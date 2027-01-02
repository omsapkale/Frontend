import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/constants/app_tokens.dart';
import '../../../core/router/app_routes.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/spiritual_artwork.dart';
import '../../../core/utils/responsive.dart';
import '../../../shared/widgets/app_sliding_pill_tabs.dart';
import '../../../shared/widgets/widgets.dart';
import '../../comeback/data/comeback_repository.dart';
import '../../comeback/presentation/comeback_journey_card.dart';
import '../data/sadhana_analytics_repository.dart';
import '../domain/sadhana_analytics_models.dart';
import '../domain/sadhana_models.dart';
import 'widgets/sadhana_analytics_charts.dart';
import 'widgets/sadhana_balance_wheel.dart';
import 'widgets/sadhana_ring_calendar.dart';

enum _ActivitySort { highest, lowest, improved, leastConsistent }

/// Detailed Sadhana Analytical Dashboard for devotees.
///
/// Uses mock server-calculated snapshots until the analytics API endpoint is
/// added to `api-contract/openapi.yaml` and implemented in the backend.
class SadhanaAnalyticsScreen extends ConsumerStatefulWidget {
  const SadhanaAnalyticsScreen({
    super.key,
    this.devoteeId,
    this.devoteeName,
    this.devoteeGroupName,
    this.embedded = false,
    this.topSwitcher,
  });

  /// Non-null when a preacher/counsellor opens a devotee's dashboard (read-only).
  final String? devoteeId;
  final String? devoteeName;
  final String? devoteeGroupName;

  /// When true, renders only the scrollable dashboard body without a Scaffold/AppBar.
  final bool embedded;

  /// Optional pill switcher placed directly below the hero banner.
  final Widget? topSwitcher;

  @override
  ConsumerState<SadhanaAnalyticsScreen> createState() =>
      _SadhanaAnalyticsScreenState();
}

class _SadhanaAnalyticsScreenState
    extends ConsumerState<SadhanaAnalyticsScreen> {
  AnalyticsPeriod _period = AnalyticsPeriod.oneMonth;
  AnalyticsPeriod _activityPeriod = AnalyticsPeriod.oneMonth;
  List<ActivityAnalyticsRow>? _activityRowsOverride;
  String? _selectedSliceId;
  bool _showHeatmap = false;
  _ActivitySort _activitySort = _ActivitySort.highest;

  bool _isLoading = true;
  String? _errorMessage;
  bool _isOffline = false;
  SadhanaAnalyticsSnapshot? _snapshot;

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
    final groupName = widget.devoteeGroupName ?? ref.read(currentSadhanaGroupNameProvider);
    final repo = ref.read(sadhanaAnalyticsRepositoryProvider);
    final result = widget.devoteeId != null
        ? await repo.fetchDevoteeAnalytics(
            devoteeId: widget.devoteeId!,
            period: _period,
            groupName: groupName,
          )
        : await repo.fetchAnalytics(
            period: _period,
            groupName: groupName,
          );
    if (!mounted) return;
    switch (result) {
      case SadhanaSuccess(:final value):
        setState(() {
          _snapshot = value;
          _isLoading = false;
        });
      case SadhanaError(:final failure):
        setState(() {
          _errorMessage = failure.message;
          _isOffline = failure.isOffline;
          _isLoading = false;
        });
    }
  }

  void _changePeriod(AnalyticsPeriod next) {
    if (next == _period) return;
    setState(() {
      _period = next;
      _activityPeriod = next;
      _activityRowsOverride = null;
    });
    _load();
  }

  Future<void> _changeActivityPeriod(AnalyticsPeriod next) async {
    if (next == _activityPeriod) return;
    setState(() => _activityPeriod = next);
    final groupName =
        widget.devoteeGroupName ?? ref.read(currentSadhanaGroupNameProvider);
    final repo = ref.read(sadhanaAnalyticsRepositoryProvider);
    final result = widget.devoteeId != null
        ? await repo.fetchDevoteeAnalytics(
            devoteeId: widget.devoteeId!,
            period: next,
            groupName: groupName,
          )
        : await repo.fetchAnalytics(
            period: next,
            groupName: groupName,
          );
    if (!mounted || _activityPeriod != next) return;
    if (result case SadhanaSuccess(:final value)) {
      setState(() => _activityRowsOverride = value.activities);
    }
  }

  List<ActivityAnalyticsRow> _sortedActivities(List<ActivityAnalyticsRow> rows) {
    final copy = [...rows];
    switch (_activitySort) {
      case _ActivitySort.highest:
        copy.sort((a, b) => b.achievementPercent.compareTo(a.achievementPercent));
      case _ActivitySort.lowest:
        copy.sort((a, b) => a.achievementPercent.compareTo(b.achievementPercent));
      case _ActivitySort.improved:
        copy.sort((a, b) => b.deltaPercent.compareTo(a.deltaPercent));
      case _ActivitySort.leastConsistent:
        copy.sort((a, b) => a.consistencyPercent.compareTo(b.consistencyPercent));
    }
    return copy;
  }

  String _reportPath() {
    if (widget.devoteeId == null) return AppRoutes.sadhanaReportPath;
    final qp = <String, String>{
      'devoteeId': widget.devoteeId!,
      if (widget.devoteeName != null) 'devoteeName': widget.devoteeName!,
      if (widget.devoteeGroupName != null) 'groupName': widget.devoteeGroupName!,
    };
    return Uri(path: AppRoutes.sadhanaReportPath, queryParameters: qp).toString();
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = context.textTheme;
    final colorScheme = context.colorScheme;
    final accents = context.accentColors;
    final snapshot = _snapshot;

    final body = RefreshIndicator(
      onRefresh: _load,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.zero,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Full-bleed edge-to-edge devotional hero with overlaid Strava hero stat
            if (widget.devoteeId == null)
              SpiritualHeroBackdrop(
                slot: SpiritualArtworkSlot.homeHero,
                height: 280,
                alignment: const Alignment(0, -0.35),
                child: snapshot == null
                    ? const SizedBox.shrink()
                    : Padding(
                        padding: const EdgeInsets.fromLTRB(
                          AppSpacing.md,
                          AppSpacing.xs,
                          AppSpacing.md,
                          AppSpacing.sm,
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.end,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              '${snapshot.groupName} · ${_period.label}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: textTheme.labelMedium?.copyWith(
                                color: Colors.white.withValues(alpha: 0.85),
                                letterSpacing: 0.6,
                              ),
                            ),
                            const SizedBox(height: 2),
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerLeft,
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.baseline,
                                textBaseline: TextBaseline.alphabetic,
                                children: [
                                  Text(
                                    '${snapshot.kpis.overallSadhanaPercent.toStringAsFixed(1)}%',
                                    style: textTheme.displaySmall?.copyWith(
                                      color: Colors.white,
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: -1.0,
                                    ),
                                  ),
                                  const SizedBox(width: AppSpacing.xs),
                                  Text(
                                    snapshot.kpis.improvementDeltaPercent >= 0
                                        ? '▲ +${snapshot.kpis.improvementDeltaPercent.toStringAsFixed(1)}%'
                                        : '▼ ${snapshot.kpis.improvementDeltaPercent.toStringAsFixed(1)}%',
                                    style: textTheme.labelLarge?.copyWith(
                                      color: snapshot.kpis.improvementDeltaPercent >= 0
                                          ? const Color(0xFF6BE09D)
                                          : const Color(0xFFFFB4AB),
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
              ),
            ResponsiveConstrainedBox(
              maxWidth: AppBreakpoints.readableContentMaxWidth,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (widget.topSwitcher != null) ...[
                    const SizedBox(height: AppSpacing.xs),
                    widget.topSwitcher!,
                  ],
                  // Strava-style hairline 3-stat summary strip (zero boxes!)
                  if (widget.devoteeId == null && snapshot != null) ...[
                    const SizedBox(height: AppSpacing.xs),
                    IntrinsicHeight(
                      child: Row(
                        children: [
                          _HeroInlineStat(
                            label: 'Consistent',
                            value:
                                '${snapshot.kpis.consistencyPercent.toStringAsFixed(0)}%',
                          ),
                          VerticalDivider(
                            width: 1,
                            thickness: 0.6,
                            color: colorScheme.outlineVariant,
                          ),
                          _HeroInlineStat(
                            label: 'Streak',
                            value: '${snapshot.kpis.currentStreakDays}d',
                          ),
                          VerticalDivider(
                            width: 1,
                            thickness: 0.6,
                            color: colorScheme.outlineVariant,
                          ),
                          _HeroInlineStat(
                            label: 'Best streak',
                            value: '${snapshot.kpis.longestStreakDays}d',
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Divider(
                      height: 1,
                      thickness: 0.6,
                      color: colorScheme.outlineVariant,
                    ),
                  ],
                  // Sleek sliding-pill period bar (+ compact History/Report icons)
                  Row(
                    children: [
                      Expanded(
                        child: AppSlidingPillTabs<AnalyticsPeriod>(
                          values: AnalyticsPeriod.values,
                          selected: _period,
                          labelBuilder: (p) => p.shortLabel,
                          onSelected: _changePeriod,
                        ),
                      ),
                      if (widget.embedded && widget.devoteeId == null) ...[
                        const SizedBox(width: AppSpacing.xs),
                        IconButton(
                          tooltip: 'Entry History',
                          icon: const Icon(Icons.history_outlined, size: 20),
                          onPressed: () =>
                              context.push(AppRoutes.sadhanaHistoryPath),
                        ),
                        IconButton(
                          tooltip: 'In-App Report',
                          icon: const Icon(Icons.summarize_outlined, size: 20),
                          onPressed: snapshot == null
                              ? null
                              : () => context.push(_reportPath()),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: AppSpacing.md),
                if (_isLoading && snapshot == null) ...[
                  const AppLoadingSkeleton(height: 300, borderRadius: AppRadius.cardLg),
                  const SizedBox(height: AppSpacing.bentoGap),
                  const AppSkeletonList(itemCount: 3, itemHeight: 110),
                ] else if (_errorMessage != null && snapshot == null)
                  AppErrorState(
                    message: _errorMessage!,
                    isOffline: _isOffline,
                    onRetry: _load,
                  )
                else if (snapshot == null)
                  const AppEmptyState(
                    icon: Icons.insights_outlined,
                    title: 'No analytics yet',
                    message: 'Fill a few daily Sadhana cards to unlock charts and insights.',
                  )
                else ...[
                  // Mock data preview notice
                  Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: AppSpacing.xs,
                    children: [
                      Text(
                        '${snapshot.groupName} • ${_period.label}',
                        style: textTheme.titleSmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                      const AppStatusChip(
                        label: 'Preview data',
                        tone: AppStatusTone.info,
                        icon: Icons.science_outlined,
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  if (widget.devoteeId == null)
                    Consumer(
                      builder: (context, ref, _) {
                        final comeback =
                            ref.watch(comebackStatusControllerProvider).asData?.value;
                        if (comeback == null || !comeback.isInProgress) {
                          return const SizedBox.shrink();
                        }
                        return Padding(
                          padding: const EdgeInsets.only(bottom: AppSpacing.bentoGap),
                          child: ComebackJourneyCard(data: comeback),
                        );
                      },
                    ),
                  // Centerpiece: Rotatable Haptic 9-Slice Balance Wheel (canvas-native, no boxed frame!)
                  SadhanaBalanceWheel(
                    slices: snapshot.wheelSlices,
                    overallPercent: snapshot.kpis.overallSadhanaPercent,
                    selectedSliceId: _selectedSliceId,
                    onSelectSlice: (id) {
                      setState(() => _selectedSliceId = id);
                    },
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Divider(
                    height: 1,
                    thickness: 0.6,
                    color: colorScheme.outlineVariant,
                  ),
                  const SizedBox(height: AppSpacing.md),

                  // Slice-specific detail panel OR full overview
                  if (_selectedSliceId != null)
                    _SliceDetailSection(
                      slice: snapshot.wheelSlices
                          .firstWhere((s) => s.id == _selectedSliceId),
                      activities: snapshot.activitiesForSlice(_selectedSliceId!),
                      onBackToOverview: () => setState(() => _selectedSliceId = null),
                    ),

                  if (_selectedSliceId == null) ...[
                    // Compact unified Performance Overview card (Option A)
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Performance Overview',
                            style: textTheme.titleMedium,
                          ),
                        ),
                        InkWell(
                          borderRadius: BorderRadius.circular(999),
                          onTap: () => _showKpiDetailsSheet(
                            context,
                            snapshot.kpis,
                          ),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 4,
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  'Details',
                                  style: textTheme.labelMedium?.copyWith(
                                    color: colorScheme.onSurfaceVariant,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                Icon(
                                  Icons.chevron_right_rounded,
                                  size: 16,
                                  color: colorScheme.onSurfaceVariant,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    _KpiGrid(kpis: snapshot.kpis),
                    const SizedBox(height: AppSpacing.md),

                    // Circular Progress Ring Calendar vs Heatmap toggle
                    Text('Daily Calendar', style: textTheme.titleMedium),
                    const SizedBox(height: AppSpacing.xs),
                    AppSlidingPillTabs<bool>(
                      values: const [false, true],
                      selected: _showHeatmap,
                      labelBuilder: (isHeat) => isHeat ? 'Heatmap' : 'Rings',
                      onSelected: (v) => setState(() => _showHeatmap = v),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    if (!_showHeatmap)
                      SadhanaRingCalendar(dailyPoints: snapshot.dailyPoints)
                    else
                      AppBentoCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Submission Consistency (last 12 weeks)',
                              style: textTheme.titleSmall,
                            ),
                            const SizedBox(height: AppSpacing.xs),
                            ConsistencyHeatmapGrid(
                              dailyPoints: snapshot.dailyPoints,
                              mostConsistentWeekday: snapshot.mostConsistentWeekday,
                            ),
                          ],
                        ),
                      ),
                    const SizedBox(height: AppSpacing.md),

                    // 3-Pillar Radar + Equal 1/3 Weight Contribution Donut
                    AppBentoCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Category Balance (Radar)', style: textTheme.titleMedium),
                          const SizedBox(height: AppSpacing.xs),
                          PillarRadarChart(
                            bodyPercent: snapshot.bodyPercent,
                            soulPercent: snapshot.soulPercent,
                            studiesPercent: snapshot.studiesPercent,
                          ),
                          const Divider(height: AppSpacing.lg),
                          PillarContributionDonut(
                            bodyPercent: snapshot.bodyPercent,
                            soulPercent: snapshot.soulPercent,
                            studiesPercent: snapshot.studiesPercent,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppSpacing.bentoGap),

                    // Weekly Locked-Week Bar Chart
                    AppBentoCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Weekly Performance', style: textTheme.titleMedium),
                          Text(
                            'Locked weeks finalized Tue 00:00 IST • Current week shown as Now',
                            style: textTheme.bodySmall?.copyWith(
                              color: colorScheme.onSurfaceVariant,
                            ),
                          ),
                          const SizedBox(height: AppSpacing.md),
                          WeeklyScoreBarChart(weeks: snapshot.weeklyPoints),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppSpacing.bentoGap),

                    // 3-Pillar Trend Line Chart
                    AppBentoCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Category Trends', style: textTheme.titleMedium),
                          const SizedBox(height: AppSpacing.sm),
                          PillarTrendLineChart(weeks: snapshot.weeklyPoints),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppSpacing.bentoGap),

                    // Own Leaderboard Rank History
                    AppBentoCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Leaderboard Rank History', style: textTheme.titleMedium),
                          Text(
                            'Private view — your own rank over recent weeks.',
                            style: textTheme.bodySmall?.copyWith(
                              color: colorScheme.onSurfaceVariant,
                            ),
                          ),
                          const SizedBox(height: AppSpacing.sm),
                          RankHistoryChart(points: snapshot.rankHistory),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppSpacing.bentoGap),

                    // Personal Insights (rule-based)
                    AppBentoCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Personal Insights', style: textTheme.titleMedium),
                          const SizedBox(height: AppSpacing.xs),
                          ...snapshot.insights.map(
                            (insight) => Padding(
                              padding: const EdgeInsets.only(bottom: AppSpacing.xs),
                              child: InkWell(
                                borderRadius: BorderRadius.circular(AppRadius.cardSm),
                                onTap: insight.relatedSliceId == null
                                    ? null
                                    : () => setState(
                                          () => _selectedSliceId =
                                              insight.relatedSliceId,
                                        ),
                                child: DecoratedBox(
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
                                    child: Row(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Icon(
                                          switch (insight.kind) {
                                            AnalyticsInsightKind.achievement =>
                                              Icons.workspace_premium_outlined,
                                            AnalyticsInsightKind.observation =>
                                              Icons.timeline_outlined,
                                            AnalyticsInsightKind.recommendation =>
                                              Icons.flag_outlined,
                                          },
                                          size: 20,
                                          color: switch (insight.kind) {
                                            AnalyticsInsightKind.achievement =>
                                              accents.green.foreground,
                                            AnalyticsInsightKind.observation =>
                                              accents.yellow.foreground,
                                            AnalyticsInsightKind.recommendation =>
                                              accents.blue.foreground,
                                          },
                                        ),
                                        const SizedBox(width: AppSpacing.sm),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                '${insight.kind.label} • ${insight.title}',
                                                style: textTheme.titleSmall,
                                              ),
                                              const SizedBox(height: 2),
                                              Text(
                                                insight.description,
                                                style: textTheme.bodySmall?.copyWith(
                                                  color:
                                                      colorScheme.onSurfaceVariant,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppSpacing.bentoGap),

                    // Sortable Activity Performance Table (clean flat rows on canvas)
                    Divider(
                      height: 1,
                      thickness: 0.6,
                      color: colorScheme.outlineVariant,
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Text('Activity Performance', style: textTheme.titleMedium),
                    const SizedBox(height: 2),
                    Text(
                      '${_activityPeriod.label} · tap an activity for details',
                      style: textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    AppSlidingPillTabs<AnalyticsPeriod>(
                      values: AnalyticsPeriod.values,
                      selected: _activityPeriod,
                      labelBuilder: (p) => p.shortLabel,
                      onSelected: _changeActivityPeriod,
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    AppSlidingPillTabs<_ActivitySort>(
                      values: _ActivitySort.values,
                      selected: _activitySort,
                      labelBuilder: (s) => switch (s) {
                        _ActivitySort.highest => 'Highest',
                        _ActivitySort.lowest => 'Lowest',
                        _ActivitySort.improved => 'Improved',
                        _ActivitySort.leastConsistent => 'Irregular',
                      },
                      onSelected: (v) => setState(() => _activitySort = v),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    ..._sortedActivities(
                      _activityRowsOverride ?? snapshot.activities,
                    ).map(
                      (row) => Column(
                        children: [
                          _ActivityRowTile(
                            row: row,
                            onTap: () => setState(
                              () => _selectedSliceId = row.sliceId,
                            ),
                          ),
                          Divider(
                            height: 1,
                            thickness: 0.5,
                            color: colorScheme.outlineVariant
                                .withValues(alpha: 0.6),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),

                    AppPrimaryButton(
                      label: 'Open In-App Report',
                      icon: Icons.summarize_outlined,
                      onPressed: () => context.push(_reportPath()),
                    ),
                  ],
                ],
              ],
            ),
        ),
            const SizedBox(height: AppSpacing.xl),
          ],
        ),
      ),
    );

    final wrappedBody = PopScope(
      canPop: _selectedSliceId == null,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _selectedSliceId != null) {
          setState(() => _selectedSliceId = null);
        }
      },
      child: body,
    );

    if (widget.embedded) {
      return wrappedBody;
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.devoteeName != null
              ? '${widget.devoteeName} • Analytics'
              : 'Sadhana Analytics',
        ),
        actions: [
          IconButton(
            tooltip: 'Open In-App Report',
            icon: const Icon(Icons.summarize_outlined),
            onPressed: snapshot == null
                ? null
                : () => context.push(_reportPath()),
          ),
        ],
      ),
      body: wrappedBody,
    );
  }
}

void _showKpiDetailsSheet(BuildContext context, AnalyticsKpiData kpis) {
  final textTheme = context.textTheme;
  final colorScheme = context.colorScheme;
  final deltaText =
      '${kpis.improvementDeltaPercent >= 0 ? '+' : ''}${kpis.improvementDeltaPercent.toStringAsFixed(1)}%';
  final rows = <(String, String, String)>[
    (
      'Overall Sadhana',
      '${kpis.overallSadhanaPercent.toStringAsFixed(1)}%',
      'Final score average',
    ),
    (
      'Consistency',
      '${kpis.consistencyPercent.toStringAsFixed(1)}%',
      'Late entries count',
    ),
    (
      'Current Streak',
      '${kpis.currentStreakDays}d',
      'Consecutive days filled',
    ),
    (
      'Longest Streak',
      '${kpis.longestStreakDays}d',
      'Personal record',
    ),
    (
      'Weekly Avg',
      '${kpis.weeklyAveragePercent.toStringAsFixed(1)}%',
      '${kpis.completedLockedWeeks} locked weeks',
    ),
    (
      'Monthly Avg',
      '${kpis.monthlyAveragePercent.toStringAsFixed(1)}%',
      'Missing weeks excluded',
    ),
    (
      'Best Category',
      kpis.bestCategoryLabel,
      '${kpis.bestCategoryPercent.toStringAsFixed(1)}%',
    ),
    (
      'Improvement',
      deltaText,
      'vs previous period',
    ),
  ];

  showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (sheetCtx) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.md,
          0,
          AppSpacing.md,
          AppSpacing.md,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Performance Details',
                style: textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              for (var i = 0; i < rows.length; i++) ...[
                if (i > 0)
                  Divider(
                    height: 1,
                    thickness: 0.6,
                    color: colorScheme.outlineVariant,
                  ),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              rows[i].$1,
                              style: textTheme.bodyMedium?.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            Text(
                              rows[i].$3,
                              style: textTheme.bodySmall?.copyWith(
                                color: colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      Text(
                        rows[i].$2,
                        style: textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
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

class _KpiGrid extends StatelessWidget {
  const _KpiGrid({required this.kpis});

  final AnalyticsKpiData kpis;

  @override
  Widget build(BuildContext context) {
    final textTheme = context.textTheme;
    final colorScheme = context.colorScheme;
    final accents = context.accentColors;
    final isPositive = kpis.improvementDeltaPercent >= 0;
    final deltaText =
        '${isPositive ? '+' : ''}${kpis.improvementDeltaPercent.toStringAsFixed(1)}%';
    final deltaColor = isPositive
        ? context.semanticColors.success
        : context.semanticColors.warning;

    return Container(
      decoration: BoxDecoration(
        color: colorScheme.surface,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(
          color: colorScheme.outlineVariant,
          width: 0.7,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Row 1: 2 primary hero metrics separated by a thin vertical divider
          IntrinsicHeight(
            child: Row(
              children: [
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 14,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Wrap(
                          crossAxisAlignment: WrapCrossAlignment.center,
                          spacing: 6,
                          runSpacing: 4,
                          children: [
                            Text(
                              '${kpis.overallSadhanaPercent.toStringAsFixed(1)}%',
                              style: textTheme.headlineSmall?.copyWith(
                                fontWeight: FontWeight.w700,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: deltaColor.withValues(alpha: 0.16),
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                deltaText,
                                style: textTheme.labelSmall?.copyWith(
                                  color: deltaColor,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Overall Sadhana',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: textTheme.bodySmall?.copyWith(
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                VerticalDivider(
                  width: 1,
                  thickness: 0.6,
                  indent: 12,
                  endIndent: 12,
                  color: colorScheme.outlineVariant,
                ),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 14,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${kpis.consistencyPercent.toStringAsFixed(1)}%',
                          style: textTheme.headlineSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                            color: accents.green.foreground,
                            fontFeatures: const [
                              FontFeature.tabularFigures(),
                            ],
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Consistency',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: textTheme.bodySmall?.copyWith(
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          Divider(
            height: 1,
            thickness: 0.6,
            color: colorScheme.outlineVariant,
          ),

          // Row 2: 4 compact equal columns (Streak, Best, Weekly, Monthly)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
            child: Row(
              children: [
                _CompactKpiCell(
                  value: '${kpis.currentStreakDays}d',
                  label: 'Streak',
                  color: accents.orange.foreground,
                ),
                _CompactKpiCell(
                  value: '${kpis.longestStreakDays}d',
                  label: 'Best',
                  color: accents.yellow.foreground,
                ),
                _CompactKpiCell(
                  value: '${kpis.weeklyAveragePercent.toStringAsFixed(1)}%',
                  label: 'Weekly',
                  color: accents.purple.foreground,
                ),
                _CompactKpiCell(
                  value: '${kpis.monthlyAveragePercent.toStringAsFixed(1)}%',
                  label: 'Monthly',
                  color: accents.blue.foreground,
                ),
              ],
            ),
          ),
          Divider(
            height: 1,
            thickness: 0.6,
            color: colorScheme.outlineVariant,
          ),

          // Row 3: Best Category footer strip
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Row(
              children: [
                Icon(
                  Icons.star_outline_rounded,
                  size: 16,
                  color: accents.purple.foreground,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'Best Category',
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
                    '${kpis.bestCategoryLabel} · ${kpis.bestCategoryPercent.toStringAsFixed(1)}%',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.end,
                    style: textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _CompactKpiCell extends StatelessWidget {
  const _CompactKpiCell({
    required this.value,
    required this.label,
    required this.color,
  });

  final String value;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final textTheme = context.textTheme;
    final colorScheme = context.colorScheme;
    return Expanded(
      child: Column(
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              maxLines: 1,
              style: textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
                color: color,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
          const SizedBox(height: 1),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: textTheme.labelSmall?.copyWith(
              color: colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

class _SliceDetailSection extends StatelessWidget {
  const _SliceDetailSection({
    required this.slice,
    required this.activities,
    required this.onBackToOverview,
  });

  final AnalyticsWheelSlice slice;
  final List<ActivityAnalyticsRow> activities;
  final VoidCallback onBackToOverview;

  @override
  Widget build(BuildContext context) {
    final accents = context.accentColors;
    final textTheme = context.textTheme;
    final color = switch (slice.pillar) {
      AnalyticsSlicePillar.body => accents.green.foreground,
      AnalyticsSlicePillar.soul => accents.purple.foreground,
      AnalyticsSlicePillar.studies => accents.blue.foreground,
      AnalyticsSlicePillar.meta => accents.yellow.foreground,
    };
    final deltaPositive = slice.deltaPercent >= 0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppBentoCard(
          radius: AppRadius.cardLg,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          slice.pillar.label.toUpperCase(),
                          style: textTheme.labelSmall?.copyWith(color: color),
                        ),
                        Text(slice.title, style: textTheme.headlineSmall),
                      ],
                    ),
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        '${slice.scorePercent.toStringAsFixed(1)}%',
                        style: textTheme.headlineSmall?.copyWith(
                          color: color,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        '${deltaPositive ? '↗ +' : '↘ '}${slice.deltaPercent.toStringAsFixed(1)}%',
                        style: textTheme.labelSmall?.copyWith(
                          color: deltaPositive
                              ? accents.green.foreground
                              : accents.orange.foreground,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                'You stayed active ${slice.completedCount} out of ${slice.totalCount} days',
                style: textTheme.bodyMedium?.copyWith(
                  color: context.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              ...activities.map(
                (a) => Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.md),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(child: Text(a.name, style: textTheme.titleSmall)),
                          Text(
                            '${a.actualLabel} of ${a.targetLabel}',
                            style: textTheme.labelSmall?.copyWith(
                              color: context.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      AppProgressBar(
                        progress: ((a.targetProgress ?? a.achievementPercent / 100))
                            .clamp(0.0, 1.0),
                        color: color,
                        semanticLabel: '${a.name} progress',
                      ),
                      if (a.distribution.isNotEmpty) ...[
                        const SizedBox(height: AppSpacing.sm),
                        RawDistributionHistogram(
                          title: a.distributionTitle ?? 'Raw value distribution',
                          buckets: a.distribution,
                          accentColor: color,
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              AppSecondaryButton(
                label: 'Back to Overview',
                icon: Icons.grid_view_outlined,
                onPressed: onBackToOverview,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ActivityRowTile extends StatelessWidget {
  const _ActivityRowTile({
    required this.row,
    required this.onTap,
  });

  final ActivityAnalyticsRow row;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final accents = context.accentColors;
    final color = switch (row.pillar) {
      SadhanaCategory.body => accents.green.foreground,
      SadhanaCategory.soul => accents.purple.foreground,
      SadhanaCategory.studiesAndCleanliness => accents.blue.foreground,
    };

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppRadius.cardSm),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Column(
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(row.name, style: context.textTheme.bodyMedium),
                      Text(
                        '${row.actualLabel} • Target ${row.targetLabel}',
                        style: context.textTheme.bodySmall?.copyWith(
                          color: context.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                Text(
                  '${row.achievementPercent.round()}%',
                  style: context.textTheme.titleSmall?.copyWith(
                    color: color,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(width: 6),
                Icon(
                  Icons.chevron_right_rounded,
                  size: 18,
                  color: context.colorScheme.onSurfaceVariant,
                ),
              ],
            ),
            const SizedBox(height: 6),
            AppProgressBar(
              progress: (row.achievementPercent / 100).clamp(0.0, 1.0),
              color: color,
              semanticLabel: '${row.name} achievement',
            ),
          ],
        ),
      ),
    );
  }
}

class _HeroInlineStat extends StatelessWidget {
  const _HeroInlineStat({
    required this.label,
    required this.value,
  });

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final textTheme = context.textTheme;
    final colorScheme = context.colorScheme;
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              value,
              style: textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: textTheme.labelSmall?.copyWith(
                color: colorScheme.onSurfaceVariant,
                letterSpacing: 0.7,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
