import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/constants/app_tokens.dart';
import '../../../core/session/session_controller.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/date_time_utils.dart';
import '../../../core/utils/responsive.dart';
import '../../../shared/widgets/widgets.dart';
import '../data/mock_leaderboard_repository.dart';
import '../domain/leaderboard_models.dart';
import 'leaderboard_controller.dart';

/// Weekly and monthly group & combined leaderboards styled with dark-first
/// bento cards and consistent per-group accent colours.
///
/// Enforces:
/// - Competition ranking (`1, 2, 2, 4, 5`) with ties crossing rank 5 included.
/// - **SRS 10.5:** Devotees see Top 5 only; Preachers can toggle Full Rankings.
/// - **SRS 6:** Displays only `rank`, `devoteeName`, `uniqueId`, `groupName`, `score`.
/// - `TODO`: Percentage / Consistency toggle awaits `metricType` in `openapi.yaml`.
class LeaderboardsScreen extends ConsumerWidget {
  const LeaderboardsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(leaderboardControllerProvider);
    final controller = ref.read(leaderboardControllerProvider.notifier);
    final user = ref.watch(currentUserProvider);
    final isPreacher = user?.isPreacher ?? false;

    return RefreshIndicator(
      onRefresh: controller.refresh,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
        child: ResponsiveConstrainedBox(
          maxWidth: AppBreakpoints.readableContentMaxWidth,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (state.mySummary != null) ...[
                _MyRankingsCard(summary: state.mySummary!),
                const SizedBox(height: AppSpacing.bentoGap),
              ],
              _LeaderboardFiltersCard(
                state: state,
                isPreacher: isPreacher,
                onScopeChanged: controller.setScope,
                onPeriodChanged: controller.setPeriod,
                onGroupChanged: controller.setGroup,
                onPreviousPeriod: controller.goPreviousPeriod,
                onNextPeriod: controller.goNextPeriod,
                onToggleFull: controller.toggleFullRankings,
              ),
              const SizedBox(height: AppSpacing.md),
              if (state.isLoading && state.entries.isEmpty)
                const AppSkeletonList(
                  itemCount: 5,
                  itemHeight: 76,
                  semanticLabel: 'Loading leaderboard rankings',
                )
              else if (state.errorMessage != null && state.entries.isEmpty)
                AppErrorState(
                  message: state.errorMessage!,
                  isOffline: state.isOffline,
                  onRetry: controller.refresh,
                )
              else if (state.entries.isEmpty)
                const AppEmptyState(
                  icon: Icons.leaderboard_outlined,
                  title: 'No locked rankings yet',
                  message:
                      'Rankings update automatically after weekly scores permanently lock at Tuesday 12:00 AM IST.',
                )
              else ...[
                _RankingHeaderNote(
                  periodLabel: state.board?.periodLabel ?? '',
                  isMonthly: state.period == LeaderboardPeriod.monthly,
                  isFullView: state.showFullRankings && isPreacher,
                  entryCount: state.entries.length,
                ),
                const SizedBox(height: AppSpacing.sm),
                ListView.separated(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: state.entries.length,
                  separatorBuilder: (_, _) =>
                      const SizedBox(height: AppSpacing.xs),
                  itemBuilder: (context, index) {
                    final entry = state.entries[index];
                    final isMe = user != null && entry.uniqueId == user.uniqueId;
                    return _LeaderboardRowCard(
                      entry: entry,
                      isCurrentUser: isMe,
                    );
                  },
                ),
                if (state.showFullRankings &&
                    isPreacher &&
                    state.hasNextPage) ...[
                  const SizedBox(height: AppSpacing.md),
                  AppSecondaryButton(
                    label: 'Load More Rankings',
                    icon: Icons.expand_more,
                    isLoading: state.isLoadingMore,
                    onPressed: controller.loadMore,
                  ),
                ],
                const SizedBox(height: AppSpacing.md),
                Text(
                  isPreacher
                      ? 'Competition ranking (1, 2, 2, 4). Scores update after Tuesday 12:00 AM IST lock.'
                      : 'Showing Top 5 (including ties at rank 5). Full rankings are available to preachers only (SRS 10.5).',
                  style: context.textTheme.bodySmall,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: AppSpacing.xxs),
                Text(
                  'TODO: Percentage / Consistency switcher awaits metricType in openapi.yaml.',
                  style: context.textTheme.bodySmall,
                  textAlign: TextAlign.center,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _MyRankingsCard extends StatelessWidget {
  const _MyRankingsCard({required this.summary});

  final MyLeaderboardSummary summary;

  @override
  Widget build(BuildContext context) {
    final accents = context.accentColors;

    String formatRank(LeaderboardEntry? e) => e != null ? '#${e.rank}' : '—';
    String? formatScore(LeaderboardEntry? e) =>
        e != null ? 'Score ${e.score.toStringAsFixed(1)}' : null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('My Rankings', style: context.textTheme.titleMedium),
        const SizedBox(height: AppSpacing.xs),
        LayoutBuilder(
          builder: (context, constraints) {
            final stack = constraints.maxWidth < 300;
            final t1 = AppStatTile(
              label: 'Weekly Group',
              value: formatRank(summary.weeklyGroupRank),
              subtitle: formatScore(summary.weeklyGroupRank),
              accent: accents.blue,
            );
            final t2 = AppStatTile(
              label: 'Weekly Combined',
              value: formatRank(summary.weeklyCombinedRank),
              subtitle: formatScore(summary.weeklyCombinedRank),
              accent: accents.orange,
            );
            final t3 = AppStatTile(
              label: 'Monthly Group',
              value: formatRank(summary.monthlyGroupRank),
              subtitle: formatScore(summary.monthlyGroupRank),
              accent: accents.purple,
            );
            final t4 = AppStatTile(
              label: 'Monthly Combined',
              value: formatRank(summary.monthlyCombinedRank),
              subtitle: formatScore(summary.monthlyCombinedRank),
              accent: accents.green,
            );

            if (stack) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  t1,
                  const SizedBox(height: AppSpacing.bentoGap),
                  t2,
                  const SizedBox(height: AppSpacing.bentoGap),
                  t3,
                  const SizedBox(height: AppSpacing.bentoGap),
                  t4,
                ],
              );
            }
            return Column(
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: t1),
                    const SizedBox(width: AppSpacing.bentoGap),
                    Expanded(child: t2),
                  ],
                ),
                const SizedBox(height: AppSpacing.bentoGap),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: t3),
                    const SizedBox(width: AppSpacing.bentoGap),
                    Expanded(child: t4),
                  ],
                ),
              ],
            );
          },
        ),
      ],
    );
  }
}

class _LeaderboardFiltersCard extends StatelessWidget {
  const _LeaderboardFiltersCard({
    required this.state,
    required this.isPreacher,
    required this.onScopeChanged,
    required this.onPeriodChanged,
    required this.onGroupChanged,
    required this.onPreviousPeriod,
    required this.onNextPeriod,
    required this.onToggleFull,
  });

  final LeaderboardState state;
  final bool isPreacher;
  final ValueChanged<LeaderboardScope> onScopeChanged;
  final ValueChanged<LeaderboardPeriod> onPeriodChanged;
  final ValueChanged<String> onGroupChanged;
  final VoidCallback onPreviousPeriod;
  final VoidCallback onNextPeriod;
  final ValueChanged<bool> onToggleFull;

  @override
  Widget build(BuildContext context) {
    final periodTitle = state.period == LeaderboardPeriod.weekly
        ? AppDateTimeUtils.formatWeekRange(state.weekStartDate)
        : AppDateTimeUtils.formatMonthFriendly(state.monthDate);
    final canGoNext = state.period == LeaderboardPeriod.weekly
        ? state.canGoNextWeek
        : state.canGoNextMonth;

    return AppBentoCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: AppSpacing.xs,
            runSpacing: AppSpacing.xs,
            children: [
              for (final scope in LeaderboardScope.values)
                ChoiceChip(
                  label: Text(scope.label),
                  selected: state.scope == scope,
                  onSelected: (_) => onScopeChanged(scope),
                ),
              for (final period in LeaderboardPeriod.values)
                ChoiceChip(
                  label: Text(period.label),
                  selected: state.period == period,
                  onSelected: (_) => onPeriodChanged(period),
                ),
            ],
          ),
          if (isPreacher && state.scope == LeaderboardScope.group) ...[
            const SizedBox(height: AppSpacing.sm),
            Wrap(
              spacing: AppSpacing.xs,
              runSpacing: AppSpacing.xs,
              children: [
                for (final group in MockLeaderboardRepository.groups)
                  Builder(
                    builder: (context) {
                      final groupAccent =
                          context.accentColors.forGroup(group.name);
                      final isSelected = state.selectedGroupId == group.id;
                      return FilterChip(
                        label: Text(group.name),
                        selected: isSelected,
                        selectedColor: groupAccent.tint,
                        side: BorderSide(
                          color: isSelected
                              ? groupAccent.foreground
                              : context.colorScheme.outlineVariant,
                        ),
                        onSelected: (_) => onGroupChanged(group.id),
                      );
                    },
                  ),
              ],
            ),
          ],
          const SizedBox(height: AppSpacing.sm),
          Row(
            children: [
              IconButton(
                tooltip: 'Previous ${state.period.label.toLowerCase()}',
                onPressed: onPreviousPeriod,
                icon: const Icon(Icons.chevron_left),
              ),
              Expanded(
                child: Text(
                  periodTitle,
                  style: context.textTheme.titleMedium,
                  textAlign: TextAlign.center,
                ),
              ),
              IconButton(
                tooltip: canGoNext
                    ? 'Next ${state.period.label.toLowerCase()}'
                    : 'Latest locked period',
                onPressed: canGoNext ? onNextPeriod : null,
                icon: const Icon(Icons.chevron_right),
              ),
            ],
          ),
          if (isPreacher) ...[
            const SizedBox(height: AppSpacing.xs),
            SwitchListTile.adaptive(
              contentPadding: EdgeInsets.zero,
              title: Text(
                'Show Full Rankings',
                style: context.textTheme.bodyMedium,
              ),
              subtitle: Text(
                'Preacher monitoring scope (off shows Top 5 + ties)',
                style: context.textTheme.bodySmall,
              ),
              value: state.showFullRankings,
              onChanged: onToggleFull,
            ),
          ],
        ],
      ),
    );
  }
}

class _RankingHeaderNote extends StatelessWidget {
  const _RankingHeaderNote({
    required this.periodLabel,
    required this.isMonthly,
    required this.isFullView,
    required this.entryCount,
  });

  final String periodLabel;
  final bool isMonthly;
  final bool isFullView;
  final int entryCount;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: AppSpacing.xs,
      runSpacing: AppSpacing.xs,
      children: [
        AppStatusChip(
          label: isFullView ? 'Full Scope ($entryCount)' : 'Top 5 & Ties',
          tone: AppStatusTone.info,
          icon: Icons.emoji_events_outlined,
        ),
        Text(
          isMonthly ? '$periodLabel • Locked weekly avg' : periodLabel,
          style: context.textTheme.bodySmall,
        ),
      ],
    );
  }
}

class _LeaderboardRowCard extends StatelessWidget {
  const _LeaderboardRowCard({
    required this.entry,
    required this.isCurrentUser,
  });

  final LeaderboardEntry entry;
  final bool isCurrentUser;

  @override
  Widget build(BuildContext context) {
    final textTheme = context.textTheme;
    final colorScheme = context.colorScheme;
    final accents = context.accentColors;
    final groupAccent = accents.forGroup(entry.groupName);
    final isTopThree = entry.rank <= 3;

    return Semantics(
      label:
          'Rank ${entry.rank}, ${entry.devoteeName}, ${entry.uniqueId}, ${entry.groupName}, score ${entry.score.toStringAsFixed(1)}',
      child: ExcludeSemantics(
        child: AppBentoCard(
          radius: AppRadius.cardSm,
          accent: isCurrentUser ? groupAccent : null,
          borderColor:
              isCurrentUser ? groupAccent.foreground.withValues(alpha: 0.6) : null,
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Row(
            children: [
              DecoratedBox(
                decoration: BoxDecoration(
                  color: isTopThree
                      ? accents.yellow.tint
                      : colorScheme.surfaceContainerHigh,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: isTopThree
                        ? accents.yellow.foreground.withValues(alpha: 0.5)
                        : colorScheme.outlineVariant,
                    width: AppBorder.hairline,
                  ),
                ),
                child: SizedBox(
                  width: 40,
                  height: 40,
                  child: Center(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        '#${entry.rank}',
                        style: textTheme.labelLarge?.copyWith(
                          color: isTopThree
                              ? accents.yellow.foreground
                              : colorScheme.onSurface,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isCurrentUser
                          ? '${entry.devoteeName} (You)'
                          : entry.devoteeName,
                      style: textTheme.titleMedium,
                    ),
                    const SizedBox(height: AppSpacing.xxs),
                    Wrap(
                      spacing: AppSpacing.xs,
                      runSpacing: AppSpacing.xxs,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(entry.uniqueId, style: textTheme.bodySmall),
                        DecoratedBox(
                          decoration: BoxDecoration(
                            color: groupAccent.tint,
                            borderRadius: BorderRadius.circular(AppRadius.full),
                            border: Border.all(
                              color: groupAccent.foreground
                                  .withValues(alpha: 0.4),
                            ),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: AppSpacing.xs,
                              vertical: 2,
                            ),
                            child: Text(
                              entry.groupName,
                              style: textTheme.labelSmall?.copyWith(
                                letterSpacing: 0.2,
                                color: groupAccent.foreground,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              Text(
                entry.score.toStringAsFixed(1),
                style: textTheme.titleLarge?.copyWith(
                  color: isCurrentUser
                      ? groupAccent.foreground
                      : colorScheme.onSurface,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
