import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/constants/app_tokens.dart';
import '../../../../core/router/app_routes.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/date_time_utils.dart';
import '../../../../shared/widgets/widgets.dart';
import '../../domain/sadhana_analytics_models.dart';

/// Monthly calendar where each date is surrounded by a circular progress ring
/// representing that day's Sadhana %, paired with a top semi-circular arc gauge
/// (inspired by photo #2).
///
/// Tapping any date opens the full Day Analytical Insight Sheet.
class SadhanaRingCalendar extends StatefulWidget {
  const SadhanaRingCalendar({
    super.key,
    required this.dailyPoints,
  });

  final List<DailyCalendarPoint> dailyPoints;

  @override
  State<SadhanaRingCalendar> createState() => _SadhanaRingCalendarState();
}

class _SadhanaRingCalendarState extends State<SadhanaRingCalendar> {
  late DateTime _visibleMonth;
  DateTime? _selectedDate;
  int _swipeDirection = 1; // 1 = next month, -1 = previous month

  void _shiftMonth(int delta) {
    HapticFeedback.selectionClick();
    setState(() {
      _swipeDirection = delta >= 0 ? 1 : -1;
      _visibleMonth = DateTime(_visibleMonth.year, _visibleMonth.month + delta, 1);
    });
  }

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _visibleMonth = DateTime(now.year, now.month, 1);
    _selectedDate = DateTime(now.year, now.month, now.day);
  }

  DailyCalendarPoint? _pointForDate(DateTime date) {
    for (final p in widget.dailyPoints) {
      if (p.date.year == date.year &&
          p.date.month == date.month &&
          p.date.day == date.day) {
        return p;
      }
    }
    return null;
  }

  String _monthLabel(DateTime dt) {
    const names = [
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
    return '${names[dt.month - 1]} ${dt.year}';
  }

  String _shortMonth(DateTime dt) {
    const names = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    return names[dt.month - 1];
  }

  String _captionForScore(double score) {
    if (score >= 88) return 'Steady and inspiring Sadhana!';
    if (score >= 75) return 'Good momentum — keep going!';
    if (score >= 55) return 'Solid effort — check focus areas.';
    return 'Gentle reminder to get back on track.';
  }

  Future<void> _openDayInsightSheet(
    BuildContext context,
    DailyCalendarPoint point,
  ) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _DayInsightSheet(point: point),
    );
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = context.textTheme;
    final colorScheme = context.colorScheme;
    final accents = context.accentColors;
    final semantic = context.semanticColors;

    final daysInMonth = DateUtils.getDaysInMonth(_visibleMonth.year, _visibleMonth.month);
    final firstWeekdayOffset = _visibleMonth.weekday - 1; // Monday = 0
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    final selectedPoint = _selectedDate != null ? _pointForDate(_selectedDate!) : null;
    final monthPoints = widget.dailyPoints.where(
      (p) =>
          p.date.year == _visibleMonth.year &&
          p.date.month == _visibleMonth.month &&
          p.submissionState != DaySubmissionState.missed &&
          p.submissionState != DaySubmissionState.future,
    );
    final displayPct = selectedPoint != null && selectedPoint.scorePercent > 0
        ? selectedPoint.scorePercent
        : (monthPoints.isEmpty
            ? 0.0
            : monthPoints.map((e) => e.scorePercent).reduce((a, b) => a + b) /
                monthPoints.length);

    final gaugeColor = displayPct >= 80
        ? accents.green.foreground
        : (displayPct >= 60 ? accents.yellow.foreground : accents.orange.foreground);

    final prevMonth = DateTime(_visibleMonth.year, _visibleMonth.month - 1, 1);
    final nextMonth = DateTime(_visibleMonth.year, _visibleMonth.month + 1, 1);

    return AppBentoCard(
      radius: AppRadius.cardLg,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Top semi-circular arc gauge
          SizedBox(
            height: 150,
            child: Stack(
              alignment: Alignment.center,
              children: [
                CustomPaint(
                  size: const Size(230, 140),
                  painter: _SemiGaugePainter(
                    progress: (displayPct / 100).clamp(0.0, 1.0),
                    activeColor: gaugeColor,
                    trackColor: colorScheme.surfaceContainerHighest,
                  ),
                ),
                Positioned(
                  bottom: 14,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        '${displayPct.round()}%',
                        style: textTheme.displaySmall?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: colorScheme.onSurface,
                        ),
                      ),
                      Text(
                        selectedPoint != null
                            ? AppDateTimeUtils.formatDayAndShortDate(selectedPoint.date)
                            : 'Monthly Average',
                        style: textTheme.labelMedium?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          // Status caption placed cleanly BELOW the semicircle so it never overlaps the arc
          const SizedBox(height: 6),
          Text(
            _captionForScore(displayPct),
            textAlign: TextAlign.center,
            style: textTheme.bodySmall?.copyWith(
              color: gaugeColor,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          // Month switcher row (supports past & future months)
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              TextButton(
                onPressed: () => _shiftMonth(-1),
                child: Text(
                  '‹ ${_shortMonth(prevMonth)}',
                  style: textTheme.labelMedium?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
              Expanded(
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 220),
                  child: Text(
                    _monthLabel(_visibleMonth),
                    key: ValueKey('label-${_visibleMonth.year}-${_visibleMonth.month}'),
                    style: textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
              TextButton(
                onPressed: () => _shiftMonth(1),
                child: Text(
                  '${_shortMonth(nextMonth)} ›',
                  style: textTheme.labelMedium?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          // Weekday header
          Row(
            children: const ['M', 'T', 'W', 'T', 'F', 'S', 'S']
                .map(
                  (d) => Expanded(
                    child: Center(
                      child: Text(
                        d,
                        style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
                      ),
                    ),
                  ),
                )
                .toList(),
          ),
          const SizedBox(height: AppSpacing.xs),
          // Calendar grid with smooth left/right month swipe transition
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
              duration: const Duration(milliseconds: 260),
              switchInCurve: Curves.easeOutCubic,
              switchOutCurve: Curves.easeInCubic,
              transitionBuilder: (child, animation) {
                final begin = Offset(0.16 * _swipeDirection, 0);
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
              child: GridView.builder(
                key: ValueKey('grid-${_visibleMonth.year}-${_visibleMonth.month}'),
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 7,
                  mainAxisSpacing: 8,
                  crossAxisSpacing: 4,
                  childAspectRatio: 1,
                ),
                itemCount: firstWeekdayOffset + daysInMonth,
                itemBuilder: (context, index) {
              if (index < firstWeekdayOffset) return const SizedBox.shrink();
              final dayNum = index - firstWeekdayOffset + 1;
              final date = DateTime(_visibleMonth.year, _visibleMonth.month, dayNum);
              final isFuture = date.isAfter(today);
              final isSelected = _selectedDate != null &&
                  _selectedDate!.year == date.year &&
                  _selectedDate!.month == date.month &&
                  _selectedDate!.day == date.day;
              final point = _pointForDate(date);
              final pct = point?.scorePercent ?? 0;

              Color ringColor;
              if (isFuture || point == null || point.submissionState == DaySubmissionState.missed) {
                ringColor = colorScheme.outlineVariant;
              } else if (point.submissionState == DaySubmissionState.late) {
                ringColor = semantic.warning;
              } else if (point.submissionState == DaySubmissionState.pending) {
                ringColor = accents.blue.foreground;
              } else {
                ringColor = accents.green.foreground;
              }

              return InkWell(
                borderRadius: BorderRadius.circular(24),
                onTap: isFuture || point == null
                    ? null
                    : () {
                        HapticFeedback.selectionClick();
                        setState(() {
                          _selectedDate = date;
                        });
                        _openDayInsightSheet(context, point);
                      },
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    CustomPaint(
                      size: const Size(38, 38),
                      painter: _DayRingPainter(
                        progress: isFuture || point == null ? 0 : (pct / 100).clamp(0.0, 1.0),
                        ringColor: ringColor,
                        trackColor: isFuture
                            ? Colors.transparent
                            : colorScheme.surfaceContainerHighest.withValues(alpha: 0.7),
                        isSelected: isSelected,
                      ),
                    ),
                    Text(
                      '$dayNum',
                      style: textTheme.labelMedium?.copyWith(
                        fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                        color: isFuture
                            ? colorScheme.onSurfaceVariant.withValues(alpha: 0.35)
                            : colorScheme.onSurface,
                      ),
                    ),
                    if (point != null && point.submissionState == DaySubmissionState.late)
                      Positioned(
                        bottom: 3,
                        child: Container(
                          width: 4,
                          height: 4,
                          decoration: BoxDecoration(
                            color: semantic.warning,
                            shape: BoxShape.circle,
                          ),
                        ),
                      ),
                  ],
                ),
              );
            },
          ),
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.xxs,
            children: [
              _LegendItem(color: accents.green.foreground, label: 'On time'),
              _LegendItem(color: semantic.warning, label: 'Late'),
              _LegendItem(color: accents.blue.foreground, label: 'Today'),
              _LegendItem(color: colorScheme.outlineVariant, label: 'Missed'),
            ],
          ),
          const SizedBox(height: AppSpacing.xxs),
          Text(
            'Swipe left or right to switch months • Tap any date for daily insight',
            style: textTheme.bodySmall?.copyWith(color: colorScheme.onSurfaceVariant),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}

class _LegendItem extends StatelessWidget {
  const _LegendItem({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 4),
        Text(label, style: context.textTheme.labelSmall),
      ],
    );
  }
}

class _SemiGaugePainter extends CustomPainter {
  _SemiGaugePainter({
    required this.progress,
    required this.activeColor,
    required this.trackColor,
  });

  final double progress;
  final Color activeColor;
  final Color trackColor;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height - 16);
    final radius = math.min(size.width / 2 - 16, size.height - 26);
    const startAngle = math.pi;
    const totalSweep = math.pi;

    final trackPaint = Paint()
      ..color = trackColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 14
      ..strokeCap = StrokeCap.round;

    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      startAngle,
      totalSweep,
      false,
      trackPaint,
    );

    final sweep = totalSweep * progress.clamp(0.0, 1.0);
    if (sweep > 0) {
      final activePaint = Paint()
        ..color = activeColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 14
        ..strokeCap = StrokeCap.round;

      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        startAngle,
        sweep,
        false,
        activePaint,
      );

      // Glowing end thumb
      final endAngle = startAngle + sweep;
      final thumb = Offset(
        center.dx + math.cos(endAngle) * radius,
        center.dy + math.sin(endAngle) * radius,
      );
      canvas.drawCircle(
        thumb,
        10,
        Paint()..color = activeColor.withValues(alpha: 0.3),
      );
      canvas.drawCircle(
        thumb,
        6,
        Paint()..color = Colors.black,
      );
      canvas.drawCircle(
        thumb,
        6,
        Paint()
          ..color = activeColor
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _SemiGaugePainter oldDelegate) {
    return oldDelegate.progress != progress || oldDelegate.activeColor != activeColor;
  }
}

class _DayRingPainter extends CustomPainter {
  _DayRingPainter({
    required this.progress,
    required this.ringColor,
    required this.trackColor,
    required this.isSelected,
  });

  final double progress;
  final Color ringColor;
  final Color trackColor;
  final bool isSelected;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2 - 2.5;

    if (isSelected) {
      canvas.drawCircle(
        center,
        radius - 1,
        Paint()..color = ringColor.withValues(alpha: 0.16),
      );
    }

    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..color = trackColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.4,
    );

    if (progress > 0) {
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        -math.pi / 2,
        math.pi * 2 * progress.clamp(0.0, 1.0),
        false,
        Paint()
          ..color = ringColor
          ..style = PaintingStyle.stroke
          ..strokeWidth = isSelected ? 3.2 : 2.6
          ..strokeCap = StrokeCap.round,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _DayRingPainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.ringColor != ringColor ||
        oldDelegate.isSelected != isSelected;
  }
}

class _DayInsightSheet extends StatelessWidget {
  const _DayInsightSheet({required this.point});

  final DailyCalendarPoint point;

  @override
  Widget build(BuildContext context) {
    final textTheme = context.textTheme;
    final colorScheme = context.colorScheme;
    final accents = context.accentColors;

    final statusTone = switch (point.submissionState) {
      DaySubmissionState.onTime => AppStatusTone.success,
      DaySubmissionState.late => AppStatusTone.warning,
      DaySubmissionState.pending => AppStatusTone.info,
      DaySubmissionState.missed || DaySubmissionState.future => AppStatusTone.neutral,
    };

    return SafeArea(
      child: DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.68,
        minChildSize: 0.45,
        maxChildSize: 0.9,
        builder: (context, scrollController) {
          return SingleChildScrollView(
            controller: scrollController,
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.md,
              AppSpacing.xs,
              AppSpacing.md,
              AppSpacing.lg,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            AppDateTimeUtils.formatDayAndShortDate(point.date),
                            style: textTheme.titleLarge,
                          ),
                          if (point.submittedAtLabelIst != null)
                            Text(
                              point.submittedAtLabelIst!,
                              style: textTheme.bodySmall?.copyWith(
                                color: colorScheme.onSurfaceVariant,
                              ),
                            ),
                        ],
                      ),
                    ),
                    Text(
                      '${point.scorePercent.round()}%',
                      style: textTheme.headlineMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: accents.green.foreground,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.xs),
                Wrap(
                  spacing: AppSpacing.xs,
                  runSpacing: AppSpacing.xs,
                  children: [
                    AppStatusChip(
                      label: point.submissionState.label,
                      tone: statusTone,
                    ),
                    AppStatusChip(
                      label: point.locked ? 'Locked • Read-only' : 'Editable',
                      tone: point.locked ? AppStatusTone.warning : AppStatusTone.info,
                      icon: point.locked ? Icons.lock_outline : Icons.lock_open_outlined,
                    ),
                    AppStatusChip(
                      label: 'Card +${point.cardFillingMarks.toStringAsFixed(0)} marks',
                      tone: AppStatusTone.neutral,
                    ),
                  ],
                ),
                if (!point.locked) ...[
                  const SizedBox(height: AppSpacing.sm),
                  AppPrimaryButton(
                    label: point.submissionState == DaySubmissionState.missed ||
                            point.submissionState == DaySubmissionState.pending
                        ? 'Fill Entry for This Day'
                        : 'Edit Entry for This Day',
                    icon: Icons.edit_calendar_outlined,
                    onPressed: () {
                      Navigator.of(context).pop();
                      final dateStr = AppDateTimeUtils.formatDateForApi(point.date);
                      context.push('${AppRoutes.sadhanaEntryPath}?date=$dateStr');
                    },
                  ),
                ],
                if (point.comparisonNote != null) ...[
                  const SizedBox(height: AppSpacing.sm),
                  AppBentoCard(
                    radius: AppRadius.cardSm,
                    padding: const EdgeInsets.all(AppSpacing.sm),
                    accent: accents.blue,
                    child: Row(
                      children: [
                        Icon(
                          Icons.lightbulb_outline_rounded,
                          size: 18,
                          color: accents.blue.foreground,
                        ),
                        const SizedBox(width: AppSpacing.xs),
                        Expanded(
                          child: Text(
                            point.comparisonNote!,
                            style: textTheme.bodySmall,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: AppSpacing.md),
                Row(
                  children: [
                    Expanded(
                      child: _MiniPillarTile(
                        label: 'Body',
                        percent: point.bodyPercent,
                        color: accents.green.foreground,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.xs),
                    Expanded(
                      child: _MiniPillarTile(
                        label: 'Soul',
                        percent: point.soulPercent,
                        color: accents.purple.foreground,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.xs),
                    Expanded(
                      child: _MiniPillarTile(
                        label: 'Studies',
                        percent: point.studiesPercent,
                        color: accents.blue.foreground,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                Text('Activity Breakdown', style: textTheme.titleMedium),
                const SizedBox(height: AppSpacing.xs),
                if (point.activities.isEmpty)
                  const AppEmptyState(
                    icon: Icons.event_busy_outlined,
                    title: 'No entries recorded',
                    message: 'Fill your daily card on time to track habits and earn card-filling marks.',
                  )
                else
                  ...point.activities.map(
                    (a) => Padding(
                      padding: const EdgeInsets.only(bottom: AppSpacing.xs),
                      child: AppBentoCard(
                        radius: AppRadius.cardSm,
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.sm,
                          vertical: AppSpacing.xs,
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(a.activityName, style: textTheme.bodyMedium),
                                  Text(
                                    'Submitted: ${a.rawValueLabel}${a.note != null ? ' • ${a.note}' : ''}',
                                    style: textTheme.bodySmall?.copyWith(
                                      color: colorScheme.onSurfaceVariant,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Text(
                              '${a.marksEarned.toStringAsFixed(0)}/${a.maxMarks.toStringAsFixed(0)}',
                              style: textTheme.labelLarge?.copyWith(
                                color: a.marksEarned <= 0
                                    ? colorScheme.error
                                    : accents.green.foreground,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _MiniPillarTile extends StatelessWidget {
  const _MiniPillarTile({
    required this.label,
    required this.percent,
    required this.color,
  });

  final String label;
  final double percent;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return AppBentoCard(
      radius: AppRadius.cardSm,
      padding: const EdgeInsets.all(AppSpacing.xs),
      child: Column(
        children: [
          Text(label, style: context.textTheme.labelSmall),
          const SizedBox(height: 2),
          Text(
            '${percent.round()}%',
            style: context.textTheme.titleMedium?.copyWith(
              color: color,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}
