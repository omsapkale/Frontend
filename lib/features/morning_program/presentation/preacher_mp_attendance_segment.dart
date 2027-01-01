import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/constants/app_tokens.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/widgets.dart';
import '../data/mp_repository.dart';
import '../domain/mp_models.dart';
import 'widgets/mp_month_ring_calendar.dart';

/// Read-only Morning Program attendance segment embedded inside
/// [PreacherDevoteeProfileScreen] (visible to same-centre preachers &
/// outside-centre assigned counsellors).
///
/// Uses the shared full-month ring calendar with silent preacher-only mismatch
/// dots & per-day notes.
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
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: AppSpacing.sm + 2,
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _MiniStat(
                label: 'Attendance',
                value: '${data.attendancePercentage}%',
                highlight: true,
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
        const SizedBox(height: AppSpacing.sm),
        MpMonthRingCalendar(
          days: data.days,
          mismatchFlags: data.mismatchFlags,
        ),
        if (data.reasonBreakdown.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.sm),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              for (final r in data.reasonBreakdown)
                Chip(label: Text('${r.reason}: ${r.count}')),
            ],
          ),
        ],
      ],
    );
  }
}

class _MiniStat extends StatelessWidget {
  const _MiniStat({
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
