import 'dart:math' as math;

import '../domain/sadhana_analytics_models.dart';
import '../domain/sadhana_models.dart';
import 'sadhana_analytics_repository.dart';

/// Realistic mock implementation for phone preview (`USE_MOCK=true`).
///
/// Respects business rules:
/// - Omits `STUDY_HOURS` automatically for `Yudhishtir`.
/// - Excludes incomplete current week from finalized weekly/monthly averages.
/// - Late entries count toward consistency but carry 0 card-filling marks.
class MockSadhanaAnalyticsRepository implements SadhanaAnalyticsRepository {
  @override
  Future<SadhanaResult<SadhanaAnalyticsSnapshot>> fetchDevoteeAnalytics({
    required String devoteeId,
    required AnalyticsPeriod period,
    String? groupName,
  }) {
    return fetchAnalytics(period: period, groupName: groupName);
  }

  @override
  Future<SadhanaResult<SadhanaAnalyticsSnapshot>> fetchAnalytics({
    required AnalyticsPeriod period,
    String? groupName,
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 220));

    final effectiveGroup = (groupName == null || groupName.trim().isEmpty)
        ? 'Arjuna'
        : groupName.trim();
    final isYudhishtir = effectiveGroup.toLowerCase().contains('yudhishtir') ||
        effectiveGroup.toLowerCase().contains('yuddhisthir');

    final shift = switch (period) {
      AnalyticsPeriod.fourWeeks => 2.4,
      AnalyticsPeriod.eightWeeks => 0.0,
      AnalyticsPeriod.twelveWeeks => -1.8,
      AnalyticsPeriod.sixMonths => -3.5,
    };

    double clampPct(double value) => value.clamp(42.0, 99.0);

    final bodyPct = clampPct(82.6 + shift);
    final soulPct = clampPct(89.4 + shift * 0.7);
    final studiesPct = clampPct((isYudhishtir ? 78.2 : 73.5) + shift * 0.9);
    final overallPct = (bodyPct + soulPct + studiesPct) / 3.0;

    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    final dailyPoints = _buildDailyPoints(
      today: today,
      isYudhishtir: isYudhishtir,
      daysBack: 95,
    );

    final weeklyPoints = _buildWeeklyPoints(
      today: today,
      count: math.min(period.weekCount, 12),
      shift: shift,
    );

    final monthlyPoints = _buildMonthlyPoints(today: today, shift: shift);

    final wheelSlices = <AnalyticsWheelSlice>[
      AnalyticsWheelSlice(
        id: 'wake_up',
        title: 'Wake Up',
        shortLabel: 'Wake',
        pillar: AnalyticsSlicePillar.body,
        scorePercent: clampPct(86.0 + shift),
        deltaPercent: 4.5,
        summaryMetric: isYudhishtir ? '03:54 avg' : '04:01 avg',
        activityCodes: const ['WAKE_UP'],
        completedCount: 24,
        totalCount: 28,
      ),
      AnalyticsWheelSlice(
        id: 'sleep_rest',
        title: 'Sleep & Rest',
        shortLabel: 'Sleep',
        pillar: AnalyticsSlicePillar.body,
        scorePercent: clampPct(77.8 + shift),
        deltaPercent: -3.2,
        summaryMetric: '22:02 / 48m',
        activityCodes: const ['TO_BED', 'DAY_REST'],
        completedCount: 21,
        totalCount: 28,
      ),
      AnalyticsWheelSlice(
        id: 'japa',
        title: 'Japa',
        shortLabel: 'Japa',
        pillar: AnalyticsSlicePillar.soul,
        scorePercent: clampPct(92.4 + shift * 0.5),
        deltaPercent: 5.1,
        summaryMetric: '06:18 avg',
        activityCodes: const ['JAPA'],
        completedCount: 26,
        totalCount: 28,
      ),
      AnalyticsWheelSlice(
        id: 'reading',
        title: 'SP Book Reading',
        shortLabel: 'Reading',
        pillar: AnalyticsSlicePillar.soul,
        scorePercent: clampPct(84.2 + shift),
        deltaPercent: 2.8,
        summaryMetric: isYudhishtir ? '290/330m' : '235/270m',
        activityCodes: const ['SP_READING'],
        completedCount: 23,
        totalCount: 28,
      ),
      AnalyticsWheelSlice(
        id: 'hearing',
        title: 'Hearing',
        shortLabel: 'Hearing',
        pillar: AnalyticsSlicePillar.soul,
        scorePercent: clampPct(81.5 + shift * 0.8),
        deltaPercent: 1.9,
        summaryMetric: isYudhishtir ? '205/240m' : '152/180m',
        activityCodes: const ['LECTURE_HEARING', 'COMMON_HEARING'],
        completedCount: 22,
        totalCount: 28,
      ),
      AnalyticsWheelSlice(
        id: 'morning_program',
        title: 'Morning Program',
        shortLabel: 'Morning',
        pillar: AnalyticsSlicePillar.soul,
        scorePercent: clampPct(90.8 + shift * 0.6),
        deltaPercent: 3.4,
        summaryMetric: '25/28 on time',
        activityCodes: const ['MANGAL_ARTI', 'MORNING_CLASS', 'SHIKSHASHTAKAM'],
        completedCount: 25,
        totalCount: 28,
      ),
      AnalyticsWheelSlice(
        id: 'study_skills',
        title: isYudhishtir ? 'Skill Learning' : 'Study & Skills',
        shortLabel: isYudhishtir ? 'Skills' : 'Study',
        pillar: AnalyticsSlicePillar.studies,
        scorePercent: clampPct((isYudhishtir ? 74.0 : 68.5) + shift),
        deltaPercent: -2.1,
        summaryMetric: isYudhishtir ? '465/600m' : '22.5/30h',
        activityCodes: isYudhishtir
            ? const ['SKILL_LEARNING']
            : const ['STUDY_HOURS', 'SKILL_LEARNING'],
        completedCount: 19,
        totalCount: 28,
      ),
      AnalyticsWheelSlice(
        id: 'cleanliness',
        title: 'Cleanliness',
        shortLabel: 'Clean',
        pillar: AnalyticsSlicePillar.studies,
        scorePercent: clampPct(83.0 + shift * 0.6),
        deltaPercent: 1.2,
        summaryMetric: '24/28 days',
        activityCodes: const ['CLEANLINESS', 'CLEANING_AREA'],
        completedCount: 24,
        totalCount: 28,
      ),
      AnalyticsWheelSlice(
        id: 'card_filling',
        title: 'Card Filling',
        shortLabel: 'Card',
        pillar: AnalyticsSlicePillar.meta,
        scorePercent: clampPct(91.5 + shift * 0.4),
        deltaPercent: 6.0,
        summaryMetric: '25 on-time',
        activityCodes: const ['FILLING_CARD'],
        completedCount: 26,
        totalCount: 28,
      ),
    ];

    final activities = <ActivityAnalyticsRow>[
      ActivityAnalyticsRow(
        code: 'WAKE_UP',
        name: 'Wake Up',
        sliceId: 'wake_up',
        pillar: SadhanaCategory.body,
        achievementPercent: clampPct(86.0 + shift),
        consistencyPercent: 93.0,
        deltaPercent: 4.5,
        actualLabel: isYudhishtir ? '03:54 avg' : '04:01 avg',
        targetLabel: '< 03:55',
        distributionTitle: 'Actual wake-up times (last 28 days)',
        distribution: const [
          DistributionBucket(label: '<3:55', count: 11, isTarget: true),
          DistributionBucket(label: '4:00', count: 8),
          DistributionBucket(label: '4:05', count: 5),
          DistributionBucket(label: '4:15', count: 3),
          DistributionBucket(label: '>4:20', count: 1),
        ],
      ),
      ActivityAnalyticsRow(
        code: 'TO_BED',
        name: 'To Bed',
        sliceId: 'sleep_rest',
        pillar: SadhanaCategory.body,
        achievementPercent: clampPct(72.0 + shift),
        consistencyPercent: 89.0,
        deltaPercent: -4.2,
        actualLabel: '22:02 avg',
        targetLabel: '< 21:30',
        distributionTitle: 'Actual bedtime distribution',
        distribution: const [
          DistributionBucket(label: '<21:30', count: 6, isTarget: true),
          DistributionBucket(label: '21:45', count: 8),
          DistributionBucket(label: '22:00', count: 7),
          DistributionBucket(label: '22:15', count: 4),
          DistributionBucket(label: '>22:30', count: 3),
        ],
      ),
      ActivityAnalyticsRow(
        code: 'DAY_REST',
        name: 'Day Rest',
        sliceId: 'sleep_rest',
        pillar: SadhanaCategory.body,
        achievementPercent: clampPct(84.5 + shift * 0.8),
        consistencyPercent: 93.0,
        deltaPercent: 1.5,
        actualLabel: '48 min avg',
        targetLabel: '< 60 min',
        distributionTitle: 'Day rest duration (minutes)',
        distribution: const [
          DistributionBucket(label: '<30m', count: 9, isTarget: true),
          DistributionBucket(label: '30-60', count: 11, isTarget: true),
          DistributionBucket(label: '61-80', count: 5),
          DistributionBucket(label: '>80m', count: 3),
        ],
      ),
      ActivityAnalyticsRow(
        code: 'JAPA',
        name: 'Japa Completion',
        sliceId: 'japa',
        pillar: SadhanaCategory.soul,
        achievementPercent: clampPct(92.4 + shift * 0.5),
        consistencyPercent: 96.0,
        deltaPercent: 5.1,
        actualLabel: '06:18 avg',
        targetLabel: '< 06:30',
        distributionTitle: 'Japa completion time distribution',
        distribution: const [
          DistributionBucket(label: '<6:30', count: 19, isTarget: true),
          DistributionBucket(label: '10:00', count: 6),
          DistributionBucket(label: '13:00', count: 2),
          DistributionBucket(label: '>13:00', count: 1),
        ],
      ),
      ActivityAnalyticsRow(
        code: 'SP_READING',
        name: 'SP Book Reading',
        sliceId: 'reading',
        pillar: SadhanaCategory.soul,
        achievementPercent: clampPct(84.2 + shift),
        consistencyPercent: 92.0,
        deltaPercent: 2.8,
        actualLabel: isYudhishtir ? '290 min/wk' : '235 min/wk',
        targetLabel: isYudhishtir ? '330 min/wk' : '270 min/wk',
        targetProgress: isYudhishtir ? 290 / 330 : 235 / 270,
        distributionTitle: 'Weekly reading pace (mins)',
        distribution: const [
          DistributionBucket(label: 'W-3', count: 215),
          DistributionBucket(label: 'W-2', count: 228),
          DistributionBucket(label: 'W-1', count: 245, isTarget: true),
          DistributionBucket(label: 'Now', count: 235),
        ],
      ),
      ActivityAnalyticsRow(
        code: 'LECTURE_HEARING',
        name: 'Prescribed Lecture Hearing',
        sliceId: 'hearing',
        pillar: SadhanaCategory.soul,
        achievementPercent: clampPct(81.5 + shift * 0.8),
        consistencyPercent: 89.0,
        deltaPercent: 1.9,
        actualLabel: isYudhishtir ? '205 min/wk' : '152 min/wk',
        targetLabel: isYudhishtir ? '240 min/wk' : '180 min/wk',
        targetProgress: isYudhishtir ? 205 / 240 : 152 / 180,
      ),
      const ActivityAnalyticsRow(
        code: 'COMMON_HEARING',
        name: 'Common Hearing / Class',
        sliceId: 'hearing',
        pillar: SadhanaCategory.soul,
        achievementPercent: 87.5,
        consistencyPercent: 88.0,
        deltaPercent: 0.0,
        actualLabel: '7/8 weeks',
        targetLabel: '1 / week',
        targetProgress: 7 / 8,
      ),
      const ActivityAnalyticsRow(
        code: 'MANGAL_ARTI',
        name: 'Mangal Arti + NA + TA',
        sliceId: 'morning_program',
        pillar: SadhanaCategory.soul,
        achievementPercent: 93.0,
        consistencyPercent: 96.0,
        deltaPercent: 3.6,
        actualLabel: '25 on-time',
        targetLabel: 'On time daily',
        distributionTitle: 'Attendance status (last 28 days)',
        distribution: [
          DistributionBucket(label: 'On Time', count: 25, isTarget: true),
          DistributionBucket(label: 'Late', count: 2),
          DistributionBucket(label: 'Absent', count: 1),
        ],
      ),
      const ActivityAnalyticsRow(
        code: 'MORNING_CLASS',
        name: 'Morning Class',
        sliceId: 'morning_program',
        pillar: SadhanaCategory.soul,
        achievementPercent: 88.0,
        consistencyPercent: 93.0,
        deltaPercent: 2.2,
        actualLabel: '23 on-time',
        targetLabel: 'On time daily',
      ),
      const ActivityAnalyticsRow(
        code: 'SHIKSHASHTAKAM',
        name: 'Shikshashtakam Reporting',
        sliceId: 'morning_program',
        pillar: SadhanaCategory.soul,
        achievementPercent: 91.0,
        consistencyPercent: 96.0,
        deltaPercent: 4.1,
        actualLabel: '24 on-time',
        targetLabel: 'Avoid -5 absent',
      ),
      if (!isYudhishtir)
        const ActivityAnalyticsRow(
          code: 'STUDY_HOURS',
          name: 'Study / Working Hours',
          sliceId: 'study_skills',
          pillar: SadhanaCategory.studiesAndCleanliness,
          achievementPercent: 75.0,
          consistencyPercent: 86.0,
          deltaPercent: -1.8,
          actualLabel: '22.5 hrs/wk',
          targetLabel: '30 hrs/wk',
          targetProgress: 22.5 / 30,
        ),
      const ActivityAnalyticsRow(
        code: 'SKILL_LEARNING',
        name: 'Skill Learning',
        sliceId: 'study_skills',
        pillar: SadhanaCategory.studiesAndCleanliness,
        achievementPercent: 66.0,
        consistencyPercent: 79.0,
        deltaPercent: -2.4,
        actualLabel: '465 min/wk',
        targetLabel: '600 min/wk',
        targetProgress: 465 / 600,
      ),
      const ActivityAnalyticsRow(
        code: 'CLEANLINESS',
        name: 'Cleanliness',
        sliceId: 'cleanliness',
        pillar: SadhanaCategory.studiesAndCleanliness,
        achievementPercent: 85.0,
        consistencyPercent: 93.0,
        deltaPercent: 1.4,
        actualLabel: '24/28 days',
        targetLabel: 'Daily',
      ),
      const ActivityAnalyticsRow(
        code: 'CLEANING_AREA',
        name: 'Cleaning Allotted Area',
        sliceId: 'cleanliness',
        pillar: SadhanaCategory.studiesAndCleanliness,
        achievementPercent: 81.0,
        consistencyPercent: 89.0,
        deltaPercent: 0.8,
        actualLabel: '23/28 days',
        targetLabel: 'Daily',
      ),
      const ActivityAnalyticsRow(
        code: 'FILLING_CARD',
        name: 'Filling Sadhana Card',
        sliceId: 'card_filling',
        pillar: SadhanaCategory.studiesAndCleanliness,
        achievementPercent: 91.5,
        consistencyPercent: 96.4,
        deltaPercent: 6.0,
        actualLabel: '25 on-time',
        targetLabel: '5 marks/day',
        distributionTitle: 'Card submission timeliness (28 days)',
        distribution: [
          DistributionBucket(label: 'On Time', count: 25, isTarget: true),
          DistributionBucket(label: 'Late (0m)', count: 2),
          DistributionBucket(label: 'Missed', count: 1),
        ],
      ),
    ];

    final rankHistory = <RankHistoryPoint>[
      const RankHistoryPoint(periodLabel: 'W1', rank: 6, totalParticipants: 28),
      const RankHistoryPoint(periodLabel: 'W2', rank: 5, totalParticipants: 28),
      const RankHistoryPoint(periodLabel: 'W3', rank: 4, totalParticipants: 28),
      const RankHistoryPoint(periodLabel: 'W4', rank: 4, totalParticipants: 29),
      const RankHistoryPoint(periodLabel: 'W5', rank: 3, totalParticipants: 29),
      const RankHistoryPoint(periodLabel: 'W6', rank: 2, totalParticipants: 30),
    ];

    final insights = <AnalyticsInsight>[
      const AnalyticsInsight(
        kind: AnalyticsInsightKind.achievement,
        title: 'Strong Soul Pillar',
        description:
            'Soul has stayed above 85% across your last 4 locked weeks, led by Japa (92.4%) and Morning Program (90.8%).',
        relatedSliceId: 'japa',
      ),
      const AnalyticsInsight(
        kind: AnalyticsInsightKind.observation,
        title: 'Late Bedtime Pattern',
        description:
            'On days you slept after 22:15, your average Wake Up drifted 34 minutes later the next morning.',
        relatedSliceId: 'sleep_rest',
      ),
      AnalyticsInsight(
        kind: AnalyticsInsightKind.recommendation,
        title: isYudhishtir
            ? 'Lift Skill Learning Pace'
            : 'Boost Studies & Cleanliness',
        description: isYudhishtir
            ? 'Adding 20 minutes/day of Skill Learning moves you comfortably past the 600 min/week target.'
            : 'Closing the 7.5 hr Study gap and hitting Skill Learning targets will lift your final score the fastest.',
        relatedSliceId: 'study_skills',
      ),
    ];

    final onTime = dailyPoints
        .where((d) => d.submissionState == DaySubmissionState.onTime)
        .length;
    final late = dailyPoints
        .where((d) => d.submissionState == DaySubmissionState.late)
        .length;
    final missed = dailyPoints
        .where((d) => d.submissionState == DaySubmissionState.missed)
        .length;

    return SadhanaSuccess(
      SadhanaAnalyticsSnapshot(
        period: period,
        groupName: effectiveGroup,
        configVersion: 'v2.1',
        mostConsistentWeekday: 'Tuesday',
        kpis: AnalyticsKpiData(
          overallSadhanaPercent: overallPct,
          consistencyPercent: ((onTime + late) / math.max(1, onTime + late + missed)) * 100,
          currentStreakDays: 12,
          longestStreakDays: 21,
          weeklyAveragePercent: clampPct(overallPct - 1.1),
          monthlyAveragePercent: clampPct(overallPct - 2.3),
          bestCategoryLabel: 'Soul',
          bestCategoryPercent: soulPct,
          improvementDeltaPercent: 4.2,
          completedLockedWeeks: weeklyPoints.where((w) => w.locked).length,
          onTimeSubmissions: onTime,
          lateSubmissions: late,
          missedDays: missed,
        ),
        bodyPercent: bodyPct,
        soulPercent: soulPct,
        studiesPercent: studiesPct,
        wheelSlices: wheelSlices,
        weeklyPoints: weeklyPoints,
        monthlyPoints: monthlyPoints,
        dailyPoints: dailyPoints,
        activities: activities,
        rankHistory: rankHistory,
        insights: insights,
      ),
    );
  }

  List<WeeklyScorePoint> _buildWeeklyPoints({
    required DateTime today,
    required int count,
    required double shift,
  }) {
    final monday = today.subtract(Duration(days: today.weekday - 1));
    final list = <WeeklyScorePoint>[];
    for (var i = count - 1; i >= 0; i--) {
      final start = monday.subtract(Duration(days: 7 * i));
      final wave = math.sin(i * 0.9) * 5.2;
      final trend = (count - 1 - i) * 0.7;
      final body = (78.0 + shift + wave + trend).clamp(58.0, 96.0);
      final soul = (85.0 + shift + wave * 0.7 + trend).clamp(64.0, 98.0);
      final studies = (69.0 + shift + wave * 1.1 + trend).clamp(50.0, 92.0);
      list.add(
        WeeklyScorePoint(
          weekStartDate: start,
          label: 'W${count - i}',
          locked: i != 0,
          finalPercent: (body + soul + studies) / 3.0,
          bodyPercent: body,
          soulPercent: soul,
          studiesPercent: studies,
        ),
      );
    }
    return list;
  }

  List<MonthlyScorePoint> _buildMonthlyPoints({
    required DateTime today,
    required double shift,
  }) {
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
    final list = <MonthlyScorePoint>[];
    for (var i = 5; i >= 0; i--) {
      final dt = DateTime(today.year, today.month - i, 1);
      final growth = (5 - i) * 2.1;
      final body = (74.0 + shift * 0.5 + growth).clamp(58.0, 95.0);
      final soul = (81.0 + shift * 0.5 + growth).clamp(65.0, 97.0);
      final studies = (64.0 + shift * 0.5 + growth).clamp(52.0, 91.0);
      list.add(
        MonthlyScorePoint(
          monthLabel: names[dt.month - 1],
          overallPercent: (body + soul + studies) / 3.0,
          bodyPercent: body,
          soulPercent: soul,
          studiesPercent: studies,
          consistencyPercent: (84.0 + growth * 1.8).clamp(70.0, 98.0),
          eligibleLockedWeeks: i == 0 ? 3 : 4,
        ),
      );
    }
    return list;
  }

  List<DailyCalendarPoint> _buildDailyPoints({
    required DateTime today,
    required bool isYudhishtir,
    required int daysBack,
  }) {
    final points = <DailyCalendarPoint>[];
    final currentWeekMonday = today.subtract(Duration(days: today.weekday - 1));
    for (var i = daysBack; i >= 0; i--) {
      final date = today.subtract(Duration(days: i));
      final seed = (date.year * 31 + date.month * 17 + date.day * 13) % 100;
      final isToday = i == 0;
      final isLocked = date.isBefore(currentWeekMonday);

      DaySubmissionState state;
      if (isToday) {
        state = DaySubmissionState.pending;
      } else if (seed % 19 == 0) {
        state = DaySubmissionState.missed;
      } else if (seed % 11 == 0) {
        state = DaySubmissionState.late;
      } else {
        state = DaySubmissionState.onTime;
      }

      if (state == DaySubmissionState.missed) {
        points.add(
          DailyCalendarPoint(
            date: date,
            scorePercent: 0,
            submissionState: state,
            locked: isLocked,
            bodyPercent: 0,
            soulPercent: 0,
            studiesPercent: 0,
            cardFillingMarks: 0,
            comparisonNote:
                'No card submitted for this day. Missing days lower consistency and streak.',
            activities: const [],
          ),
        );
        continue;
      }

      final base = state == DaySubmissionState.pending
          ? 74.0
          : (58.0 + (seed % 38)).clamp(52.0, 97.0);
      final body = (base - 2 + (seed % 9)).clamp(45.0, 100.0);
      final soul = (base + 5 - (seed % 6)).clamp(55.0, 100.0);
      final studies = (base - 6 + (seed % 12)).clamp(40.0, 100.0);
      final overall = (body + soul + studies) / 3.0;
      final wakeMin = (seed % 28);
      final japaHour = seed % 5 == 0 ? 7 : 6;
      final japaMin = (seed % 45).toString().padLeft(2, '0');

      points.add(
        DailyCalendarPoint(
          date: date,
          scorePercent: overall,
          submissionState: state,
          locked: isLocked,
          bodyPercent: body,
          soulPercent: soul,
          studiesPercent: studies,
          cardFillingMarks: state == DaySubmissionState.onTime ? 5 : 0,
          submittedAtLabelIst: state == DaySubmissionState.pending
              ? 'Not finalized yet'
              : state == DaySubmissionState.late
                  ? '2 days late • 21:40 IST'
                  : 'Same day • 21:${(10 + seed % 45).toString().padLeft(2, '0')} IST',
          comparisonNote: wakeMin < 10
              ? 'Wake Up was ${12 - wakeMin} min earlier than your 30-day average.'
              : 'Bedtime after 22:00 correlated with slightly later morning Japa.',
          activities: [
            DayActivityInsight(
              activityCode: 'WAKE_UP',
              activityName: 'Wake Up',
              pillar: SadhanaCategory.body,
              rawValueLabel: '03:${(45 + wakeMin % 15).toString().padLeft(2, '0')}',
              marksEarned: wakeMin < 10 ? 25 : 20,
              maxMarks: 25,
            ),
            DayActivityInsight(
              activityCode: 'DAY_REST',
              activityName: 'Day Rest',
              pillar: SadhanaCategory.body,
              rawValueLabel: '${30 + (seed % 40)} min',
              marksEarned: seed % 3 == 0 ? 20 : 15,
              maxMarks: 25,
            ),
            DayActivityInsight(
              activityCode: 'JAPA',
              activityName: 'Japa',
              pillar: SadhanaCategory.soul,
              rawValueLabel: '0$japaHour:$japaMin',
              marksEarned: japaHour == 6 ? 25 : 20,
              maxMarks: 25,
            ),
            DayActivityInsight(
              activityCode: 'SP_READING',
              activityName: 'SP Book Reading',
              pillar: SadhanaCategory.soul,
              rawValueLabel: '${30 + (seed % 30)} min',
              marksEarned: 15,
              maxMarks: 17,
            ),
            DayActivityInsight(
              activityCode: 'MANGAL_ARTI',
              activityName: 'Mangal Arti + NA + TA',
              pillar: SadhanaCategory.soul,
              rawValueLabel: seed % 9 == 0 ? 'LATE' : 'ON_TIME',
              marksEarned: seed % 9 == 0 ? 2 : 5,
              maxMarks: 5,
            ),
            if (!isYudhishtir)
              DayActivityInsight(
                activityCode: 'STUDY_HOURS',
                activityName: 'Study / Working Hours',
                pillar: SadhanaCategory.studiesAndCleanliness,
                rawValueLabel: '${(3.0 + (seed % 4) * 0.5).toStringAsFixed(1)} hrs',
                marksEarned: 7,
                maxMarks: 8,
              ),
            DayActivityInsight(
              activityCode: 'CLEANLINESS',
              activityName: 'Cleanliness',
              pillar: SadhanaCategory.studiesAndCleanliness,
              rawValueLabel: seed % 7 == 0 ? 'No' : 'Yes',
              marksEarned: seed % 7 == 0 ? 0 : 5,
              maxMarks: 5,
              note: seed % 7 == 0 ? 'Missed — counts against daily score' : null,
            ),
          ],
        ),
      );
    }
    return points;
  }
}
