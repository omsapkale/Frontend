import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/config/feature_flags.dart';
import '../../../core/constants/app_tokens.dart';
import '../../../core/router/app_routes.dart';
import '../../../core/session/session_controller.dart';
import '../../../core/session/session_models.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/spiritual_artwork.dart';
import '../../../core/utils/date_time_utils.dart';
import '../../../core/utils/responsive.dart';
import '../../../core/utils/server_clock.dart';
import '../../../shared/models/decision_request.dart';
import '../../../shared/widgets/app_sliding_pill_tabs.dart';
import '../../../shared/widgets/widgets.dart';
import '../../im/presentation/im_controller.dart';
import '../../im/presentation/im_dashboard_screen.dart';
import '../domain/seva_models.dart';
import 'seva_controller.dart';
import 'seva_day_detail_screen.dart';
import 'seva_ui_helpers.dart';

/// Devotee Seva v2 screen (`openapi.yaml` v0.4.0):
/// - `My Sevas`: 3-line cards with 9-value merged status & tap-to-detail.
/// - `Catalogue`: server-returned `capacityPerDay`, `frequencyLimit`, `offeringWindow`.
/// - `Roster`: Monday-first month calendar reading `WeeklySevaRosterData.cells`
///   and server-authoritative `vacantCount` (side-by-side on wide screens).
/// - All `x-proposed` UI stays strictly behind `FeatureFlags`.
class SevaHomeScreen extends ConsumerStatefulWidget {
  const SevaHomeScreen({super.key});

  @override
  ConsumerState<SevaHomeScreen> createState() => _SevaHomeScreenState();
}

enum _ImSevaTab {
  verify('Verify'),
  short('Short'),
  sevas('Sevas'),
  roster('Roster');

  const _ImSevaTab(this.label);
  final String label;
}

class _SevaHomeScreenState extends ConsumerState<SevaHomeScreen> {
  late DateTime _selectedRosterDate;
  int _rosterSlideDirection = 1;
  _ImSevaTab _imTab = _ImSevaTab.roster;

  @override
  void initState() {
    super.initState();
    final nowUtc = ref.read(serverClockProvider).nowUtc();
    final ist = AppDateTimeUtils.toIstWallClock(nowUtc);
    _selectedRosterDate = DateTime(ist.year, ist.month, ist.day);
  }

  void _selectRosterDate(DateTime date) {
    final state = ref.read(sevaControllerProvider);
    final controller = ref.read(sevaControllerProvider.notifier);
    final normalized = DateTime(date.year, date.month, date.day);
    final direction = normalized.isBefore(_selectedRosterDate) ? -1 : 1;

    setState(() {
      _rosterSlideDirection = direction;
      _selectedRosterDate = normalized;
    });
    HapticFeedback.selectionClick();

    if (!isDateInLoadedRoster(normalized, state.roster)) {
      controller.loadRosterWeek(AppDateTimeUtils.weekStartMonday(normalized));
    }
    if (FeatureFlags.sevaAvailability) {
      controller.loadAvailabilityForDate(normalized);
    }
  }

  void _changeRosterWeek(DateTime monday) {
    final normalized = DateTime(monday.year, monday.month, monday.day);
    final offset = _selectedRosterDate.weekday - DateTime.monday;
    final targetDate = normalized.add(Duration(days: offset));
    final direction = targetDate.isBefore(_selectedRosterDate) ? -1 : 1;
    setState(() {
      _rosterSlideDirection = direction;
      _selectedRosterDate = targetDate;
    });
    HapticFeedback.selectionClick();
    final controller = ref.read(sevaControllerProvider.notifier);
    controller.loadRosterWeek(normalized);
    if (FeatureFlags.sevaAvailability) {
      controller.loadAvailabilityForDate(targetDate);
    }
  }

  void _swipeRosterDay(int deltaDays) {
    final next = _selectedRosterDate.add(Duration(days: deltaDays));
    _selectRosterDate(next);
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(sevaControllerProvider);
    final controller = ref.read(sevaControllerProvider.notifier);
    final user = ref.watch(currentUserProvider);
    final nowUtc = ref.watch(serverClockProvider).nowUtc();
    final ist = AppDateTimeUtils.toIstWallClock(nowUtc);
    final todayIst = DateTime(ist.year, ist.month, ist.day);

    final isPreacher = user?.isPreacher ?? false;
    final isIm = user?.isIm ?? false;
    final onBreak = user?.onBreak ?? false;
    final isTemporarilyInactive =
        user?.residenceStatus == ResidenceStatus.temporarilyInactive;
    final isNonResident =
        user?.residenceStatus == ResidenceStatus.nonResident;
    final isBlocked =
        isPreacher || isIm || onBreak || isTemporarilyInactive || isNonResident;
    final isWideLayout = !context.isCompact;
    final rosterOnlyRole = isPreacher || isIm;
    final activeSection = rosterOnlyRole ? SevaSection.roster : state.section;

    return PopScope(
      canPop: rosterOnlyRole || activeSection == SevaSection.mySevas,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && !rosterOnlyRole && activeSection != SevaSection.mySevas) {
          controller.selectSection(SevaSection.mySevas);
        }
      },
      child: RefreshIndicator(
        onRefresh: controller.refresh,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.zero,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Full-bleed edge-to-edge devotional header (no boxed rectangle)
            const SpiritualHeroBackdrop(
              slot: SpiritualArtworkSlot.sevaHeader,
              height: 275,
              alignment: Alignment(0, -0.35),
            ),
            ResponsiveConstrainedBox(
              maxWidth: isWideLayout && activeSection == SevaSection.roster
                  ? 1080
                  : AppBreakpoints.readableContentMaxWidth,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SizedBox(height: AppSpacing.xs),
                  if (isPreacher) ...[
                const SevaStatusBanner(
                  chipLabel: 'Roster Monitoring (Read-Only)',
                  tone: AppStatusTone.info,
                  icon: Icons.visibility_outlined,
                  message:
                      'View which devotee is assigned to which Seva each day '
                      'and browse previous weeks. Booking is hidden for '
                      'preacher accounts.',
                ),
                const SizedBox(height: AppSpacing.md),
              ] else if (isIm) ...[
                const SevaStatusBanner(
                  chipLabel: 'Seva Exempt (Active IM)',
                  tone: AppStatusTone.warning,
                  icon: Icons.lock_outline,
                  message:
                      'As an active IM, you can view the weekly roster and '
                      'catalogue here, but you do not perform Seva and are '
                      'exempt from Seva requirements.',
                ),
                const SizedBox(height: AppSpacing.md),
              ] else if (onBreak) ...[
                const SevaStatusBanner(
                  chipLabel: 'Seva Paused (On Break)',
                  tone: AppStatusTone.info,
                  icon: Icons.beach_access_outlined,
                  message:
                      'You are currently On Break. New Seva bookings are '
                      'blocked while you are away. Breaks covering 4 or more '
                      'days pause the weekly minimum.',
                ),
                const SizedBox(height: AppSpacing.md),
              ] else if (isTemporarilyInactive) ...[
                const SevaStatusBanner(
                  chipLabel: 'Seva Paused (Temporarily Inactive)',
                  tone: AppStatusTone.info,
                  icon: Icons.pause_circle_outline,
                  message:
                      'Your Seva requirements are paused and you are excluded '
                      'from Seva allocation. Sadhana tracking and leaderboards '
                      'continue normally.',
                ),
                const SizedBox(height: AppSpacing.md),
              ] else if (isNonResident) ...[
                const SevaStatusBanner(
                  chipLabel: 'Non-resident Account',
                  tone: AppStatusTone.neutral,
                  icon: Icons.home_work_outlined,
                  message:
                      'Seva booking and weekly minimums apply to active '
                      'residents only. You can still view the roster and '
                      'catalogue.',
                ),
                const SizedBox(height: AppSpacing.md),
              ],
              if (isIm) ...[
                AppSlidingPillTabs<_ImSevaTab>(
                  values: _ImSevaTab.values,
                  selected: _imTab,
                  labelBuilder: (t) => t.label,
                  onSelected: (t) => setState(() => _imTab = t),
                ),
                const SizedBox(height: AppSpacing.md),
              ] else if (!rosterOnlyRole) ...[
                _SectionTabs(
                  selected: activeSection,
                  onSelected: controller.selectSection,
                ),
                const SizedBox(height: AppSpacing.lg),
              ],
              if (isIm && _imTab != _ImSevaTab.roster) ...[
                Builder(
                  builder: (context) {
                    final imState = ref.watch(imControllerProvider);
                    return switch (_imTab) {
                      _ImSevaTab.verify => ImCompletionsSection(state: imState),
                      _ImSevaTab.short => ImShortagesSection(state: imState),
                      _ImSevaTab.sevas => ImCatalogueSection(state: imState),
                      _ImSevaTab.roster => const SizedBox.shrink(),
                    };
                  },
                ),
              ] else if (state.isLoading &&
                  state.assignments.isEmpty &&
                  state.catalogue.isEmpty &&
                  state.roster == null)
                const AppSkeletonList(
                  itemCount: 4,
                  itemHeight: 88,
                  semanticLabel: 'Loading Seva details',
                )
              else if (state.errorMessage != null &&
                  state.assignments.isEmpty &&
                  state.catalogue.isEmpty &&
                  state.roster == null)
                AppErrorState(
                  message: state.errorMessage!,
                  isOffline: state.isOffline,
                  onRetry: controller.refresh,
                )
              else ...[
                if (state.errorMessage != null) ...[
                  AppBentoCard(
                    borderColor: context.colorScheme.error.withValues(
                      alpha: 0.4,
                    ),
                    child: Row(
                      children: [
                        Icon(
                          state.isOffline
                              ? Icons.wifi_off_outlined
                              : Icons.error_outline,
                          color: context.colorScheme.error,
                        ),
                        const SizedBox(width: AppSpacing.xs),
                        Expanded(
                          child: Text(
                            state.errorMessage!,
                            style: context.textTheme.bodySmall,
                          ),
                        ),
                        TextButton(
                          onPressed: controller.refresh,
                          child: const Text('Retry'),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                ],
                switch (activeSection) {
                  SevaSection.mySevas => _MySevasSection(
                      state: state,
                      isBlocked: isBlocked,
                      blockedLabel: isIm
                          ? 'Active IM accounts are exempt from Seva.'
                          : onBreak
                              ? 'Your Seva tasks are paused while On Break.'
                              : isTemporarilyInactive
                                  ? 'Your Seva requirements are paused.'
                                  : 'Seva assignments apply to active residents.',
                      onBrowseRoster: () =>
                          controller.selectSection(SevaSection.roster),
                    ),
                  SevaSection.catalogue => _CatalogueSection(
                      catalogue: state.catalogue,
                    ),
                  SevaSection.roster => _RosterWeekSection(
                      state: state,
                      todayIst: todayIst,
                      selectedDate: _selectedRosterDate,
                      slideDirection: _rosterSlideDirection,
                      isWideLayout: isWideLayout,
                      onSelectDate: _selectRosterDate,
                      onChangeWeek: _changeRosterWeek,
                      onSwipeDay: _swipeRosterDay,
                    ),
                },
              ],
            ],
          ),
        ),
            const SizedBox(height: AppSpacing.xl),
          ],
        ),
      ),
    ),
    );
  }
}

class _SectionTabs extends StatelessWidget {
  const _SectionTabs({
    required this.selected,
    required this.onSelected,
  });

  final SevaSection selected;
  final ValueChanged<SevaSection> onSelected;

  @override
  Widget build(BuildContext context) {
    return AppSlidingPillTabs<SevaSection>(
      values: SevaSection.values,
      selected: selected,
      labelBuilder: (s) => s.label,
      onSelected: onSelected,
    );
  }
}

class _MySevasSection extends ConsumerWidget {
  const _MySevasSection({
    required this.state,
    required this.isBlocked,
    required this.blockedLabel,
    required this.onBrowseRoster,
  });

  final SevaState state;
  final bool isBlocked;
  final String blockedLabel;
  final VoidCallback onBrowseRoster;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final progress = state.weeklyProgress;
    final hasReplacements = FeatureFlags.sevaPeerReplacement &&
        (state.incomingReplacements.isNotEmpty ||
            state.outgoingReplacements.isNotEmpty);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (FeatureFlags.sevaWeeklyProgress && progress != null) ...[
          _WeeklyProgressCard(progress: progress),
          const SizedBox(height: AppSpacing.md),
        ],
        if (hasReplacements) ...[
          _ReplacementsSummaryCard(
            incoming: state.incomingReplacements,
            outgoing: state.outgoingReplacements,
          ),
          const SizedBox(height: AppSpacing.md),
        ],
        if (!isBlocked) ...[
          AppPrimaryButton(
            label: 'Book a Seva',
            icon: Icons.add_rounded,
            onPressed: onBrowseRoster,
          ),
          const SizedBox(height: AppSpacing.md),
        ],
        if (state.assignments.isEmpty)
          AppEmptyState(
            icon: isBlocked
                ? Icons.pause_circle_outline
                : Icons.volunteer_activism_outlined,
            title: isBlocked ? 'No active Sevas' : 'No Sevas assigned yet',
            message: isBlocked
                ? blockedLabel
                : 'Tap "Book a Seva" to pick an open slot from the Roster calendar.',
            actionLabel: isBlocked ? 'Open Roster' : 'Book a Seva',
            onAction: onBrowseRoster,
          )
        else ...[
          Text('My Sevas', style: context.textTheme.titleMedium),
          const SizedBox(height: AppSpacing.xs),
          Builder(
            builder: (context) {
              final sortedAssignments = List<SevaAssignmentData>.from(
                state.assignments,
              )..sort((a, b) {
                  final dateCmp = a.assignmentDate.compareTo(b.assignmentDate);
                  if (dateCmp != 0) return dateCmp;
                  return a.sevaName.compareTo(b.sevaName);
                });
              return ListView.separated(
                shrinkWrap: true,
                padding: EdgeInsets.zero,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: sortedAssignments.length,
                separatorBuilder: (_, _) =>
                    const SizedBox(height: AppSpacing.xs),
                itemBuilder: (context, index) {
                  final assignment = sortedAssignments[index];
              final (tone, icon) =
                  sevaAssignmentDataChipStyle(assignment.status);
              return AppBentoCard(
                radius: AppRadius.cardSm,
                onTap: () => context.pushNamed(
                  AppRoutes.sevaAssignmentDetailName,
                  pathParameters: <String, String>{'id': assignment.id},
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            assignment.sevaName,
                            style: context.textTheme.titleMedium,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: AppSpacing.xs),
                        const Icon(Icons.chevron_right, size: 20),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.xxs),
                    Text(
                      formatSevaCardDate(assignment.assignmentDate),
                      style: context.textTheme.bodySmall,
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Wrap(
                      spacing: AppSpacing.xs,
                      runSpacing: AppSpacing.xxs,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        AppStatusChip(
                          label: assignment.status.label,
                          tone: tone,
                          icon: icon,
                        ),
                        if (!isBlocked &&
                            assignment.status.canReportCompletion)
                          TextButton.icon(
                            onPressed: () => showSevaCompletionSheet(
                              context: context,
                              assignment: assignment,
                              isResubmission: assignment.status.isRejected,
                            ),
                            icon: const Icon(
                              Icons.check_circle_outline,
                              size: 16,
                            ),
                            label: Text(
                              assignment.status.isRejected
                                  ? 'Resubmit'
                                  : 'Report',
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              );
            },
          );
            },
          ),
        ],
      ],
    );
  }
}

class _WeeklyProgressCard extends StatelessWidget {
  const _WeeklyProgressCard({required this.progress});

  final SevaWeeklyProgressData progress;

  @override
  Widget build(BuildContext context) {
    final accents = context.accentColors;
    final ratio = progress.requiredCount == 0
        ? 0.0
        : (progress.bookedCount / progress.requiredCount).clamp(0.0, 1.0);

    return AppBentoCard(
      accent: progress.minimumPaused ? accents.blue : accents.green,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            spacing: AppSpacing.xs,
            runSpacing: AppSpacing.xxs,
            children: [
              Text('Weekly Seva Progress', style: context.textTheme.titleMedium),
              AppStatusChip(
                label: progress.minimumPaused
                    ? 'Minimum Paused'
                    : '${progress.remainingCount} remaining',
                tone: progress.minimumPaused
                    ? AppStatusTone.info
                    : AppStatusTone.success,
                icon: progress.minimumPaused
                    ? Icons.pause_circle_outline
                    : Icons.track_changes_outlined,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            '${progress.bookedCount} of ${progress.requiredCount} booked • '
            '${progress.awaitingVerificationCount} awaiting verification • '
            '${progress.verifiedCount} verified',
            style: context.textTheme.bodySmall,
          ),
          const SizedBox(height: AppSpacing.xs),
          AppProgressBar(
            progress: ratio,
            color: accents.green.foreground,
            semanticLabel:
                '${progress.bookedCount} of ${progress.requiredCount} weekly Sevas booked',
          ),
        ],
      ),
    );
  }
}

class _ReplacementsSummaryCard extends ConsumerWidget {
  const _ReplacementsSummaryCard({
    required this.incoming,
    required this.outgoing,
  });

  final List<SevaReplacementRequestData> incoming;
  final List<SevaReplacementRequestData> outgoing;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final controller = ref.read(sevaControllerProvider.notifier);

    return AppBentoCard(
      accent: context.accentColors.purple,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Peer Replacement Requests',
            style: context.textTheme.titleMedium,
          ),
          const SizedBox(height: AppSpacing.xs),
          for (final req in incoming) ...[
            Builder(
              builder: (context) {
                final (tone, icon) = sevaReplacementChipStyle(req.status);
                return Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.xs),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${req.sevaName} • ${formatSevaCardDate(req.assignmentDate)}',
                        style: context.textTheme.bodyMedium,
                      ),
                      Text(
                        'From ${req.senderName}',
                        style: context.textTheme.bodySmall,
                      ),
                      const SizedBox(height: AppSpacing.xxs),
                      Wrap(
                        spacing: AppSpacing.xs,
                        runSpacing: AppSpacing.xxs,
                        children: [
                          AppStatusChip(
                            label: req.status.label,
                            tone: tone,
                            icon: icon,
                          ),
                          if (req.status == SevaReplacementStatus.pending) ...[
                            TextButton(
                              onPressed: () => controller.decideReplacement(
                                req.id,
                                const DecisionRequestDto(
                                  decision: DecisionAction.approve,
                                ),
                              ),
                              child: const Text('Accept'),
                            ),
                            TextButton(
                              onPressed: () => controller.decideReplacement(
                                req.id,
                                const DecisionRequestDto(
                                  decision: DecisionAction.reject,
                                  reason: 'Unavailable on this date',
                                ),
                              ),
                              child: const Text('Decline'),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                );
              },
            ),
          ],
          for (final req in outgoing) ...[
            Builder(
              builder: (context) {
                final (tone, icon) = sevaReplacementChipStyle(req.status);
                return Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.xs),
                  child: Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: AppSpacing.xs,
                    children: [
                      Text(
                        '${req.sevaName} → ${req.recipientName}',
                        style: context.textTheme.bodySmall,
                      ),
                      AppStatusChip(
                        label: req.status.label,
                        tone: tone,
                        icon: icon,
                      ),
                      if (req.status == SevaReplacementStatus.pending)
                        TextButton(
                          onPressed: () => controller.cancelReplacement(req.id),
                          child: const Text('Cancel'),
                        ),
                    ],
                  ),
                );
              },
            ),
          ],
        ],
      ),
    );
  }
}

class _CatalogueSection extends StatelessWidget {
  const _CatalogueSection({required this.catalogue});

  final List<SevaCatalogueItem> catalogue;

  @override
  Widget build(BuildContext context) {
    if (catalogue.isEmpty) {
      return const AppEmptyState(
        icon: Icons.list_alt_outlined,
        title: 'No Seva catalogue items',
        message: 'Active Sevas for your centre will appear here.',
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Seva Catalogue', style: context.textTheme.titleMedium),
        const SizedBox(height: AppSpacing.xs),
        ListView.separated(
          shrinkWrap: true,
                padding: EdgeInsets.zero,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: catalogue.length,
          separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.xs),
          itemBuilder: (context, index) {
            final item = catalogue[index];
            return AppBentoCard(
              radius: AppRadius.cardSm,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(item.name, style: context.textTheme.titleMedium),
                  if (item.description != null &&
                      item.description!.trim().isNotEmpty) ...[
                    const SizedBox(height: AppSpacing.xxs),
                    Text(
                      item.description!,
                      style: context.textTheme.bodySmall,
                    ),
                  ],
                  const SizedBox(height: AppSpacing.xs),
                  Wrap(
                    spacing: AppSpacing.xs,
                    runSpacing: AppSpacing.xxs,
                    children: [
                      AppStatusChip(
                        label: '${item.capacityPerDay}/day',
                        tone: AppStatusTone.info,
                        icon: Icons.groups_outlined,
                      ),
                      if (item.frequencyLimit != null)
                        AppStatusChip(
                          label:
                              'Max ${item.frequencyLimit!.maxDaysPerWeek}/wk',
                          tone: AppStatusTone.warning,
                          icon: Icons.event_repeat_outlined,
                        ),
                      if (item.offeringWindow != null)
                        AppStatusChip(
                          label:
                              '${item.offeringWindow!.startTimeIst}–${item.offeringWindow!.endTimeIst} IST',
                          tone: AppStatusTone.success,
                          icon: Icons.notifications_active_outlined,
                        ),
                      if (item.isCustom)
                        const AppStatusChip(
                          label: 'Custom',
                          tone: AppStatusTone.neutral,
                          icon: Icons.star_outline,
                        ),
                    ],
                  ),
                ],
              ),
            );
          },
        ),
      ],
    );
  }
}

class _RosterWeekSection extends StatelessWidget {
  const _RosterWeekSection({
    required this.state,
    required this.todayIst,
    required this.selectedDate,
    required this.slideDirection,
    required this.isWideLayout,
    required this.onSelectDate,
    required this.onChangeWeek,
    required this.onSwipeDay,
  });

  final SevaState state;
  final DateTime todayIst;
  final DateTime selectedDate;
  final int slideDirection;
  final bool isWideLayout;
  final ValueChanged<DateTime> onSelectDate;
  final ValueChanged<DateTime> onChangeWeek;
  final ValueChanged<int> onSwipeDay;

  static const List<String> _weekdayLabels = <String>[
    'M',
    'T',
    'W',
    'T',
    'F',
    'S',
    'S',
  ];

  bool _isSameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final textTheme = context.textTheme;
    final weekStart = AppDateTimeUtils.weekStartMonday(selectedDate);
    final accent = context.accentColors.blue.foreground;

    final weekPickerCard = AppBentoCard(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (FeatureFlags.sevaWeekStatus)
            SevaWeekStatusBanner(weekStatus: state.weekStatus),
          Row(
            children: [
              IconButton(
                tooltip: 'Previous week',
                onPressed: () =>
                    onChangeWeek(weekStart.subtract(const Duration(days: 7))),
                icon: const Icon(Icons.chevron_left),
              ),
              Expanded(
                child: Text(
                  AppDateTimeUtils.formatWeekRange(weekStart),
                  style: textTheme.titleSmall,
                  textAlign: TextAlign.center,
                ),
              ),
              IconButton(
                tooltip: 'Next week',
                onPressed: () =>
                    onChangeWeek(weekStart.add(const Duration(days: 7))),
                icon: const Icon(Icons.chevron_right),
              ),
            ],
          ),
          if (!_isSameDay(
            weekStart,
            AppDateTimeUtils.weekStartMonday(todayIst),
          )) ...[
            const SizedBox(height: AppSpacing.xxs),
            Align(
              alignment: Alignment.center,
              child: ActionChip(
                avatar: Icon(Icons.today, size: 16, color: accent),
                label: Text(
                  'This week',
                  style: textTheme.labelMedium?.copyWith(
                    color: accent,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                side: BorderSide(color: accent.withValues(alpha: 0.6)),
                onPressed: () => onSelectDate(todayIst),
              ),
            ),
          ],
          const SizedBox(height: AppSpacing.xs),
          Row(
            children: List<Widget>.generate(7, (index) {
              final day = weekStart.add(Duration(days: index));
              final isSelected = _isSameDay(day, selectedDate);
              final isToday = _isSameDay(day, todayIst);
              return Expanded(
                child: Semantics(
                  button: true,
                  selected: isSelected,
                  label: '${AppDateTimeUtils.formatDayAndShortDate(day)}'
                      '${isToday ? ', today' : ''}'
                      '${isSelected ? ', selected' : ''}',
                  excludeSemantics: true,
                  child: InkWell(
                    onTap: () => onSelectDate(day),
                    borderRadius: BorderRadius.circular(AppRadius.full),
                    child: Container(
                      constraints: const BoxConstraints(
                        minHeight: AppTouchTargets.minSize,
                      ),
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      decoration: BoxDecoration(
                        color: isSelected
                            ? accent.withValues(alpha: 0.2)
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(AppRadius.cardSm),
                        border: isSelected
                            ? Border.all(color: accent, width: 1.5)
                            : (isToday
                                ? Border.all(
                                    color: colorScheme.outline,
                                    width: 1,
                                  )
                                : null),
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            _weekdayLabels[index],
                            style: textTheme.labelSmall?.copyWith(
                              color: isSelected
                                  ? accent
                                  : colorScheme.onSurfaceVariant,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${day.day}',
                            style: textTheme.titleSmall?.copyWith(
                              color: isSelected
                                  ? accent
                                  : colorScheme.onSurface,
                              fontWeight: isSelected || isToday
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            }),
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            'Swipe left or right below to switch days',
            style: textTheme.bodySmall?.copyWith(
              color: colorScheme.onSurfaceVariant,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );

    final dayPane = GestureDetector(
      behavior: HitTestBehavior.translucent,
      onHorizontalDragEnd: (details) {
        final velocity = details.primaryVelocity ?? 0;
        if (velocity < -250) {
          onSwipeDay(1);
        } else if (velocity > 250) {
          onSwipeDay(-1);
        }
      },
      child: ClipRect(
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 260),
          switchInCurve: Curves.easeOutCubic,
          switchOutCurve: Curves.easeInCubic,
          transitionBuilder: (child, animation) {
            final childKey = child.key;
            final currentKey = ValueKey<String>(
              AppDateTimeUtils.formatDateForApi(selectedDate),
            );
            final isIncoming = childKey == currentKey;
            final beginOffset = isIncoming
                ? Offset(slideDirection.toDouble(), 0)
                : Offset(-slideDirection.toDouble(), 0);
            return SlideTransition(
              position: Tween<Offset>(
                begin: beginOffset,
                end: Offset.zero,
              ).animate(animation),
              child: FadeTransition(opacity: animation, child: child),
            );
          },
          child: KeyedSubtree(
            key: ValueKey<String>(
              AppDateTimeUtils.formatDateForApi(selectedDate),
            ),
            child: SevaDayDetailPane(
              date: selectedDate,
              showTitleHeader: true,
            ),
          ),
        ),
      ),
    );

    if (!isWideLayout) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          weekPickerCard,
          const SizedBox(height: AppSpacing.md),
          dayPane,
        ],
      );
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(flex: 5, child: weekPickerCard),
        const SizedBox(width: AppSpacing.md),
        Expanded(flex: 6, child: dayPane),
      ],
    );
  }
}
