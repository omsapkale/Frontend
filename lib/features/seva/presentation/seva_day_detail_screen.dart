import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/config/feature_flags.dart';
import '../../../core/constants/app_tokens.dart';
import '../../../core/session/session_controller.dart';
import '../../../core/session/session_models.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/date_time_utils.dart';
import '../../../core/utils/responsive.dart';
import '../../../core/utils/server_clock.dart';
import '../../../shared/widgets/widgets.dart';
import '../../im/presentation/im_assign_seva_sheet.dart';
import '../data/seva_dtos.dart';
import '../domain/seva_models.dart';
import 'seva_controller.dart';
import 'seva_ui_helpers.dart';

/// Pushed Day Detail route for compact screens (above the navigation shell).
class SevaDayDetailScreen extends StatelessWidget {
  const SevaDayDetailScreen({
    super.key,
    required this.date,
  });

  final DateTime date;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(formatSevaDayTitle(date))),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
          child: ResponsiveConstrainedBox(
            maxWidth: AppBreakpoints.readableFormMaxWidth,
            child: SevaDayDetailPane(date: date, showTitleHeader: false),
          ),
        ),
      ),
    );
  }
}

/// Column-style Day Detail reading strictly from `WeeklySevaRosterData.cells`
/// (and `SevaAvailabilityItem` when `FeatureFlags.sevaAvailability` is on).
///
/// Uses server-authoritative `vacantCount` — never calculates
/// `capacity - list.length` on the client.
class SevaDayDetailPane extends ConsumerWidget {
  const SevaDayDetailPane({
    super.key,
    required this.date,
    this.showTitleHeader = true,
  });

  final DateTime date;
  final bool showTitleHeader;

  Future<void> _bookSeva(
    BuildContext context,
    WidgetRef ref,
    String sevaId,
    String sevaName,
  ) async {
    final result = await ref.read(sevaControllerProvider.notifier).bookSeva(
          SevaBookingCreateRequestDto(sevaId: sevaId, date: date),
        );
    if (!context.mounted) return;
    switch (result) {
      case SevaSuccess():
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Booked $sevaName for ${formatSevaCardDate(date)}.')),
        );
      case SevaError(:final failure):
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(failure.message)),
        );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(sevaControllerProvider);
    final controller = ref.read(sevaControllerProvider.notifier);
    final user = ref.watch(currentUserProvider);
    final nowUtc = ref.watch(serverClockProvider).nowUtc();
    final istNow = AppDateTimeUtils.toIstWallClock(nowUtc);
    final todayIst = DateTime(istNow.year, istNow.month, istNow.day);
    final normalizedDate = DateTime(date.year, date.month, date.day);
    final isPastDate = normalizedDate.isBefore(todayIst);
    final isClosedDay =
        isPastDate || state.weekStatus?.status == SevaWeekStatus.locked;
    final isPreacher = user?.isPreacher ?? false;
    final isIm = user?.isIm ?? false;
    final onBreak = user?.onBreak ?? false;
    final isTemporarilyInactive =
        user?.residenceStatus == ResidenceStatus.temporarilyInactive;
    final isNonResident =
        user?.residenceStatus == ResidenceStatus.nonResident;
    final canAttemptBooking = FeatureFlags.sevaDirectBooking &&
        !isPreacher &&
        !isClosedDay &&
        !isIm &&
        !onBreak &&
        !isTemporarilyInactive &&
        !isNonResident;

    final isLoaded = isDateInLoadedRoster(date, state.roster);
    final rawDayCells = cellsForDate(date: date, roster: state.roster);
    final rosterBySevaId = <String, WeeklySevaRosterCell>{
      if (rawDayCells != null)
        for (final rc in rawDayCells) rc.sevaId: rc,
    };
    final availList = FeatureFlags.sevaAvailability
        ? state.availabilityForDate(date)
        : null;
    final availBySevaId = <String, SevaAvailabilityItem>{
      if (availList != null)
        for (final item in availList) item.sevaId: item,
    };
    // Live Render backend returns `roster.assignments` instead of `roster.cells`,
    // so merge availability items with any matching roster assignments so booked
    // devotee names are always shown.
    final dayCells = (availList != null && availList.isNotEmpty)
        ? availList
            .map((a) {
              final rosterCell = rosterBySevaId[a.sevaId];
              return WeeklySevaRosterCell(
                sevaId: a.sevaId,
                sevaName: a.sevaName,
                date: date,
                capacity: a.capacity,
                vacantCount: a.vacantCount,
                assignments:
                    rosterCell?.assignments ?? const <SevaAssignmentData>[],
              );
            })
            .toList(growable: false)
        : rawDayCells;
    final hasAnyData =
        isLoaded || (availList != null && availList.isNotEmpty);

    var totalOpen = 0;
    if (dayCells != null) {
      for (final cell in dayCells) {
        totalOpen += availBySevaId[cell.sevaId]?.vacantCount ?? cell.vacantCount;
      }
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (showTitleHeader) ...[
          Text(formatSevaDayTitle(date), style: context.textTheme.headlineSmall),
          const SizedBox(height: AppSpacing.xxs),
        ],
        if (dayCells != null) ...[
          Text(
            '$totalOpen open slot${totalOpen == 1 ? '' : 's'}',
            style: context.textTheme.bodyMedium?.copyWith(
              color: context.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
        ],
        if (FeatureFlags.sevaWeekStatus && !showTitleHeader)
          SevaWeekStatusBanner(weekStatus: state.weekStatus),
        if (isPreacher)
          const SevaStatusBanner(
            chipLabel: 'Read-Only Monitoring',
            tone: AppStatusTone.info,
            icon: Icons.visibility_outlined,
            message: 'Preachers monitor Seva assignments without booking.',
          )
        else if (isIm && !showTitleHeader) ...[
          const SevaStatusBanner(
            chipLabel: 'Seva Exempt (Active IM)',
            tone: AppStatusTone.warning,
            icon: Icons.lock_outline,
            message: 'IM accounts do not book or perform Seva.',
          ),
          const SizedBox(height: AppSpacing.sm),
        ] else if (onBreak) ...[
          const SevaStatusBanner(
            chipLabel: 'On Break',
            tone: AppStatusTone.info,
            icon: Icons.beach_access_outlined,
            message: 'Booking is disabled while you are On Break.',
          ),
          const SizedBox(height: AppSpacing.sm),
        ] else if (isTemporarilyInactive) ...[
          const SevaStatusBanner(
            chipLabel: 'Seva Paused',
            tone: AppStatusTone.info,
            icon: Icons.pause_circle_outline,
            message: 'Booking is disabled while Temporarily Inactive.',
          ),
          const SizedBox(height: AppSpacing.sm),
        ] else if (isNonResident) ...[
          const SevaStatusBanner(
            chipLabel: 'Non-resident Account',
            tone: AppStatusTone.neutral,
            icon: Icons.home_work_outlined,
            message: 'Direct Seva booking is for active residents only.',
          ),
          const SizedBox(height: AppSpacing.sm),
        ],
        if (state.isRosterLoading || (state.isLoading && !hasAnyData))
          const AppSkeletonList(
            itemCount: 3,
            itemHeight: 96,
            semanticLabel: 'Loading day roster',
          )
        else if (state.errorMessage != null && !hasAnyData)
          AppErrorState(
            message: state.errorMessage!,
            isOffline: state.isOffline,
            onRetry: () => controller.loadRosterWeek(
              AppDateTimeUtils.weekStartMonday(date),
            ),
          )
        else if (dayCells == null || dayCells.isEmpty)
          const AppEmptyState(
            icon: Icons.calendar_today_outlined,
            title: 'No Seva scheduled for this day',
            message: 'No Seva roster entries exist for this date.',
          )
        else
          ListView.separated(
            padding: EdgeInsets.zero,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: dayCells.length,
            separatorBuilder: (_, _) =>
                const SizedBox(height: AppSpacing.bentoGap),
            itemBuilder: (context, index) {
              final cell = dayCells[index];
              final avail = availBySevaId[cell.sevaId];
              final cat = state.catalogueItemById(cell.sevaId);
              final assignedNames = (avail != null &&
                      avail.assignedDevoteeNames.isNotEmpty)
                  ? avail.assignedDevoteeNames
                  : cell.assignments
                      .map((a) => a.devoteeName)
                      .where((n) => n.trim().isNotEmpty)
                      .toList(growable: false);
              final occupiedCount =
                  cell.assignments.length > assignedNames.length
                      ? cell.assignments.length
                      : assignedNames.length;
              final derivedVacant =
                  (cell.capacity - occupiedCount).clamp(0, cell.capacity);
              final rawVacant = avail?.vacantCount ?? cell.vacantCount;
              final vacantCount =
                  derivedVacant < rawVacant ? derivedVacant : rawVacant;
              final alreadyBookedByMe = (avail?.heldByMe ?? false) ||
                  (user != null &&
                      cell.assignments.any(
                        (a) =>
                            a.devoteeId == user.id ||
                            (a.devoteeName.trim().toLowerCase() ==
                                user.fullName.trim().toLowerCase()),
                      ));
              final canBookThis = canAttemptBooking &&
                  !alreadyBookedByMe &&
                  vacantCount > 0 &&
                  (avail == null || avail.bookable);
              final statusLabel = isClosedDay
                  ? (assignedNames.isNotEmpty
                      ? 'Booked · ${assignedNames.join(', ')}'
                      : 'Closed')
                  : (vacantCount > 0
                      ? '$vacantCount open'
                      : (assignedNames.isNotEmpty
                          ? 'Booked · ${assignedNames.join(', ')}'
                          : 'Full'));

              return AppBentoCard(
                radius: AppRadius.cardSm,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: AppSpacing.xs,
                      runSpacing: AppSpacing.xxs,
                      children: [
                        Text(
                          cell.sevaName,
                          style: context.textTheme.titleMedium,
                        ),
                        AppStatusChip(
                          label: statusLabel,
                          tone: isClosedDay
                              ? (assignedNames.isNotEmpty
                                  ? AppStatusTone.success
                                  : AppStatusTone.neutral)
                              : (vacantCount > 0
                                  ? AppStatusTone.info
                                  : AppStatusTone.success),
                          icon: isClosedDay
                              ? (assignedNames.isNotEmpty
                                  ? Icons.person_outline
                                  : Icons.lock_clock_outlined)
                              : (vacantCount > 0
                                  ? Icons.add_circle_outline
                                  : Icons.person_outline),
                        ),
                      ],
                    ),
                    if (cat?.offeringWindow != null) ...[
                      const SizedBox(height: AppSpacing.xxs),
                      Text(
                        cat!.offeringWindow!.displayRangeIst,
                        style: context.textTheme.bodySmall,
                      ),
                    ],
                    const SizedBox(height: AppSpacing.sm),
                    if (isClosedDay && assignedNames.isEmpty)
                      Text(
                        'No devotees recorded',
                        style: context.textTheme.bodySmall?.copyWith(
                          color: context.colorScheme.onSurfaceVariant,
                        ),
                      )
                    else
                      Wrap(
                        spacing: AppSpacing.xs,
                        runSpacing: AppSpacing.xs,
                        children: [
                          for (final name in assignedNames)
                            Chip(
                              avatar:
                                  const Icon(Icons.person_outline, size: 16),
                              label: Text(name),
                            ),
                          if (!isClosedDay)
                            for (var i = 0; i < vacantCount; i++)
                              ActionChip(
                                avatar: Icon(
                                  isIm
                                      ? Icons.person_add_alt_1_rounded
                                      : (canBookThis
                                          ? Icons.add_rounded
                                          : Icons.radio_button_unchecked),
                                  size: 16,
                                ),
                                label: Text(
                                  isIm
                                      ? 'Assign'
                                      : (canBookThis ? 'Book' : 'Open'),
                                ),
                                onPressed: isIm
                                    ? () => showImAssignSevaSheet(
                                          context: context,
                                          ref: ref,
                                          sevaId: cell.sevaId,
                                          sevaName: cell.sevaName,
                                          date: date,
                                        )
                                    : (canBookThis && !state.isMutating
                                        ? () => _bookSeva(
                                              context,
                                              ref,
                                              cell.sevaId,
                                              cell.sevaName,
                                            )
                                        : null),
                              ),
                        ],
                      ),
                    if (avail?.notBookableReasonCode != null) ...[
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        avail!.notBookableReasonCode!.label,
                        style: context.textTheme.bodySmall,
                      ),
                    ],
                  ],
                ),
              );
            },
          ),
      ],
    );
  }
}
