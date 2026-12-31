import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/constants/app_tokens.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/date_time_utils.dart';
import '../../../shared/widgets/widgets.dart';
import '../data/mp_repository.dart';
import '../domain/mp_models.dart';

/// Read-only Morning Program attendance segment embedded inside
/// [PreacherDevoteeProfileScreen] (visible to same-centre preachers &
/// outside-centre assigned counsellors).
///
/// Includes silent preacher-only mismatch flags when a devotee self-logged
/// `ON_TIME` in Sadhana while MP Incharge marked `LATE` or `ABSENT`.
class PreacherMpAttendanceSegment extends ConsumerStatefulWidget {
  const PreacherMpAttendanceSegment({
    super.key,
    required this.devoteeId,
  });

  final String devoteeId;

  @override
  ConsumerState<PreacherMpAttendanceSegment> createState() =>
      _PreacherMpAttendanceSegmentState();
}

class _PreacherMpAttendanceSegmentState
    extends ConsumerState<PreacherMpAttendanceSegment> {
  MpPreacherDevoteeView? _data;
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
    final res = await ref
        .read(morningProgramRepositoryProvider)
        .fetchPreacherDevoteeView(devoteeId: widget.devoteeId);
    if (!mounted) return;
    switch (res) {
      case MpSuccess<MpPreacherDevoteeView>(:final data):
        setState(() {
          _data = data;
          _loading = false;
        });
      case MpError<MpPreacherDevoteeView>(:final failure):
        setState(() {
          _error = failure.message;
          _loading = false;
        });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_error != null) {
      return Center(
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
      );
    }
    final data = _data;
    if (data == null) return const Center(child: Text('No MP records yet.'));

    return ListView(
      padding: const EdgeInsets.all(AppSpacing.md),
      children: [
        AppBentoCard(
          radius: AppRadius.card,
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _MiniStat(
                label: 'Attendance',
                value: '${data.attendancePercentage}%',
              ),
              _MiniStat(
                label: 'Streak',
                value: '${data.currentFullStreakDays}d',
              ),
              _MiniStat(
                label: 'On Break',
                value: '${data.onBreakDays}d',
              ),
            ],
          ),
        ),
        if (data.mismatchFlags.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.md),
          AppBentoCard(
            radius: AppRadius.card,
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      Icons.flag_outlined,
                      size: 18,
                      color: Colors.amber.shade700,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      'Cross-check Note (Preacher only)',
                      style: context.textTheme.labelLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: Colors.amber.shade700,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                for (final flag in data.mismatchFlags)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 2),
                    child: Text(
                      '${AppDateTimeUtils.formatDateForApi(flag.date)} • '
                      '${flag.activityName}: Sadhana logged ${flag.sadhanaStatus}, '
                      'MP marked ${flag.mpStatus.label}.',
                      style: context.textTheme.bodySmall,
                    ),
                  ),
              ],
            ),
          ),
        ],
        if (data.reasonBreakdown.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.md),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              for (final r in data.reasonBreakdown)
                Chip(label: Text('${r.reason}: ${r.count}')),
            ],
          ),
        ],
        const SizedBox(height: AppSpacing.md),
        for (final day in data.days)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.sm),
            child: AppBentoCard(
              radius: AppRadius.card,
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    AppDateTimeUtils.formatDateForApi(day.date),
                    style: context.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 6),
                  for (final e in day.entries)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 2),
                      child: Row(
                        children: [
                          Expanded(child: Text(e.activityName)),
                          Text(
                            e.status.label +
                                (e.reason != null
                                    ? ' (${e.reason!.label})'
                                    : ''),
                            style: context.textTheme.labelMedium?.copyWith(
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
    );
  }
}

class _MiniStat extends StatelessWidget {
  const _MiniStat({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Column(
        children: [
          Text(
            value,
            style: context.textTheme.titleLarge?.copyWith(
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
