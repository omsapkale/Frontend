import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../../core/constants/app_tokens.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/date_time_utils.dart';
import '../../../../shared/widgets/widgets.dart';
import '../../domain/mp_models.dart';

/// Shared full-month ring calendar with:
/// - Smooth left/right **month swipe** transition (`AnimatedSwitcher` + slide)
/// - **Connected streak ribbons** across consecutive 4/4 Present days in each
///   week row (keeping every date number crisp & visible, never covered by ticks)
/// - Optional silent preacher-only mismatch dots & per-day notes
class MpMonthRingCalendar extends StatefulWidget {
  const MpMonthRingCalendar({
    super.key,
    required this.days,
    this.mismatchFlags = const [],
  });

  final List<MpDayHistoryRecord> days;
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

  late DateTime _visibleMonth;
  late DateTime _selectedDate;
  int _swipeDirection = 1; // 1 = next month, -1 = previous month

  String _monthYear(DateTime d) => '${_months[d.month - 1]} ${d.year}';
  String _shortMonth(DateTime d) => _months[d.month - 1].substring(0, 3);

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
      _swipeDirection = delta >= 0 ? 1 : -1;
      _visibleMonth = DateTime(_visibleMonth.year, _visibleMonth.month + delta);
    });
  }

  bool _isFullDay(MpDayHistoryRecord? rec) {
    if (rec == null || rec.onBreakSnapshot || rec.entries.isEmpty) return false;
    return rec.entries.every((e) => e.status == MpAttendanceStatus.present);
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

              // Smooth left/right swipeable month grid with connected streak ribbons
              GestureDetector(
                behavior: HitTestBehavior.translucent,
                onHorizontalDragEnd: (details) {
                  final v = details.primaryVelocity ?? 0;
                  if (v < -250) {
                    _shiftMonth(1);
                  } else if (v > 250) {
                    _shiftMonth(-1);
                  }
                },
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 240),
                  switchInCurve: Curves.easeOutCubic,
                  switchOutCurve: Curves.easeInCubic,
                  transitionBuilder: (child, animation) {
                    final begin = Offset(0.14 * _swipeDirection, 0);
                    return FadeTransition(
                      opacity: animation,
                      child: SlideTransition(
                        position: Tween<Offset>(
                          begin: begin,
                          end: Offset.zero,
                        ).animate(animation),
                        child: child,
                      ),
                    );
                  },
                  child: KeyedSubtree(
                    key: ValueKey('${_visibleMonth.year}-${_visibleMonth.month}'),
                    child: _buildMonthRows(
                      context,
                      byDate,
                      flagsByDate,
                    ),
                  ),
                ),
              ),

              const SizedBox(height: AppSpacing.sm),
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 12,
                runSpacing: 4,
                children: [
                  _LegendStreakBar(color: context.semanticColors.success),
                  const _LegendDot(color: Colors.amber, label: 'Partial'),
                  _LegendDot(color: colorScheme.error, label: 'Absent'),
                  _LegendDot(color: colorScheme.outline, label: 'Break'),
                  if (widget.mismatchFlags.isNotEmpty)
                    _LegendDot(color: colorScheme.primary, label: 'Flag'),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                'Swipe left or right to switch months',
                textAlign: TextAlign.center,
                style: context.textTheme.labelSmall?.copyWith(
                  fontSize: 10,
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        _SelectedDayCard(
          date: _selectedDate,
          record: selectedRecord,
          flags: selectedFlags,
        ),
      ],
    );
  }

  Widget _buildMonthRows(
    BuildContext context,
    Map<String, MpDayHistoryRecord> byDate,
    Map<String, List<MpMismatchFlag>> flagsByDate,
  ) {
    final colorScheme = context.colorScheme;
    final success = context.semanticColors.success;
    final firstOfMonth = DateTime(_visibleMonth.year, _visibleMonth.month, 1);
    final daysInMonth =
        DateTime(_visibleMonth.year, _visibleMonth.month + 1, 0).day;
    final leadingEmpty = firstOfMonth.weekday - DateTime.monday;
    final weekCount = ((leadingEmpty + daysInMonth) / 7).ceil();

    return Column(
      children: [
        for (int w = 0; w < weekCount; w++) ...[
          if (w > 0) const SizedBox(height: 6),
          Row(
            children: [
              for (int col = 0; col < 7; col++)
                Expanded(
                  child: () {
                    final dayNum = w * 7 + col - leadingEmpty + 1;
                    if (dayNum < 1 || dayNum > daysInMonth) {
                      return const SizedBox(height: 40);
                    }
                    final date = DateTime(
                      _visibleMonth.year,
                      _visibleMonth.month,
                      dayNum,
                    );
                    final key = _dateKey(date);
                    final rec = byDate[key];
                    final isFull = _isFullDay(rec);
                    final hasFlag =
                        (flagsByDate[key] ?? const []).isNotEmpty;
                    final isSelected = _sameDay(date, _selectedDate);

                    // Check adjacent days in same row for connected streak ribbon
                    final prevDayNum = dayNum - 1;
                    final nextDayNum = dayNum + 1;
                    final prevFull = col > 0 &&
                        prevDayNum >= 1 &&
                        _isFullDay(
                          byDate[_dateKey(DateTime(
                            _visibleMonth.year,
                            _visibleMonth.month,
                            prevDayNum,
                          ))],
                        );
                    final nextFull = col < 6 &&
                        nextDayNum <= daysInMonth &&
                        _isFullDay(
                          byDate[_dateKey(DateTime(
                            _visibleMonth.year,
                            _visibleMonth.month,
                            nextDayNum,
                          ))],
                        );

                    final showRibbon = isFull && (prevFull || nextFull);
                    final (double progress, Color ringColor) =
                        _ringStyleFor(context, rec);

                    return InkWell(
                      onTap: () => setState(() => _selectedDate = date),
                      borderRadius: BorderRadius.circular(20),
                      child: Container(
                        height: 40,
                        alignment: Alignment.center,
                        decoration: showRibbon
                            ? BoxDecoration(
                                color: success.withValues(alpha: 0.16),
                                borderRadius: BorderRadius.horizontal(
                                  left: prevFull
                                      ? Radius.zero
                                      : const Radius.circular(20),
                                  right: nextFull
                                      ? Radius.zero
                                      : const Radius.circular(20),
                                ),
                              )
                            : null,
                        child: SizedBox(
                          width: 36,
                          height: 36,
                          child: Stack(
                            alignment: Alignment.center,
                            children: [
                              if (isSelected)
                                Container(
                                  width: 36,
                                  height: 36,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: colorScheme.primary
                                        .withValues(alpha: 0.20),
                                  ),
                                )
                              else if (isFull)
                                Container(
                                  width: 34,
                                  height: 34,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: success.withValues(alpha: 0.14),
                                  ),
                                ),
                              CustomPaint(
                                size: const Size(36, 36),
                                painter: _DayRingPainter(
                                  progress: progress,
                                  trackColor: rec == null
                                      ? colorScheme.surfaceContainerHighest
                                      : Colors.transparent,
                                  ringColor: isSelected
                                      ? colorScheme.primary
                                      : ringColor,
                                  strokeWidth: isSelected ? 2.8 : 2.1,
                                ),
                              ),
                              // Date number ALWAYS crisp and visible (no ticks covering it)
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
                                  top: 0,
                                  right: 1,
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
                  }(),
                ),
            ],
          ),
        ],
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

    if (trackColor.a > 0) {
      final trackPaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..color = trackColor;
      canvas.drawCircle(center, radius, trackPaint);
    }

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

class _LegendStreakBar extends StatelessWidget {
  const _LegendStreakBar({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 14,
            height: 6,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.45),
              borderRadius: BorderRadius.circular(4),
            ),
          ),
          const SizedBox(width: 4),
          Text(
            'Streak',
            style: context.textTheme.labelSmall?.copyWith(
              fontSize: 10,
              color: context.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      );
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
                    'On break on this date.',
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
