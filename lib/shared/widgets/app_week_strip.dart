import 'package:material_ui/material_ui.dart';

import '../../core/constants/app_tokens.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/date_time_utils.dart';
import 'app_day_dot.dart';

/// Monday-first 7-day strip (`M T W T F S S`) highlighting today (IST) and
/// showing check marks for filled days.
class AppWeekStrip extends StatelessWidget {
  const AppWeekStrip({
    super.key,
    required this.weekStartDate,
    required this.completedDates,
    this.todayIst,
    this.selectedDate,
    this.accentColor,
    this.onSelectDate,
  });

  final DateTime weekStartDate;
  final Set<DateTime> completedDates;

  /// Defaults to [AppDateTimeUtils.todayIstDate] when omitted.
  final DateTime? todayIst;

  /// Optional currently viewed date to highlight unmistakably in the strip.
  final DateTime? selectedDate;

  final Color? accentColor;
  final ValueChanged<DateTime>? onSelectDate;

  static const List<String> _weekdayLabels = <String>[
    'M',
    'T',
    'W',
    'T',
    'F',
    'S',
    'S',
  ];

  bool _containsDate(Set<DateTime> set, DateTime target) {
    return set.any(
      (d) =>
          d.year == target.year &&
          d.month == target.month &&
          d.day == target.day,
    );
  }

  @override
  Widget build(BuildContext context) {
    final monday = AppDateTimeUtils.weekStartMonday(weekStartDate);
    final today = todayIst ?? AppDateTimeUtils.todayIstDate();
    final colorScheme = context.colorScheme;
    final textTheme = context.textTheme;
    final fillAccent = accentColor ?? context.accentColors.blue.foreground;

    return Row(
      children: List<Widget>.generate(7, (index) {
        final day = monday.add(Duration(days: index));
        final isToday = day.year == today.year &&
            day.month == today.month &&
            day.day == today.day;
        final isSelected = selectedDate != null &&
            day.year == selectedDate!.year &&
            day.month == selectedDate!.month &&
            day.day == selectedDate!.day;
        final isCompleted = _containsDate(completedDates, day);
        final formatted = AppDateTimeUtils.formatDayAndShortDate(day);

        return Expanded(
          child: Semantics(
            button: onSelectDate != null,
            label: '$formatted'
                '${isSelected ? ', selected' : ''}'
                '${isToday ? ', today' : ''}'
                '${isCompleted ? ', filled' : ', not filled'}',
            excludeSemantics: true,
            child: InkWell(
              onTap: onSelectDate != null ? () => onSelectDate!(day) : null,
              borderRadius: BorderRadius.circular(AppRadius.md),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                curve: Curves.easeOutCubic,
                margin: const EdgeInsets.symmetric(horizontal: 2),
                padding: const EdgeInsets.symmetric(vertical: 6),
                constraints: const BoxConstraints(
                  minHeight: AppTouchTargets.minSize,
                ),
                decoration: BoxDecoration(
                  color: isSelected
                      ? colorScheme.primary.withValues(alpha: 0.18)
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(AppRadius.md),
                  border: isSelected
                      ? Border.all(color: colorScheme.primary, width: 1.8)
                      : Border.all(color: Colors.transparent, width: 1.8),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      _weekdayLabels[index],
                      style: textTheme.labelSmall?.copyWith(
                        fontWeight: isSelected || isToday
                            ? FontWeight.w800
                            : FontWeight.w500,
                        color: isSelected
                            ? colorScheme.primary
                            : (isToday
                                ? colorScheme.onSurface
                                : colorScheme.onSurfaceVariant),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    AppDayDot(
                      dayNumber: day.day,
                      isCompleted: isCompleted,
                      isToday: isToday,
                      accentColor: fillAccent,
                      size: 32,
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      }),
    );
  }
}
