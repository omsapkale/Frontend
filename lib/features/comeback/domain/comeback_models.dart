import 'package:flutter/foundation.dart';

/// Server-driven lifecycle states for the Comeback Mechanism.
enum ComebackStatus {
  active('ACTIVE'),
  inactive('INACTIVE'),
  returning('RETURNING'),
  inProgress('COMEBACK_IN_PROGRESS'),
  completed('COMEBACK_COMPLETED'),
  closedSuperseded('CLOSED_SUPERSEDED');

  const ComebackStatus(this.apiValue);
  final String apiValue;

  static ComebackStatus fromApi(String? value) {
    for (final s in values) {
      if (s.apiValue == value) return s;
    }
    return ComebackStatus.active;
  }
}

/// Optional UI-only starting focus chosen on the Welcome Back screen.
/// Targets, validation, and scoring remain unchanged on the server.
enum ComebackStartMode {
  completeSadhana('COMPLETE_SADHANA', 'Complete Sadhana'),
  oneActivity('ONE_ACTIVITY', 'One Activity');

  const ComebackStartMode(this.apiValue, this.label);
  final String apiValue;
  final String label;
}

/// Human-friendly labels for comeback milestones (0 points, separate from scoring).
const Map<String, String> kComebackMilestoneLabels = {
  'FIRST_RETURN': 'First Return',
  'FINDING_RHYTHM': 'Finding Rhythm',
  'RENEWED_DETERMINATION': 'Renewed Determination',
  'WEEK_OF_DEVOTION': 'A Week of Devotion',
};

@immutable
class ComebackStatusData {
  const ComebackStatusData({
    this.journeyId,
    required this.status,
    required this.showWelcomeScreen,
    this.inactivityThresholdDays = 3,
    this.lastActivityDate,
    this.journeyDay = 0,
    this.journeyMessage,
    this.consecutiveDaysCount = 0,
    this.completedMilestones = const [],
    this.totalPracticeDays = 0,
    this.previousWeeklyPercent,
    this.scriptureRefs = const ['BG 2.40', 'BG 6.40', 'BG 9.31', 'NOI 3', 'SB 1.2.6'],
  });

  final String? journeyId;
  final ComebackStatus status;
  final bool showWelcomeScreen;
  final int inactivityThresholdDays;
  final String? lastActivityDate;
  final int journeyDay;
  final String? journeyMessage;
  final int consecutiveDaysCount;
  final List<String> completedMilestones;
  final int totalPracticeDays;
  final double? previousWeeklyPercent;
  final List<String> scriptureRefs;

  bool get isInProgress =>
      status == ComebackStatus.inProgress && journeyDay >= 1 && journeyDay <= 7;

  ComebackStatusData copyWith({
    bool? showWelcomeScreen,
    ComebackStatus? status,
    int? journeyDay,
    String? journeyMessage,
    int? consecutiveDaysCount,
    List<String>? completedMilestones,
  }) {
    return ComebackStatusData(
      journeyId: journeyId,
      status: status ?? this.status,
      showWelcomeScreen: showWelcomeScreen ?? this.showWelcomeScreen,
      inactivityThresholdDays: inactivityThresholdDays,
      lastActivityDate: lastActivityDate,
      journeyDay: journeyDay ?? this.journeyDay,
      journeyMessage: journeyMessage ?? this.journeyMessage,
      consecutiveDaysCount: consecutiveDaysCount ?? this.consecutiveDaysCount,
      completedMilestones: completedMilestones ?? this.completedMilestones,
      totalPracticeDays: totalPracticeDays,
      previousWeeklyPercent: previousWeeklyPercent,
      scriptureRefs: scriptureRefs,
    );
  }

  factory ComebackStatusData.fromJson(Map<String, dynamic> json) {
    final milestonesRaw = json['completedMilestones'];
    final refsRaw = json['scriptureRefs'];
    return ComebackStatusData(
      journeyId: json['journeyId'] as String?,
      status: ComebackStatus.fromApi(json['status'] as String?),
      showWelcomeScreen: json['showWelcomeScreen'] as bool? ?? false,
      inactivityThresholdDays:
          (json['inactivityThresholdDays'] as num?)?.toInt() ?? 3,
      lastActivityDate: json['lastActivityDate'] as String?,
      journeyDay: (json['journeyDay'] as num?)?.toInt() ?? 0,
      journeyMessage: json['journeyMessage'] as String?,
      consecutiveDaysCount:
          (json['consecutiveDaysCount'] as num?)?.toInt() ?? 0,
      completedMilestones: milestonesRaw is List
          ? milestonesRaw.whereType<String>().toList()
          : const [],
      totalPracticeDays: (json['totalPracticeDays'] as num?)?.toInt() ?? 0,
      previousWeeklyPercent:
          (json['previousWeeklyPercent'] as num?)?.toDouble(),
      scriptureRefs: refsRaw is List
          ? refsRaw.whereType<String>().toList()
          : const ['BG 2.40', 'BG 6.40', 'BG 9.31', 'NOI 3', 'SB 1.2.6'],
    );
  }
}
