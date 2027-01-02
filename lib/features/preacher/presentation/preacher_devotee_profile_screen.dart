import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/config/feature_flags.dart';
import '../../../core/constants/app_tokens.dart';
import '../../../core/session/session_models.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/date_time_utils.dart';
import '../../../core/utils/responsive.dart';
import '../../../shared/models/decision_request.dart';
import '../../../shared/widgets/app_sliding_pill_tabs.dart';
import '../../../shared/widgets/widgets.dart';
import '../../groups/data/group_repository.dart';
import '../../groups/domain/group_models.dart';
import '../../morning_program/presentation/preacher_mp_attendance_segment.dart';
import '../../sadhana/presentation/sadhana_analytics_screen.dart';
import '../../seva/domain/seva_models.dart';
import '../data/preacher_dtos.dart';
import '../data/preacher_repository.dart';
import '../domain/devotee_centre_role.dart';
import '../domain/preacher_models.dart';
import 'preacher_controller.dart';

/// Full-screen devotee profile opened from the Preacher Dashboard (replaces the
/// old bottom drag sheet).
///
/// Tabs:
/// 1. **Analytics** — embeds the exact same Sadhana Analytical Dashboard the
///    devotee sees (read-only).
/// 2. **Seva History** — weekly bar chart (`W1`, `W2`, ...), monthly counts,
///    and week-by-week list of Sevas done.
/// 3. **Profile** — devotee info + existing preacher management actions
///    (Promote Group, Update Residence Status, Suspend/Reactivate).
class PreacherDevoteeProfileScreen extends ConsumerStatefulWidget {
  const PreacherDevoteeProfileScreen({
    super.key,
    required this.devotee,
  });

  final MonitoredDevoteeItem devotee;

  @override
  ConsumerState<PreacherDevoteeProfileScreen> createState() =>
      _PreacherDevoteeProfileScreenState();
}

class _PreacherDevoteeProfileScreenState
    extends ConsumerState<PreacherDevoteeProfileScreen> {
  int _tabIndex = 0;

  @override
  Widget build(BuildContext context) {
    final item = widget.devotee;
    final state = ref.watch(preacherControllerProvider);

    return PopScope(
      canPop: _tabIndex == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _tabIndex != 0) {
          setState(() => _tabIndex = 0);
        }
      },
      child: Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(item.fullName),
            Text(
              '${item.uniqueId} • ${item.centreName}',
              style: context.textTheme.bodySmall?.copyWith(
                color: context.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.md,
              AppSpacing.xs,
              AppSpacing.md,
              AppSpacing.xs,
            ),
            child: AppSlidingPillTabs<int>(
              values: const [0, 1, 2, 3],
              selected: _tabIndex,
              labelBuilder: (i) =>
                  const ['Analytics', 'Seva', 'MP', 'Profile'][i],
              onSelected: (i) => setState(() => _tabIndex = i),
            ),
          ),
          Expanded(
            child: IndexedStack(
              index: _tabIndex,
              children: [
                SadhanaAnalyticsScreen(
                  devoteeId: item.id,
                  devoteeName: item.fullName,
                  devoteeGroupName: item.groupName,
                  embedded: true,
                ),
                _DevoteeSevaHistorySegment(devoteeId: item.id),
                PreacherMpAttendanceSegment(devoteeId: item.id),
                _DevoteeManageProfileSegment(
                  item: item,
                  isMutating: state.isMutating,
                ),
              ],
            ),
          ),
        ],
      ),
    ),
    );
  }
}

class _WeekSevaBucket {
  _WeekSevaBucket({required this.weekStart, required this.label});

  final DateTime weekStart;
  final String label;
  final List<SevaAssignmentData> items = [];
}

class _DevoteeSevaHistorySegment extends ConsumerStatefulWidget {
  const _DevoteeSevaHistorySegment({required this.devoteeId});

  final String devoteeId;

  @override
  ConsumerState<_DevoteeSevaHistorySegment> createState() =>
      _DevoteeSevaHistorySegmentState();
}

class _DevoteeSevaHistorySegmentState
    extends ConsumerState<_DevoteeSevaHistorySegment> {
  bool _isLoading = true;
  String? _errorMessage;
  bool _isOffline = false;
  List<SevaAssignmentData> _items = const [];
  int? _selectedWeekIndex;

  @override
  void initState() {
    super.initState();
    Future.microtask(_load);
  }

  Future<void> _load() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
      _isOffline = false;
    });
    final res = await ref
        .read(preacherRepositoryProvider)
        .fetchDevoteeSevaHistory(widget.devoteeId);
    if (!mounted) return;
    switch (res) {
      case PreacherSuccess(:final value):
        final sorted = [...value]
          ..sort((a, b) => b.assignmentDate.compareTo(a.assignmentDate));
        setState(() {
          _items = sorted;
          _isLoading = false;
        });
      case PreacherError(:final failure):
        setState(() {
          _errorMessage = failure.message;
          _isOffline = failure.isOffline;
          _isLoading = false;
        });
    }
  }

  String _monthKey(DateTime dt) {
    const names = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    return '${names[dt.month - 1]} ${dt.year}';
  }

  AppStatusTone _toneForStatus(SevaAssignmentDataStatus status) {
    return switch (status) {
      SevaAssignmentDataStatus.verified ||
      SevaAssignmentDataStatus.lateVerified =>
        AppStatusTone.success,
      SevaAssignmentDataStatus.awaitingVerification ||
      SevaAssignmentDataStatus.lateAwaitingVerification ||
      SevaAssignmentDataStatus.assigned =>
        AppStatusTone.info,
      SevaAssignmentDataStatus.rejected ||
      SevaAssignmentDataStatus.lateRejected ||
      SevaAssignmentDataStatus.notReported =>
        AppStatusTone.warning,
      SevaAssignmentDataStatus.released => AppStatusTone.neutral,
    };
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = context.textTheme;
    final colorScheme = context.colorScheme;
    final accents = context.accentColors;

    if (_isLoading) {
      return const Padding(
        padding: EdgeInsets.all(AppSpacing.md),
        child: AppSkeletonList(itemCount: 4, itemHeight: 72),
      );
    }
    if (_errorMessage != null) {
      return Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: AppErrorState(
          message: _errorMessage!,
          isOffline: _isOffline,
          onRetry: _load,
        ),
      );
    }
    if (_items.isEmpty) {
      return const Padding(
        padding: EdgeInsets.all(AppSpacing.md),
        child: AppEmptyState(
          icon: Icons.volunteer_activism_outlined,
          title: 'No Seva history yet',
          message: 'Completed and assigned Sevas will appear here grouped by week.',
        ),
      );
    }

    // Group by week (Monday start) ascending for bar chart labels W1, W2, ...
    final byWeek = <DateTime, List<SevaAssignmentData>>{};
    final byMonth = <String, int>{};
    for (final s in _items) {
      final weekStart = AppDateTimeUtils.weekStartMonday(s.assignmentDate);
      byWeek.putIfAbsent(weekStart, () => []).add(s);
      final mk = _monthKey(s.assignmentDate);
      byMonth.update(mk, (v) => v + 1, ifAbsent: () => 1);
    }

    final sortedWeekKeys = byWeek.keys.toList()..sort();
    final buckets = <_WeekSevaBucket>[];
    for (var i = 0; i < sortedWeekKeys.length; i++) {
      final wk = sortedWeekKeys[i];
      final bucket = _WeekSevaBucket(weekStart: wk, label: 'W${i + 1}');
      bucket.items.addAll(byWeek[wk]!);
      buckets.add(bucket);
    }

    final maxCount = buckets.map((b) => b.items.length).reduce(math.max);
    final selectedIdx = _selectedWeekIndex != null &&
            _selectedWeekIndex! < buckets.length
        ? _selectedWeekIndex!
        : buckets.length - 1;
    final selectedBucket = buckets[selectedIdx];

    return RefreshIndicator(
      onRefresh: _load,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
        child: ResponsiveConstrainedBox(
          maxWidth: AppBreakpoints.readableContentMaxWidth,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Monthly summary count pills
              Text('Monthly Seva Counts', style: textTheme.titleMedium),
              const SizedBox(height: AppSpacing.xs),
              Wrap(
                spacing: AppSpacing.xs,
                runSpacing: AppSpacing.xs,
                children: byMonth.entries.map((entry) {
                  return AppBadge(
                    label: '${entry.key}: ${entry.value} Sevas',
                    accent: accents.blue,
                  );
                }).toList(),
              ),
              const SizedBox(height: AppSpacing.md),

              // Weekly Bar Chart (W1, W2, W3...)
              AppBentoCard(
                radius: AppRadius.cardLg,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Weekly Seva Bar Chart', style: textTheme.titleMedium),
                    Text(
                      'Tap any bar to inspect the Sevas done that week.',
                      style: textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    SizedBox(
                      height: 150,
                      child: SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: List.generate(buckets.length, (i) {
                            final b = buckets[i];
                            final selected = i == selectedIdx;
                            final factor = (b.items.length / math.max(1, maxCount))
                                .clamp(0.15, 1.0);
                            return Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 6),
                              child: InkWell(
                                borderRadius: BorderRadius.circular(8),
                                onTap: () =>
                                    setState(() => _selectedWeekIndex = i),
                                child: SizedBox(
                                  width: 40,
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.end,
                                    children: [
                                      Text(
                                        '${b.items.length}',
                                        style: textTheme.labelSmall?.copyWith(
                                          fontWeight: selected
                                              ? FontWeight.w700
                                              : FontWeight.w500,
                                          color: selected
                                              ? accents.green.foreground
                                              : colorScheme.onSurfaceVariant,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Expanded(
                                        child: Align(
                                          alignment: Alignment.bottomCenter,
                                          child: FractionallySizedBox(
                                            heightFactor: factor,
                                            child: Container(
                                              width: 28,
                                              decoration: BoxDecoration(
                                                color: selected
                                                    ? accents.green.foreground
                                                    : accents.blue.foreground
                                                        .withValues(alpha: 0.45),
                                                borderRadius:
                                                    const BorderRadius.vertical(
                                                  top: Radius.circular(6),
                                                ),
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                      const SizedBox(height: 6),
                                      Text(
                                        b.label,
                                        style: textTheme.labelSmall?.copyWith(
                                          fontWeight: selected
                                              ? FontWeight.w700
                                              : FontWeight.w500,
                                          color: selected
                                              ? colorScheme.onSurface
                                              : colorScheme.onSurfaceVariant,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            );
                          }),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.md),

              // Selected week Seva list
              Text(
                '${selectedBucket.label} • ${AppDateTimeUtils.formatWeekRange(selectedBucket.weekStart)}',
                style: textTheme.titleMedium,
              ),
              const SizedBox(height: AppSpacing.xs),
              AppBentoCard(
                padding: EdgeInsets.zero,
                child: Column(
                  children: List.generate(selectedBucket.items.length, (idx) {
                    final s = selectedBucket.items[idx];
                    return Column(
                      children: [
                        if (idx > 0)
                          Divider(
                            height: 1,
                            color: colorScheme.outlineVariant,
                          ),
                        ListTile(
                          title: Text(s.sevaName, style: textTheme.bodyMedium),
                          subtitle: Text(
                            AppDateTimeUtils.formatDayAndShortDate(
                              s.assignmentDate,
                            ),
                            style: textTheme.bodySmall?.copyWith(
                              color: colorScheme.onSurfaceVariant,
                            ),
                          ),
                          trailing: AppStatusChip(
                            label: s.status.label,
                            tone: _toneForStatus(s.status),
                          ),
                        ),
                      ],
                    );
                  }),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}


class _DevoteeManageProfileSegment extends ConsumerWidget {
  const _DevoteeManageProfileSegment({
    required this.item,
    required this.isMutating,
  });

  final MonitoredDevoteeItem item;
  final bool isMutating;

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

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final textTheme = context.textTheme;
    final colorScheme = context.colorScheme;
    final rolesMap = ref.watch(devoteeCentreRolesProvider);
    final assignedRole = rolesMap[item.id] ?? rolesMap[item.uniqueId];
    final roleSummary = assignedRole?.shortLabel ?? 'Devotee';

    final initialsWidget = Text(
      _initials(item.fullName),
      style: textTheme.headlineSmall?.copyWith(
        color: colorScheme.primary,
        fontWeight: FontWeight.w700,
      ),
    );

    final statusColor = item.isSuspended
        ? colorScheme.error
        : context.semanticColors.success;

    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
      child: ResponsiveConstrainedBox(
        maxWidth: AppBreakpoints.readableContentMaxWidth,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Clean professional identity header (no capsule clutter)
            Container(
              padding: const EdgeInsets.all(AppSpacing.md),
              decoration: BoxDecoration(
                color: colorScheme.surface,
                borderRadius: BorderRadius.circular(AppRadius.card),
                border: Border.all(
                  color: colorScheme.outlineVariant,
                  width: 0.7,
                ),
              ),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 32,
                    backgroundColor:
                        colorScheme.primary.withValues(alpha: 0.14),
                    child: item.profilePhotoUrl != null &&
                            item.profilePhotoUrl!.trim().isNotEmpty
                        ? ClipOval(
                            child: Image.network(
                              item.profilePhotoUrl!,
                              width: 64,
                              height: 64,
                              fit: BoxFit.cover,
                              errorBuilder: (_, _, _) => initialsWidget,
                            ),
                          )
                        : initialsWidget,
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item.fullName,
                          style: textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${item.uniqueId} · ${item.centreName}',
                          style: textTheme.bodySmall?.copyWith(
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            Container(
                              width: 7,
                              height: 7,
                              decoration: BoxDecoration(
                                color: statusColor,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                '${item.isSuspended ? 'Suspended' : 'Active'} · $roleSummary',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: textTheme.bodySmall?.copyWith(
                                  color: statusColor,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.md),

            // Structured devotee details card
            Padding(
              padding: const EdgeInsets.only(left: 4, bottom: 6),
              child: Text(
                'Devotee Details',
                style: textTheme.labelLarge?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            Container(
              decoration: BoxDecoration(
                color: colorScheme.surface,
                borderRadius: BorderRadius.circular(AppRadius.card),
                border: Border.all(
                  color: colorScheme.outlineVariant,
                  width: 0.7,
                ),
              ),
              child: Column(
                children: [
                  _DetailRow(
                    icon: Icons.badge_outlined,
                    label: 'Member ID',
                    value: item.uniqueId,
                  ),
                  _rowDivider(colorScheme),
                  _DetailRow(
                    icon: Icons.phone_outlined,
                    label: 'Mobile',
                    value: item.mobileNumber ?? 'Not available',
                  ),
                  _rowDivider(colorScheme),
                  _DetailRow(
                    icon: Icons.mail_outline_rounded,
                    label: 'Email',
                    value: item.email ?? 'Not available',
                  ),
                  _rowDivider(colorScheme),
                  _DetailRow(
                    icon: Icons.temple_hindu_outlined,
                    label: 'Centre',
                    value: item.centreName,
                  ),
                  _rowDivider(colorScheme),
                  _DetailRow(
                    icon: Icons.groups_outlined,
                    label: 'Sadhana Group',
                    value: item.groupName ?? 'Unassigned',
                  ),
                  _rowDivider(colorScheme),
                  _DetailRow(
                    icon: Icons.people_outline_rounded,
                    label: 'Relationship',
                    value: item.relationship.label,
                  ),
                  _rowDivider(colorScheme),
                  _DetailRow(
                    icon: Icons.home_outlined,
                    label: 'Residence',
                    value: item.residenceStatus.label,
                  ),
                  _rowDivider(colorScheme),
                  _DetailRow(
                    icon: Icons.verified_user_outlined,
                    label: 'Account Status',
                    value: item.accountStatus.label,
                    valueColor: statusColor,
                  ),
                  _rowDivider(colorScheme),
                  _DetailRow(
                    icon: Icons.assignment_ind_outlined,
                    label: 'Appointed Role',
                    value: assignedRole?.shortLabel ?? 'None',
                  ),
                  if (item.counsellorName != null) ...[
                    _rowDivider(colorScheme),
                    _DetailRow(
                      icon: Icons.supervisor_account_outlined,
                      label: 'Counsellor',
                      value: item.counsellorName!,
                    ),
                  ],
                  if (item.joinedAt != null) ...[
                    _rowDivider(colorScheme),
                    _DetailRow(
                      icon: Icons.calendar_today_outlined,
                      label: 'Joined',
                      value: AppDateTimeUtils.formatDateFriendly(item.joinedAt!),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.md),

            // Clean grouped Preacher Controls card
            Padding(
              padding: const EdgeInsets.only(left: 4, bottom: 6),
              child: Text(
                'Preacher Controls',
                style: textTheme.labelLarge?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            Container(
              decoration: BoxDecoration(
                color: colorScheme.surface,
                borderRadius: BorderRadius.circular(AppRadius.card),
                border: Border.all(
                  color: colorScheme.outlineVariant,
                  width: 0.7,
                ),
              ),
              child: Column(
                children: [
                  if (FeatureFlags.preacherGroupPromotion &&
                      item.isCounselee) ...[
                    _ControlRow(
                      icon: Icons.upgrade_outlined,
                      label: 'Promote Group',
                      subtitle: item.groupName ?? 'Select target group',
                      onTap: isMutating
                          ? null
                          : () => _showPromoteGroupDialog(context, ref, item),
                    ),
                    _rowDivider(colorScheme),
                  ],
                  _ControlRow(
                    icon: Icons.home_work_outlined,
                    label: 'Update Residence Status',
                    subtitle: item.residenceStatus.label,
                    onTap: isMutating
                        ? null
                        : () => _showResidenceStatusDialog(context, ref, item),
                  ),
                  _rowDivider(colorScheme),
                  _ControlRow(
                    icon: Icons.assignment_ind_outlined,
                    label: 'Role Appointment',
                    subtitle: assignedRole == null
                        ? 'Assign one role: IM, OC, MP Incharge or Kitchen'
                        : assignedRole.label,
                    onTap: isMutating
                        ? null
                        : () => _showRoleAppointmentSheet(
                              context,
                              ref,
                              item,
                              assignedRole,
                            ),
                  ),
                  _rowDivider(colorScheme),
                  if (item.isSuspended)
                    _ControlRow(
                      icon: Icons.check_circle_outline,
                      label: 'Reactivate Account',
                      subtitle: 'Restore active app access',
                      tint: context.semanticColors.success,
                      onTap: isMutating
                          ? null
                          : () async {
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
                                      PreacherError(:final failure) =>
                                        failure.message,
                                    },
                                  ),
                                ),
                              );
                            },
                    )
                  else
                    _ControlRow(
                      icon: Icons.block_outlined,
                      label: 'Suspend Account',
                      subtitle: 'Requires a mandatory reason',
                      tint: colorScheme.error,
                      onTap: isMutating
                          ? null
                          : () async {
                              final dto = await showAppDecisionSheet(
                                context: context,
                                action: DecisionAction.reject,
                                title: 'Suspend Account',
                                subtitle:
                                    'Suspending ${item.fullName} (${item.uniqueId}) blocks access until reactivated. A reason is mandatory.',
                                confirmLabel: 'Confirm Suspend',
                              );
                              if (dto == null || !context.mounted) return;
                              final res = await ref
                                  .read(preacherControllerProvider.notifier)
                                  .suspendDevotee(
                                    item.id,
                                    SuspendDevoteeRequestDto(
                                      reason: dto.reason?.trim() ?? '',
                                    ),
                                  );
                              if (!context.mounted) return;
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    switch (res) {
                                      PreacherSuccess() =>
                                        '${item.fullName} suspended.',
                                      PreacherError(:final failure) =>
                                        failure.message,
                                    },
                                  ),
                                ),
                              );
                            },
                    ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.xl),
          ],
        ),
      ),
    );
  }

  Widget _rowDivider(ColorScheme colorScheme) => Divider(
        height: 1,
        thickness: 0.6,
        color: colorScheme.outlineVariant,
      );

  Future<void> _showRoleAppointmentSheet(
    BuildContext context,
    WidgetRef ref,
    MonitoredDevoteeItem item,
    DevoteeCentreRole? initialRole,
  ) async {
    final result = await showModalBottomSheet<_RolePickerResult>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _RoleAppointmentSheet(
        devoteeName: item.fullName,
        initialRole: initialRole,
      ),
    );
    if (result == null || !context.mounted) return;
    ref.read(devoteeCentreRolesProvider.notifier).setRole(
          item.id,
          result.role,
          uniqueId: item.uniqueId,
        );
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          result.role == null
              ? 'Removed appointed role for ${item.fullName}.'
              : 'Assigned ${result.role!.shortLabel} to ${item.fullName}.',
        ),
      ),
    );
  }

  Future<void> _showPromoteGroupDialog(
    BuildContext context,
    WidgetRef ref,
    MonitoredDevoteeItem item,
  ) async {
    final groupsRes = await ref.read(groupRepositoryProvider).fetchGroups();
    if (!context.mounted) return;
    final groups = switch (groupsRes) {
      GroupSuccess(:final value) => value,
      GroupError() => const <GroupSummary>[],
    };
    if (groups.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not load groups.')),
      );
      return;
    }
    var selectedGroupId = groups.first.id;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text('Promote ${item.fullName}'),
          content: DropdownButtonFormField<String>(
            initialValue: selectedGroupId,
            items: groups
                .map((g) => DropdownMenuItem(value: g.id, child: Text(g.name)))
                .toList(),
            onChanged: (v) {
              if (v != null) setDialogState(() => selectedGroupId = v);
            },
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('Promote'),
            ),
          ],
        ),
      ),
    );
    if (confirmed != true || !context.mounted) return;
    final res = await ref
        .read(preacherControllerProvider.notifier)
        .promoteCounselee(
          item.id,
          GroupPromotionRequestDto(targetGroupId: selectedGroupId),
        );
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          switch (res) {
            PreacherSuccess() => '${item.fullName} promoted.',
            PreacherError(:final failure) => failure.message,
          },
        ),
      ),
    );
  }

  Future<void> _showResidenceStatusDialog(
    BuildContext context,
    WidgetRef ref,
    MonitoredDevoteeItem item,
  ) async {
    var selected = item.residenceStatus;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Update Residence Status'),
          content: DropdownButtonFormField<ResidenceStatus>(
            initialValue: selected,
            items: ResidenceStatus.values
                .map((s) => DropdownMenuItem(value: s, child: Text(s.label)))
                .toList(),
            onChanged: (v) {
              if (v != null) setDialogState(() => selected = v);
            },
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('Update'),
            ),
          ],
        ),
      ),
    );
    if (confirmed != true || !context.mounted) return;
    final res = await ref
        .read(preacherControllerProvider.notifier)
        .updateResidenceStatus(
          item.id,
          DirectResidenceStatusRequestDto(residenceStatus: selected),
        );
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          switch (res) {
            PreacherSuccess() => 'Residence status updated.',
            PreacherError(:final failure) => failure.message,
          },
        ),
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({
    required this.icon,
    required this.label,
    required this.value,
    this.valueColor,
  });

  final IconData icon;
  final String label;
  final String value;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        children: [
          Icon(icon, size: 18, color: colorScheme.onSurfaceVariant),
          const SizedBox(width: 12),
          Text(
            label,
            style: context.textTheme.bodyMedium?.copyWith(
              color: colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.end,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: context.textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w600,
                color: valueColor ?? colorScheme.onSurface,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ControlRow extends StatelessWidget {
  const _ControlRow({
    required this.icon,
    required this.label,
    this.subtitle,
    this.tint,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final String? subtitle;
  final Color? tint;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final fg = tint ?? colorScheme.onSurface;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        child: Row(
          children: [
            Icon(icon, size: 20, color: fg),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: context.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                      color: fg,
                    ),
                  ),
                  if (subtitle != null && subtitle!.isNotEmpty) ...[
                    const SizedBox(height: 1),
                    Text(
                      subtitle!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: context.textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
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
}

class _RolePickerResult {
  const _RolePickerResult(this.role);

  final DevoteeCentreRole? role;
}

class _RoleAppointmentSheet extends StatefulWidget {
  const _RoleAppointmentSheet({
    required this.devoteeName,
    required this.initialRole,
  });

  final String devoteeName;
  final DevoteeCentreRole? initialRole;

  @override
  State<_RoleAppointmentSheet> createState() => _RoleAppointmentSheetState();
}

class _RoleAppointmentSheetState extends State<_RoleAppointmentSheet> {
  DevoteeCentreRole? _selected;

  @override
  void initState() {
    super.initState();
    _selected = widget.initialRole;
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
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
            Text(
              'Role Appointment',
              style: textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 2),
            Text(
              'Only one designation can be active at a time for ${widget.devoteeName}.',
              style: textTheme.bodySmall?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            RadioGroup<DevoteeCentreRole?>(
              groupValue: _selected,
              onChanged: (val) => setState(() => _selected = val),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  RadioListTile<DevoteeCentreRole?>(
                    contentPadding: const EdgeInsets.symmetric(horizontal: 6),
                    value: null,
                    title: Text(
                      'None (Regular Devotee)',
                      style: textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    subtitle: Text(
                      'No active centre designation.',
                      style: textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                  Divider(
                    height: 1,
                    thickness: 0.5,
                    color: colorScheme.outlineVariant,
                  ),
                  for (final role in DevoteeCentreRole.values) ...[
                    RadioListTile<DevoteeCentreRole?>(
                      contentPadding: const EdgeInsets.symmetric(horizontal: 6),
                      value: role,
                      title: Row(
                        children: [
                          Flexible(
                            child: Text(
                              role.label,
                              style: textTheme.bodyMedium?.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          if (!role.isLive) ...[
                            const SizedBox(width: 6),
                            Text(
                              'Soon',
                              style: textTheme.labelSmall?.copyWith(
                                color: colorScheme.primary,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ],
                      ),
                      subtitle: Text(
                        role.description,
                        style: textTheme.bodySmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                    if (role != DevoteeCentreRole.values.last)
                      Divider(
                        height: 1,
                        thickness: 0.5,
                        color: colorScheme.outlineVariant,
                      ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            AppPrimaryButton(
              label: 'Save Role',
              icon: Icons.check_rounded,
              onPressed: () =>
                  Navigator.of(context).pop(_RolePickerResult(_selected)),
            ),
          ],
        ),
      ),
    );
  }
}
