import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/constants/app_tokens.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/date_time_utils.dart';
import '../../../core/utils/server_clock.dart';
import '../../../shared/widgets/app_sliding_pill_tabs.dart';
import '../../../shared/widgets/widgets.dart';
import '../data/mp_repository.dart';
import '../domain/mp_models.dart';

/// MP Incharge Dashboard:
/// 1. Attendance (date-wise marking, Combined/Group-wise toggle, filter chips,
///    daily completion summary bar, Mark all Present, Quick Cascade, optional
///    reasons, locked ON_BREAK rows, Tuesday 00:00:00 IST lock)
/// 2. Insights (attendance %, consecutive-absence alerts, reason breakdown)
/// 3. Handover (temporary delegation request / Take Back Seva / history)
class MpInchargeScreen extends ConsumerStatefulWidget {
  const MpInchargeScreen({super.key});

  @override
  ConsumerState<MpInchargeScreen> createState() => _MpInchargeScreenState();
}

class _MpInchargeScreenState extends ConsumerState<MpInchargeScreen> {
  int _tabIndex = 0;
  late DateTime _selectedDate;
  bool _groupWise = false;
  MpAttendanceFilter _filter = MpAttendanceFilter.all;

  MpAttendanceSheet? _sheet;
  MpInsights? _insights;
  MpCurrentAppointments? _appointments;
  List<MpHandover> _handovers = const [];
  String? _error;
  bool _loading = true;
  bool _saving = false;

  DateTime _todayIst() {
    final w = AppDateTimeUtils.toIstWallClock(
      ref.read(serverClockProvider).nowUtc(),
    );
    return DateTime(w.year, w.month, w.day);
  }

  @override
  void initState() {
    super.initState();
    _selectedDate = _todayIst();
    _loadAll();
  }

  Future<void> _loadAll() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final repo = ref.read(morningProgramRepositoryProvider);
    final end = _selectedDate;
    final start = DateTime(end.year, end.month, end.day - 6);

    final sheetRes = await repo.fetchAttendanceSheet(date: _selectedDate);
    final insightsRes =
        await repo.fetchInsights(startDate: start, endDate: end);
    final apptRes = await repo.fetchCurrentAppointments();
    final handoverRes = await repo.fetchHandovers();

    if (!mounted) return;
    if (sheetRes is MpError<MpAttendanceSheet>) {
      setState(() {
        _error = sheetRes.failure.message;
        _loading = false;
      });
      return;
    }

    setState(() {
      _sheet = (sheetRes as MpSuccess<MpAttendanceSheet>).data;
      if (insightsRes is MpSuccess<MpInsights>) _insights = insightsRes.data;
      if (apptRes is MpSuccess<MpCurrentAppointments>) {
        _appointments = apptRes.data;
      }
      if (handoverRes is MpSuccess<List<MpHandover>>) {
        _handovers = handoverRes.data;
      }
      _loading = false;
    });
  }

  Future<void> _changeDate(int deltaDays) async {
    final today = _todayIst();
    final next = DateTime(
      _selectedDate.year,
      _selectedDate.month,
      _selectedDate.day + deltaDays,
    );
    if (isMpFutureDate(next, today)) {
      _showSnack('Future dates cannot be marked.');
      return;
    }
    setState(() => _selectedDate = next);
    await _loadAll();
  }

  Future<void> _saveEntries(List<MpBulkEntryInput> entries) async {
    if (entries.isEmpty) return;
    setState(() => _saving = true);
    final res = await ref.read(morningProgramRepositoryProvider).saveAttendanceBulk(
          date: _selectedDate,
          entries: entries,
        );
    if (!mounted) return;
    setState(() => _saving = false);
    switch (res) {
      case MpSuccess<MpAttendanceSheet>(:final data, :final notifications):
        setState(() => _sheet = data);
        if (notifications.isNotEmpty) {
          _showSnack(
            'Saved. ${notifications.length} combined notification'
            '${notifications.length == 1 ? '' : 's'} queued.',
          );
        } else {
          _showSnack('Attendance updated.');
        }
      case MpError<MpAttendanceSheet>(:final failure):
        _showSnack(failure.message);
    }
  }

  Future<void> _markAllPresent() async {
    final sheet = _sheet;
    if (sheet == null || sheet.isLocked) return;
    final inputs = <MpBulkEntryInput>[];
    for (final row in sheet.rows) {
      if (row.onBreakSnapshot) continue;
      for (final act in sheet.activities) {
        inputs.add(
          MpBulkEntryInput(
            devoteeId: row.devoteeId,
            activityId: act.id,
            status: MpAttendanceStatus.present,
          ),
        );
      }
    }
    await _saveEntries(inputs);
  }

  Future<void> _openEntrySheet(
    MpDevoteeDayRow row,
    MpActivityEntry entry,
  ) async {
    if (_sheet?.isLocked == true || row.onBreakSnapshot) return;
    final result = await showModalBottomSheet<_EntryPickerResult>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _EntryStatusPickerSheet(
        devoteeName: row.devoteeName,
        activityName: entry.activityName,
        initialStatus: entry.status == MpAttendanceStatus.unmarked
            ? MpAttendanceStatus.present
            : entry.status,
        initialReason: entry.reason,
        initialNote: entry.customNote,
      ),
    );
    if (result == null || !mounted) return;

    if (result.applyToAll) {
      final inputs = row.entries
          .map(
            (e) => MpBulkEntryInput(
              devoteeId: row.devoteeId,
              activityId: e.activityId,
              status: result.status,
              reason: result.reason,
              customNote: result.note,
            ),
          )
          .toList(growable: false);
      await _saveEntries(inputs);
    } else {
      await _saveEntries([
        MpBulkEntryInput(
          devoteeId: row.devoteeId,
          activityId: entry.activityId,
          status: result.status,
          reason: result.reason,
          customNote: result.note,
        ),
      ]);
    }
  }

  void _showSnack(String msg) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(msg)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Morning Program'),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            onPressed: _loadAll,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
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
              values: const [0, 1, 2],
              selected: _tabIndex,
              labelBuilder: (i) =>
                  const ['Attendance', 'Insights', 'Handover'][i],
              onSelected: (i) => setState(() => _tabIndex = i),
            ),
          ),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _error != null
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(AppSpacing.lg),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(_error!, textAlign: TextAlign.center),
                              const SizedBox(height: AppSpacing.md),
                              AppPrimaryButton(
                                label: 'Retry',
                                icon: Icons.refresh_rounded,
                                onPressed: _loadAll,
                              ),
                            ],
                          ),
                        ),
                      )
                    : IndexedStack(
                        index: _tabIndex,
                        children: [
                          _buildAttendanceTab(context),
                          _buildInsightsTab(context),
                          _buildHandoverTab(context),
                        ],
                      ),
          ),
        ],
      ),
    );
  }

  Widget _buildAttendanceTab(BuildContext context) {
    final sheet = _sheet;
    if (sheet == null) return const SizedBox.shrink();
    final today = _todayIst();
    final isToday = _selectedDate.year == today.year &&
        _selectedDate.month == today.month &&
        _selectedDate.day == today.day;

    final filteredRows = sheet.rows
        .where((r) => r.matchesFilter(_filter))
        .toList(growable: false);

    return ListView(
      padding: const EdgeInsets.all(AppSpacing.md),
      children: [
        // Date bar
        AppBentoCard(
          radius: AppRadius.card,
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.sm,
            vertical: AppSpacing.xs,
          ),
          child: Row(
            children: [
              IconButton(
                onPressed: () => _changeDate(-1),
                icon: const Icon(Icons.chevron_left_rounded),
              ),
              Expanded(
                child: Column(
                  children: [
                    Text(
                      AppDateTimeUtils.formatDateForApi(_selectedDate),
                      style: context.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      sheet.isLocked
                          ? 'Locked (Read-only)'
                          : isToday
                              ? 'Today • Locks Tue 12:00 AM IST'
                              : 'Editable until Tue 12:00 AM IST',
                      style: context.textTheme.labelSmall?.copyWith(
                        color: sheet.isLocked
                            ? context.colorScheme.error
                            : context.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                onPressed: isToday ? null : () => _changeDate(1),
                icon: const Icon(Icons.chevron_right_rounded),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.sm),

        // Daily completion summary bar
        _SummaryBar(summary: sheet.summary),
        const SizedBox(height: AppSpacing.sm),

        // Actions row: Mark all Present + Combined / Group-wise toggle
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.xs,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            FilledButton.tonalIcon(
              onPressed: (sheet.isLocked || _saving) ? null : _markAllPresent,
              icon: const Icon(Icons.done_all_rounded, size: 18),
              label: const Text('Mark All Present'),
            ),
            ChoiceChip(
              label: const Text('Combined'),
              selected: !_groupWise,
              onSelected: (_) => setState(() => _groupWise = false),
            ),
            ChoiceChip(
              label: const Text('Group-wise'),
              selected: _groupWise,
              onSelected: (_) => setState(() => _groupWise = true),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),

        // Filter chips
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final f in MpAttendanceFilter.values) ...[
                FilterChip(
                  label: Text(f.label),
                  selected: _filter == f,
                  onSelected: (_) => setState(() => _filter = f),
                ),
                const SizedBox(width: 6),
              ],
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),

        if (filteredRows.isEmpty)
          AppBentoCard(
            radius: AppRadius.card,
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Text(
              'No devotees match the "${_filter.label}" filter.',
              textAlign: TextAlign.center,
              style: context.textTheme.bodyMedium?.copyWith(
                color: context.colorScheme.onSurfaceVariant,
              ),
            ),
          )
        else if (!_groupWise)
          ...filteredRows.map((row) => _ResidentAttendanceCard(
                row: row,
                locked: sheet.isLocked || _saving,
                onTapEntry: (entry) => _openEntrySheet(row, entry),
              ))
        else
          ..._buildGroupedRows(filteredRows, sheet.isLocked || _saving),
      ],
    );
  }

  List<Widget> _buildGroupedRows(List<MpDevoteeDayRow> rows, bool locked) {
    final grouped = <String, List<MpDevoteeDayRow>>{};
    for (final r in rows) {
      grouped.putIfAbsent(r.groupName, () => []).add(r);
    }
    final widgets = <Widget>[];
    for (final entry in grouped.entries) {
      widgets.add(
        Padding(
          padding: const EdgeInsets.only(top: AppSpacing.sm, bottom: 6),
          child: Text(
            '${entry.key} (${entry.value.length})',
            style: context.textTheme.labelLarge?.copyWith(
              fontWeight: FontWeight.w700,
              color: context.colorScheme.primary,
            ),
          ),
        ),
      );
      widgets.addAll(
        entry.value.map(
          (row) => _ResidentAttendanceCard(
            row: row,
            locked: locked,
            onTapEntry: (e) => _openEntrySheet(row, e),
          ),
        ),
      );
    }
    return widgets;
  }

  Widget _buildInsightsTab(BuildContext context) {
    final insights = _insights;
    if (insights == null) {
      return const Center(child: Text('No insights yet.'));
    }
    return ListView(
      padding: const EdgeInsets.all(AppSpacing.md),
      children: [
        AppBentoCard(
          radius: AppRadius.card,
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '7-Day Attendance',
                      style: context.textTheme.labelLarge?.copyWith(
                        color: context.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${insights.overallAttendancePercentage}%',
                      style: context.textTheme.headlineMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      'On Break days excluded from denominator',
                      style: context.textTheme.bodySmall?.copyWith(
                        color: context.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.insights_rounded,
                size: 40,
                color: context.colorScheme.primary,
              ),
            ],
          ),
        ),
        if (insights.consecutiveAbsenceAlerts.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.md),
          Text(
            'Consecutive Absence Alerts',
            style: context.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          for (final alert in insights.consecutiveAbsenceAlerts)
            AppBentoCard(
              radius: AppRadius.cardSm,
              padding: const EdgeInsets.all(AppSpacing.sm),
              child: ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(
                  Icons.warning_amber_rounded,
                  color: context.colorScheme.error,
                ),
                title: Text(alert.devoteeName),
                subtitle: Text('${alert.groupName} • ${alert.uniqueId}'),
                trailing: Text(
                  '${alert.consecutiveDays} days',
                  style: context.textTheme.labelLarge?.copyWith(
                    color: context.colorScheme.error,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
        ],
        if (insights.reasonBreakdown.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.md),
          Text(
            'Reason Breakdown',
            style: context.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          AppBentoCard(
            radius: AppRadius.card,
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final r in insights.reasonBreakdown)
                  Chip(label: Text('${r.reason}: ${r.count}')),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildHandoverTab(BuildContext context) {
    final activeHandover = _appointments?.activeHandover;
    final sheet = _sheet;
    final eligibleTargets = (sheet?.rows ?? const <MpDevoteeDayRow>[])
        .where((r) => !r.isSelfRow && !r.onBreakSnapshot)
        .toList(growable: false);

    return ListView(
      padding: const EdgeInsets.all(AppSpacing.md),
      children: [
        if (activeHandover != null)
          AppBentoCard(
            radius: AppRadius.card,
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Temporary Handover Active',
                  style: context.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Currently delegated to ${activeHandover.toDevoteeName}.',
                  style: context.textTheme.bodyMedium?.copyWith(
                    color: context.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                AppPrimaryButton(
                  label: 'Take Back Seva',
                  icon: Icons.undo_rounded,
                  onPressed: () async {
                    final res = await ref
                        .read(morningProgramRepositoryProvider)
                        .reclaimHandover(activeHandover.id);
                    if (!mounted) return;
                    if (res is MpSuccess<MpHandover>) {
                      _showSnack('MP Incharge seva reclaimed.');
                      await _loadAll();
                    } else if (res is MpError<MpHandover>) {
                      _showSnack(res.failure.message);
                    }
                  },
                ),
              ],
            ),
          )
        else
          AppBentoCard(
            radius: AppRadius.card,
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Temporary Handover',
                  style: context.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Going on break or travelling? Request any eligible ACTIVE_RESIDENT devotee (with no existing designation) to record Morning Program attendance temporarily.',
                  style: context.textTheme.bodySmall?.copyWith(
                    color: context.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                AppPrimaryButton(
                  label: 'Send Handover Request',
                  icon: Icons.swap_horiz_rounded,
                  onPressed: eligibleTargets.isEmpty
                      ? null
                      : () async {
                          final picked =
                              await showModalBottomSheet<MpDevoteeDayRow>(
                            context: context,
                            showDragHandle: true,
                            builder: (ctx) => SafeArea(
                              child: ListView(
                                shrinkWrap: true,
                                children: [
                                  Padding(
                                    padding:
                                        const EdgeInsets.all(AppSpacing.md),
                                    child: Text(
                                      'Select Resident Devotee',
                                      style: ctx.textTheme.titleMedium
                                          ?.copyWith(
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                  for (final r in eligibleTargets)
                                    ListTile(
                                      title: Text(r.devoteeName),
                                      subtitle:
                                          Text('${r.groupName} • ${r.uniqueId}'),
                                      onTap: () => Navigator.of(ctx).pop(r),
                                    ),
                                ],
                              ),
                            ),
                          );
                          if (picked == null || !mounted) return;
                          final res = await ref
                              .read(morningProgramRepositoryProvider)
                              .createHandover(toDevoteeId: picked.devoteeId);
                          if (!mounted) return;
                          if (res is MpSuccess<MpHandover>) {
                            _showSnack(
                              'Handover active with ${picked.devoteeName}.',
                            );
                            await _loadAll();
                          } else if (res is MpError<MpHandover>) {
                            _showSnack(res.failure.message);
                          }
                        },
                ),
              ],
            ),
          ),
        const SizedBox(height: AppSpacing.md),
        Text(
          'Handover History',
          style: context.textTheme.titleSmall?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: AppSpacing.xs),
        if (_handovers.isEmpty)
          AppBentoCard(
            radius: AppRadius.card,
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Text(
              'No handover requests yet.',
              style: context.textTheme.bodySmall?.copyWith(
                color: context.colorScheme.onSurfaceVariant,
              ),
            ),
          )
        else
          for (final h in _handovers)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.xs),
              child: AppBentoCard(
                radius: AppRadius.cardSm,
                padding: const EdgeInsets.all(AppSpacing.sm),
                child: ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text('${h.fromDevoteeName} → ${h.toDevoteeName}'),
                  subtitle: Text(
                    'Status: ${h.status.label}'
                    '${h.note != null ? ' • ${h.note}' : ''}',
                  ),
                ),
              ),
            ),
      ],
    );
  }
}

class _SummaryBar extends StatelessWidget {
  const _SummaryBar({required this.summary});

  final MpDailySummary summary;

  @override
  Widget build(BuildContext context) {
    final pct = summary.totalResidents == 0
        ? 0.0
        : (summary.markedResidents + summary.onBreakCount) /
            summary.totalResidents;
    return AppBentoCard(
      radius: AppRadius.card,
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '${summary.markedResidents}/${summary.totalResidents - summary.onBreakCount} marked',
                  style: context.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Text(
                '${summary.onBreakCount} on break',
                style: context.textTheme.labelSmall?.copyWith(
                  color: context.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          LinearProgressIndicator(value: pct.clamp(0.0, 1.0)),
          const SizedBox(height: 8),
          Wrap(
            spacing: 12,
            runSpacing: 4,
            children: [
              _CountPill(
                label: 'Present',
                count: summary.presentCount,
                color: context.semanticColors.success,
              ),
              _CountPill(
                label: 'Late',
                count: summary.lateCount,
                color: Colors.amber,
              ),
              _CountPill(
                label: 'Absent',
                count: summary.absentCount,
                color: context.colorScheme.error,
              ),
              _CountPill(
                label: 'Unmarked',
                count: summary.unmarkedCount,
                color: context.colorScheme.onSurfaceVariant,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _CountPill extends StatelessWidget {
  const _CountPill({
    required this.label,
    required this.count,
    required this.color,
  });

  final String label;
  final int count;
  final Color color;

  @override
  Widget build(BuildContext context) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 4),
          Text(
            '$label: $count',
            style: context.textTheme.labelSmall?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      );
}

class _ResidentAttendanceCard extends StatelessWidget {
  const _ResidentAttendanceCard({
    required this.row,
    required this.locked,
    required this.onTapEntry,
  });

  final MpDevoteeDayRow row;
  final bool locked;
  final ValueChanged<MpActivityEntry> onTapEntry;

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: AppBentoCard(
        radius: AppRadius.card,
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              row.devoteeName,
                              style: context.textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          if (row.isSelfRow) ...[
                            const SizedBox(width: 6),
                            Text(
                              '(You)',
                              style: context.textTheme.labelSmall?.copyWith(
                                color: colorScheme.primary,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ],
                      ),
                      Text(
                        '${row.groupName} • ${row.uniqueId}',
                        style: context.textTheme.bodySmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                if (row.onBreakSnapshot)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: colorScheme.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      'ON BREAK',
                      style: context.textTheme.labelSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final entry in row.entries)
                  _ActivityStatusChip(
                    entry: entry,
                    enabled: !locked && !row.onBreakSnapshot,
                    onTap: () => onTapEntry(entry),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _ActivityStatusChip extends StatelessWidget {
  const _ActivityStatusChip({
    required this.entry,
    required this.enabled,
    required this.onTap,
  });

  final MpActivityEntry entry;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final (Color bg, Color fg, String short) = switch (entry.status) {
      MpAttendanceStatus.present => (
          context.semanticColors.success.withValues(alpha: 0.16),
          context.semanticColors.success,
          'P',
        ),
      MpAttendanceStatus.late => (
          Colors.amber.withValues(alpha: 0.18),
          Colors.amber.shade700,
          'L',
        ),
      MpAttendanceStatus.absent => (
          context.colorScheme.error.withValues(alpha: 0.16),
          context.colorScheme.error,
          'A',
        ),
      MpAttendanceStatus.onBreak => (
          context.colorScheme.surfaceContainerHighest,
          context.colorScheme.onSurfaceVariant,
          'B',
        ),
      MpAttendanceStatus.unmarked => (
          context.colorScheme.surfaceContainerHighest,
          context.colorScheme.onSurfaceVariant,
          '—',
        ),
    };

    return ActionChip(
      backgroundColor: bg,
      labelStyle: TextStyle(color: fg, fontWeight: FontWeight.w700),
      label: Text('${entry.activityName.split(' ').first}: $short'),
      onPressed: enabled ? onTap : null,
    );
  }
}

class _EntryPickerResult {
  const _EntryPickerResult({
    required this.status,
    required this.applyToAll,
    this.reason,
    this.note,
  });

  final MpAttendanceStatus status;
  final bool applyToAll;
  final MpAbsenceReason? reason;
  final String? note;
}

class _EntryStatusPickerSheet extends StatefulWidget {
  const _EntryStatusPickerSheet({
    required this.devoteeName,
    required this.activityName,
    required this.initialStatus,
    this.initialReason,
    this.initialNote,
  });

  final String devoteeName;
  final String activityName;
  final MpAttendanceStatus initialStatus;
  final MpAbsenceReason? initialReason;
  final String? initialNote;

  @override
  State<_EntryStatusPickerSheet> createState() =>
      _EntryStatusPickerSheetState();
}

class _EntryStatusPickerSheetState extends State<_EntryStatusPickerSheet> {
  late MpAttendanceStatus _status;
  MpAbsenceReason? _reason;
  late TextEditingController _noteCtrl;

  @override
  void initState() {
    super.initState();
    _status = widget.initialStatus;
    _reason = widget.initialReason;
    _noteCtrl = TextEditingController(text: widget.initialNote ?? '');
  }

  @override
  void dispose() {
    _noteCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final showReason = _status == MpAttendanceStatus.late ||
        _status == MpAttendanceStatus.absent;

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          AppSpacing.md,
          0,
          AppSpacing.md,
          AppSpacing.md + MediaQuery.of(context).viewInsets.bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              '${widget.devoteeName} • ${widget.activityName}',
              style: context.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            Wrap(
              spacing: 8,
              children: [
                for (final st in const [
                  MpAttendanceStatus.present,
                  MpAttendanceStatus.late,
                  MpAttendanceStatus.absent,
                ])
                  ChoiceChip(
                    label: Text(st.label),
                    selected: _status == st,
                    onSelected: (_) => setState(() {
                      _status = st;
                      if (st == MpAttendanceStatus.present) _reason = null;
                    }),
                  ),
              ],
            ),
            if (showReason) ...[
              const SizedBox(height: AppSpacing.md),
              Text(
                'Reason (optional)',
                style: context.textTheme.labelLarge?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final r in MpAbsenceReason.values)
                    ChoiceChip(
                      label: Text(r.label),
                      selected: _reason == r,
                      onSelected: (sel) =>
                          setState(() => _reason = sel ? r : null),
                    ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              TextField(
                controller: _noteCtrl,
                decoration: const InputDecoration(
                  labelText: 'Custom note (optional)',
                  border: OutlineInputBorder(),
                ),
              ),
            ],
            const SizedBox(height: AppSpacing.md),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.of(context).pop(
                      _EntryPickerResult(
                        status: _status,
                        reason: _reason,
                        note: _noteCtrl.text,
                        applyToAll: true,
                      ),
                    ),
                    child: const Text('Apply to All 4'),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: FilledButton(
                    onPressed: () => Navigator.of(context).pop(
                      _EntryPickerResult(
                        status: _status,
                        reason: _reason,
                        note: _noteCtrl.text,
                        applyToAll: false,
                      ),
                    ),
                    child: const Text('Save'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
