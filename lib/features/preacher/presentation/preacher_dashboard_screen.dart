import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/config/feature_flags.dart';
import '../../../core/constants/app_tokens.dart';
import '../../../core/router/app_routes.dart';
import '../../../core/session/session_models.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/spiritual_artwork.dart';
import '../../../core/utils/date_time_utils.dart';
import '../../../core/utils/responsive.dart';
import '../../../shared/models/decision_request.dart';
import '../../../shared/widgets/app_sliding_pill_tabs.dart';
import '../../../shared/widgets/widgets.dart';
import '../../centre_transfer/presentation/centre_transfer_pending_section.dart';
import '../../counsellor/presentation/counsellor_change_pending_section.dart';
import '../../groups/data/group_repository.dart';
import '../../sadhana/domain/sadhana_models.dart';
import '../../seva/domain/seva_models.dart';
import '../data/preacher_dtos.dart';
import '../domain/preacher_models.dart';
import 'preacher_controller.dart';

/// Preacher Dashboard (v0.4.0): summary KPIs, server-deduplicated monitoring
/// scope (`GET /preacher/devotees` with `relationship`, group & search filters),
/// account suspend/reactivate, direct residence-status updates, pending
/// registrations, flag-gated preacher onboarding, and workflow approvals.
class PreacherDashboardScreen extends ConsumerWidget {
  const PreacherDashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(preacherControllerProvider);
    final controller = ref.read(preacherControllerProvider.notifier);

    return PopScope(
      canPop: state.section == PreacherSection.monitoring,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && state.section != PreacherSection.monitoring) {
          controller.selectSection(PreacherSection.monitoring);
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
            // Full-bleed devotional header framing Narada Muni & Dhruva Maharaja uncropped
            const SpiritualHeroBackdrop(
              slot: SpiritualArtworkSlot.preacherHeader,
              height: 275,
              alignment: Alignment(0.05, 0.05),
              topScrim: true,
            ),
            ResponsiveConstrainedBox(
              maxWidth: AppBreakpoints.readableContentMaxWidth,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SizedBox(height: AppSpacing.xs),
                  if (state.dashboard != null) ...[
                    _DashboardSummaryCard(dashboard: state.dashboard!),
                    const SizedBox(height: AppSpacing.md),
                  ],
              _PreacherSectionSelector(
                selected: state.section,
                dashboard: state.dashboard,
                onSelected: controller.selectSection,
              ),
              const SizedBox(height: AppSpacing.md),
              if (state.isLoading && state.dashboard == null)
                const AppSkeletonList(
                  itemCount: 4,
                  itemHeight: 96,
                  semanticLabel: 'Loading preacher dashboard',
                )
              else if (state.errorMessage != null && state.dashboard == null)
                AppErrorState(
                  message: state.errorMessage!,
                  isOffline: state.isOffline,
                  onRetry: controller.refresh,
                )
              else
                switch (state.section) {
                  PreacherSection.monitoring =>
                    _MonitoringSection(state: state),
                  PreacherSection.registrations =>
                    _RegistrationsSection(state: state),
                  PreacherSection.requests => _RequestsSection(state: state),
                },
                  const SizedBox(height: AppSpacing.xl),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
    );
  }
}

class _DashboardSummaryCard extends StatelessWidget {
  const _DashboardSummaryCard({required this.dashboard});

  final PreacherDashboardData dashboard;

  @override
  Widget build(BuildContext context) {
    final totalPending =
        dashboard.pendingRegistrationsCount + dashboard.pendingRequestsCount;
    final totalDevotees = dashboard.counseleeCount > dashboard.centreResidentCount
        ? dashboard.counseleeCount
        : dashboard.centreResidentCount;

    return Row(
      children: [
        Expanded(
          child: _CompactOverviewTile(
            title: '$totalDevotees+ Devotees',
            subtitle:
                '${dashboard.counseleeCount} Counselees · ${dashboard.centreResidentCount} Residents',
          ),
        ),
        const SizedBox(width: AppSpacing.xs),
        Expanded(
          child: _CompactOverviewTile(
            title: '$totalPending Pending',
            subtitle:
                '${dashboard.pendingRegistrationsCount} Reg · ${dashboard.pendingRequestsCount} Req',
          ),
        ),
      ],
    );
  }
}

class _CompactOverviewTile extends StatelessWidget {
  const _CompactOverviewTile({
    required this.title,
    required this.subtitle,
  });

  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final textTheme = context.textTheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: colorScheme.surface,
        borderRadius: BorderRadius.circular(AppRadius.cardSm),
        border: Border.all(color: colorScheme.outlineVariant, width: 0.7),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 2),
          Text(
            subtitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: textTheme.bodySmall?.copyWith(
              color: colorScheme.onSurfaceVariant,
              fontSize: 11.5,
            ),
          ),
        ],
      ),
    );
  }
}

class _PreacherSectionSelector extends StatelessWidget {
  const _PreacherSectionSelector({
    required this.selected,
    required this.dashboard,
    required this.onSelected,
  });

  final PreacherSection selected;
  final PreacherDashboardData? dashboard;
  final ValueChanged<PreacherSection> onSelected;

  @override
  Widget build(BuildContext context) {
    final regCount = dashboard?.pendingRegistrationsCount ?? 0;
    final reqCount = dashboard?.pendingRequestsCount ?? 0;

    return AppSlidingPillTabs<PreacherSection>(
      values: PreacherSection.values,
      selected: selected,
      labelBuilder: (s) => switch (s) {
        PreacherSection.monitoring => 'Devotees',
        PreacherSection.registrations =>
          regCount > 0 ? 'Approvals ($regCount)' : 'Approvals',
        PreacherSection.requests =>
          reqCount > 0 ? 'Requests ($reqCount)' : 'Requests',
      },
      onSelected: onSelected,
    );
  }
}

// =============================================================================
// 1. CLEAN DEVOTEE LIST (`GET /preacher/devotees`)
// =============================================================================

class _MonitoringSection extends ConsumerStatefulWidget {
  const _MonitoringSection({required this.state});

  final PreacherState state;

  @override
  ConsumerState<_MonitoringSection> createState() => _MonitoringSectionState();
}

class _MonitoringSectionState extends ConsumerState<_MonitoringSection> {
  final _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  String _initials(String fullName) {
    final parts = fullName
        .trim()
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .toList();
    if (parts.isEmpty) return 'D';
    if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }

  Future<void> _openFilterSheet(
    BuildContext context,
    PreacherState state,
    PreacherController controller,
  ) async {
    final groups = ref.read(groupsListProvider).value ?? const [];
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (_) => _MonitoringFilterSheet(
        initialFilter: state.monitoringFilter,
        initialGroupId: state.selectedGroupId,
        groups: groups,
        onApply: (filter, groupId) {
          controller.selectMonitoringFilter(filter);
          controller.selectGroupFilter(groupId);
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final controller = ref.read(preacherControllerProvider.notifier);
    final state = widget.state;
    final list = state.devotees;
    final textTheme = context.textTheme;
    final colorScheme = context.colorScheme;
    final hasActiveFilter = state.monitoringFilter != MonitoringFilter.all ||
        state.selectedGroupId != null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Single clean Search + Filter row
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _searchController,
                decoration: InputDecoration(
                  hintText: 'Search name or ID…',
                  prefixIcon: const Icon(Icons.search, size: 20),
                  suffixIcon: _searchController.text.isEmpty
                      ? null
                      : IconButton(
                          tooltip: 'Clear search',
                          icon: const Icon(Icons.close, size: 18),
                          onPressed: () {
                            _searchController.clear();
                            setState(() {});
                            controller.setSearchQuery('');
                          },
                        ),
                  isDense: true,
                ),
                onChanged: (value) {
                  setState(() {});
                  controller.setSearchQuery(value);
                },
              ),
            ),
            const SizedBox(width: AppSpacing.xs),
            Stack(
              clipBehavior: Clip.none,
              children: [
                Material(
                  color: colorScheme.surface,
                  borderRadius: BorderRadius.circular(12),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () => _openFilterSheet(context, state, controller),
                    child: Container(
                      width: 46,
                      height: 46,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: hasActiveFilter
                              ? colorScheme.primary
                              : colorScheme.outlineVariant,
                          width: hasActiveFilter ? 1.2 : 0.8,
                        ),
                      ),
                      child: Icon(
                        Icons.tune_rounded,
                        size: 20,
                        color: hasActiveFilter
                            ? colorScheme.primary
                            : colorScheme.onSurface,
                      ),
                    ),
                  ),
                ),
                if (hasActiveFilter)
                  Positioned(
                    top: -3,
                    right: -3,
                    child: Container(
                      width: 10,
                      height: 10,
                      decoration: BoxDecoration(
                        color: colorScheme.primary,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: Theme.of(context).scaffoldBackgroundColor,
                          width: 1.5,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),

        // Single calm count line
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 2),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  '${list.length} ${list.length == 1 ? 'devotee' : 'devotees'}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.bodySmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  'Read-only',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.end,
                  style: textTheme.bodySmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.xs),

        if (state.isLoadingDevotees)
          const AppSkeletonList(
            itemCount: 3,
            itemHeight: 68,
            semanticLabel: 'Loading devotees',
          )
        else if (list.isEmpty)
          const AppEmptyState(
            icon: Icons.groups_outlined,
            title: 'No devotees in this scope',
            message:
                'Assigned counselees and active centre residents will appear here.',
          )
        else
          Container(
            decoration: BoxDecoration(
              color: colorScheme.surface,
              borderRadius: BorderRadius.circular(AppRadius.card),
              border: Border.all(
                color: colorScheme.outlineVariant,
                width: 0.7,
              ),
            ),
            child: ListView.separated(
              shrinkWrap: true,
              padding: EdgeInsets.zero,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: list.length,
              separatorBuilder: (_, _) => Divider(
                height: 1,
                thickness: 0.6,
                indent: 68,
                color: colorScheme.outlineVariant,
              ),
              itemBuilder: (context, index) {
                final item = list[index];
                // Never show Member ID or "Both" here — keep rows scannable.
                final roleLabel =
                    item.isCounselee ? 'Counselee' : 'Resident';
                final subtitle = item.groupName != null
                    ? '${item.groupName!} · $roleLabel'
                    : roleLabel;

                return InkWell(
                  borderRadius: index == 0
                      ? const BorderRadius.vertical(
                          top: Radius.circular(AppRadius.card),
                        )
                      : index == list.length - 1
                          ? const BorderRadius.vertical(
                              bottom: Radius.circular(AppRadius.card),
                            )
                          : BorderRadius.zero,
                  onTap: () => context.push(
                    '/preacher/devotees/${item.id}',
                    extra: item,
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    child: Row(
                      children: [
                        CircleAvatar(
                          radius: 20,
                          backgroundColor:
                              colorScheme.surfaceContainerHigh,
                          child: Text(
                            _initials(item.fullName),
                            style: textTheme.labelLarge?.copyWith(
                              color: colorScheme.onSurface,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                item.fullName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: textTheme.titleSmall?.copyWith(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: 1),
                              Text(
                                subtitle,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: textTheme.bodySmall?.copyWith(
                                  color: item.isSuspended
                                      ? colorScheme.error
                                      : colorScheme.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Icon(
                          Icons.chevron_right_rounded,
                          size: 20,
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
      ],
    );
  }
}

class _MonitoringFilterSheet extends StatefulWidget {
  const _MonitoringFilterSheet({
    required this.initialFilter,
    required this.initialGroupId,
    required this.groups,
    required this.onApply,
  });

  final MonitoringFilter initialFilter;
  final String? initialGroupId;
  final List<dynamic> groups;
  final void Function(MonitoringFilter filter, String? groupId) onApply;

  @override
  State<_MonitoringFilterSheet> createState() => _MonitoringFilterSheetState();
}

class _MonitoringFilterSheetState extends State<_MonitoringFilterSheet> {
  late MonitoringFilter _filter;
  String? _groupId;

  @override
  void initState() {
    super.initState();
    _filter = widget.initialFilter;
    _groupId = widget.initialGroupId;
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = context.textTheme;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.md,
          0,
          AppSpacing.md,
          AppSpacing.md,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Text(
                  'Filter Devotees',
                  style: textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const Spacer(),
                TextButton(
                  onPressed: () {
                    setState(() {
                      _filter = MonitoringFilter.all;
                      _groupId = null;
                    });
                  },
                  child: const Text('Clear'),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.xs),
            Text('Relationship', style: textTheme.labelLarge),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final f in MonitoringFilter.values)
                  ChoiceChip(
                    label: Text(
                      switch (f) {
                        MonitoringFilter.all => 'All',
                        MonitoringFilter.counselees => 'Counselees',
                        MonitoringFilter.residents => 'Residents',
                        MonitoringFilter.both => 'Both',
                      },
                    ),
                    selected: _filter == f,
                    onSelected: (_) => setState(() => _filter = f),
                  ),
              ],
            ),
            if (widget.groups.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.md),
              Text('Sadhana Group', style: textTheme.labelLarge),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  ChoiceChip(
                    label: const Text('All'),
                    selected: _groupId == null,
                    onSelected: (_) => setState(() => _groupId = null),
                  ),
                  for (final g in widget.groups)
                    ChoiceChip(
                      label: Text('${g.name}'),
                      selected: _groupId == g.id,
                      onSelected: (_) =>
                          setState(() => _groupId = g.id as String?),
                    ),
                ],
              ),
            ],
            const SizedBox(height: AppSpacing.md),
            AppPrimaryButton(
              label: 'Apply Filters',
              icon: Icons.check_rounded,
              onPressed: () {
                widget.onApply(_filter, _groupId);
                Navigator.of(context).pop();
              },
            ),
          ],
        ),
      ),
    );
  }
}

// ignore: unused_element
void _showDevoteeActionSheet({
  required BuildContext context,
  required WidgetRef ref,
  required MonitoredDevoteeItem item,
  required bool isMutating,
}) {
  showModalBottomSheet<void>(
    context: context,
    useSafeArea: true,
    isScrollControlled: true,
    builder: (sheetContext) => Padding(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(item.fullName, style: sheetContext.textTheme.titleLarge),
            const SizedBox(height: AppSpacing.xxs),
            Text(
              'Member ID: ${item.uniqueId}',
              style: sheetContext.textTheme.bodyMedium?.copyWith(
                color: sheetContext.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            Wrap(
              spacing: AppSpacing.xs,
              runSpacing: AppSpacing.xs,
              children: [
                if (item.isCounselee)
                  const AppStatusChip(
                    label: 'Counselee',
                    tone: AppStatusTone.info,
                  ),
                if (item.isCentreResident)
                  const AppStatusChip(
                    label: 'Centre Resident',
                    tone: AppStatusTone.success,
                  ),
                AppStatusChip(
                  label: item.residenceStatus.label,
                  tone: AppStatusTone.neutral,
                ),
                if (item.isSuspended)
                  const AppStatusChip(
                    label: 'Suspended',
                    tone: AppStatusTone.error,
                    icon: Icons.block_outlined,
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            Text(
              'Centre: ${item.centreName}\nGroup: ${item.groupName ?? '—'}',
              style: sheetContext.textTheme.bodyMedium,
            ),
            const SizedBox(height: AppSpacing.sm),
            DecoratedBox(
              decoration: BoxDecoration(
                color: sheetContext.semanticColors.infoContainer,
                borderRadius: BorderRadius.circular(AppRadius.sm),
              ),
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.sm),
                child: Text(
                  'Read-only monitoring: Sadhana entries/scores, Seva '
                  'completion verification, and IM allocations cannot be '
                  'modified here.',
                  style: sheetContext.textTheme.bodySmall?.copyWith(
                    color: sheetContext.semanticColors.onInfoContainer,
                  ),
                ),
              ),
            ),
            if (FeatureFlags.preacherDevoteeDrillDown) ...[
              const SizedBox(height: AppSpacing.md),
              AppPrimaryButton(
                label: 'View Analytics Dashboard (Read-Only)',
                icon: Icons.insights_rounded,
                onPressed: () {
                  Navigator.of(sheetContext).pop();
                  final uri = Uri(
                    path: AppRoutes.sadhanaAnalyticsPath,
                    queryParameters: {
                      'devoteeId': item.id,
                      'devoteeName': item.fullName,
                      if (item.groupName != null) 'groupName': item.groupName!,
                    },
                  );
                  context.push(uri.toString());
                },
              ),
              const SizedBox(height: AppSpacing.xs),
              AppSecondaryButton(
                label: 'View Sadhana History (Read-Only)',
                icon: Icons.self_improvement_outlined,
                onPressed: () {
                  Navigator.of(sheetContext).pop();
                  _showDevoteeSadhanaSheet(
                    context: context,
                    ref: ref,
                    item: item,
                  );
                },
              ),
              const SizedBox(height: AppSpacing.xs),
              AppSecondaryButton(
                label: 'View Seva History (Read-Only)',
                icon: Icons.volunteer_activism_outlined,
                onPressed: () {
                  Navigator.of(sheetContext).pop();
                  _showDevoteeSevaSheet(
                    context: context,
                    ref: ref,
                    item: item,
                  );
                },
              ),
            ],
            if (FeatureFlags.preacherGroupPromotion && item.isCounselee) ...[
              const SizedBox(height: AppSpacing.xs),
              AppSecondaryButton(
                label: 'Promote Group',
                icon: Icons.upgrade_outlined,
                onPressed: isMutating
                    ? null
                    : () {
                        Navigator.of(sheetContext).pop();
                        _showPromoteGroupSheet(
                          context: context,
                          ref: ref,
                          item: item,
                        );
                      },
              ),
            ],
            const SizedBox(height: AppSpacing.xs),
            AppSecondaryButton(
              label: 'Update Residence Status',
              icon: Icons.home_work_outlined,
              onPressed: isMutating
                  ? null
                  : () async {
                      Navigator.of(sheetContext).pop();
                      await _showResidenceStatusDialog(
                        context: context,
                        ref: ref,
                        item: item,
                      );
                    },
            ),
            const SizedBox(height: AppSpacing.xs),
            if (item.isSuspended)
              AppPrimaryButton(
                label: 'Reactivate Account',
                icon: Icons.check_circle_outline,
                onPressed: isMutating
                    ? null
                    : () async {
                        Navigator.of(sheetContext).pop();
                        final confirmed = await showAppConfirmationDialog(
                          context: context,
                          title: 'Reactivate Account',
                          message:
                              'Restore active access for ${item.fullName} (${item.uniqueId})?',
                          confirmLabel: 'Reactivate',
                        );
                        if (!confirmed || !context.mounted) return;
                        final res = await ref
                            .read(preacherControllerProvider.notifier)
                            .reactivateDevotee(item.id);
                        if (!context.mounted) return;
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              switch (res) {
                                PreacherSuccess() =>
                                  '${item.fullName} reactivated.',
                                PreacherError(:final failure) => failure.message,
                              },
                            ),
                          ),
                        );
                      },
              )
            else
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: sheetContext.colorScheme.error,
                  side: BorderSide(color: sheetContext.colorScheme.error),
                  minimumSize: const Size.fromHeight(48),
                ),
                icon: const Icon(Icons.block_outlined),
                label: const Text('Suspend Account'),
                onPressed: isMutating
                    ? null
                    : () async {
                        Navigator.of(sheetContext).pop();
                        final dto = await showAppDecisionSheet(
                          context: context,
                          action: DecisionAction.reject,
                          title: 'Suspend Account',
                          subtitle:
                              'Suspending ${item.fullName} (${item.uniqueId}) blocks access until reactivated. A reason is mandatory.',
                          confirmLabel: 'Confirm Suspend',
                        );
                        if (dto == null || !context.mounted) return;
                        final reason = dto.reason?.trim() ?? '';
                        final res = await ref
                            .read(preacherControllerProvider.notifier)
                            .suspendDevotee(
                              item.id,
                              SuspendDevoteeRequestDto(reason: reason),
                            );
                        if (!context.mounted) return;
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              switch (res) {
                                PreacherSuccess() =>
                                  '${item.fullName} suspended.',
                                PreacherError(:final failure) => failure.message,
                              },
                            ),
                          ),
                        );
                      },
              ),
            const SizedBox(height: AppSpacing.xs),
            AppSecondaryButton(
              label: 'Close',
              onPressed: () => Navigator.of(sheetContext).pop(),
            ),
          ],
        ),
      ),
    ),
  );
}

Future<void> _showResidenceStatusDialog({
  required BuildContext context,
  required WidgetRef ref,
  required MonitoredDevoteeItem item,
}) async {
  var selected = item.residenceStatus;
  final reasonController = TextEditingController();

  final submitted = await showModalBottomSheet<DirectResidenceStatusRequestDto>(
    context: context,
    useSafeArea: true,
    isScrollControlled: true,
    builder: (sheetContext) => StatefulBuilder(
      builder: (ctx, setModalState) {
        final bottomInset = MediaQuery.viewInsetsOf(ctx).bottom;
        return Padding(
          padding: EdgeInsets.fromLTRB(
            AppSpacing.md,
            AppSpacing.md,
            AppSpacing.md,
            AppSpacing.md + bottomInset,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Update Residence Status',
                  style: ctx.textTheme.titleLarge,
                ),
                const SizedBox(height: AppSpacing.xxs),
                Text(
                  '${item.fullName} (${item.uniqueId})',
                  style: ctx.textTheme.bodyMedium?.copyWith(
                    color: ctx.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                Wrap(
                  spacing: AppSpacing.xs,
                  runSpacing: AppSpacing.xs,
                  children: [
                    for (final status in ResidenceStatus.values)
                      ChoiceChip(
                        label: Text(status.label),
                        selected: selected == status,
                        onSelected: (_) =>
                            setModalState(() => selected = status),
                      ),
                  ],
                ),
                if (selected == ResidenceStatus.nonResident) ...[
                  const SizedBox(height: AppSpacing.sm),
                  DecoratedBox(
                    decoration: BoxDecoration(
                      color: ctx.semanticColors.warningContainer,
                      borderRadius: BorderRadius.circular(AppRadius.sm),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(AppSpacing.sm),
                      child: Row(
                        children: [
                          Icon(
                            Icons.warning_amber_outlined,
                            color: ctx.semanticColors.onWarningContainer,
                            size: 20,
                          ),
                          const SizedBox(width: AppSpacing.xs),
                          Expanded(
                            child: Text(
                              'Setting Non-resident automatically releases all '
                              'future booked Sevas for this devotee.',
                              style: ctx.textTheme.bodySmall?.copyWith(
                                color: ctx.semanticColors.onWarningContainer,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: AppSpacing.md),
                AppTextField(
                  label: 'Reason (Optional)',
                  controller: reasonController,
                  maxLength: 500,
                  maxLines: 3,
                  minLines: 2,
                  hintText: 'Optional note for this status update',
                ),
                const SizedBox(height: AppSpacing.md),
                AppPrimaryButton(
                  label: 'Save Status',
                  onPressed: () {
                    Navigator.of(ctx).pop(
                      DirectResidenceStatusRequestDto(
                        residenceStatus: selected,
                        reason: reasonController.text.trim(),
                      ),
                    );
                  },
                ),
                const SizedBox(height: AppSpacing.xs),
                AppSecondaryButton(
                  label: 'Cancel',
                  onPressed: () => Navigator.of(ctx).pop(),
                ),
              ],
            ),
          ),
        );
      },
    ),
  );
  reasonController.dispose();

  if (submitted == null || !context.mounted) return;
  final res = await ref
      .read(preacherControllerProvider.notifier)
      .updateResidenceStatus(item.id, submitted);
  if (!context.mounted) return;
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text(
        switch (res) {
          PreacherSuccess() => submitted.residenceStatus ==
                  ResidenceStatus.nonResident
              ? 'Residence updated to Non-resident. Future Sevas released.'
              : 'Residence status updated to ${submitted.residenceStatus.label}.',
          PreacherError(:final failure) => failure.message,
        },
      ),
    ),
  );
}

// =============================================================================
// 2. CLEAN PENDING REGISTRATIONS & PREACHER ONBOARDING
// =============================================================================

String _shortIstDate(DateTime utc) {
  final ist = AppDateTimeUtils.toIstWallClock(utc);
  return AppDateTimeUtils.formatDateFriendly(
    DateTime(ist.year, ist.month, ist.day),
  ).replaceAll(RegExp(r'\s\d{4}$'), '');
}

String _nameInitials(String fullName) {
  final parts = fullName
      .trim()
      .split(RegExp(r'\s+'))
      .where((p) => p.isNotEmpty)
      .toList();
  if (parts.isEmpty) return 'D';
  if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
  return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
}

class _RegistrationsSection extends ConsumerWidget {
  const _RegistrationsSection({required this.state});

  final PreacherState state;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final textTheme = context.textTheme;
    final colorScheme = context.colorScheme;
    final regs = state.pendingRegistrations;
    final onboarding = state.pendingOnboarding;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 2, bottom: 8),
          child: Text(
            'Devotee Registrations · ${regs.length}',
            style: textTheme.labelLarge?.copyWith(
              color: colorScheme.onSurfaceVariant,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        if (regs.isEmpty)
          const AppEmptyState(
            icon: Icons.how_to_reg_outlined,
            title: 'No pending registrations',
            message: 'New devotee sign-ups for your centre will appear here.',
          )
        else
          Container(
            decoration: BoxDecoration(
              color: colorScheme.surface,
              borderRadius: BorderRadius.circular(AppRadius.card),
              border: Border.all(
                color: colorScheme.outlineVariant,
                width: 0.7,
              ),
            ),
            child: ListView.separated(
              shrinkWrap: true,
              padding: EdgeInsets.zero,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: regs.length,
              separatorBuilder: (_, _) => Divider(
                height: 1,
                thickness: 0.6,
                indent: 68,
                color: colorScheme.outlineVariant,
              ),
              itemBuilder: (context, index) => _RegistrationApprovalRow(
                item: regs[index],
                isMutating: state.isMutating,
                isFirst: index == 0,
                isLast: index == regs.length - 1,
              ),
            ),
          ),
        if (regs.isNotEmpty) ...[
          const SizedBox(height: 6),
          Padding(
            padding: const EdgeInsets.only(left: 4),
            child: Text(
              'Tap a row to review details, approve or reject.',
              style: textTheme.bodySmall?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        ],
        if (FeatureFlags.preacherOnboarding) ...[
          const SizedBox(height: AppSpacing.lg),
          Padding(
            padding: const EdgeInsets.only(left: 2, bottom: 8),
            child: Text(
              'Preacher Onboarding · ${onboarding.length}',
              style: textTheme.labelLarge?.copyWith(
                color: colorScheme.onSurfaceVariant,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          if (onboarding.isEmpty)
            const AppEmptyState(
              icon: Icons.badge_outlined,
              title: 'No pending preacher onboarding',
              message:
                  'Self-registered preacher accounts awaiting approval appear here.',
            )
          else
            Container(
              decoration: BoxDecoration(
                color: colorScheme.surface,
                borderRadius: BorderRadius.circular(AppRadius.card),
                border: Border.all(
                  color: colorScheme.outlineVariant,
                  width: 0.7,
                ),
              ),
              child: ListView.separated(
                shrinkWrap: true,
                padding: EdgeInsets.zero,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: onboarding.length,
                separatorBuilder: (_, _) => Divider(
                  height: 1,
                  thickness: 0.6,
                  indent: 68,
                  color: colorScheme.outlineVariant,
                ),
                itemBuilder: (context, index) => _RegistrationApprovalRow(
                  item: onboarding[index],
                  isMutating: state.isMutating,
                  isFirst: index == 0,
                  isLast: index == onboarding.length - 1,
                ),
              ),
            ),
        ],
      ],
    );
  }
}

class _RegistrationApprovalRow extends ConsumerWidget {
  const _RegistrationApprovalRow({
    required this.item,
    required this.isMutating,
    required this.isFirst,
    required this.isLast,
  });

  final PreacherRegistrationItem item;
  final bool isMutating;
  final bool isFirst;
  final bool isLast;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final textTheme = context.textTheme;
    final colorScheme = context.colorScheme;
    final subtitle =
        '${item.centreName ?? 'Centre'} · ${_shortIstDate(item.submittedAt)}';

    return InkWell(
      borderRadius: BorderRadius.vertical(
        top: isFirst ? const Radius.circular(AppRadius.card) : Radius.zero,
        bottom: isLast ? const Radius.circular(AppRadius.card) : Radius.zero,
      ),
      onTap: isMutating ? null : () => _showReviewSheet(context, ref),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: [
            CircleAvatar(
              radius: 20,
              backgroundColor: colorScheme.primary.withValues(alpha: 0.14),
              child: Text(
                _nameInitials(item.fullName),
                style: textTheme.labelLarge?.copyWith(
                  color: colorScheme.primary,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.fullName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 1),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.bodySmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            Icon(
              Icons.chevron_right_rounded,
              size: 20,
              color: colorScheme.onSurfaceVariant,
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showReviewSheet(BuildContext context, WidgetRef ref) async {
    final textTheme = context.textTheme;
    final colorScheme = context.colorScheme;
    final chosen = await showModalBottomSheet<DecisionAction>(
      context: context,
      showDragHandle: true,
      builder: (sheetCtx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.md,
            0,
            AppSpacing.md,
            AppSpacing.md,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                item.fullName,
                style: textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                item.isPreacherOnboarding
                    ? 'Preacher Onboarding'
                    : 'Devotee Registration',
                style: textTheme.bodySmall?.copyWith(
                  color: colorScheme.primary,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              _SheetInfoLine(label: 'Email', value: item.email),
              _SheetInfoLine(label: 'Centre', value: item.centreName ?? '—'),
              _SheetInfoLine(
                label: 'Submitted',
                value: AppDateTimeUtils.formatDateTimeIst(item.submittedAt),
              ),
              const SizedBox(height: AppSpacing.md),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: colorScheme.error,
                        side: BorderSide(color: colorScheme.error),
                        minimumSize: const Size.fromHeight(46),
                      ),
                      icon: const Icon(Icons.close, size: 18),
                      label: const Text('Reject'),
                      onPressed: () =>
                          Navigator.of(sheetCtx).pop(DecisionAction.reject),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  Expanded(
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(
                        minimumSize: const Size.fromHeight(46),
                      ),
                      icon: const Icon(Icons.check, size: 18),
                      label: const Text('Approve'),
                      onPressed: () =>
                          Navigator.of(sheetCtx).pop(DecisionAction.approve),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
    if (chosen == null || !context.mounted) return;
    await _handleDecision(context: context, ref: ref, action: chosen);
  }

  Future<void> _handleDecision({
    required BuildContext context,
    required WidgetRef ref,
    required DecisionAction action,
  }) async {
    final dto = await showAppDecisionSheet(
      context: context,
      action: action,
      title: '${action.label} Registration',
      subtitle:
          '${item.fullName} (${item.centreName ?? 'Centre'}). '
          '${action == DecisionAction.reject ? 'A reason is mandatory for rejections.' : 'This applicant will become Active.'}',
    );
    if (dto == null || !context.mounted) return;

    final controller = ref.read(preacherControllerProvider.notifier);
    final result = item.isPreacherOnboarding
        ? await controller.decideOnboarding(item.id, dto)
        : await controller.decideRegistration(item.id, dto);
    if (!context.mounted) return;

    switch (result) {
      case PreacherSuccess():
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              action == DecisionAction.approve
                  ? 'Registration approved.'
                  : 'Registration rejected with reason.',
            ),
          ),
        );
      case PreacherError(:final failure):
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(failure.message)),
        );
    }
  }
}

class _SheetInfoLine extends StatelessWidget {
  const _SheetInfoLine({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Text(
            label,
            style: context.textTheme.bodyMedium?.copyWith(
              color: context.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: context.textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// =============================================================================
// 3. CLEAN PENDING PREACHER REQUESTS
// =============================================================================

class _RequestsSection extends ConsumerWidget {
  const _RequestsSection({required this.state});

  final PreacherState state;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final textTheme = context.textTheme;
    final colorScheme = context.colorScheme;
    final reqs = state.pendingRequests;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 2, bottom: 8),
          child: Text(
            'Pending Requests · ${reqs.length}',
            style: textTheme.labelLarge?.copyWith(
              color: colorScheme.onSurfaceVariant,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        if (reqs.isEmpty)
          const AppEmptyState(
            icon: Icons.pending_actions_outlined,
            title: 'No pending requests',
            message: 'You are all caught up on approvals.',
          )
        else
          Container(
            decoration: BoxDecoration(
              color: colorScheme.surface,
              borderRadius: BorderRadius.circular(AppRadius.card),
              border: Border.all(
                color: colorScheme.outlineVariant,
                width: 0.7,
              ),
            ),
            child: ListView.separated(
              shrinkWrap: true,
              padding: EdgeInsets.zero,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: reqs.length,
              separatorBuilder: (_, _) => Divider(
                height: 1,
                thickness: 0.6,
                indent: 68,
                color: colorScheme.outlineVariant,
              ),
              itemBuilder: (context, index) {
                final req = reqs[index];
                return InkWell(
                  borderRadius: BorderRadius.vertical(
                    top: index == 0
                        ? const Radius.circular(AppRadius.card)
                        : Radius.zero,
                    bottom: index == reqs.length - 1
                        ? const Radius.circular(AppRadius.card)
                        : Radius.zero,
                  ),
                  onTap: state.isMutating
                      ? null
                      : () => _showRequestSheet(context, ref, req),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: colorScheme.primary.withValues(alpha: 0.12),
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            Icons.swap_horiz_rounded,
                            size: 20,
                            color: colorScheme.primary,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                req.requesterName ?? 'Devotee',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: textTheme.titleSmall?.copyWith(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: 1),
                              Text(
                                '${req.readableType} · ${_shortIstDate(req.createdAt)}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: textTheme.bodySmall?.copyWith(
                                  color: colorScheme.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Icon(
                          Icons.chevron_right_rounded,
                          size: 20,
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        const CentreTransferPendingSection(),
        const CounsellorChangePendingSection(),
        if (reqs.isNotEmpty) ...[
          const SizedBox(height: 8),
          Padding(
            padding: const EdgeInsets.only(left: 4),
            child: Text(
              'Tap any request to review and decide.',
              style: textTheme.bodySmall?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        ],
        if (FeatureFlags.preacherResidenceStatusQueue) ...[
          const SizedBox(height: AppSpacing.lg),
          Text(
            'Residence Status Change Requests',
            style: textTheme.titleMedium,
          ),
          const SizedBox(height: AppSpacing.xxs),
          Text(
            'Only the devotee’s current assigned counsellor can approve or '
            'reject. Rejections require a reason.',
            style: textTheme.bodySmall?.copyWith(
              color: colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          if (state.pendingResidenceRequests.isEmpty)
            const AppEmptyState(
              icon: Icons.home_work_outlined,
              title: 'No residence status requests',
              message: 'Pending residence-status changes appear here.',
            )
          else
            ListView.separated(
              shrinkWrap: true,
            padding: EdgeInsets.zero,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: state.pendingResidenceRequests.length,
              separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.xs),
              itemBuilder: (context, index) {
                final item = state.pendingResidenceRequests[index];
                return AppBentoCard(
                  radius: AppRadius.cardSm,
                  padding: const EdgeInsets.all(AppSpacing.md),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: AppSpacing.xs,
                        runSpacing: AppSpacing.xs,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            '${item.previousStatus.label} → ${item.requestedStatus.label}',
                            style: textTheme.titleSmall,
                          ),
                          const AppStatusChip(
                            label: 'Pending',
                            tone: AppStatusTone.warning,
                            icon: Icons.hourglass_top_outlined,
                          ),
                        ],
                      ),
                      if (item.reason != null && item.reason!.isNotEmpty) ...[
                        const SizedBox(height: AppSpacing.xxs),
                        Text(
                          item.reason!,
                          style: textTheme.bodySmall?.copyWith(
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                      const SizedBox(height: AppSpacing.xxs),
                      Text(
                        'Submitted: ${AppDateTimeUtils.formatDateTimeIst(item.createdAt)}',
                        style: textTheme.bodySmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      Wrap(
                        spacing: AppSpacing.xs,
                        runSpacing: AppSpacing.xs,
                        children: [
                          AppPrimaryButton(
                            label: 'Approve',
                            icon: Icons.check,
                            expand: false,
                            onPressed: state.isMutating
                                ? null
                                : () => _decideResidence(
                                      context: context,
                                      ref: ref,
                                      item: item,
                                      action: DecisionAction.approve,
                                    ),
                          ),
                          OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              foregroundColor: colorScheme.error,
                              side: BorderSide(color: colorScheme.error),
                            ),
                            icon: const Icon(Icons.close, size: 20),
                            label: const Text('Reject'),
                            onPressed: state.isMutating
                                ? null
                                : () => _decideResidence(
                                      context: context,
                                      ref: ref,
                                      item: item,
                                      action: DecisionAction.reject,
                                    ),
                          ),
                        ],
                      ),
                    ],
                  ),
                );
              },
            ),
        ],
      ],
    );
  }

  Future<void> _decideResidence({
    required BuildContext context,
    required WidgetRef ref,
    required ResidenceStatusChangeItem item,
    required DecisionAction action,
  }) async {
    final dto = await showAppDecisionSheet(
      context: context,
      action: action,
      title: '${action.label} Residence Change',
      subtitle:
          '${item.previousStatus.label} → ${item.requestedStatus.label}. '
          '${action == DecisionAction.reject ? 'A reason is mandatory.' : 'Confirm this residence status change.'}',
    );
    if (dto == null || !context.mounted) return;
    final res = await ref
        .read(preacherControllerProvider.notifier)
        .decideResidenceStatusRequest(item.id, dto);
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          switch (res) {
            PreacherSuccess() => action == DecisionAction.approve
                ? 'Residence status request approved.'
                : 'Residence status request rejected.',
            PreacherError(:final failure) => failure.message,
          },
        ),
      ),
    );
  }

  Future<void> _showRequestSheet(
    BuildContext context,
    WidgetRef ref,
    PreacherRequestItem req,
  ) async {
    final textTheme = context.textTheme;
    final colorScheme = context.colorScheme;
    final chosen = await showModalBottomSheet<DecisionAction>(
      context: context,
      showDragHandle: true,
      builder: (sheetCtx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.md,
            0,
            AppSpacing.md,
            AppSpacing.md,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                req.requesterName ?? 'Devotee',
                style: textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                req.readableType,
                style: textTheme.bodySmall?.copyWith(
                  color: colorScheme.primary,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              _SheetInfoLine(
                label: 'Submitted',
                value: AppDateTimeUtils.formatDateTimeIst(req.createdAt),
              ),
              const SizedBox(height: AppSpacing.md),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: colorScheme.error,
                        side: BorderSide(color: colorScheme.error),
                        minimumSize: const Size.fromHeight(46),
                      ),
                      icon: const Icon(Icons.close, size: 18),
                      label: const Text('Reject'),
                      onPressed: () =>
                          Navigator.of(sheetCtx).pop(DecisionAction.reject),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  Expanded(
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(
                        minimumSize: const Size.fromHeight(46),
                      ),
                      icon: const Icon(Icons.check, size: 18),
                      label: const Text('Approve'),
                      onPressed: () =>
                          Navigator.of(sheetCtx).pop(DecisionAction.approve),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
    if (chosen == null || !context.mounted) return;
    await _decide(context: context, ref: ref, req: req, action: chosen);
  }

  Future<void> _decide({
    required BuildContext context,
    required WidgetRef ref,
    required PreacherRequestItem req,
    required DecisionAction action,
  }) async {
    final dto = await showAppDecisionSheet(
      context: context,
      action: action,
      title: '${action.label} ${req.readableType}',
      subtitle:
          'Requested by ${req.requesterName ?? 'Devotee'}. '
          '${action == DecisionAction.reject ? 'Provide a mandatory rejection reason.' : 'Confirm approval of this workflow request.'}',
    );
    if (dto == null || !context.mounted) return;

    final result = await ref
        .read(preacherControllerProvider.notifier)
        .decideRequest(req.id, dto);
    if (!context.mounted) return;

    switch (result) {
      case PreacherSuccess():
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              action == DecisionAction.approve
                  ? 'Request approved.'
                  : 'Request rejected with reason.',
            ),
          ),
        );
      case PreacherError(:final failure):
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(failure.message)),
        );
    }
  }
}

void _showDevoteeSadhanaSheet({
  required BuildContext context,
  required WidgetRef ref,
  required MonitoredDevoteeItem item,
}) {
  final future = ref
      .read(preacherControllerProvider.notifier)
      .fetchDevoteeSadhanaHistory(item.id);
  showModalBottomSheet<void>(
    context: context,
    useSafeArea: true,
    isScrollControlled: true,
    builder: (sheetContext) => Padding(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              '${item.fullName} — Sadhana',
              style: sheetContext.textTheme.titleLarge,
            ),
            const SizedBox(height: AppSpacing.xxs),
            Text(
              'Read-only weekly history (SRS 3.2)',
              style: sheetContext.textTheme.bodySmall?.copyWith(
                color: sheetContext.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            FutureBuilder<PreacherResult<List<SadhanaWeek>>>(
              future: future,
              builder: (ctx, snap) {
                if (!snap.hasData) {
                  return const AppSkeletonList(
                    itemCount: 2,
                    itemHeight: 72,
                    semanticLabel: 'Loading devotee Sadhana history',
                  );
                }
                final res = snap.data!;
                if (res is PreacherError<List<SadhanaWeek>>) {
                  return AppErrorState(
                    message: res.failure.message,
                    isOffline: res.failure.isOffline,
                    onRetry: () => Navigator.of(sheetContext).pop(),
                  );
                }
                final weeks = (res as PreacherSuccess<List<SadhanaWeek>>).value;
                if (weeks.isEmpty) {
                  return const AppEmptyState(
                    icon: Icons.self_improvement_outlined,
                    title: 'No Sadhana history yet',
                    message: 'No weekly Sadhana records found for this devotee.',
                  );
                }
                return Column(
                  children: [
                    for (final w in weeks) ...[
                      AppBentoCard(
                        radius: AppRadius.cardSm,
                        padding: const EdgeInsets.all(AppSpacing.sm),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '${AppDateTimeUtils.formatDateShort(w.weekStartDate)} – ${AppDateTimeUtils.formatDateShort(w.weekEndDate)}',
                                    style: ctx.textTheme.titleSmall,
                                  ),
                                  Text(
                                    '${w.entries.length} day(s) • ${w.locked ? 'Locked' : 'Open'}',
                                    style: ctx.textTheme.bodySmall?.copyWith(
                                      color: ctx.colorScheme.onSurfaceVariant,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Text(
                              w.finalWeeklyPercentage != null
                                  ? '${w.finalWeeklyPercentage!.toStringAsFixed(2)}%'
                                  : w.weeklyTotalScore.toStringAsFixed(2),
                              style: ctx.textTheme.titleMedium,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xs),
                    ],
                  ],
                );
              },
            ),
            const SizedBox(height: AppSpacing.md),
            AppSecondaryButton(
              label: 'Close',
              onPressed: () => Navigator.of(sheetContext).pop(),
            ),
          ],
        ),
      ),
    ),
  );
}

void _showDevoteeSevaSheet({
  required BuildContext context,
  required WidgetRef ref,
  required MonitoredDevoteeItem item,
}) {
  final future = ref
      .read(preacherControllerProvider.notifier)
      .fetchDevoteeSevaHistory(item.id);
  showModalBottomSheet<void>(
    context: context,
    useSafeArea: true,
    isScrollControlled: true,
    builder: (sheetContext) => Padding(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              '${item.fullName} — Seva',
              style: sheetContext.textTheme.titleLarge,
            ),
            const SizedBox(height: AppSpacing.xxs),
            Text(
              'Read-only Seva assignments (IM holds verification authority)',
              style: sheetContext.textTheme.bodySmall?.copyWith(
                color: sheetContext.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            FutureBuilder<PreacherResult<List<SevaAssignmentData>>>(
              future: future,
              builder: (ctx, snap) {
                if (!snap.hasData) {
                  return const AppSkeletonList(
                    itemCount: 2,
                    itemHeight: 72,
                    semanticLabel: 'Loading devotee Seva history',
                  );
                }
                final res = snap.data!;
                if (res is PreacherError<List<SevaAssignmentData>>) {
                  return AppErrorState(
                    message: res.failure.message,
                    isOffline: res.failure.isOffline,
                    onRetry: () => Navigator.of(sheetContext).pop(),
                  );
                }
                final items =
                    (res as PreacherSuccess<List<SevaAssignmentData>>).value;
                if (items.isEmpty) {
                  return const AppEmptyState(
                    icon: Icons.volunteer_activism_outlined,
                    title: 'No Seva assignments yet',
                    message: 'No Seva history found for this devotee.',
                  );
                }
                return Column(
                  children: [
                    for (final a in items) ...[
                      AppBentoCard(
                        radius: AppRadius.cardSm,
                        padding: const EdgeInsets.all(AppSpacing.sm),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(a.sevaName, style: ctx.textTheme.titleSmall),
                            const SizedBox(height: 2),
                            Text(
                              AppDateTimeUtils.formatDateShort(a.assignmentDate),
                              style: ctx.textTheme.bodySmall?.copyWith(
                                color: ctx.colorScheme.onSurfaceVariant,
                              ),
                            ),
                            const SizedBox(height: AppSpacing.xxs),
                            AppStatusChip(
                              label: a.status.label,
                              tone: a.status.isRejected
                                  ? AppStatusTone.error
                                  : (a.status.isVerified
                                      ? AppStatusTone.success
                                      : AppStatusTone.info),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xs),
                    ],
                  ],
                );
              },
            ),
            const SizedBox(height: AppSpacing.md),
            AppSecondaryButton(
              label: 'Close',
              onPressed: () => Navigator.of(sheetContext).pop(),
            ),
          ],
        ),
      ),
    ),
  );
}

Future<void> _showPromoteGroupSheet({
  required BuildContext context,
  required WidgetRef ref,
  required MonitoredDevoteeItem item,
}) async {
  final groups = await ref.read(groupsListProvider.future);
  if (!context.mounted) return;
  if (groups.isEmpty) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('No Sadhana groups available.')),
    );
    return;
  }

  String selectedGroupId = groups
      .firstWhere(
        (g) => g.name.toLowerCase() != (item.groupName ?? '').toLowerCase(),
        orElse: () => groups.first,
      )
      .id;
  final reasonController = TextEditingController();

  final submitted = await showModalBottomSheet<GroupPromotionRequestDto>(
    context: context,
    useSafeArea: true,
    isScrollControlled: true,
    builder: (sheetContext) => StatefulBuilder(
      builder: (ctx, setModalState) {
        final bottomInset = MediaQuery.viewInsetsOf(ctx).bottom;
        return Padding(
          padding: EdgeInsets.fromLTRB(
            AppSpacing.md,
            AppSpacing.md,
            AppSpacing.md,
            AppSpacing.md + bottomInset,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('Promote Group', style: ctx.textTheme.titleLarge),
                const SizedBox(height: AppSpacing.xxs),
                Text(
                  '${item.fullName} (current: ${item.groupName ?? '—'}). '
                  'Historical scores remain preserved under previous group rules.',
                  style: ctx.textTheme.bodySmall?.copyWith(
                    color: ctx.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                Wrap(
                  spacing: AppSpacing.xs,
                  runSpacing: AppSpacing.xs,
                  children: [
                    for (final g in groups)
                      ChoiceChip(
                        label: Text(g.name),
                        selected: selectedGroupId == g.id,
                        onSelected: (_) =>
                            setModalState(() => selectedGroupId = g.id),
                      ),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                AppTextField(
                  label: 'Reason (Optional)',
                  controller: reasonController,
                  maxLength: 500,
                  maxLines: 2,
                  hintText: 'Optional note for group promotion',
                ),
                const SizedBox(height: AppSpacing.md),
                AppPrimaryButton(
                  label: 'Confirm Promotion',
                  onPressed: () => Navigator.of(ctx).pop(
                    GroupPromotionRequestDto(
                      targetGroupId: selectedGroupId,
                      reason: reasonController.text.trim(),
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
                AppSecondaryButton(
                  label: 'Cancel',
                  onPressed: () => Navigator.of(ctx).pop(),
                ),
              ],
            ),
          ),
        );
      },
    ),
  );
  reasonController.dispose();
  if (submitted == null || !context.mounted) return;

  final res = await ref
      .read(preacherControllerProvider.notifier)
      .promoteCounselee(item.id, submitted);
  if (!context.mounted) return;
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text(
        switch (res) {
          PreacherSuccess(:final value) =>
            'Promoted ${item.fullName} to ${value.group?.name ?? 'new group'}.',
          PreacherError(:final failure) => failure.message,
        },
      ),
    ),
  );
}
