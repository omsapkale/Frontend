import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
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

/// Full detail page for a single [SevaRequest], pushed above the shell.
///
/// Shows all request fields, remarks, IST submitted time, status,
/// `ALTERNATIVE_SEVA_ASSIGNED` explanation, and Edit / Withdraw actions.
class SevaRequestDetailScreen extends ConsumerWidget {
  const SevaRequestDetailScreen({
    super.key,
    required this.requestId,
  });

  final String requestId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(sevaControllerProvider);
    final user = ref.watch(currentUserProvider);
    final isIm = user?.isIm ?? false;
    final isTemporarilyInactive =
        user?.residenceStatus == ResidenceStatus.temporarilyInactive;
    final isExemptOrPaused = isIm || isTemporarilyInactive;
    final request =
        state.requests.where((r) => r.id == requestId).firstOrNull;
    final textTheme = context.textTheme;
    final colorScheme = context.colorScheme;

    if (request == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Request Details')),
        body: SafeArea(
          child: state.isLoading
              ? const Padding(
                  padding: EdgeInsets.all(AppSpacing.md),
                  child: AppSkeletonList(
                    itemCount: 2,
                    itemHeight: 120,
                    semanticLabel: 'Loading Seva request',
                  ),
                )
              : const AppEmptyState(
                  icon: Icons.edit_calendar_outlined,
                  title: 'Request not found',
                  message:
                      'This Seva request is not available in the loaded list.',
                ),
        ),
      );
    }

    final (tone, icon) = sevaRequestChipStyle(request.status);
    final canAct = !isExemptOrPaused && request.canModify;
    final slotMeta =
        state.slots.where((s) => s.id == request.slotId).firstOrNull;

    return Scaffold(
      appBar: AppBar(title: const Text('Request Details')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
          child: ResponsiveConstrainedBox(
            maxWidth: AppBreakpoints.readableFormMaxWidth,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                AppBentoCard(
                  accent: request.status ==
                          SevaRequestStatus.alternativeSevaAssigned
                      ? context.accentColors.blue
                      : null,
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
                            request.sevaName,
                            style: textTheme.headlineSmall,
                          ),
                          AppStatusChip(
                            label: request.status.label,
                            tone: tone,
                            icon: icon,
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.md),
                      SevaMetadataRow(
                        icon: Icons.event_outlined,
                        text: formatSevaDayTitle(request.requestedDate),
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      SevaMetadataRow(
                        icon: Icons.schedule_outlined,
                        text: slotMeta != null
                            ? '${request.slotName} (${slotMeta.startTime} – ${slotMeta.endTime} IST)'
                            : 'Slot: ${request.slotName}',
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      SevaMetadataRow(
                        icon: Icons.access_time_outlined,
                        text:
                            'Submitted: ${AppDateTimeUtils.formatDateTimeIst(request.createdAt)}',
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      SevaMetadataRow(
                        icon: Icons.person_outline,
                        text: 'Requested by: ${request.devoteeName}',
                      ),
                      if (request.remarks != null &&
                          request.remarks!.trim().isNotEmpty) ...[
                        const SizedBox(height: AppSpacing.md),
                        DecoratedBox(
                          decoration: BoxDecoration(
                            color: colorScheme.surfaceContainerLow,
                            borderRadius:
                                BorderRadius.circular(AppRadius.cardSm),
                            border: Border.all(
                              color: colorScheme.outlineVariant,
                              width: AppBorder.hairline,
                            ),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.all(AppSpacing.sm),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Remarks',
                                  style: textTheme.labelSmall?.copyWith(
                                    color: colorScheme.onSurfaceVariant,
                                  ),
                                ),
                                const SizedBox(height: AppSpacing.xxs),
                                Text(
                                  request.remarks!,
                                  style: textTheme.bodyMedium,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                      if (request.status ==
                          SevaRequestStatus.alternativeSevaAssigned) ...[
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
                                  Icons.swap_horiz_outlined,
                                  size: 18,
                                  color: context.semanticColors.onInfoContainer,
                                ),
                                const SizedBox(width: AppSpacing.xs),
                                Expanded(
                                  child: Text(
                                    'An alternative Seva was assigned by the IM. '
                                    'Check My Sevas or the Weekly Roster for your confirmed slot.',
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
                if (canAct) ...[
                  const SizedBox(height: AppSpacing.md),
                  AppPrimaryButton(
                    label: 'Edit Request',
                    icon: Icons.edit_outlined,
                    onPressed: state.isMutating
                        ? null
                        : () => showSevaRequestSheet(
                              context: context,
                              ref: ref,
                              catalogue: state.catalogue,
                              slots: state.slots,
                              existing: request,
                            ),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Semantics(
                    button: true,
                    label: 'Withdraw request for ${request.sevaName}',
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: colorScheme.error,
                        side: BorderSide(color: colorScheme.error),
                      ),
                      icon: const Icon(Icons.delete_outline, size: 20),
                      label: const Text('Withdraw'),
                      onPressed: state.isMutating
                          ? null
                          : () async {
                              final ok = await confirmWithdrawSevaRequest(
                                context: context,
                                ref: ref,
                                request: request,
                              );
                              if (ok && context.mounted) {
                                context.pop();
                              }
                            },
                    ),
                  ),
                ] else if (request.canModify && isExemptOrPaused) ...[
                  const SizedBox(height: AppSpacing.md),
                  Text(
                    'Actions are disabled while your account is exempt or paused.',
                    style: textTheme.bodySmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
