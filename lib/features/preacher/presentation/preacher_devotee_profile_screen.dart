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
import '../../../shared/widgets/widgets.dart';
import '../../groups/data/group_repository.dart';
import '../../groups/domain/group_models.dart';
import '../../sadhana/presentation/sadhana_analytics_screen.dart';
import '../../seva/domain/seva_models.dart';
import '../data/preacher_dtos.dart';
import '../data/preacher_repository.dart';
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

    return Scaffold(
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
            child: SegmentedButton<int>(
              segments: const [
                ButtonSegment(
                  value: 0,
                  icon: Icon(Icons.insights_outlined, size: 18),
                  label: Text('Analytics'),
                ),
                ButtonSegment(
                  value: 1,
                  icon: Icon(Icons.volunteer_activism_outlined, size: 18),
                  label: Text('Seva'),
                ),
                ButtonSegment(
                  value: 2,
                  icon: Icon(Icons.person_outline, size: 18),
                  label: Text('Profile'),
                ),
              ],
              selected: {_tabIndex},
              onSelectionChanged: (s) => setState(() => _tabIndex = s.first),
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
                _DevoteeManageProfileSegment(
                  item: item,
                  isMutating: state.isMutating,
                ),
              ],
            ),
          ),
        ],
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

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final textTheme = context.textTheme;
    final colorScheme = context.colorScheme;
    final groupAccent = item.groupName != null
        ? context.accentColors.forGroup(item.groupName!)
        : null;

    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
      child: ResponsiveConstrainedBox(
        maxWidth: AppBreakpoints.readableContentMaxWidth,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AppBentoCard(
              radius: AppRadius.cardLg,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(item.fullName, style: textTheme.headlineSmall),
                  const SizedBox(height: 2),
                  Text(
                    '${item.uniqueId} • ${item.centreName}',
                    style: textTheme.bodySmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Wrap(
                    spacing: AppSpacing.xs,
                    runSpacing: AppSpacing.xs,
                    children: [
                      if (item.groupName != null && groupAccent != null)
                        AppBadge(label: item.groupName!, accent: groupAccent),
                      if (item.isCounselee)
                        const AppStatusChip(
                          label: 'Counselee',
                          tone: AppStatusTone.info,
                          icon: Icons.supervisor_account_outlined,
                        ),
                      if (item.isCentreResident)
                        const AppStatusChip(
                          label: 'Centre Resident',
                          tone: AppStatusTone.success,
                          icon: Icons.home_outlined,
                        ),
                      AppStatusChip(
                        label: item.residenceStatus.label,
                        tone: item.residenceStatus ==
                                ResidenceStatus.temporarilyInactive
                            ? AppStatusTone.warning
                            : AppStatusTone.neutral,
                      ),
                      if (item.isSuspended)
                        const AppStatusChip(
                          label: 'Suspended',
                          tone: AppStatusTone.error,
                          icon: Icons.block_outlined,
                        ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            Text('Preacher Controls', style: textTheme.titleMedium),
            const SizedBox(height: AppSpacing.xs),
            if (FeatureFlags.preacherGroupPromotion && item.isCounselee) ...[
              AppSecondaryButton(
                label: 'Promote Group',
                icon: Icons.upgrade_outlined,
                onPressed: isMutating
                    ? null
                    : () => _showPromoteGroupDialog(context, ref, item),
              ),
              const SizedBox(height: AppSpacing.xs),
            ],
            AppSecondaryButton(
              label: 'Update Residence Status',
              icon: Icons.home_work_outlined,
              onPressed: isMutating
                  ? null
                  : () => _showResidenceStatusDialog(context, ref, item),
            ),
            const SizedBox(height: AppSpacing.xs),
            if (item.isSuspended)
              AppPrimaryButton(
                label: 'Reactivate Account',
                icon: Icons.check_circle_outline,
                onPressed: isMutating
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
                  foregroundColor: colorScheme.error,
                  side: BorderSide(color: colorScheme.error),
                  minimumSize: const Size.fromHeight(48),
                ),
                icon: const Icon(Icons.block_outlined),
                label: const Text('Suspend Account'),
                onPressed: isMutating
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
                                PreacherError(:final failure) => failure.message,
                              },
                            ),
                          ),
                        );
                      },
              ),
          ],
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
