import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/constants/app_tokens.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/spiritual_artwork.dart';
import '../../../shared/widgets/widgets.dart';
import '../data/mp_repository.dart';
import '../domain/mp_models.dart';
import 'widgets/mp_month_ring_calendar.dart';

/// Read-only self-view accessible from Profile → Account → My Morning Program.
/// Features the Gajendra lotus full-bleed hero banner, streak summary, and
/// the swipeable full-month ring calendar with connected streak ribbons.
class MyMorningProgramScreen extends ConsumerStatefulWidget {
  const MyMorningProgramScreen({
    super.key,
    this.embedded = false,
    this.topSwitcher,
    this.readOnlyNote,
  });

  /// True when embedded inside [SadhanaHomeHubScreen] (hides back arrow & Scaffold).
  final bool embedded;

  /// Optional pill switcher placed directly below the hero banner.
  final Widget? topSwitcher;

  /// Optional informational banner shown above the calendar (e.g. for
  /// non-residents viewing past attendance history).
  final String? readOnlyNote;

  @override
  ConsumerState<MyMorningProgramScreen> createState() =>
      _MyMorningProgramScreenState();
}

class _MyMorningProgramScreenState
    extends ConsumerState<MyMorningProgramScreen> {
  MpDevoteeHistory? _history;
  String? _error;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final res =
        await ref.read(morningProgramRepositoryProvider).fetchMyMorningProgram();
    if (!mounted) return;
    switch (res) {
      case MpSuccess<MpDevoteeHistory>(:final data):
        setState(() {
          _history = data;
          _loading = false;
        });
      case MpError<MpDevoteeHistory>(:final failure):
        setState(() {
          _error = failure.message;
          _loading = false;
        });
    }
  }

  @override
  Widget build(BuildContext context) {
    final history = _history;
    final topPad = MediaQuery.of(context).padding.top;
    final colorScheme = context.colorScheme;

    final body = RefreshIndicator(
      onRefresh: _load,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.only(bottom: widget.embedded ? 110 : AppSpacing.xl * 2),
        child: Stack(
          children: [
            const SpiritualHeroBackdrop(
              slot: SpiritualArtworkSlot.morningProgramHeader,
              height: 255,
              alignment: Alignment(0, 0.08),
              topScrim: true,
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (widget.embedded)
                  SizedBox(height: topPad + kToolbarHeight + 82)
                else ...[
                  // Transparent floating header row (standalone pushed route)
                  Padding(
                    padding: EdgeInsets.fromLTRB(
                      AppSpacing.sm,
                      topPad + 6,
                      AppSpacing.md,
                      0,
                    ),
                    child: Row(
                      children: [
                        IconButton(
                          style: IconButton.styleFrom(
                            backgroundColor:
                                Colors.black.withValues(alpha: 0.42),
                            foregroundColor: Colors.white,
                          ),
                          onPressed: () => Navigator.of(context).pop(),
                          icon: const Icon(Icons.arrow_back_rounded),
                        ),
                        const SizedBox(width: 8),
                        const Text(
                          'My Morning Program',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 19,
                            fontWeight: FontWeight.w700,
                            shadows: [
                              Shadow(color: Colors.black54, blurRadius: 10),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 82),
                ],

                if (_loading)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 80),
                    child: Center(child: CircularProgressIndicator()),
                  )
                else if (_error != null)
                  Padding(
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(_error!, textAlign: TextAlign.center),
                        const SizedBox(height: AppSpacing.md),
                        AppPrimaryButton(
                          label: 'Retry',
                          icon: Icons.refresh_rounded,
                          onPressed: _load,
                        ),
                      ],
                    ),
                  )
                else if (history == null)
                  const Padding(
                    padding: EdgeInsets.all(AppSpacing.lg),
                    child: Center(child: Text('No attendance records yet.')),
                  )
                else ...[
                  // Hero bottom streak + attendance summary
                  Padding(
                    padding:
                        const EdgeInsets.symmetric(horizontal: AppSpacing.md),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.baseline,
                                textBaseline: TextBaseline.alphabetic,
                                children: [
                                  Text(
                                    '${history.currentFullStreakDays}',
                                    style: context.textTheme.headlineLarge
                                        ?.copyWith(
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    'day streak',
                                    style:
                                        context.textTheme.labelLarge?.copyWith(
                                      color: colorScheme.primary,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ],
                              ),
                              Text(
                                '${history.attendancePercentage}% attendance · Best ${history.bestFullStreakDays}d',
                                style: context.textTheme.bodySmall?.copyWith(
                                  color: colorScheme.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (history.milestonesReached.isNotEmpty)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: colorScheme.primary.withValues(alpha: 0.16),
                              borderRadius:
                                  BorderRadius.circular(AppRadius.full),
                              border: Border.all(
                                color:
                                    colorScheme.primary.withValues(alpha: 0.45),
                              ),
                            ),
                            child: Text(
                              '🏆 ${history.milestonesReached.last}d',
                              style: context.textTheme.labelSmall?.copyWith(
                                color: colorScheme.primary,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  if (widget.topSwitcher != null) ...[
                    const SizedBox(height: AppSpacing.xs),
                    widget.topSwitcher!,
                  ],
                  if (widget.readOnlyNote != null) ...[
                    const SizedBox(height: AppSpacing.xs),
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.md,
                      ),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.sm + 4,
                          vertical: AppSpacing.sm,
                        ),
                        decoration: BoxDecoration(
                          color: colorScheme.surfaceContainerHighest
                              .withValues(alpha: 0.65),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: colorScheme.outlineVariant
                                .withValues(alpha: 0.55),
                          ),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(
                              Icons.info_outline_rounded,
                              size: 16,
                              color: colorScheme.primary,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                widget.readOnlyNote!,
                                style: context.textTheme.bodySmall?.copyWith(
                                  color: colorScheme.onSurfaceVariant,
                                  height: 1.35,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: AppSpacing.sm),
                  Padding(
                    padding:
                        const EdgeInsets.symmetric(horizontal: AppSpacing.md),
                    child: MpMonthRingCalendar(days: history.days),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );

    if (widget.embedded) return body;
    return Scaffold(
      extendBodyBehindAppBar: true,
      body: body,
    );
  }
}
