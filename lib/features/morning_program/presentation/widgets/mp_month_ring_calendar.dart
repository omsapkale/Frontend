import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../../core/constants/app_tokens.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/date_time_utils.dart';
import '../../../../shared/widgets/widgets.dart';
import '../../domain/mp_models.dart';

/// Shared full-month ring calendar used in both:
/// - **Preacher → Devotee Profile → MP tab** (with optional silent mismatch
///   flags shown only to preachers)
/// - **Profile → My Morning Program** (read-only self-view, never shows flags)
///
/// Each date renders a proportional circular ring (`Full`, `Partial`, `Absent`,
/// `Break`, or empty future/unmarked). Tapping a date smoothly updates the
/// single insight card right below.
class MpMonthRingCalendar extends StatefulWidget {
  const MpMonthRingCalendar({
    super.key,
    required this.days,
    this.mismatchFlags = const [],
  });

  final List<MpDayHistoryRecord> days;

  /// Only passed in Preacher view — leaves a tiny gold dot on flagged dates
  /// and displays the silent note strictly inside that day's detail card.
  final List<MpMismatchFlag> mismatchFlags;

  @override
  State<MpMonthRingCalendar> createState() => _MpMonthRingCalendarState();
}

class _MpMonthRingCalendarState extends State<MpMonthRingCalendar> {
  static const List<String> _weekdays = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];
  static const List<String> _months = [
    'January',
    'February',
    'March',
    'April',
    'May',
    'June',
    'July',
    'August',
    'September',
    'October',
    'November',
    'December',
  ];

  String _monthYear(DateTime d) => '${_months[d.month - 1]} ${d.year}';
  String _shortMonth(DateTime d) => _months[d.month - 1].substring(0, 3);

  late DateTime _visibleMonth;
  late DateTime _selectedDate;

  @override
  void initState() {
    super.initState();
    final sorted = [...widget.days]..sort((a, b) => b.date.compareTo(a.date));
    final latest = sorted.isNotEmpty ? sorted.first.date : DateTime.now();
    _selectedDate = DateTime(latest.year, latest.month, latest.day);
    _visibleMonth = DateTime(latest.year, latest.month);
  }

  bool _sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  String _dateKey(DateTime d) => AppDateTimeUtils.formatDateForApi(d);

  void _shiftMonth(int delta) {
    setState(() {
      _visibleMonth = DateTime(_visibleMonth.year, _visibleMonth.month + delta);
    });
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final byDate = <String, MpDayHistoryRecord>{
      for (final r in widget.days) _dateKey(r.date): r,
    };
    final flagsByDate = <String, List<MpMismatchFlag>>{};
    for (final f in widget.mismatchFlags) {
      flagsByDate.putIfAbsent(_dateKey(f.date), () => []).add(f);
    }

    final firstOfMonth = DateTime(_visibleMonth.year, _visibleMonth.month, 1);
    final daysInMonth =
        DateTime(_visibleMonth.year, _visibleMonth.month + 1, 0).day;
    final leadingEmpty = firstOfMonth.weekday - DateTime.monday;
    final totalCells = ((leadingEmpty + daysInMonth) / 7).ceil() * 7;

    final selectedKey = _dateKey(_selectedDate);
    final selectedRecord = byDate[selectedKey];
    final selectedFlags = flagsByDate[selectedKey] ?? const <MpMismatchFlag>[];

    final prevMonthLabel =
        _shortMonth(DateTime(_visibleMonth.year, _visibleMonth.month - 1));
    final nextMonthLabel =
        _shortMonth(DateTime(_visibleMonth.year, _visibleMonth.month + 1));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppBentoCard(
          radius: AppRadius.card,
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  TextButton(
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      minimumSize: const Size(0, 32),
                    ),
                    onPressed: () => _shiftMonth(-1),
                    child: Text(
                      '‹ $prevMonthLabel',
                      style: context.textTheme.labelMedium?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                  Expanded(
                    child: Text(
                      _monthYear(_visibleMonth),
                      textAlign: TextAlign.center,
                      style: context.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  TextButton(
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      minimumSize: const Size(0, 32),
                    ),
                    onPressed: () => _shiftMonth(1),
                    child: Text(
                      '$nextMonthLabel ›',
                      style: context.textTheme.labelMedium?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.xs),
              Row(
                children: [
                  for (final label in _weekdays)
                    Expanded(
                      child: Text(
                        label,
                        textAlign: TextAlign.center,
                        style: context.textTheme.labelSmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: totalCells,
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 7,
                  mainAxisSpacing: 8,
                  crossAxisSpacing: 2,
                ),
                itemBuilder: (context, idx) {
                  final dayNum = idx - leadingEmpty + 1;
                  if (dayNum < 1 || dayNum > daysInMonth) {
                    return const SizedBox.shrink();
                  }
                  final date =
                      DateTime(_visibleMonth.year, _visibleMonth.month, dayNum);
                  final key = _dateKey(date);
                  final rec = byDate[key];
                  final hasFlag = (flagsByDate[key] ?? const []).isNotEmpty;
                  final isSelected = _sameDay(date, _selectedDate);

                  final (double progress, Color ringColor) =
                      _ringStyleFor(context, rec);

                  return InkWell(
                    onTap: () => setState(() => _selectedDate = date),
                    customBorder: const CircleBorder(),
                    child: Center(
                      child: SizedBox(
                        width: 40,
                        height: 40,
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            if (isSelected)
                              Container(
                                width: 40,
                                height: 40,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: colorScheme.primary
                                      .withValues(alpha: 0.16),
                                ),
                              ),
                            CustomPaint(
                              size: const Size(38, 38),
                              painter: _DayRingPainter(
                                progress: progress,
                                trackColor:
                                    colorScheme.surfaceContainerHighest,
                                ringColor: ringColor,
                                strokeWidth: isSelected ? 3.0 : 2.4,
                              ),
                            ),
                            Text(
                              '$dayNum',
                              style: context.textTheme.labelMedium?.copyWith(
                                fontWeight: FontWeight.w700,
                                color: isSelected
                                    ? colorScheme.primary
                                    : (rec == null
                                        ? colorScheme.onSurfaceVariant
                                        : colorScheme.onSurface),
                              ),
                            ),
                            if (hasFlag)
                              Positioned(
                                top: 1,
                                right: 2,
                                child: Container(
                                  width: 8,
                                  height: 8,
                                  decoration: BoxDecoration(
                                    color: colorScheme.primary,
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: colorScheme.surface,
                                      width: 1,
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
              const SizedBox(height: AppSpacing.sm),
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 12,
                runSpacing: 4,
                children: [
                  _LegendDot(
                    color: context.semanticColors.success,
                    label: 'Full',
                  ),
                  const _LegendDot(color: Colors.amber, label: 'Partial'),
                  _LegendDot(color: colorScheme.error, label: 'Absent'),
                  _LegendDot(
                    color: colorScheme.outline,
                    label: 'Break',
                  ),
                  if (widget.mismatchFlags.isNotEmpty)
                    _LegendDot(
                      color: colorScheme.primary,
                      label: 'Flag',
                    ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        // Single Selected Day Insight Card
        _SelectedDayCard(
          date: _selectedDate,
          record: selectedRecord,
          flags: selectedFlags,
        ),
      ],
    );
  }

  (double, Color) _ringStyleFor(
    BuildContext context,
    MpDayHistoryRecord? rec,
  ) {
    final colorScheme = context.colorScheme;
    if (rec == null) return (0.0, Colors.transparent);
    if (rec.onBreakSnapshot) return (1.0, colorScheme.outline);
    final entries = rec.entries;
    if (entries.isEmpty) return (0.0, Colors.transparent);

    final present =
        entries.where((e) => e.status == MpAttendanceStatus.present).length;
    final late =
        entries.where((e) => e.status == MpAttendanceStatus.late).length;
    final absent =
        entries.where((e) => e.status == MpAttendanceStatus.absent).length;
    final total = entries.length;

    final pct = ((present + late * 0.5) / total).clamp(0.0, 1.0);
    if (present == total) return (1.0, context.semanticColors.success);
    if (absent > 0 && present < total - 1) return (pct, colorScheme.error);
    if (absent > 0) return (pct, colorScheme.error);
    return (pct, Colors.amber);
  }
}

class _DayRingPainter extends CustomPainter {
  const _DayRingPainter({
    required this.progress,
    required this.trackColor,
    required this.ringColor,
    required this.strokeWidth,
  });

  final double progress;
  final Color trackColor;
  final Color ringColor;
  final double strokeWidth;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (size.width - strokeWidth) / 2;

    final trackPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..color = trackColor;
    canvas.drawCircle(center, radius, trackPaint);

    if (progress <= 0) return;
    final ringPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round
      ..color = ringColor;

    final sweep = 2 * math.pi * progress.clamp(0.0, 1.0);
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      -math.pi / 2,
      sweep,
      false,
      ringPaint,
    );
  }

  @override
  bool shouldRepaint(covariant _DayRingPainter old) =>
      old.progress != progress ||
      old.ringColor != ringColor ||
      old.trackColor != trackColor ||
      old.strokeWidth != strokeWidth;
}

class _LegendDot extends StatelessWidget {
  const _LegendDot({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 7,
            height: 7,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 4),
          Text(
            label,
            style: context.textTheme.labelSmall?.copyWith(
              fontSize: 10,
              color: context.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      );
}

class _SelectedDayCard extends StatelessWidget {
  const _SelectedDayCard({
    required this.date,
    required this.record,
    required this.flags,
  });

  final DateTime date;
  final MpDayHistoryRecord? record;
  final List<MpMismatchFlag> flags;

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final title = AppDateTimeUtils.formatDayAndShortDate(date);
    final rec = record;

    if (rec == null) {
      return AppBentoCard(
        radius: AppRadius.card,
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: context.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'No Morning Program record for this date.',
              style: context.textTheme.bodySmall?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      );
    }

    if (rec.onBreakSnapshot) {
      return AppBentoCard(
        radius: AppRadius.card,
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: context.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Devotee was on break on this date.',
                    style: context.textTheme.bodySmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            Container(
              padding:
                  const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: colorScheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(AppRadius.full),
              ),
              child: Text(
                'ON BREAK',
                style: context.textTheme.labelSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      );
    }

    final present =
        rec.entries.where((e) => e.status == MpAttendanceStatus.present).length;
    final late =
        rec.entries.where((e) => e.status == MpAttendanceStatus.late).length;
    final pct = rec.entries.isEmpty
        ? 0
        : (((present + late * 0.5) / rec.entries.length) * 100).round();

    return AppBentoCard(
      radius: AppRadius.card,
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: context.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                decoration: BoxDecoration(
                  color: colorScheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(AppRadius.full),
                ),
                child: Text(
                  '$pct%',
                  style: context.textTheme.labelSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          if (flags.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.sm),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: Colors.amber.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(AppRadius.cardSm),
                border: Border.all(
                  color: colorScheme.primary.withValues(alpha: 0.4),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final f in flags)
                    Text(
                      '⚑ ${f.activityName}: Sadhana logged ${f.sadhanaStatus}, '
                      'MP marked ${f.mpStatus.label}.',
                      style: context.textTheme.bodySmall?.copyWith(
                        color: Colors.amber.shade400,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                ],
              ),
            ),
          ],
          const SizedBox(height: AppSpacing.sm),
          for (final e in rec.entries)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      e.activityName,
                      style: context.textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                  Text(
                    e.status.label +
                        (e.reason != null ? ' · ${e.reason!.label}' : ''),
                    style: context.textTheme.labelMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: switch (e.status) {
                        MpAttendanceStatus.present =>
                          context.semanticColors.success,
                        MpAttendanceStatus.late => Colors.amber,
                        MpAttendanceStatus.absent => colorScheme.error,
                        _ => colorScheme.onSurfaceVariant,
                      },
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
