import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/constants/app_tokens.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/date_time_utils.dart';
import '../../../shared/widgets/widgets.dart';
import '../data/mp_repository.dart';
import '../domain/mp_models.dart';

/// Read-only self-view accessible from Profile → Account → My Morning Program.
/// Privacy-preserving: displays only the current devotee's own attendance.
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
                          padding: const EdgeInsets.all(AppSpacing.md),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceAround,
                            children: [
                              _StatColumn(
                                label: 'Attendance',
                                value: '${history.attendancePercentage}%',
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
                        const SizedBox(height: AppSpacing.md),
                        Text(
                          'Recent Days',
                          style: context.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        for (final day in history.days)
                          Padding(
                            padding:
                                const EdgeInsets.only(bottom: AppSpacing.sm),
                            child: AppBentoCard(
                              radius: AppRadius.card,
                              padding: const EdgeInsets.all(AppSpacing.md),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    AppDateTimeUtils.formatDateForApi(day.date),
                                    style: context.textTheme.titleSmall
                                        ?.copyWith(fontWeight: FontWeight.w700),
                                  ),
                                  const SizedBox(height: 6),
                                  for (final e in day.entries)
                                    Padding(
                                      padding: const EdgeInsets.symmetric(
                                          vertical: 2),
                                      child: Row(
                                        children: [
                                          Expanded(child: Text(e.activityName)),
                                          Text(
                                            e.status.label +
                                                (e.reason != null
                                                    ? ' (${e.reason!.label})'
                                                    : ''),
                                            style: context.textTheme.labelMedium
                                                ?.copyWith(
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ),
                      ],
                    ),
    );
  }
}

class _StatColumn extends StatelessWidget {
  const _StatColumn({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Column(
        children: [
          Text(
            value,
            style: context.textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.w800,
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
