import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/constants/app_tokens.dart';
import '../../../core/session/session_controller.dart';
import '../../../core/session/session_models.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/date_time_utils.dart';
import '../../../core/utils/responsive.dart';
import '../../../shared/widgets/widgets.dart';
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

/// Column-style Day Detail content modelled on one column of the weekly Excel
/// sheet, reused by both [SevaDayDetailScreen] and the side-by-side
/// master-detail layout on medium/expanded widths.
class SevaDayDetailPane extends ConsumerWidget {
  const SevaDayDetailPane({
    super.key,
    required this.date,
    this.showTitleHeader = true,
  });

  final DateTime date;
  final bool showTitleHeader;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(sevaControllerProvider);
    final controller = ref.read(sevaControllerProvider.notifier);
    final user = ref.watch(currentUserProvider);
    final isIm = user?.isIm ?? false;
    final isTemporarilyInactive =
        user?.residenceStatus == ResidenceStatus.temporarilyInactive;
    final canRequest = !isIm && !isTemporarilyInactive;
    final textTheme = context.textTheme;
    final colorScheme = context.colorScheme;

    final isLoaded = isDateInLoadedRoster(date, state.roster);
    final groups = buildRosterDayGroups(
      date: date,
      roster: state.roster,
      slots: state.slots,
    );

    // TODO(API-PROPOSAL-4): When week status API exists and returns LOCKED,
    // set read-only state and hide request actions with an explanation banner.
    const bool isWeekLocked = false;

    String? openSummary;
    if (groups != null) {
      var anyKnown = false;
      var totalOpen = 0;
      for (final g in groups) {
        if (g.capacityKnown && g.openCount != null) {
          anyKnown = true;
          totalOpen += g.openCount!;
        }
      }
      if (anyKnown) {
        openSummary =
            '$totalOpen open slot${totalOpen == 1 ? '' : 's'}';
      }
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (showTitleHeader) ...[
          Text(formatSevaDayTitle(date), style: textTheme.headlineSmall),
          if (openSummary != null) ...[
            const SizedBox(height: AppSpacing.xxs),
            Text(
              openSummary,
              style: textTheme.bodyMedium?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            ),
          ],
          const SizedBox(height: AppSpacing.sm),
        ] else if (openSummary != null) ...[
          Text(
            openSummary,
            style: textTheme.bodyMedium?.copyWith(
              color: colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
        ],
        SevaWeekStatusBannerPlaceholder(
          weekStartDate: AppDateTimeUtils.weekStartMonday(date),
        ),
        if (isTemporarilyInactive) ...[
          const SevaStatusBanner(
            chipLabel: 'Seva Paused (Temporarily Inactive)',
            tone: AppStatusTone.info,
            icon: Icons.pause_circle_outline,
            message:
                'Your Seva requirements are paused, so request actions are hidden.',
          ),
          const SizedBox(height: AppSpacing.sm),
        ],
        if (state.isRosterLoading || (state.isLoading && !isLoaded))
          const AppSkeletonList(
            itemCount: 3,
            itemHeight: 96,
            semanticLabel: 'Loading day roster',
          )
        else if (state.errorMessage != null && !isLoaded)
          AppErrorState(
            message: state.errorMessage!,
            isOffline: state.isOffline,
            onRetry: () => controller.loadRosterWeek(
              AppDateTimeUtils.weekStartMonday(date),
            ),
          )
        else if (groups == null || groups.isEmpty)
          const AppEmptyState(
            icon: Icons.calendar_today_outlined,
            title: 'No Seva scheduled for this day',
            message: 'No Seva assignments have been published for this date.',
          )
        else
          ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: groups.length,
            separatorBuilder: (_, _) =>
                const SizedBox(height: AppSpacing.bentoGap),
            itemBuilder: (context, index) {
              final group = groups[index];
              return _DaySevaPositionCard(
                date: date,
                group: group,
                canRequest: canRequest && !isWeekLocked,
                isMutating: state.isMutating,
                catalogue: state.catalogue,
                slots: state.slots,
              );
            },
          ),
      ],
    );
  }
}

class _DaySevaPositionCard extends ConsumerWidget {
  const _DaySevaPositionCard({
    required this.date,
    required this.group,
    required this.canRequest,
    required this.isMutating,
    required this.catalogue,
    required this.slots,
  });

  final DateTime date;
  final SevaRosterDayGroup group;
  final bool canRequest;
  final bool isMutating;
  final List<SevaCatalogueItem> catalogue;
  final List<SevaSlot> slots;

  void _showFullDevoteeName(BuildContext context, String name) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(name),
          duration: const Duration(seconds: 2),
        ),
      );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final textTheme = context.textTheme;
    final colorScheme = context.colorScheme;
    final openCount = group.openCount ?? 0;

    return AppBentoCard(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            group.sevaName,
            style: textTheme.titleMedium,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: AppSpacing.xxs),
          Text(
            '${group.slot.name} (${group.slot.startTime} – ${group.slot.endTime} IST)',
            style: textTheme.bodySmall?.copyWith(
              color: colorScheme.onSurfaceVariant,
            ),
          ),
          if (group.capacityKnown) ...[
            const SizedBox(height: AppSpacing.sm),
            Wrap(
              spacing: AppSpacing.xs,
              runSpacing: AppSpacing.xs,
              children: [
                for (final assignment in group.assignments)
                  _FilledPositionChip(
                    name: assignment.devoteeName,
                    onTap: () => _showFullDevoteeName(
                      context,
                      assignment.devoteeName,
                    ),
                  ),
                for (var i = 0; i < openCount; i++)
                  _OpenPositionChip(
                    sevaName: group.sevaName,
                    canRequest: canRequest && !isMutating,
                    onTap: () => showSevaRequestSheet(
                      context: context,
                      ref: ref,
                      catalogue: catalogue,
                      slots: slots,
                      initialSevaId: group.sevaId,
                      initialSlotId: group.slot.id,
                      initialDate: date,
                    ),
                  ),
              ],
            ),
            // TODO(API-PROPOSAL-5): Show requester count on each Open chip and
            // a "Requested by" list here once GET /api/v1/seva/slots/{slotId}/requesters
            // is approved in openapi.yaml. Show nothing until then.
          ],
        ],
      ),
    );
  }
}

class _FilledPositionChip extends StatelessWidget {
  const _FilledPositionChip({
    required this.name,
    required this.onTap,
  });

  final String name;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final accent = context.accentColors.green;

    return Semantics(
      button: true,
      label: 'Assigned to $name',
      child: Material(
        color: accent.tint,
        shape: StadiumBorder(
          side: BorderSide(
            color: accent.foreground.withValues(alpha: 0.35),
            width: AppBorder.hairline,
          ),
        ),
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
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.person_outline,
                    size: 16,
                    color: accent.foreground,
                  ),
                  const SizedBox(width: AppSpacing.xxs),
                  Flexible(
                    child: Text(
                      name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: context.textTheme.labelLarge?.copyWith(
                        color: colorScheme.onSurface,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _OpenPositionChip extends StatelessWidget {
  const _OpenPositionChip({
    required this.sevaName,
    required this.canRequest,
    required this.onTap,
  });

  final String sevaName;
  final bool canRequest;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final accent = context.accentColors.blue;
    final colorScheme = context.colorScheme;

    if (!canRequest) {
      return Semantics(
        label: 'Open position for $sevaName',
        child: DecoratedBox(
          decoration: ShapeDecoration(
            color: colorScheme.surfaceContainerHigh,
            shape: StadiumBorder(
              side: BorderSide(
                color: colorScheme.outlineVariant,
                width: AppBorder.hairline,
              ),
            ),
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              minHeight: AppTouchTargets.minSize,
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.sm,
                vertical: AppSpacing.xs,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Open',
                    style: context.textTheme.labelLarge?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return Semantics(
      button: true,
      label: 'Request open position for $sevaName',
      child: Material(
        color: accent.tint,
        shape: StadiumBorder(
          side: BorderSide(
            color: accent.foreground.withValues(alpha: 0.5),
            width: AppBorder.hairline,
          ),
        ),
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
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.add_rounded,
                    size: 18,
                    color: accent.foreground,
                  ),
                  const SizedBox(width: AppSpacing.xxs),
                  Text(
                    'Open',
                    style: context.textTheme.labelLarge?.copyWith(
                      color: accent.foreground,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
