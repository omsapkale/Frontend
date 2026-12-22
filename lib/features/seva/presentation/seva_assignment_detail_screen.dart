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

/// Full detail page for a single [SevaAssignment], pushed above the shell.
///
/// Shows full Seva metadata, IST slot time window, offering notification window
/// (with the `TODO` boundary note moved here from the list card), completion
/// history covering all 7 verification statuses, mandatory IM rejection reason,
/// and the Report Completion / Request Change actions.
class SevaAssignmentDetailScreen extends ConsumerWidget {
  const SevaAssignmentDetailScreen({
    super.key,
    required this.assignmentId,
  });

  final String assignmentId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(sevaControllerProvider);
    final user = ref.watch(currentUserProvider);
    final isIm = user?.isIm ?? false;
    final isTemporarilyInactive =
        user?.residenceStatus == ResidenceStatus.temporarilyInactive;
    final isExemptOrPaused = isIm || isTemporarilyInactive;
    final assignment = state.assignmentById(assignmentId);
    final textTheme = context.textTheme;
    final colorScheme = context.colorScheme;

    if (assignment == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Seva Details')),
        body: SafeArea(
          child: state.isLoading
              ? const Padding(
                  padding: EdgeInsets.all(AppSpacing.md),
                  child: AppSkeletonList(
                    itemCount: 2,
                    itemHeight: 120,
                    semanticLabel: 'Loading Seva assignment',
                  ),
                )
              : const AppEmptyState(
                  icon: Icons.event_busy_outlined,
                  title: 'Assignment not found',
                  message:
                      'This Seva assignment is not available in the loaded list.',
                ),
        ),
      );
    }

    final isOwn = user == null || assignment.devoteeId == user.id;
    final canAct = isOwn && !isExemptOrPaused;
    final canReport = canAct &&
        (assignment.status == SevaAssignmentStatus.assigned ||
            assignment.status == SevaAssignmentStatus.rejected);
    final canRequestChange =
        canAct && assignment.status == SevaAssignmentStatus.assigned;
    final offeringWindow = assignment.offeringNotificationWindow;
    final (tone, icon) = sevaAssignmentChipStyle(assignment.status);

    final relatedCompletions = state.completions
        .where((c) => c.assignmentId == assignment.id)
        .toList(growable: false);
    final catalogueItem = state.catalogue
        .where((c) => c.id == assignment.sevaId)
        .firstOrNull;

    return Scaffold(
      appBar: AppBar(title: const Text('Seva Details')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
          child: ResponsiveConstrainedBox(
            maxWidth: AppBreakpoints.readableFormMaxWidth,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                AppBentoCard(
                  accent: canReport ? context.accentColors.orange : null,
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: AppSpacing.xs,
                        runSpacing: AppSpacing.xs,
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            assignment.sevaName,
                            style: textTheme.headlineSmall,
                          ),
                          AppStatusChip(
                            label: assignment.status.label,
                            tone: tone,
                            icon: icon,
                          ),
                        ],
                      ),
                      if (catalogueItem?.description != null &&
                          catalogueItem!.description!.trim().isNotEmpty) ...[
                        const SizedBox(height: AppSpacing.xs),
                        Text(
                          catalogueItem.description!,
                          style: textTheme.bodyMedium?.copyWith(
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                      const SizedBox(height: AppSpacing.md),
                      SevaMetadataRow(
                        icon: Icons.event_outlined,
                        text: formatSevaDayTitle(assignment.assignmentDate),
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      SevaMetadataRow(
                        icon: Icons.schedule_outlined,
                        text:
                            '${assignment.slot.name} (${assignment.slot.startTime} – ${assignment.slot.endTime} IST)',
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      SevaMetadataRow(
                        icon: Icons.person_outline,
                        text: assignment.devoteeName,
                      ),
                      if (offeringWindow != null) ...[
                        const SizedBox(height: AppSpacing.md),
                        DecoratedBox(
                          decoration: BoxDecoration(
                            color: context.semanticColors.infoContainer,
                            borderRadius:
                                BorderRadius.circular(AppRadius.cardSm),
                            border: Border.all(
                              color: context.semanticColors.onInfoContainer
                                  .withValues(alpha: 0.25),
                              width: AppBorder.hairline,
                            ),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.all(AppSpacing.sm),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Icon(
                                  Icons.notifications_active_outlined,
                                  size: 18,
                                  color: context.semanticColors.onInfoContainer,
                                ),
                                const SizedBox(width: AppSpacing.xs),
                                Expanded(
                                  child: Text(
                                    'Offering window: $offeringWindow. '
                                    'TODO: Window boundary inclusivity TBD.',
                                    style: textTheme.bodySmall?.copyWith(
                                      color: context
                                          .semanticColors.onInfoContainer,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                if (canReport || canRequestChange) ...[
                  const SizedBox(height: AppSpacing.md),
                  if (canReport)
                    AppPrimaryButton(
                      label: assignment.status == SevaAssignmentStatus.rejected
                          ? 'Resubmit Completion'
                          : 'Report Completion',
                      icon: Icons.task_alt_outlined,
                      isLoading: state.isMutating,
                      onPressed: () => showReportCompletionSheet(
                        context: context,
                        ref: ref,
                        assignment: assignment,
                      ),
                    ),
                  if (canReport && canRequestChange)
                    const SizedBox(height: AppSpacing.xs),
                  if (canRequestChange)
                    AppSecondaryButton(
                      label: 'Request Change',
                      icon: Icons.swap_horiz_outlined,
                      onPressed: state.isMutating
                          ? null
                          : () => showChangeRequestSheet(
                                context: context,
                                ref: ref,
                                assignment: assignment,
                                slots: state.slots,
                              ),
                    ),
                ] else if (isOwn && isExemptOrPaused) ...[
                  const SizedBox(height: AppSpacing.md),
                  Text(
                    'Actions are disabled while your account is exempt or paused.',
                    style: textTheme.bodySmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
                const SizedBox(height: AppSpacing.lg),
                Text('Completion History', style: textTheme.titleMedium),
                const SizedBox(height: AppSpacing.xxs),
                Text(
                  'Only Verified and Late – Verified reports count officially. '
                  'Rejected reports include the IM’s mandatory reason.',
                  style: textTheme.bodySmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                if (relatedCompletions.isEmpty)
                  AppBentoCard(
                    radius: AppRadius.cardSm,
                    padding: const EdgeInsets.all(AppSpacing.md),
                    child: Text(
                      'No completion reports submitted for this assignment yet.',
                      style: textTheme.bodyMedium?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  )
                else
                  ListView.separated(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: relatedCompletions.length,
                    separatorBuilder: (_, _) =>
                        const SizedBox(height: AppSpacing.xs),
                    itemBuilder: (context, index) {
                      final completion = relatedCompletions[index];
                      final (cTone, cIcon) = sevaVerificationChipStyle(
                        completion.verificationStatus,
                      );
                      return AppBentoCard(
                        radius: AppRadius.cardSm,
                        padding: const EdgeInsets.all(AppSpacing.md),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            AppStatusChip(
                              label: completion.verificationStatus.label,
                              tone: cTone,
                              icon: cIcon,
                            ),
                            const SizedBox(height: AppSpacing.xs),
                            SevaMetadataRow(
                              icon: Icons.access_time_outlined,
                              text:
                                  'Reported: ${AppDateTimeUtils.formatDateTimeIst(completion.reportedAt)}',
                            ),
                            if (completion.remarks != null &&
                                completion.remarks!.trim().isNotEmpty) ...[
                              const SizedBox(height: AppSpacing.xs),
                              Text(
                                'Remarks: ${completion.remarks}',
                                style: textTheme.bodyMedium?.copyWith(
                                  color: colorScheme.onSurfaceVariant,
                                ),
                              ),
                            ],
                            if (completion.isRejected &&
                                completion.rejectionReason != null &&
                                completion.rejectionReason!
                                    .trim()
                                    .isNotEmpty) ...[
                              const SizedBox(height: AppSpacing.xs),
                              DecoratedBox(
                                decoration: BoxDecoration(
                                  color: colorScheme.errorContainer,
                                  borderRadius:
                                      BorderRadius.circular(AppRadius.sm),
                                ),
                                child: Padding(
                                  padding: const EdgeInsets.all(AppSpacing.xs),
                                  child: Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Icon(
                                        Icons.feedback_outlined,
                                        size: 18,
                                        color: colorScheme.onErrorContainer,
                                      ),
                                      const SizedBox(width: AppSpacing.xs),
                                      Expanded(
                                        child: Text(
                                          'IM Rejection Reason: ${completion.rejectionReason}',
                                          style: textTheme.bodyMedium?.copyWith(
                                            color: colorScheme.onErrorContainer,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      );
                    },
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
