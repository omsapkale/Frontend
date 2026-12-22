import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/constants/app_tokens.dart';
import '../../../core/router/app_routes.dart';
import '../../../core/session/session_controller.dart';
import '../../../core/session/session_models.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/date_time_utils.dart';
import '../../../core/utils/responsive.dart';
import '../../../shared/widgets/widgets.dart';
import '../domain/seva_models.dart';
import 'seva_controller.dart';
import 'seva_day_detail_screen.dart';
import 'seva_ui_helpers.dart';

/// Devotee Seva screen: calm, simple 3-line cards with tap-to-detail and a
/// calendar-based Roster (side-by-side master-detail on medium/expanded widths).
class SevaHomeScreen extends ConsumerStatefulWidget {
  const SevaHomeScreen({super.key});

  @override
  ConsumerState<SevaHomeScreen> createState() => _SevaHomeScreenState();
}

class _SevaHomeScreenState extends ConsumerState<SevaHomeScreen> {
  late DateTime _displayedMonth;
  late DateTime _selectedRosterDate;

  @override
  void initState() {
    super.initState();
    final today = AppDateTimeUtils.todayIstDate();
    _displayedMonth = DateTime(today.year, today.month, 1);
    _selectedRosterDate = today;
  }

  void _changeMonth(int deltaMonths) {
    setState(() {
      _displayedMonth = DateTime(
        _displayedMonth.year,
        _displayedMonth.month + deltaMonths,
        1,
      );
    });
  }

  void _onCalendarDateSelected(
    DateTime date, {
    required bool isWideLayout,
  }) {
    final state = ref.read(sevaControllerProvider);
    final controller = ref.read(sevaControllerProvider.notifier);
    final normalized = DateTime(date.year, date.month, date.day);

    setState(() {
      _selectedRosterDate = normalized;
    });

    if (!isDateInLoadedRoster(normalized, state.roster)) {
      controller.loadRosterWeek(AppDateTimeUtils.weekStartMonday(normalized));
    }

    if (!isWideLayout) {
      context.pushNamed(
        AppRoutes.sevaDayDetailName,
        pathParameters: <String, String>{
          'date': AppDateTimeUtils.formatDateForApi(normalized),
        },
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(sevaControllerProvider);
    final controller = ref.read(sevaControllerProvider.notifier);
    final user = ref.watch(currentUserProvider);
    final isIm = user?.isIm ?? false;
    final isTemporarilyInactive =
        user?.residenceStatus == ResidenceStatus.temporarilyInactive;
    final isExemptOrPaused = isIm || isTemporarilyInactive;
    final isWideLayout = !context.isCompact;

    return RefreshIndicator(
      onRefresh: controller.refresh,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
        child: ResponsiveConstrainedBox(
          maxWidth: isWideLayout && state.section == SevaSection.roster
              ? 1080
              : AppBreakpoints.readableContentMaxWidth,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (isIm) ...[
                const SevaStatusBanner(
                  chipLabel: 'Seva Exempt (Active IM)',
                  tone: AppStatusTone.warning,
                  icon: Icons.lock_outline,
                  message:
                      'As an active IM, you can view the complete weekly roster '
                      'here, but you are exempt from Seva assignments, requests, '
                      'and completion reporting.',
                ),
                const SizedBox(height: AppSpacing.md),
              ] else if (isTemporarilyInactive) ...[
                const SevaStatusBanner(
                  chipLabel: 'Seva Paused (Temporarily Inactive)',
                  tone: AppStatusTone.info,
                  icon: Icons.pause_circle_outline,
                  message:
                      'Your Seva requirements are paused and you are excluded '
                      'from Seva allocation. No deficiency is recorded. Sadhana '
                      'tracking and leaderboard eligibility continue normally.',
                ),
                const SizedBox(height: AppSpacing.md),
              ],
              _LightSectionTabs(
                selected: state.section,
                onSelected: controller.selectSection,
              ),
              const SizedBox(height: AppSpacing.lg),
              if (state.isLoading &&
                  state.assignments.isEmpty &&
                  state.requests.isEmpty &&
                  state.roster == null)
                const AppSkeletonList(
                  itemCount: 4,
                  itemHeight: 88,
                  semanticLabel: 'Loading Seva details',
                )
              else if (state.errorMessage != null &&
                  state.assignments.isEmpty &&
                  state.requests.isEmpty &&
                  state.roster == null)
                AppErrorState(
                  message: state.errorMessage!,
                  isOffline: state.isOffline,
                  onRetry: controller.refresh,
                )
              else ...[
                if (state.errorMessage != null) ...[
                  _InlineBannerError(
                    message: state.errorMessage!,
                    isOffline: state.isOffline,
                    onRetry: controller.refresh,
                  ),
                  const SizedBox(height: AppSpacing.sm),
                ],
                switch (state.section) {
                  SevaSection.mySevas => _MySevasSection(
                      state: state,
                      isExemptOrPaused: isExemptOrPaused,
                      isIm: isIm,
                    ),
                  SevaSection.requests => _RequestsSection(
                      state: state,
                      isExemptOrPaused: isExemptOrPaused,
                    ),
                  SevaSection.roster => _RosterCalendarSection(
                      state: state,
                      displayedMonth: _displayedMonth,
                      selectedDate: _selectedRosterDate,
                      isWideLayout: isWideLayout,
                      onPreviousMonth: () => _changeMonth(-1),
                      onNextMonth: () => _changeMonth(1),
                      onSelectDate: (d) => _onCalendarDateSelected(
                        d,
                        isWideLayout: isWideLayout,
                      ),
                    ),
                },
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _LightSectionTabs extends StatelessWidget {
  const _LightSectionTabs({
    required this.selected,
    required this.onSelected,
  });

  final SevaSection selected;
  final ValueChanged<SevaSection> onSelected;

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);

    return DecoratedBox(
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(AppRadius.full),
        border: Border.all(
          color: colorScheme.outlineVariant,
          width: AppBorder.hairline,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xxs),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final useWrap = textScale >= 1.4 || constraints.maxWidth < 300;
            final items = [
              for (final section in SevaSection.values)
                _SegmentTabButton(
                  label: section.label,
                  selected: selected == section,
                  onTap: () => onSelected(section),
                ),
            ];

            if (useWrap) {
              return Wrap(
                spacing: AppSpacing.xxs,
                runSpacing: AppSpacing.xxs,
                alignment: WrapAlignment.center,
                children: items,
              );
            }

            return Row(
              children: [
                for (final item in items) Expanded(child: item),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _SegmentTabButton extends StatelessWidget {
  const _SegmentTabButton({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: selected
            ? colorScheme.surfaceContainerHighest
            : Colors.transparent,
        shape: const StadiumBorder(),
        child: InkWell(
          onTap: onTap,
          customBorder: const StadiumBorder(),
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              minHeight: AppTouchTargets.minSize,
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.sm,
                vertical: AppSpacing.xs,
              ),
              child: Center(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: context.textTheme.labelLarge?.copyWith(
                    color: selected
                        ? colorScheme.onSurface
                        : colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _InlineBannerError extends StatelessWidget {
  const _InlineBannerError({
    required this.message,
    required this.isOffline,
    required this.onRetry,
  });

  final String message;
  final bool isOffline;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final semanticColors = context.semanticColors;
    final colorScheme = context.colorScheme;
    final bg = isOffline
        ? semanticColors.warningContainer
        : colorScheme.errorContainer;
    final fg = isOffline
        ? semanticColors.onWarningContainer
        : colorScheme.onErrorContainer;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(AppRadius.cardSm),
        border: Border.all(
          color: fg.withValues(alpha: 0.28),
          width: AppBorder.hairline,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.sm),
        child: Row(
          children: [
            Icon(
              isOffline ? Icons.wifi_off_outlined : Icons.error_outline,
              color: fg,
            ),
            const SizedBox(width: AppSpacing.xs),
            Expanded(
              child: Text(
                message,
                style: context.textTheme.bodyMedium?.copyWith(color: fg),
              ),
            ),
            const SizedBox(width: AppSpacing.xs),
            TextButton(
              onPressed: onRetry,
              child: Text('Retry', style: TextStyle(color: fg)),
            ),
          ],
        ),
      ),
    );
  }
}

// =============================================================================
// 1. MY SEVAS (Simple 3-line tappable cards)
// =============================================================================

class _MySevasSection extends ConsumerWidget {
  const _MySevasSection({
    required this.state,
    required this.isExemptOrPaused,
    required this.isIm,
  });

  final SevaState state;
  final bool isExemptOrPaused;
  final bool isIm;

  bool _isSameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final textTheme = context.textTheme;
    final todayIst = AppDateTimeUtils.todayIstDate();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Assigned Sevas', style: textTheme.titleMedium),
        const SizedBox(height: AppSpacing.sm),
        if (state.assignments.isEmpty)
          AppEmptyState(
            icon: Icons.volunteer_activism_outlined,
            title: isIm
                ? 'Exempt from Seva assignments'
                : 'No Seva assignments yet',
            message: isIm
                ? 'Active IM accounts do not perform weekly Seva. Check the Roster tab to view the community schedule.'
                : 'Once the IM allocates your weekly Seva, it will appear here.',
            actionLabel: 'View Roster',
            onAction: () => ref
                .read(sevaControllerProvider.notifier)
                .selectSection(SevaSection.roster),
          )
        else
          ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: state.assignments.length,
            separatorBuilder: (_, _) =>
                const SizedBox(height: AppSpacing.bentoGap),
            itemBuilder: (context, index) {
              final assignment = state.assignments[index];
              final isTodayAssigned = !isExemptOrPaused &&
                  assignment.status == SevaAssignmentStatus.assigned &&
                  _isSameDay(assignment.assignmentDate, todayIst);
              return _SimpleAssignmentCard(
                assignment: assignment,
                showReportAction: isTodayAssigned,
                isMutating: state.isMutating,
                onTap: () => context.pushNamed(
                  AppRoutes.sevaAssignmentDetailName,
                  pathParameters: <String, String>{'id': assignment.id},
                ),
                onReportCompletion: () => showReportCompletionSheet(
                  context: context,
                  ref: ref,
                  assignment: assignment,
                ),
              );
            },
          ),
        const SizedBox(height: AppSpacing.xl),
        Text('Completion History', style: textTheme.titleMedium),
        const SizedBox(height: AppSpacing.sm),
        if (state.completions.isEmpty)
          const AppEmptyState(
            icon: Icons.history_outlined,
            title: 'No completion reports yet',
            message:
                'When you report Seva completion, verification updates will appear here.',
          )
        else
          ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: state.completions.length,
            separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.sm),
            itemBuilder: (context, index) {
              final completion = state.completions[index];
              final assignment = state.assignmentById(completion.assignmentId);
              final title = assignment?.sevaName ?? 'Past Seva Assignment';
              final dateLine = assignment != null
                  ? formatSevaCardDateAndSlot(
                      assignment.assignmentDate,
                      assignment.slot.name,
                    )
                  : AppDateTimeUtils.formatDateFriendly(
                      AppDateTimeUtils.toIstWallClock(completion.reportedAt),
                    );
              return _SimpleCompletionCard(
                completion: completion,
                title: title,
                subtitle: dateLine,
                onTap: () {
                  if (assignment != null) {
                    context.pushNamed(
                      AppRoutes.sevaAssignmentDetailName,
                      pathParameters: <String, String>{'id': assignment.id},
                    );
                  } else {
                    showCompletionDetailSheet(
                      context: context,
                      completion: completion,
                      title: title,
                    );
                  }
                },
              );
            },
          ),
      ],
    );
  }
}

class _SimpleAssignmentCard extends StatelessWidget {
  const _SimpleAssignmentCard({
    required this.assignment,
    required this.showReportAction,
    required this.isMutating,
    required this.onTap,
    required this.onReportCompletion,
  });

  final SevaAssignment assignment;
  final bool showReportAction;
  final bool isMutating;
  final VoidCallback onTap;
  final VoidCallback onReportCompletion;

  @override
  Widget build(BuildContext context) {
    final textTheme = context.textTheme;
    final colorScheme = context.colorScheme;
    final (tone, icon) = sevaAssignmentChipStyle(assignment.status);
    final dateAndSlot = formatSevaCardDateAndSlot(
      assignment.assignmentDate,
      assignment.slot.name,
    );

    return AppBentoCard(
      accent: showReportAction ? context.accentColors.orange : null,
      padding: const EdgeInsets.all(AppSpacing.md),
      onTap: onTap,
      semanticLabel:
          '${assignment.sevaName}, ${assignment.status.label}, $dateAndSlot. Tap for details.',
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: AppTouchTargets.minSize),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        assignment.sevaName,
                        style: textTheme.titleMedium,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      AppStatusChip(
                        label: assignment.status.label,
                        tone: tone,
                        icon: icon,
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        dateAndSlot,
                        style: textTheme.bodyMedium?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Icon(
                    Icons.chevron_right_rounded,
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
            if (showReportAction) ...[
              const SizedBox(height: AppSpacing.md),
              AppPrimaryButton(
                label: 'Report Completion',
                icon: Icons.task_alt_outlined,
                isLoading: isMutating,
                onPressed: onReportCompletion,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _SimpleCompletionCard extends StatelessWidget {
  const _SimpleCompletionCard({
    required this.completion,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final SevaCompletion completion;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = context.textTheme;
    final colorScheme = context.colorScheme;
    final (tone, icon) =
        sevaVerificationChipStyle(completion.verificationStatus);

    return AppBentoCard(
      radius: AppRadius.cardSm,
      padding: const EdgeInsets.all(AppSpacing.md),
      onTap: onTap,
      semanticLabel:
          '$title, ${completion.verificationStatus.label}, $subtitle. Tap for details.',
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: AppTouchTargets.minSize),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: textTheme.titleMedium,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  AppStatusChip(
                    label: completion.verificationStatus.label,
                    tone: tone,
                    icon: icon,
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    subtitle,
                    style: textTheme.bodyMedium?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Icon(
                Icons.chevron_right_rounded,
                color: colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// =============================================================================
// 2. REQUESTS (Simple 3-line tappable cards)
// =============================================================================

class _RequestsSection extends ConsumerWidget {
  const _RequestsSection({
    required this.state,
    required this.isExemptOrPaused,
  });

  final SevaState state;
  final bool isExemptOrPaused;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final textTheme = context.textTheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.xs,
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text('My Seva Requests', style: textTheme.titleMedium),
            if (!isExemptOrPaused)
              AppPrimaryButton(
                label: 'New Seva Request',
                icon: Icons.add,
                expand: false,
                onPressed: state.isMutating
                    ? null
                    : () => showSevaRequestSheet(
                          context: context,
                          ref: ref,
                          catalogue: state.catalogue,
                          slots: state.slots,
                        ),
              ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        if (state.requests.isEmpty)
          AppEmptyState(
            icon: Icons.edit_calendar_outlined,
            title: 'No Seva requests yet',
            message: isExemptOrPaused
                ? 'Seva requests are unavailable while exempt or paused.'
                : 'Submit a weekly Seva request for the IM to review.',
            actionLabel: isExemptOrPaused ? null : 'New Seva Request',
            onAction: isExemptOrPaused
                ? null
                : () => showSevaRequestSheet(
                      context: context,
                      ref: ref,
                      catalogue: state.catalogue,
                      slots: state.slots,
                    ),
          )
        else
          ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: state.requests.length,
            separatorBuilder: (_, _) =>
                const SizedBox(height: AppSpacing.bentoGap),
            itemBuilder: (context, index) {
              final request = state.requests[index];
              return _SimpleRequestCard(
                request: request,
                onTap: () => context.pushNamed(
                  AppRoutes.sevaRequestDetailName,
                  pathParameters: <String, String>{'id': request.id},
                ),
              );
            },
          ),
      ],
    );
  }
}

class _SimpleRequestCard extends StatelessWidget {
  const _SimpleRequestCard({
    required this.request,
    required this.onTap,
  });

  final SevaRequest request;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = context.textTheme;
    final colorScheme = context.colorScheme;
    final (tone, icon) = sevaRequestChipStyle(request.status);
    final dateAndSlot = formatSevaCardDateAndSlot(
      request.requestedDate,
      request.slotName,
    );

    return AppBentoCard(
      accent: request.status == SevaRequestStatus.alternativeSevaAssigned
          ? context.accentColors.blue
          : null,
      padding: const EdgeInsets.all(AppSpacing.md),
      onTap: onTap,
      semanticLabel:
          '${request.sevaName}, ${request.status.label}, $dateAndSlot. Tap for details.',
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: AppTouchTargets.minSize),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    request.sevaName,
                    style: textTheme.titleMedium,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  AppStatusChip(
                    label: request.status.label,
                    tone: tone,
                    icon: icon,
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    dateAndSlot,
                    style: textTheme.bodyMedium?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Icon(
                Icons.chevron_right_rounded,
                color: colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// =============================================================================
// 3. ROSTER CALENDAR (Master-detail on medium/expanded widths)
// =============================================================================

class _RosterCalendarSection extends StatelessWidget {
  const _RosterCalendarSection({
    required this.state,
    required this.displayedMonth,
    required this.selectedDate,
    required this.isWideLayout,
    required this.onPreviousMonth,
    required this.onNextMonth,
    required this.onSelectDate,
  });

  final SevaState state;
  final DateTime displayedMonth;
  final DateTime selectedDate;
  final bool isWideLayout;
  final VoidCallback onPreviousMonth;
  final VoidCallback onNextMonth;
  final ValueChanged<DateTime> onSelectDate;

  @override
  Widget build(BuildContext context) {
    final calendarCard = _RosterMonthCard(
      state: state,
      displayedMonth: displayedMonth,
      selectedDate: isWideLayout ? selectedDate : null,
      onPreviousMonth: onPreviousMonth,
      onNextMonth: onNextMonth,
      onSelectDate: onSelectDate,
    );

    if (!isWideLayout) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SevaWeekStatusBannerPlaceholder(
            weekStartDate: AppDateTimeUtils.weekStartMonday(selectedDate),
          ),
          calendarCard,
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SevaWeekStatusBannerPlaceholder(
          weekStartDate: AppDateTimeUtils.weekStartMonday(selectedDate),
        ),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(flex: 5, child: calendarCard),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              flex: 6,
              child: AppBentoCard(
                padding: const EdgeInsets.all(AppSpacing.lg),
                child: SevaDayDetailPane(
                  date: selectedDate,
                  showTitleHeader: true,
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _RosterMonthCard extends StatelessWidget {
  const _RosterMonthCard({
    required this.state,
    required this.displayedMonth,
    this.selectedDate,
    required this.onPreviousMonth,
    required this.onNextMonth,
    required this.onSelectDate,
  });

  final SevaState state;
  final DateTime displayedMonth;
  final DateTime? selectedDate;
  final VoidCallback onPreviousMonth;
  final VoidCallback onNextMonth;
  final ValueChanged<DateTime> onSelectDate;

  @override
  Widget build(BuildContext context) {
    final textTheme = context.textTheme;
    final colorScheme = context.colorScheme;
    final accents = context.accentColors;
    final todayIst = AppDateTimeUtils.todayIstDate();
    final markers = buildSevaCalendarMarkers(
      context: context,
      roster: state.roster,
      slots: state.slots,
    );

    return AppBentoCard(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              IconButton(
                tooltip: 'Previous month',
                onPressed: onPreviousMonth,
                icon: const Icon(Icons.chevron_left),
              ),
              Expanded(
                child: Text(
                  AppDateTimeUtils.formatMonthFriendly(displayedMonth),
                  style: textTheme.titleMedium,
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              IconButton(
                tooltip: 'Next month',
                onPressed: onNextMonth,
                icon: const Icon(Icons.chevron_right),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          if (state.isRosterLoading)
            const Padding(
              padding: EdgeInsets.only(bottom: AppSpacing.xs),
              child: AppProgressBar(
                progress: 0.6,
                semanticLabel: 'Loading roster week',
              ),
            ),
          AppMonthCalendar(
            monthDate: displayedMonth,
            completedDates: const <DateTime>{},
            todayIst: todayIst,
            accentColor: accents.blue.foreground,
            highlightedWeekStart: todayIst,
            selectedDate: selectedDate,
            dayMarkers: markers,
            showFilledSemantics: false,
            onSelectDate: onSelectDate,
          ),
          const SizedBox(height: AppSpacing.sm),
          Wrap(
            spacing: AppSpacing.md,
            runSpacing: AppSpacing.xxs,
            alignment: WrapAlignment.center,
            children: [
              _LegendItem(
                icon: Icons.add_circle_outline,
                color: accents.blue.foreground,
                label: 'Open slots',
              ),
              _LegendItem(
                icon: Icons.check_circle_outline,
                color: accents.green.foreground,
                label: 'Full',
              ),
              _LegendItem(
                icon: Icons.remove_rounded,
                color: colorScheme.onSurfaceVariant,
                label: 'None scheduled',
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _LegendItem extends StatelessWidget {
  const _LegendItem({
    required this.icon,
    required this.color,
    required this.label,
  });

  final IconData icon;
  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: color),
        const SizedBox(width: AppSpacing.xxs),
        Flexible(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: context.textTheme.labelSmall?.copyWith(
              color: context.colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      ],
    );
  }
}
