import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/constants/app_tokens.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/spiritual_artwork.dart';
import '../../../core/utils/date_time_utils.dart';
import '../../../core/utils/server_clock.dart';
import '../../../shared/widgets/app_sliding_pill_tabs.dart';
import '../../../shared/widgets/widgets.dart';
import '../data/mp_repository.dart';
import '../domain/mp_models.dart';

/// MP Incharge Dashboard:
/// 1. Attendance — Seva-style weekly strip (`M–S`) + smooth `PageView`
///    left/right swipe between dates, daily completion summary bar,
///    Mark All Present, Combined/Group-wise toggle, filter chips, locked
///    `ON_BREAK` rows, Quick Cascade (`Apply to All 4`), optional reasons,
///    and Tuesday 00:00:00 IST permanent lock.
/// 2. Insights — 7-day attendance %, consecutive-absence alerts, reason breakdown.
/// 3. Handover — temporary delegation request, Take Back Seva, history.
class MpInchargeScreen extends ConsumerStatefulWidget {
  const MpInchargeScreen({super.key, this.embedded = false});

  /// True when hosted inside the bottom-nav `MP` tab (hides duplicate AppBar).
  final bool embedded;

  @override
  ConsumerState<MpInchargeScreen> createState() => _MpInchargeScreenState();
}

class _MpInchargeScreenState extends ConsumerState<MpInchargeScreen> {
  static const List<String> _weekdayLabels = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];

  int _tabIndex = 0;
  late DateTime _selectedDate;
  late PageController _dayPageController;
  bool _groupWise = false;
  MpAttendanceFilter _filter = MpAttendanceFilter.all;

  // Cached per-date sheets so swiping left/right feels instant and smooth.
  final Map<String, MpAttendanceSheet> _sheetCache = {};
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

  DateTime get _weekStart => AppDateTimeUtils.weekStartMonday(_selectedDate);

  bool _isSameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  int _dayIndexInWeek(DateTime date) =>
      date.difference(AppDateTimeUtils.weekStartMonday(date)).inDays.clamp(0, 6);

  /// Max swipeable day index inside the active week (blocks future dates).
  int get _maxPageIndex {
    final today = _todayIst();
    final ws = _weekStart;
    final currentWeekStart = AppDateTimeUtils.weekStartMonday(today);
    if (ws.isBefore(currentWeekStart)) return 6;
    return _dayIndexInWeek(today);
  }

  @override
  void initState() {
    super.initState();
    _selectedDate = _todayIst();
    _dayPageController = PageController(
      initialPage: _dayIndexInWeek(_selectedDate),
    );
    _loadWeekAndMeta();
  }

  @override
  void dispose() {
    _dayPageController.dispose();
    super.dispose();
  }

  Future<void> _loadWeekAndMeta() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final repo = ref.read(morningProgramRepositoryProvider);
    final ws = _weekStart;
    final maxIdx = _maxPageIndex;

    // Preload every eligible day of the active week for zero-jank swiping.
    for (int i = 0; i <= maxIdx; i++) {
      final d = ws.add(Duration(days: i));
      final res = await repo.fetchAttendanceSheet(date: d);
      if (!mounted) return;
      if (res is MpSuccess<MpAttendanceSheet>) {
        _sheetCache[AppDateTimeUtils.formatDateForApi(d)] = res.data;
      } else if (res is MpError<MpAttendanceSheet> && _isSameDay(d, _selectedDate)) {
        setState(() {
          _error = res.failure.message;
          _loading = false;
        });
        return;
      }
    }

    final end = _selectedDate;
    final start = DateTime(end.year, end.month, end.day - 6);
    final insightsRes = await repo.fetchInsights(startDate: start, endDate: end);
    final apptRes = await repo.fetchCurrentAppointments();
    final handoverRes = await repo.fetchHandovers();

    if (!mounted) return;
    setState(() {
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

  void _selectDate(DateTime date) {
    final today = _todayIst();
    if (isMpFutureDate(date, today)) return;
    final oldWeek = _weekStart;
    final newWeek = AppDateTimeUtils.weekStartMonday(date);
    setState(() => _selectedDate = date);

    final targetIndex = _dayIndexInWeek(date);
    if (!_isSameDay(oldWeek, newWeek)) {
      if (_dayPageController.hasClients) {
        _dayPageController.jumpToPage(targetIndex);
      }
      _loadWeekAndMeta();
    } else if (_dayPageController.hasClients) {
      _dayPageController.animateToPage(
        targetIndex,
        duration: const Duration(milliseconds: 260),
        curve: Curves.easeOutCubic,
      );
    }
  }

  void _changeWeek(DateTime targetWeekStart) {
    final today = _todayIst();
    final currentWeekStart = AppDateTimeUtils.weekStartMonday(today);
    if (targetWeekStart.isAfter(currentWeekStart)) return;
    final nextDate = _isSameDay(targetWeekStart, currentWeekStart)
        ? today
        : targetWeekStart.add(const Duration(days: 6));
    _selectDate(nextDate);
  }

  Future<void> _saveEntries(DateTime date, List<MpBulkEntryInput> entries) async {
    if (entries.isEmpty) return;
    setState(() => _saving = true);
    final res = await ref.read(morningProgramRepositoryProvider).saveAttendanceBulk(
          date: date,
          entries: entries,
        );
    if (!mounted) return;
    setState(() => _saving = false);
    switch (res) {
      case MpSuccess<MpAttendanceSheet>(:final data, :final notifications):
        setState(() {
          _sheetCache[AppDateTimeUtils.formatDateForApi(date)] = data;
        });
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

  Future<void> _markAllPresent(MpAttendanceSheet sheet) async {
    if (sheet.isLocked) return;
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
    await _saveEntries(sheet.date, inputs);
  }

  Future<void> _openEntrySheet(
    MpAttendanceSheet sheet,
    MpDevoteeDayRow row,
    MpActivityEntry entry,
  ) async {
    if (sheet.isLocked || row.onBreakSnapshot) return;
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
      await _saveEntries(sheet.date, inputs);
    } else {
      await _saveEntries(sheet.date, [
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
    final topInset = widget.embedded
        ? MediaQuery.of(context).padding.top + kToolbarHeight
        : 0.0;
    final content = Stack(
      children: [
        const SpiritualHeroBackdrop(
          slot: SpiritualArtworkSlot.morningProgramHeader,
          height: 275,
          alignment: Alignment(0, -0.25),
          topScrim: true,
        ),
        Column(
          children: [
            SizedBox(height: widget.embedded ? topInset + 90 : 0),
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
                                  onPressed: _loadWeekAndMeta,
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
      ],
    );

    if (widget.embedded) return content;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Morning Program'),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            onPressed: _loadWeekAndMeta,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: content,
    );
  }

  Widget _buildAttendanceTab(BuildContext context) {
    final weekStart = _weekStart;
    final today = _todayIst();
    final currentWeekStart = AppDateTimeUtils.weekStartMonday(today);
    final isCurrentWeek = _isSameDay(weekStart, currentWeekStart);
    final lockUtc = mpWeekLockAtUtc(_selectedDate);
    final isLocked = isMpDateLocked(
      _selectedDate,
      ref.read(serverClockProvider).nowUtc(),
    );
    final lockIst = AppDateTimeUtils.toIstWallClock(lockUtc);
    final accent = context.accentColors.blue.foreground;
    final statusColor = isLocked ? context.colorScheme.error : accent;

    final weekCard = Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.xs,
        AppSpacing.md,
        AppSpacing.xs,
      ),
      child: AppBentoCard(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Exact Seva-style week status banner
            Container(
              padding: const EdgeInsets.all(AppSpacing.sm),
              decoration: BoxDecoration(
                color: statusColor.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(AppRadius.cardSm),
                border: Border.all(
                  color: statusColor.withValues(alpha: 0.45),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: statusColor.withValues(alpha: 0.18),
                      borderRadius: BorderRadius.circular(AppRadius.full),
                      border: Border.all(color: statusColor),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          isLocked
                              ? Icons.lock_outline_rounded
                              : Icons.calendar_today_outlined,
                          size: 13,
                          color: statusColor,
                        ),
                        const SizedBox(width: 5),
                        Text(
                          isLocked ? 'Locked' : 'Ongoing',
                          style: context.textTheme.labelSmall?.copyWith(
                            color: statusColor,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    isLocked
                        ? 'Week locked permanently. Read-only.'
                        : 'Week in progress. Locks '
                            '${AppDateTimeUtils.formatDayAndShortDate(lockIst)}, '
                            '12:00 AM IST.',
                    style: context.textTheme.bodySmall?.copyWith(
                      color: context.colorScheme.onSurface,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.xs),
            // Week arrows + range
            Row(
              children: [
                IconButton(
                  tooltip: 'Previous week',
                  onPressed: () =>
                      _changeWeek(weekStart.subtract(const Duration(days: 7))),
                  icon: const Icon(Icons.chevron_left),
                ),
                Expanded(
                  child: Text(
                    AppDateTimeUtils.formatWeekRange(weekStart),
                    style: context.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ),
                IconButton(
                  tooltip: 'Next week',
                  onPressed: isCurrentWeek
                      ? null
                      : () => _changeWeek(weekStart.add(const Duration(days: 7))),
                  icon: const Icon(Icons.chevron_right),
                ),
              ],
            ),
            if (!isCurrentWeek) ...[
              const SizedBox(height: AppSpacing.xxs),
              Align(
                alignment: Alignment.center,
                child: ActionChip(
                  avatar: Icon(Icons.today, size: 16, color: accent),
                  label: Text(
                    'This week',
                    style: context.textTheme.labelMedium?.copyWith(
                      color: accent,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  side: BorderSide(color: accent.withValues(alpha: 0.6)),
                  onPressed: () => _selectDate(today),
                ),
              ),
            ],
            const SizedBox(height: AppSpacing.xs),
            // M-S 7-day strip
            Row(
              children: List<Widget>.generate(7, (index) {
                final day = weekStart.add(Duration(days: index));
                final isSelected = _isSameDay(day, _selectedDate);
                final isToday = _isSameDay(day, today);
                final isFuture = isMpFutureDate(day, today);
                return Expanded(
                  child: InkWell(
                    onTap: isFuture ? null : () => _selectDate(day),
                    borderRadius: BorderRadius.circular(AppRadius.cardSm),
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
                                    color: context.colorScheme.outline,
                                    width: 1,
                                  )
                                : null),
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            _weekdayLabels[index],
                            style: context.textTheme.labelSmall?.copyWith(
                              color: isFuture
                                  ? context.colorScheme.outline
                                  : isSelected
                                      ? accent
                                      : context.colorScheme.onSurfaceVariant,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${day.day}',
                            style: context.textTheme.titleSmall?.copyWith(
                              color: isFuture
                                  ? context.colorScheme.outline
                                  : isSelected
                                      ? accent
                                      : context.colorScheme.onSurface,
                              fontWeight: isSelected || isToday
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              }),
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              'Swipe left or right below to switch days',
              style: context.textTheme.bodySmall?.copyWith(
                color: context.colorScheme.onSurfaceVariant,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );

    return Column(
      children: [
        weekCard,
        Expanded(
          child: PageView.builder(
            controller: _dayPageController,
            physics: const BouncingScrollPhysics(),
            itemCount: _maxPageIndex + 1,
            onPageChanged: (index) {
              final nextDate = weekStart.add(Duration(days: index));
              if (!_isSameDay(nextDate, _selectedDate)) {
                setState(() => _selectedDate = nextDate);
              }
            },
            itemBuilder: (context, index) {
              final day = weekStart.add(Duration(days: index));
              final sheet = _sheetCache[AppDateTimeUtils.formatDateForApi(day)];
              if (sheet == null) {
                return const Center(child: CircularProgressIndicator());
              }
              return _buildDayRosterList(context, sheet);
            },
          ),
        ),
      ],
    );
  }

  Widget _buildDayRosterList(BuildContext context, MpAttendanceSheet sheet) {
    final filteredRows = sheet.rows
        .where((r) => r.matchesFilter(_filter))
        .toList(growable: false);
    final filterName = _filter == MpAttendanceFilter.all
        ? 'Showing all residents'
        : 'Filtered: ${_filter.label}';

    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.xs,
        AppSpacing.md,
        AppSpacing.xl * 2,
      ),
      children: [
        _SummaryBar(
          summary: sheet.summary,
          activeFilter: _filter,
          onSelectFilter: (f) => setState(() => _filter = f),
          onMarkAllPresent: (sheet.isLocked || _saving)
              ? null
              : () => _markAllPresent(sheet),
        ),
        const SizedBox(height: AppSpacing.sm),
        // Single clean toolbar row: segmented toggle + active filter readout
        Row(
          children: [
            _ViewSegmentedToggle(
              groupWise: _groupWise,
              onChanged: (gw) => setState(() => _groupWise = gw),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Text(
                filterName,
                textAlign: TextAlign.end,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: context.textTheme.bodySmall?.copyWith(
                  color: context.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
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
          ...filteredRows.map(
            (row) => _ResidentAttendanceCard(
              row: row,
              locked: sheet.isLocked || _saving,
              onTapEntry: (entry) => _openEntrySheet(sheet, row, entry),
            ),
          )
        else
          ..._buildGroupedRows(sheet, filteredRows, sheet.isLocked || _saving),
      ],
    );
  }

  List<Widget> _buildGroupedRows(
    MpAttendanceSheet sheet,
    List<MpDevoteeDayRow> rows,
    bool locked,
  ) {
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
            onTapEntry: (e) => _openEntrySheet(sheet, row, e),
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
    final sheet =
        _sheetCache[AppDateTimeUtils.formatDateForApi(_selectedDate)];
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
                      await _loadWeekAndMeta();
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
                                      subtitle: Text(
                                          '${r.groupName} • ${r.uniqueId}'),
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
                            await _loadWeekAndMeta();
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

class _ViewSegmentedToggle extends StatelessWidget {
  const _ViewSegmentedToggle({
    required this.groupWise,
    required this.onChanged,
  });

  final bool groupWise;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final primary = colorScheme.primary;
    Widget item(String label, bool selected, VoidCallback onTap) {
      return InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.full),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
          decoration: BoxDecoration(
            color: selected
                ? primary.withValues(alpha: 0.18)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(AppRadius.full),
          ),
          child: Text(
            label,
            style: context.textTheme.labelMedium?.copyWith(
              color: selected ? primary : colorScheme.onSurfaceVariant,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(AppRadius.full),
        border: Border.all(color: colorScheme.outlineVariant),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          item('Combined', !groupWise, () => onChanged(false)),
          item('By Group', groupWise, () => onChanged(true)),
        ],
      ),
    );
  }
}

class _SummaryBar extends StatelessWidget {
  const _SummaryBar({
    required this.summary,
    required this.activeFilter,
    required this.onSelectFilter,
    this.onMarkAllPresent,
  });

  final MpDailySummary summary;
  final MpAttendanceFilter activeFilter;
  final ValueChanged<MpAttendanceFilter> onSelectFilter;
  final VoidCallback? onMarkAllPresent;

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final primary = colorScheme.primary;
    final eligibleTotal = summary.totalResidents - summary.onBreakCount;
    final pct = summary.totalResidents == 0
        ? 0.0
        : (summary.markedResidents + summary.onBreakCount) /
            summary.totalResidents;
    final fifthFilter = summary.unmarkedCount > 0
        ? (
            filter: MpAttendanceFilter.unmarked,
            label: 'Unmarked',
            count: summary.unmarkedCount,
            dot: colorScheme.outline,
          )
        : (
            filter: MpAttendanceFilter.onBreak,
            label: 'Break',
            count: summary.onBreakCount,
            dot: colorScheme.onSurfaceVariant,
          );

    final tiles = [
      (
        filter: MpAttendanceFilter.all,
        label: 'All',
        count: summary.totalResidents,
        dot: primary,
      ),
      (
        filter: MpAttendanceFilter.present,
        label: 'Present',
        count: summary.presentCount,
        dot: context.semanticColors.success,
      ),
      (
        filter: MpAttendanceFilter.late,
        label: 'Late',
        count: summary.lateCount,
        dot: Colors.amber,
      ),
      (
        filter: MpAttendanceFilter.absent,
        label: 'Absent',
        count: summary.absentCount,
        dot: colorScheme.error,
      ),
      fifthFilter,
    ];

    return AppBentoCard(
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
                    Text(
                      '${summary.markedResidents} / $eligibleTotal marked',
                      style: context.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 1),
                    Text(
                      '${summary.onBreakCount} on break · tap a stat to filter',
                      style: context.textTheme.labelSmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              InkWell(
                onTap: onMarkAllPresent,
                borderRadius: BorderRadius.circular(AppRadius.full),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    color: onMarkAllPresent == null
                        ? colorScheme.surfaceContainerHighest
                        : primary.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(AppRadius.full),
                    border: Border.all(
                      color: onMarkAllPresent == null
                          ? colorScheme.outlineVariant
                          : primary.withValues(alpha: 0.5),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.done_all_rounded,
                        size: 15,
                        color: onMarkAllPresent == null
                            ? colorScheme.onSurfaceVariant
                            : primary,
                      ),
                      const SizedBox(width: 5),
                      Text(
                        'Mark all',
                        style: context.textTheme.labelMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: onMarkAllPresent == null
                              ? colorScheme.onSurfaceVariant
                              : primary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(AppRadius.full),
            child: LinearProgressIndicator(
              minHeight: 5,
              value: pct.clamp(0.0, 1.0),
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              for (int i = 0; i < tiles.length; i++) ...[
                if (i > 0) const SizedBox(width: 6),
                Expanded(
                  child: _StatFilterTile(
                    label: tiles[i].label,
                    count: tiles[i].count,
                    dotColor: tiles[i].dot,
                    selected: activeFilter == tiles[i].filter,
                    onTap: () => onSelectFilter(tiles[i].filter),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

class _StatFilterTile extends StatelessWidget {
  const _StatFilterTile({
    required this.label,
    required this.count,
    required this.dotColor,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final int count;
  final Color dotColor;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final primary = colorScheme.primary;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppRadius.cardSm),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 2),
        decoration: BoxDecoration(
          color: selected ? primary.withValues(alpha: 0.14) : Colors.transparent,
          borderRadius: BorderRadius.circular(AppRadius.cardSm),
          border: Border.all(
            color: selected ? primary : Colors.transparent,
            width: 1.2,
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '$count',
              style: context.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 2),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  width: 6,
                  height: 6,
                  decoration: BoxDecoration(
                    color: dotColor,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 3),
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: context.textTheme.labelSmall?.copyWith(
                      fontSize: 10,
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                      color: selected
                          ? colorScheme.onSurface
                          : colorScheme.onSurfaceVariant,
                    ),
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
            if (!row.onBreakSnapshot) ...[
              const SizedBox(height: AppSpacing.sm),
              Row(
                children: [
                  for (int i = 0; i < row.entries.length; i++) ...[
                    if (i > 0) const SizedBox(width: 6),
                    Expanded(
                      child: _ActivityStatusChip(
                        entry: row.entries[i],
                        enabled: !locked,
                        onTap: () => onTapEntry(row.entries[i]),
                      ),
                    ),
                  ],
                ],
              ),
            ],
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

    final rawFirst = entry.activityName.split(' ').first;
    final shortName = rawFirst.length > 6
        ? '${rawFirst.substring(0, 5)}.'
        : rawFirst;

    return InkWell(
      onTap: enabled ? onTap : null,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: fg.withValues(alpha: 0.35)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              shortName,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: fg.withValues(alpha: 0.85),
                fontSize: 10,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 1),
            Text(
              short,
              style: TextStyle(
                color: fg,
                fontSize: 13,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
      ),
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
