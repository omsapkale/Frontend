import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/constants/app_tokens.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/widgets.dart';
import '../data/mp_repository.dart';
import '../domain/mp_models.dart';
import 'widgets/mp_month_ring_calendar.dart';

/// Read-only self-view accessible from Profile → Account → My Morning Program.
/// Privacy-preserving: displays only the current devotee's own attendance in
/// the shared full-month ring calendar (never exposes mismatch flags).
class MyMorningProgramScreen extends ConsumerStatefulWidget {
  const MyMorningProgramScreen({super.key});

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
    return Scaffold(
      appBar: AppBar(title: const Text('My Morning Program')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(_error!),
                      const SizedBox(height: AppSpacing.md),
                      AppPrimaryButton(
                        label: 'Retry',
                        icon: Icons.refresh_rounded,
                        onPressed: _load,
                      ),
                    ],
                  ),
                )
              : history == null
                  ? const Center(child: Text('No attendance records yet.'))
                  : ListView(
                      padding: const EdgeInsets.all(AppSpacing.md),
                      children: [
                        AppBentoCard(
                          radius: AppRadius.card,
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.md,
                            vertical: AppSpacing.sm + 2,
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceAround,
                            children: [
                              _StatColumn(
                                label: 'Attendance',
                                value: '${history.attendancePercentage}%',
                                highlight: true,
                              ),
                              _StatColumn(
                                label: 'Streak',
                                value: '${history.currentFullStreakDays}d',
                              ),
                              _StatColumn(
                                label: 'Best',
                                value: '${history.bestFullStreakDays}d',
                              ),
                            ],
                          ),
                        ),
                        if (history.milestonesReached.isNotEmpty) ...[
                          const SizedBox(height: AppSpacing.sm),
                          Wrap(
                            spacing: 8,
                            runSpacing: 6,
                            children: [
                              for (final m in history.milestonesReached)
                                Chip(
                                  avatar: const Icon(
                                    Icons.emoji_events_outlined,
                                    size: 16,
                                  ),
                                  label: Text('$m-day milestone'),
                                ),
                            ],
                          ),
                        ],
                        const SizedBox(height: AppSpacing.sm),
                        // Shared full-month ring calendar (no preacher flags)
                        MpMonthRingCalendar(days: history.days),
                      ],
                    ),
    );
  }
}

class _StatColumn extends StatelessWidget {
  const _StatColumn({
    required this.label,
    required this.value,
    this.highlight = false,
  });

  final String label;
  final String value;
  final bool highlight;

  @override
  Widget build(BuildContext context) => Column(
        children: [
          Text(
            value,
            style: context.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w800,
              color: highlight ? context.colorScheme.primary : null,
            ),
          ),
          Text(
            label,
            style: context.textTheme.labelSmall?.copyWith(
              color: context.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      );
}
