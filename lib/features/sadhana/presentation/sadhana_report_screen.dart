import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/constants/app_tokens.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/responsive.dart';
import '../../../shared/widgets/widgets.dart';
import '../data/sadhana_analytics_repository.dart';
import '../domain/sadhana_analytics_models.dart';
import '../domain/sadhana_models.dart';
import 'widgets/sadhana_analytics_charts.dart';

/// Clean In-App Weekly / Monthly Sadhana Report Screen (Phase 2).
class SadhanaReportScreen extends ConsumerStatefulWidget {
  const SadhanaReportScreen({
    super.key,
    this.devoteeId,
    this.devoteeName,
    this.devoteeGroupName,
  });

  final String? devoteeId;
  final String? devoteeName;
  final String? devoteeGroupName;

  @override
  ConsumerState<SadhanaReportScreen> createState() => _SadhanaReportScreenState();
}

class _SadhanaReportScreenState extends ConsumerState<SadhanaReportScreen> {
  bool _monthlyMode = false;
  bool _isLoading = true;
  String? _errorMessage;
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
    });
    final groupName = widget.devoteeGroupName ?? ref.read(currentSadhanaGroupNameProvider);
    final period = _monthlyMode
        ? AnalyticsPeriod.sixMonths
        : AnalyticsPeriod.threeMonths;
    final repo = ref.read(sadhanaAnalyticsRepositoryProvider);
    final result = widget.devoteeId != null
        ? await repo.fetchDevoteeAnalytics(
            devoteeId: widget.devoteeId!,
            period: period,
            groupName: groupName,
          )
        : await repo.fetchAnalytics(period: period, groupName: groupName);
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
          _isLoading = false;
        });
    }
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = context.textTheme;
    final colorScheme = context.colorScheme;
    final accents = context.accentColors;
    final snapshot = _snapshot;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.devoteeName != null
              ? '${widget.devoteeName} • Report'
              : 'Sadhana Report',
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
        child: ResponsiveConstrainedBox(
          maxWidth: AppBreakpoints.readableContentMaxWidth,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SegmentedButton<bool>(
                segments: const [
                  ButtonSegment(value: false, label: Text('Weekly Report')),
                  ButtonSegment(value: true, label: Text('Monthly Report')),
                ],
                selected: {_monthlyMode},
                onSelectionChanged: (s) {
                  setState(() => _monthlyMode = s.first);
                  _load();
                },
              ),
              const SizedBox(height: AppSpacing.md),
              if (_isLoading && snapshot == null)
                const AppSkeletonList(itemCount: 3, itemHeight: 120)
              else if (_errorMessage != null && snapshot == null)
                AppErrorState(message: _errorMessage!, onRetry: _load)
              else if (snapshot != null) ...[
                AppBentoCard(
                  radius: AppRadius.cardLg,
                  accent: accents.blue,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _monthlyMode
                            ? '6-Month Sadhana Summary'
                            : 'Recent Locked-Weeks Summary',
                        style: textTheme.titleLarge,
                      ),
                      const SizedBox(height: AppSpacing.xxs),
                      Text(
                        '${snapshot.groupName} • Config ${snapshot.configVersion}',
                        style: textTheme.bodySmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.md),
                      PillarContributionDonut(
                        bodyPercent: snapshot.bodyPercent,
                        soulPercent: snapshot.soulPercent,
                        studiesPercent: snapshot.studiesPercent,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.bentoGap),
                AppBentoCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Consistency Summary', style: textTheme.titleMedium),
                      const SizedBox(height: AppSpacing.sm),
                      _ReportMetricRow(
                        label: 'Consistency %',
                        value: '${snapshot.kpis.consistencyPercent.toStringAsFixed(1)}%',
                      ),
                      _ReportMetricRow(
                        label: 'On-time submissions',
                        value: '${snapshot.kpis.onTimeSubmissions}',
                      ),
                      _ReportMetricRow(
                        label: 'Late submissions (0 card marks)',
                        value: '${snapshot.kpis.lateSubmissions}',
                      ),
                      _ReportMetricRow(
                        label: 'Missed days',
                        value: '${snapshot.kpis.missedDays}',
                      ),
                      _ReportMetricRow(
                        label: 'Current / Longest streak',
                        value:
                            '${snapshot.kpis.currentStreakDays}d / ${snapshot.kpis.longestStreakDays}d',
                      ),
                      _ReportMetricRow(
                        label: 'Most consistent weekday',
                        value: snapshot.mostConsistentWeekday,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.bentoGap),
                AppBentoCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _monthlyMode ? 'Monthly History' : 'Locked Weeks',
                        style: textTheme.titleMedium,
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      if (_monthlyMode)
                        ...snapshot.monthlyPoints.reversed.map(
                          (m) => _ReportMetricRow(
                            label: '${m.monthLabel} (${m.eligibleLockedWeeks} wks)',
                            value:
                                '${m.overallPercent.toStringAsFixed(1)}% • Cons ${m.consistencyPercent.round()}%',
                          ),
                        )
                      else
                        ...snapshot.lockedWeeks.reversed.map(
                          (w) => _ReportMetricRow(
                            label: '${w.label} (Locked)',
                            value:
                                '${w.finalPercent.toStringAsFixed(1)}%  B:${w.bodyPercent.round()} S:${w.soulPercent.round()} St:${w.studiesPercent.round()}',
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.bentoGap),
                AppBentoCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Key Takeaways', style: textTheme.titleMedium),
                      const SizedBox(height: AppSpacing.xs),
                      ...snapshot.insights.map(
                        (i) => Padding(
                          padding: const EdgeInsets.only(bottom: AppSpacing.xs),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${i.kind.label}: ${i.title}',
                                style: textTheme.titleSmall,
                              ),
                              Text(
                                i.description,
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
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _ReportMetricRow extends StatelessWidget {
  const _ReportMetricRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(child: Text(label, style: context.textTheme.bodyMedium)),
          Text(
            value,
            style: context.textTheme.labelLarge?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}
