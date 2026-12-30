import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/constants/app_tokens.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/date_time_utils.dart';
import '../../../core/utils/server_clock.dart';
import '../../../shared/widgets/widgets.dart';
import 'sadhana_controller.dart';
import 'sadhana_entry_screen.dart';

/// Full-screen dedicated window opened by the center `+` button.
///
/// Layout:
/// - Top: Compact Monday–Sunday Weekly Sadhana Date Selector (with `<` / `>`
///   week arrows, `M–S` completion dots, and IST lock badge).
/// - Below: Directly renders the Sadhana filling list for the selected date.
/// - Horizontal swipe left/right switches days:
///   - Swipe right → previous day (works into past & locked weeks).
///   - Swipe left → next day (strictly stops at today IST — never future dates).
class SadhanaQuickEntryScreen extends ConsumerStatefulWidget {
  const SadhanaQuickEntryScreen({
    super.key,
    this.initialDate,
  });

  final DateTime? initialDate;

  @override
  ConsumerState<SadhanaQuickEntryScreen> createState() =>
      _SadhanaQuickEntryScreenState();
}

class _SadhanaQuickEntryScreenState
    extends ConsumerState<SadhanaQuickEntryScreen> {
  late DateTime _selectedDate;
  int _slideDirection = 1;

  @override
  void initState() {
    super.initState();
    final todayIst = AppDateTimeUtils.todayIstDate();
    final initial = widget.initialDate ?? todayIst;
    _selectedDate = initial.isAfter(todayIst) ? todayIst : initial;
    Future.microtask(() {
      ref.read(sadhanaWeekControllerProvider.notifier).selectDate(_selectedDate);
    });
  }

  bool _isSameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  void _selectDate(DateTime date, {required DateTime todayIst}) {
    final normalized = DateTime(date.year, date.month, date.day);
    if (normalized.isAfter(todayIst) || _isSameDay(normalized, _selectedDate)) {
      return;
    }
    final dir = normalized.isBefore(_selectedDate) ? -1 : 1;
    setState(() {
      _slideDirection = dir;
      _selectedDate = normalized;
    });
    HapticFeedback.selectionClick();

    final controller = ref.read(sadhanaWeekControllerProvider.notifier);
    final currentWeekStart = ref.read(sadhanaWeekControllerProvider).weekStartDate;
    final targetWeekStart = AppDateTimeUtils.weekStartMonday(normalized);
    if (!_isSameDay(currentWeekStart, targetWeekStart)) {
      controller.selectDate(normalized);
      if (targetWeekStart.isBefore(currentWeekStart)) {
        controller.goPreviousWeek();
      } else {
        controller.goNextWeek();
      }
    } else {
      controller.selectDate(normalized);
    }
  }

  void _stepDay(int deltaDays, DateTime todayIst) {
    final target = _selectedDate.add(Duration(days: deltaDays));
    if (target.isAfter(todayIst)) {
      // Gently reject swiping into future/upcoming days.
      HapticFeedback.lightImpact();
      return;
    }
    _selectDate(target, todayIst: todayIst);
  }

  void _handleWeekArrow(int deltaWeeks, DateTime todayIst) {
    final controller = ref.read(sadhanaWeekControllerProvider.notifier);
    if (deltaWeeks < 0) {
      controller.goPreviousWeek();
      final nextDate = _selectedDate.subtract(const Duration(days: 7));
      setState(() {
        _slideDirection = -1;
        _selectedDate = nextDate;
      });
      controller.selectDate(nextDate);
    } else {
      final candidate = _selectedDate.add(const Duration(days: 7));
      final clamped = candidate.isAfter(todayIst) ? todayIst : candidate;
      controller.goNextWeek();
      setState(() {
        _slideDirection = 1;
        _selectedDate = clamped;
      });
      controller.selectDate(clamped);
    }
    HapticFeedback.selectionClick();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(sadhanaWeekControllerProvider);
    final serverClock = ref.watch(serverClockProvider);
    final todayIst = AppDateTimeUtils.todayIstDate();
    final isToday = _isSameDay(_selectedDate, todayIst);
    final canGoNextWeek = state.canGoNextWeekFrom(serverClock.nowUtc());
    final week = state.week;
    final weekLocked = week?.locked ?? false;
    final completedDates =
        week?.entries.map((e) => e.entryDate).toSet() ?? const <DateTime>{};
    final textTheme = context.textTheme;
    final colorScheme = context.colorScheme;
    final accents = context.accentColors;

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(AppDateTimeUtils.formatDayAndShortDate(_selectedDate)),
            Text(
              weekLocked ? 'Locked • Read-Only' : 'Swipe left/right to switch days',
              style: textTheme.bodySmall?.copyWith(
                color: weekLocked
                    ? context.semanticColors.warning
                    : colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
        actions: [
          if (!isToday)
            TextButton(
              onPressed: () => _selectDate(todayIst, todayIst: todayIst),
              child: const Text('Today'),
            ),
        ],
      ),
      body: Column(
        children: [
          // Top Weekly Sadhana Date Selector
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.sm,
              AppSpacing.xs,
              AppSpacing.sm,
              AppSpacing.xs,
            ),
            child: AppBentoCard(
              radius: AppRadius.card,
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.xs,
                vertical: AppSpacing.sm,
              ),
              accent: weekLocked ? null : accents.blue,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      IconButton(
                        tooltip: 'Previous week',
                        onPressed: () => _handleWeekArrow(-1, todayIst),
                        icon: const Icon(Icons.chevron_left),
                        visualDensity: VisualDensity.compact,
                      ),
                      Expanded(
                        child: Text(
                          AppDateTimeUtils.formatWeekRange(state.weekStartDate),
                          style: textTheme.titleSmall,
                          textAlign: TextAlign.center,
                        ),
                      ),
                      IconButton(
                        tooltip: canGoNextWeek
                            ? 'Next week'
                            : 'Cannot view future weeks',
                        onPressed: canGoNextWeek
                            ? () => _handleWeekArrow(1, todayIst)
                            : null,
                        icon: const Icon(Icons.chevron_right),
                        visualDensity: VisualDensity.compact,
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.xxs),
                  AppWeekStrip(
                    weekStartDate: state.weekStartDate,
                    completedDates: completedDates,
                    todayIst: todayIst,
                    selectedDate: _selectedDate,
                    accentColor: accents.green.foreground,
                    onSelectDate: (day) => _selectDate(day, todayIst: todayIst),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Wrap(
                    alignment: WrapAlignment.center,
                    spacing: AppSpacing.xs,
                    children: [
                      AppStatusChip(
                        label: weekLocked
                            ? 'Locked Permanently'
                            : '${week?.entries.length.clamp(0, 7) ?? 0}/7 filled',
                        tone: weekLocked
                            ? AppStatusTone.warning
                            : AppStatusTone.success,
                        icon: weekLocked
                            ? Icons.lock_outline
                            : Icons.check_circle_outline,
                      ),
                      if (isToday)
                        const AppStatusChip(
                          label: 'Today',
                          tone: AppStatusTone.info,
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          // Swipeable Sadhana filling list directly below
          Expanded(
            child: GestureDetector(
              behavior: HitTestBehavior.translucent,
              onHorizontalDragEnd: (details) {
                final vx = details.primaryVelocity ?? 0;
                if (vx > 240) {
                  // Swipe right → previous day
                  _stepDay(-1, todayIst);
                } else if (vx < -240) {
                  // Swipe left → next day (strictly blocked past todayIst)
                  _stepDay(1, todayIst);
                }
              },
              child: ClipRect(
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 260),
                  switchInCurve: Curves.easeOutCubic,
                  switchOutCurve: Curves.easeInCubic,
                  transitionBuilder: (child, animation) {
                    final isIncoming = child.key ==
                        ValueKey<String>(
                          AppDateTimeUtils.formatDateForApi(_selectedDate),
                        );
                    final dir = _slideDirection >= 0 ? 1.0 : -1.0;
                    final beginOffset = isIncoming
                        ? Offset(dir * 0.45, 0)
                        : Offset(-dir * 0.35, 0);
                    return FadeTransition(
                      opacity: animation,
                      child: SlideTransition(
                        position: Tween<Offset>(
                          begin: beginOffset,
                          end: Offset.zero,
                        ).animate(animation),
                        child: child,
                      ),
                    );
                  },
                  child: SadhanaEntryScreen(
                    key: ValueKey<String>(
                      AppDateTimeUtils.formatDateForApi(_selectedDate),
                    ),
                    entryDate: _selectedDate,
                    embedded: true,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
