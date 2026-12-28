import 'sadhana_models.dart';

/// Time window selector for the Sadhana analytical dashboard.
enum AnalyticsPeriod {
  fourWeeks('4W', 'Last 4 weeks', 4),
  eightWeeks('8W', 'Last 8 weeks', 8),
  twelveWeeks('12W', 'Last 12 weeks', 12),
  sixMonths('6M', 'Last 6 months', 26);

  const AnalyticsPeriod(this.shortLabel, this.label, this.weekCount);

  final String shortLabel;
  final String label;
  final int weekCount;
}

/// Visual pillar grouping for the 9-slice wheel (plus Card Filling meta).
enum AnalyticsSlicePillar {
  body('Body'),
  soul('Soul'),
  studies('Studies & Cleanliness'),
  meta('Discipline');

  const AnalyticsSlicePillar(this.label);

  final String label;
}

/// Submission state for a single calendar day.
enum DaySubmissionState {
  onTime('On time'),
  late('Late'),
  pending('Pending'),
  missed('Missed'),
  future('Upcoming');

  const DaySubmissionState(this.label);

  final String label;
}

/// Rule-based personal insight category.
enum AnalyticsInsightKind {
  achievement('Strength'),
  observation('Pattern'),
  recommendation('Next focus');

  const AnalyticsInsightKind(this.label);

  final String label;
}

/// One of the 9 thumb-friendly slices on the rotatable haptic Balance Wheel.
class AnalyticsWheelSlice {
  const AnalyticsWheelSlice({
    required this.id,
    required this.title,
    required this.shortLabel,
    required this.pillar,
    required this.scorePercent,
    required this.deltaPercent,
    required this.summaryMetric,
    required this.activityCodes,
    required this.completedCount,
    required this.totalCount,
  });

  final String id;
  final String title;
  final String shortLabel;
  final AnalyticsSlicePillar pillar;

  /// Server-calculated percentage (0..100).
  final double scorePercent;

  /// Change vs previous period (percentage points).
  final double deltaPercent;

  /// Compact metric text (e.g. "04:12 avg" or "255/300m").
  final String summaryMetric;

  /// Activity codes included inside this slice (dynamic per group).
  final List<String> activityCodes;
  final int completedCount;
  final int totalCount;
}

/// 8 KPI overview metrics (strictly server-calculated).
class AnalyticsKpiData {
  const AnalyticsKpiData({
    required this.overallSadhanaPercent,
    required this.consistencyPercent,
    required this.currentStreakDays,
    required this.longestStreakDays,
    required this.weeklyAveragePercent,
    required this.monthlyAveragePercent,
    required this.bestCategoryLabel,
    required this.bestCategoryPercent,
    required this.improvementDeltaPercent,
    required this.completedLockedWeeks,
    required this.onTimeSubmissions,
    required this.lateSubmissions,
    required this.missedDays,
  });

  final double overallSadhanaPercent;
  final double consistencyPercent;
  final int currentStreakDays;
  final int longestStreakDays;
  final double weeklyAveragePercent;
  final double monthlyAveragePercent;
  final String bestCategoryLabel;
  final double bestCategoryPercent;
  final double improvementDeltaPercent;
  final int completedLockedWeeks;
  final int onTimeSubmissions;
  final int lateSubmissions;
  final int missedDays;
}

/// Per-activity detail shown inside the Tap-a-Day Insight Sheet.
class DayActivityInsight {
  const DayActivityInsight({
    required this.activityCode,
    required this.activityName,
    required this.pillar,
    required this.rawValueLabel,
    required this.marksEarned,
    required this.maxMarks,
    this.note,
  });

  final String activityCode;
  final String activityName;
  final SadhanaCategory pillar;
  final String rawValueLabel;
  final double marksEarned;
  final double maxMarks;
  final String? note;
}

/// One calendar day used by both the Circular Ring Calendar & Heatmap.
class DailyCalendarPoint {
  const DailyCalendarPoint({
    required this.date,
    required this.scorePercent,
    required this.submissionState,
    required this.locked,
    required this.bodyPercent,
    required this.soulPercent,
    required this.studiesPercent,
    required this.cardFillingMarks,
    this.submittedAtLabelIst,
    this.comparisonNote,
    this.activities = const <DayActivityInsight>[],
  });

  final DateTime date;

  /// Server-calculated overall daily Sadhana % (0..100).
  final double scorePercent;
  final DaySubmissionState submissionState;
  final bool locked;
  final double bodyPercent;
  final double soulPercent;
  final double studiesPercent;
  final double cardFillingMarks;
  final String? submittedAtLabelIst;
  final String? comparisonNote;
  final List<DayActivityInsight> activities;
}

/// Weekly summary point for bar & grouped-pillar charts.
class WeeklyScorePoint {
  const WeeklyScorePoint({
    required this.weekStartDate,
    required this.label,
    required this.locked,
    required this.finalPercent,
    required this.bodyPercent,
    required this.soulPercent,
    required this.studiesPercent,
  });

  final DateTime weekStartDate;
  final String label;
  final bool locked;
  final double finalPercent;
  final double bodyPercent;
  final double soulPercent;
  final double studiesPercent;
}

/// Monthly summary point (excludes missing/incomplete weeks).
class MonthlyScorePoint {
  const MonthlyScorePoint({
    required this.monthLabel,
    required this.overallPercent,
    required this.bodyPercent,
    required this.soulPercent,
    required this.studiesPercent,
    required this.consistencyPercent,
    required this.eligibleLockedWeeks,
  });

  final String monthLabel;
  final double overallPercent;
  final double bodyPercent;
  final double soulPercent;
  final double studiesPercent;
  final double consistencyPercent;
  final int eligibleLockedWeeks;
}

/// Raw-value histogram bucket (e.g. Wake Up "< 04:00", "04:00-04:15", etc.).
class DistributionBucket {
  const DistributionBucket({
    required this.label,
    required this.count,
    this.isTarget = false,
  });

  final String label;
  final int count;
  final bool isTarget;
}

/// Activity row shown in the sortable table & inside each wheel slice detail.
class ActivityAnalyticsRow {
  const ActivityAnalyticsRow({
    required this.code,
    required this.name,
    required this.sliceId,
    required this.pillar,
    required this.achievementPercent,
    required this.consistencyPercent,
    required this.deltaPercent,
    required this.actualLabel,
    required this.targetLabel,
    this.targetProgress,
    this.distributionTitle,
    this.distribution = const <DistributionBucket>[],
  });

  final String code;
  final String name;
  final String sliceId;
  final SadhanaCategory pillar;
  final double achievementPercent;
  final double consistencyPercent;
  final double deltaPercent;
  final String actualLabel;
  final String targetLabel;

  /// Optional 0..1 progress for weekly-target activities (Reading, Hearing, Study, Skill).
  final double? targetProgress;
  final String? distributionTitle;
  final List<DistributionBucket> distribution;
}

/// Own leaderboard rank history point (privacy-safe: own rank only).
class RankHistoryPoint {
  const RankHistoryPoint({
    required this.periodLabel,
    required this.rank,
    required this.totalParticipants,
  });

  final String periodLabel;
  final int rank;
  final int totalParticipants;
}

/// Rule-based personal insight card.
class AnalyticsInsight {
  const AnalyticsInsight({
    required this.kind,
    required this.title,
    required this.description,
    required this.relatedSliceId,
  });

  final AnalyticsInsightKind kind;
  final String title;
  final String description;
  final String? relatedSliceId;
}

/// Complete server-returned payload for the Sadhana Analytical Dashboard.
class SadhanaAnalyticsSnapshot {
  const SadhanaAnalyticsSnapshot({
    required this.period,
    required this.groupName,
    required this.configVersion,
    required this.mostConsistentWeekday,
    required this.kpis,
    required this.bodyPercent,
    required this.soulPercent,
    required this.studiesPercent,
    required this.wheelSlices,
    required this.weeklyPoints,
    required this.monthlyPoints,
    required this.dailyPoints,
    required this.activities,
    required this.rankHistory,
    required this.insights,
  });

  final AnalyticsPeriod period;
  final String groupName;
  final String configVersion;
  final String mostConsistentWeekday;
  final AnalyticsKpiData kpis;
  final double bodyPercent;
  final double soulPercent;
  final double studiesPercent;
  final List<AnalyticsWheelSlice> wheelSlices;
  final List<WeeklyScorePoint> weeklyPoints;
  final List<MonthlyScorePoint> monthlyPoints;
  final List<DailyCalendarPoint> dailyPoints;
  final List<ActivityAnalyticsRow> activities;
  final List<RankHistoryPoint> rankHistory;
  final List<AnalyticsInsight> insights;

  List<ActivityAnalyticsRow> activitiesForSlice(String sliceId) {
    return activities.where((a) => a.sliceId == sliceId).toList();
  }

  List<WeeklyScorePoint> get lockedWeeks =>
      weeklyPoints.where((w) => w.locked).toList();
}
