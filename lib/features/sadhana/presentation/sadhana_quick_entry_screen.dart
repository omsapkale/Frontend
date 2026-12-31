import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/constants/app_tokens.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/spiritual_artwork.dart';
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
  static const int _totalPastDays = 3650; // ~10 years back; strictly capped at Today IST
  late final DateTime _todayIst;
  late DateTime _selectedDate;
  late final PageController _pageController;

  @override
  void initState() {
    super.initState();
    _todayIst = AppDateTimeUtils.todayIstDate();
    final initial = widget.initialDate ?? _todayIst;
    _selectedDate = initial.isAfter(_todayIst)
        ? _todayIst
        : DateTime(initial.year, initial.month, initial.day);
    _pageController = PageController(initialPage: _indexForDate(_selectedDate));
    Future.microtask(() {
      ref.read(sadhanaWeekControllerProvider.notifier).selectDate(_selectedDate);
    });
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  int _indexForDate(DateTime date) {
    final normalized = DateTime(date.year, date.month, date.day);
    final daysAgo = _todayIst.difference(normalized).inDays;
    return (_totalPastDays - daysAgo).clamp(0, _totalPastDays);
  }

  DateTime _dateForIndex(int index) {
    final daysAgo = _totalPastDays - index;
    return _todayIst.subtract(Duration(days: daysAgo));
  }

  bool _isSameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  void _syncProviderForDate(DateTime normalized) {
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

  void _selectDate(DateTime date, {required DateTime todayIst}) {
    final normalized = DateTime(date.year, date.month, date.day);
    if (normalized.isAfter(todayIst) || _isSameDay(normalized, _selectedDate)) {
      return;
    }
    HapticFeedback.selectionClick();
    final targetIndex = _indexForDate(normalized);
    setState(() => _selectedDate = normalized);
    _syncProviderForDate(normalized);
    if (_pageController.hasClients) {
      _pageController.animateToPage(
        targetIndex,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOutCubic,
      );
    }
  }

  void _handleWeekArrow(int deltaWeeks, DateTime todayIst) {
    final target = deltaWeeks < 0
        ? _selectedDate.subtract(const Duration(days: 7))
        : _selectedDate.add(const Duration(days: 7));
    final clamped = target.isAfter(todayIst) ? todayIst : target;
    _selectDate(clamped, todayIst: todayIst);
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
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        foregroundColor: Colors.white,
        iconTheme: const IconThemeData(color: Colors.white),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              AppDateTimeUtils.formatDayAndShortDate(_selectedDate),
              style: const TextStyle(color: Colors.white),
            ),
            Text(
              weekLocked ? 'Locked • Read-Only' : 'Swipe left/right to switch days',
              style: textTheme.bodySmall?.copyWith(
                color: weekLocked
                    ? const Color(0xFFFFD67A)
                    : Colors.white.withValues(alpha: 0.85),
              ),
            ),
          ],
        ),
        actions: [
          if (!isToday)
            TextButton(
              style: TextButton.styleFrom(foregroundColor: Colors.white),
              onPressed: () => _selectDate(todayIst, todayIst: todayIst),
              child: const Text('Today'),
            ),
        ],
      ),
      body: Column(
        children: [
          // Full-bleed devotional banner framing Haridasa Thakura uncropped
          const SpiritualHeroBackdrop(
            slot: SpiritualArtworkSlot.sadhanaEntryHeader,
            height: 200,
            alignment: Alignment(0.28, 0.0),
            topScrim: true,
          ),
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
          // Native 1:1 finger-tracking horizontal PageView (strictly stops at Today IST)
          Expanded(
            child: PageView.builder(
              controller: _pageController,
              itemCount: _totalPastDays + 1,
              physics: const PageScrollPhysics(),
              onPageChanged: (index) {
                final nextDate = _dateForIndex(index);
                if (!_isSameDay(nextDate, _selectedDate)) {
                  HapticFeedback.selectionClick();
                  setState(() => _selectedDate = nextDate);
                  _syncProviderForDate(nextDate);
                }
              },
              itemBuilder: (context, index) {
                final pageDate = _dateForIndex(index);
                return SadhanaEntryScreen(
                  key: ValueKey<String>(
                    AppDateTimeUtils.formatDateForApi(pageDate),
                  ),
                  entryDate: pageDate,
                  embedded: true,
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
