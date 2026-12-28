import 'package:dio/dio.dart';

import '../../../core/network/app_failure.dart';
import '../../../core/utils/date_time_utils.dart';
import '../domain/sadhana_analytics_models.dart';
import '../domain/sadhana_models.dart';
import 'sadhana_analytics_repository.dart';

/// Real Dio implementation calling the Spring Boot analytics endpoints:
/// - Devotee self-view: `GET /sadhana/me/analytics`
/// - Preacher read-only view: `GET /preacher/devotees/{devoteeId}/analytics`
class DioSadhanaAnalyticsRepository implements SadhanaAnalyticsRepository {
  DioSadhanaAnalyticsRepository(this._dio);

  final Dio _dio;

  String _periodToApi(AnalyticsPeriod period) => switch (period) {
        AnalyticsPeriod.fourWeeks => 'FOUR_WEEKS',
        AnalyticsPeriod.eightWeeks => 'EIGHT_WEEKS',
        AnalyticsPeriod.twelveWeeks => 'TWELVE_WEEKS',
        AnalyticsPeriod.sixMonths => 'SIX_MONTHS',
      };

  @override
  Future<SadhanaResult<SadhanaAnalyticsSnapshot>> fetchAnalytics({
    required AnalyticsPeriod period,
    String? groupName,
  }) {
    return _fetch(
      path: '/sadhana/me/analytics',
      period: period,
    );
  }

  @override
  Future<SadhanaResult<SadhanaAnalyticsSnapshot>> fetchDevoteeAnalytics({
    required String devoteeId,
    required AnalyticsPeriod period,
    String? groupName,
  }) {
    return _fetch(
      path: '/preacher/devotees/$devoteeId/analytics',
      period: period,
    );
  }

  Future<SadhanaResult<SadhanaAnalyticsSnapshot>> _fetch({
    required String path,
    required AnalyticsPeriod period,
  }) async {
    try {
      final response = await _dio.get<Map<String, dynamic>>(
        path,
        queryParameters: {'period': _periodToApi(period)},
      );
      final data = response.data?['data'] as Map<String, dynamic>?;
      if (data == null) {
        return const SadhanaError(
          ServerFailure(message: 'Empty analytics response from server.'),
        );
      }
      return SadhanaSuccess(_parseSnapshot(data, period));
    } on DioException catch (e) {
      return SadhanaError(AppFailure.fromDioException(e));
    } catch (e, st) {
      return SadhanaError(AppFailure.fromUnexpected(e, st, context: 'GET $path'));
    }
  }

  double _d(Object? v) => (v is num) ? v.toDouble() : 0.0;
  int _i(Object? v) => (v is num) ? v.toInt() : 0;

  AnalyticsSlicePillar _pillarFromApi(String? raw) => switch (raw?.toUpperCase()) {
        'BODY' => AnalyticsSlicePillar.body,
        'SOUL' => AnalyticsSlicePillar.soul,
        'STUDIES' => AnalyticsSlicePillar.studies,
        _ => AnalyticsSlicePillar.meta,
      };

  SadhanaCategory _categoryFromApi(String? raw) => switch (raw?.toUpperCase()) {
        'BODY' => SadhanaCategory.body,
        'SOUL' => SadhanaCategory.soul,
        _ => SadhanaCategory.studiesAndCleanliness,
      };

  DaySubmissionState _submissionFromApi(String? raw) => switch (raw?.toUpperCase()) {
        'ON_TIME' => DaySubmissionState.onTime,
        'LATE' => DaySubmissionState.late,
        'PENDING' => DaySubmissionState.pending,
        'FUTURE' => DaySubmissionState.future,
        _ => DaySubmissionState.missed,
      };

  AnalyticsInsightKind _insightKindFromApi(String? raw) => switch (raw?.toUpperCase()) {
        'ACHIEVEMENT' => AnalyticsInsightKind.achievement,
        'OBSERVATION' => AnalyticsInsightKind.observation,
        _ => AnalyticsInsightKind.recommendation,
      };

  SadhanaAnalyticsSnapshot _parseSnapshot(
    Map<String, dynamic> json,
    AnalyticsPeriod period,
  ) {
    final k = (json['kpis'] as Map<String, dynamic>?) ?? const {};
    final slicesRaw = (json['wheelSlices'] as List<dynamic>?) ?? const [];
    final weeksRaw = (json['weeklyPoints'] as List<dynamic>?) ?? const [];
    final monthsRaw = (json['monthlyPoints'] as List<dynamic>?) ?? const [];
    final daysRaw = (json['dailyPoints'] as List<dynamic>?) ?? const [];
    final actsRaw = (json['activities'] as List<dynamic>?) ?? const [];
    final ranksRaw = (json['rankHistory'] as List<dynamic>?) ?? const [];
    final insightsRaw = (json['insights'] as List<dynamic>?) ?? const [];

    return SadhanaAnalyticsSnapshot(
      period: period,
      groupName: (json['groupName'] as String?) ?? 'Arjuna',
      configVersion: (json['configVersion'] as String?) ?? '',
      mostConsistentWeekday: (json['mostConsistentWeekday'] as String?) ?? 'Monday',
      bodyPercent: _d(json['bodyPercent']),
      soulPercent: _d(json['soulPercent']),
      studiesPercent: _d(json['studiesPercent']),
      kpis: AnalyticsKpiData(
        overallSadhanaPercent: _d(k['overallSadhanaPercent']),
        consistencyPercent: _d(k['consistencyPercent']),
        currentStreakDays: _i(k['currentStreakDays']),
        longestStreakDays: _i(k['longestStreakDays']),
        weeklyAveragePercent: _d(k['weeklyAveragePercent']),
        monthlyAveragePercent: _d(k['monthlyAveragePercent']),
        bestCategoryLabel: (k['bestCategoryLabel'] as String?) ?? 'Soul',
        bestCategoryPercent: _d(k['bestCategoryPercent']),
        improvementDeltaPercent: _d(k['improvementDeltaPercent']),
        completedLockedWeeks: _i(k['completedLockedWeeks']),
        onTimeSubmissions: _i(k['onTimeSubmissions']),
        lateSubmissions: _i(k['lateSubmissions']),
        missedDays: _i(k['missedDays']),
      ),
      wheelSlices: slicesRaw.whereType<Map<String, dynamic>>().map((s) {
        final codes = (s['activityCodes'] as List<dynamic>?) ?? const [];
        return AnalyticsWheelSlice(
          id: (s['id'] as String?) ?? '',
          title: (s['title'] as String?) ?? '',
          shortLabel: (s['shortLabel'] as String?) ?? '',
          pillar: _pillarFromApi(s['pillar'] as String?),
          scorePercent: _d(s['scorePercent']),
          deltaPercent: _d(s['deltaPercent']),
          summaryMetric: (s['summaryMetric'] as String?) ?? '',
          activityCodes: codes.whereType<String>().toList(),
          completedCount: _i(s['completedCount']),
          totalCount: _i(s['totalCount']),
        );
      }).toList(),
      weeklyPoints: weeksRaw.whereType<Map<String, dynamic>>().map((w) {
        return WeeklyScorePoint(
          weekStartDate: AppDateTimeUtils.parseApiDate(
            (w['weekStartDate'] as String?) ?? '2026-01-01',
          ),
          label: (w['label'] as String?) ?? '',
          locked: (w['locked'] as bool?) ?? false,
          finalPercent: _d(w['finalPercent']),
          bodyPercent: _d(w['bodyPercent']),
          soulPercent: _d(w['soulPercent']),
          studiesPercent: _d(w['studiesPercent']),
        );
      }).toList(),
      monthlyPoints: monthsRaw.whereType<Map<String, dynamic>>().map((m) {
        return MonthlyScorePoint(
          monthLabel: (m['monthLabel'] as String?) ?? '',
          overallPercent: _d(m['overallPercent']),
          bodyPercent: _d(m['bodyPercent']),
          soulPercent: _d(m['soulPercent']),
          studiesPercent: _d(m['studiesPercent']),
          consistencyPercent: _d(m['consistencyPercent']),
          eligibleLockedWeeks: _i(m['eligibleLockedWeeks']),
        );
      }).toList(),
      dailyPoints: daysRaw.whereType<Map<String, dynamic>>().map((d) {
        final dayActs = (d['activities'] as List<dynamic>?) ?? const [];
        return DailyCalendarPoint(
          date: AppDateTimeUtils.parseApiDate((d['date'] as String?) ?? '2026-01-01'),
          scorePercent: _d(d['scorePercent']),
          submissionState: _submissionFromApi(d['submissionState'] as String?),
          locked: (d['locked'] as bool?) ?? false,
          bodyPercent: _d(d['bodyPercent']),
          soulPercent: _d(d['soulPercent']),
          studiesPercent: _d(d['studiesPercent']),
          cardFillingMarks: _d(d['cardFillingMarks']),
          submittedAtLabelIst: d['submittedAtLabelIst'] as String?,
          comparisonNote: d['comparisonNote'] as String?,
          activities: dayActs.whereType<Map<String, dynamic>>().map((a) {
            return DayActivityInsight(
              activityCode: (a['activityCode'] as String?) ?? '',
              activityName: (a['activityName'] as String?) ?? '',
              pillar: _categoryFromApi(a['pillar'] as String?),
              rawValueLabel: (a['rawValueLabel'] as String?) ?? '',
              marksEarned: _d(a['marksEarned']),
              maxMarks: _d(a['maxMarks']),
              note: a['note'] as String?,
            );
          }).toList(),
        );
      }).toList(),
      activities: actsRaw.whereType<Map<String, dynamic>>().map((a) {
        final dist = (a['distribution'] as List<dynamic>?) ?? const [];
        return ActivityAnalyticsRow(
          code: (a['code'] as String?) ?? '',
          name: (a['name'] as String?) ?? '',
          sliceId: (a['sliceId'] as String?) ?? '',
          pillar: _categoryFromApi(a['pillar'] as String?),
          achievementPercent: _d(a['achievementPercent']),
          consistencyPercent: _d(a['consistencyPercent']),
          deltaPercent: _d(a['deltaPercent']),
          actualLabel: (a['actualLabel'] as String?) ?? '',
          targetLabel: (a['targetLabel'] as String?) ?? '',
          targetProgress: a['targetProgress'] is num ? _d(a['targetProgress']) : null,
          distributionTitle: a['distributionTitle'] as String?,
          distribution: dist.whereType<Map<String, dynamic>>().map((b) {
            return DistributionBucket(
              label: (b['label'] as String?) ?? '',
              count: _i(b['count']),
              isTarget: (b['isTarget'] as bool?) ?? false,
            );
          }).toList(),
        );
      }).toList(),
      rankHistory: ranksRaw.whereType<Map<String, dynamic>>().map((r) {
        return RankHistoryPoint(
          periodLabel: (r['periodLabel'] as String?) ?? '',
          rank: _i(r['rank']),
          totalParticipants: _i(r['totalParticipants']),
        );
      }).toList(),
      insights: insightsRaw.whereType<Map<String, dynamic>>().map((i) {
        return AnalyticsInsight(
          kind: _insightKindFromApi(i['kind'] as String?),
          title: (i['title'] as String?) ?? '',
          description: (i['description'] as String?) ?? '',
          relatedSliceId: i['relatedSliceId'] as String?,
        );
      }).toList(),
    );
  }
}
