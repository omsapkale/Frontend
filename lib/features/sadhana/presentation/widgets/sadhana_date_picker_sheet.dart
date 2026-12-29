import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/constants/app_tokens.dart';
import '../../../../core/router/app_routes.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/date_time_utils.dart';
import '../../../../core/utils/server_clock.dart';
import '../../../../shared/widgets/widgets.dart';
import '../sadhana_controller.dart';

/// Opens the Monday–Sunday Sadhana Week Selector sheet triggered by the center
/// `+` button in the bottom navigation bar.
///
/// Tapping any day circle (`M`–`S`) immediately navigates straight to that
/// day's Sadhana Card (`Fill Entry`, `Edit Entry`, or read-only `Locked`).
Future<void> showSadhanaDatePickerSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => const _SadhanaDatePickerSheet(),
  );
}

class _SadhanaDatePickerSheet extends ConsumerWidget {
  const _SadhanaDatePickerSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(sadhanaWeekControllerProvider);
    final controller = ref.read(sadhanaWeekControllerProvider.notifier);
    final serverClock = ref.watch(serverClockProvider);
    final textTheme = context.textTheme;
    final colorScheme = context.colorScheme;
    final semanticColors = context.semanticColors;
    final accents = context.accentColors;
    final todayIst = AppDateTimeUtils.todayIstDate();

    final week = state.week;
    final canGoNext = state.canGoNextWeekFrom(serverClock.nowUtc());

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.sm,
          0,
          AppSpacing.sm,
          AppSpacing.sm,
        ),
        child: AppBentoCard(
          radius: AppRadius.cardLg,
          accent: (week?.locked ?? false) ? null : accents.blue,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Drag handle
              Center(
                child: Container(
                  width: 38,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: AppSpacing.sm),
                  decoration: BoxDecoration(
                    color: colorScheme.outlineVariant,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              if (state.isLoading && week == null)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: AppSpacing.lg),
                  child: AppLoadingSkeleton(
                    height: 180,
                    borderRadius: AppRadius.card,
                  ),
                )
              else if (state.errorMessage != null && week == null)
                AppErrorState(
                  message: state.errorMessage!,
                  isOffline: state.isOffline,
                  onRetry: controller.refresh,
                )
              else if (week != null) ...[
                Builder(
                  builder: (context) {
                    final deadlineUtc = AppDateTimeUtils.sadhanaLockDeadlineUtc(
                      week.weekStartDate,
                    );
                    final filledCount = week.entries.length.clamp(0, 7);
                    final completedDates =
                        week.entries.map((e) => e.entryDate).toSet();

                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            IconButton(
                              tooltip: 'Previous week',
                              onPressed: controller.goPreviousWeek,
                              icon: const Icon(Icons.chevron_left),
                            ),
                            Expanded(
                              child: Column(
                                children: [
                                  Text(
                                    AppDateTimeUtils.formatWeekRange(
                                      week.weekStartDate,
                                    ),
                                    style: textTheme.titleMedium,
                                    textAlign: TextAlign.center,
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    'Monday – Sunday',
                                    style: textTheme.bodySmall,
                                    textAlign: TextAlign.center,
                                  ),
                                ],
                              ),
                            ),
                            IconButton(
                              tooltip: canGoNext
                                  ? 'Next week'
                                  : 'Cannot view future weeks',
                              onPressed:
                                  canGoNext ? controller.goNextWeek : null,
                              icon: const Icon(Icons.chevron_right),
                            ),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        AppStreakHero(
                          value: filledCount,
                          label: 'days filled this week',
                          caption: '$filledCount of 7 days filled',
                          icon: week.locked
                              ? Icons.lock_outline_rounded
                              : Icons.self_improvement_rounded,
                          accent: week.locked ? accents.yellow : accents.blue,
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        AppProgressBar(
                          progress: filledCount / 7,
                          color: week.locked
                              ? semanticColors.warning
                              : accents.blue.foreground,
                          semanticLabel: '$filledCount of 7 days filled',
                        ),
                        const SizedBox(height: AppSpacing.md),
                        AppWeekStrip(
                          weekStartDate: week.weekStartDate,
                          completedDates: completedDates,
                          todayIst: todayIst,
                          accentColor: accents.green.foreground,
                          onSelectDate: (day) {
                            if (day.isAfter(todayIst)) return;
                            controller.selectDate(day);
                            final dateParam =
                                AppDateTimeUtils.formatDateForApi(day);
                            Navigator.of(context).pop();
                            context.push(
                              '${AppRoutes.sadhanaEntryPath}?date=$dateParam',
                            );
                          },
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        Wrap(
                          spacing: AppSpacing.xs,
                          runSpacing: AppSpacing.xs,
                          alignment: WrapAlignment.center,
                          children: [
                            AppStatusChip(
                              label: week.locked
                                  ? 'Locked Permanently'
                                  : 'Open • ${AppDateTimeUtils.formatTimeRemaining(deadlineUtc, nowUtc: serverClock.nowUtc())}',
                              tone: week.locked
                                  ? AppStatusTone.warning
                                  : AppStatusTone.success,
                              icon: week.locked
                                  ? Icons.lock_outline
                                  : Icons.lock_open_outlined,
                            ),
                            if (filledCount == 7)
                              AppBadge(
                                label: 'All 7 filled',
                                icon: Icons.check_rounded,
                                accent: accents.green,
                              ),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        DecoratedBox(
                          decoration: BoxDecoration(
                            color: week.locked
                                ? semanticColors.warningContainer
                                : colorScheme.surfaceContainerLow,
                            borderRadius: BorderRadius.circular(AppRadius.md),
                            border: Border.all(
                              color: week.locked
                                  ? semanticColors.warning
                                      .withValues(alpha: 0.35)
                                  : colorScheme.outlineVariant,
                              width: AppBorder.hairline,
                            ),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.all(AppSpacing.sm),
                            child: Text(
                              week.locked
                                  ? 'Read-only: Tap any day to view its locked entry.'
                                  : 'Tap any day above to jump straight to Fill / Edit Entry.',
                              style: textTheme.bodySmall?.copyWith(
                                color: week.locked
                                    ? semanticColors.onWarningContainer
                                    : colorScheme.onSurfaceVariant,
                              ),
                              textAlign: TextAlign.center,
                            ),
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
