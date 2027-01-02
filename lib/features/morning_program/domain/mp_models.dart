import '../../../core/utils/date_time_utils.dart';

/// Attendance status for a single Morning Program activity.
enum MpAttendanceStatus {
  unmarked(apiValue: 'UNMARKED', label: 'Unmarked'),
  present(apiValue: 'PRESENT', label: 'Present'),
  late(apiValue: 'LATE', label: 'Late'),
  absent(apiValue: 'ABSENT', label: 'Absent'),
  onBreak(apiValue: 'ON_BREAK', label: 'On Break');

  const MpAttendanceStatus({required this.apiValue, required this.label});

  final String apiValue;
  final String label;

  static MpAttendanceStatus fromApi(String? raw) =>
      MpAttendanceStatus.values.firstWhere(
        (v) => v.apiValue == raw,
        orElse: () => MpAttendanceStatus.unmarked,
      );
}

/// Optional preset reason when a devotee is marked LATE or ABSENT.
enum MpAbsenceReason {
  healthIssue(apiValue: 'HEALTH_ISSUE', label: 'Health issue'),
  goneToTemple(apiValue: 'GONE_TO_TEMPLE', label: 'Gone to temple'),
  goneForWork(apiValue: 'GONE_FOR_WORK', label: 'Gone to work'),
  examStudy(apiValue: 'EXAM_STUDY', label: 'Exam study'),
  other(apiValue: 'OTHER', label: 'Other');

  const MpAbsenceReason({required this.apiValue, required this.label});

  final String apiValue;
  final String label;

  static MpAbsenceReason? fromApi(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    for (final v in MpAbsenceReason.values) {
      if (v.apiValue == raw) return v;
    }
    return null;
  }
}

/// Filter chips shown above the MP Incharge resident list.
enum MpAttendanceFilter {
  all(label: 'All'),
  unmarked(label: 'Unmarked'),
  present(label: 'Present'),
  late(label: 'Late'),
  absent(label: 'Absent'),
  onBreak(label: 'On Break');

  const MpAttendanceFilter({required this.label});

  final String label;
}

/// MP Incharge slot type.
enum MpAppointmentType {
  main(apiValue: 'MAIN', label: 'Morning Program Incharge'),
  backup(apiValue: 'BACKUP', label: 'Backup Morning Program Incharge'),
  temporary(apiValue: 'TEMPORARY', label: 'Temporary Delegate');

  const MpAppointmentType({required this.apiValue, required this.label});

  final String apiValue;
  final String label;

  static MpAppointmentType fromApi(String? raw) =>
      MpAppointmentType.values.firstWhere(
        (v) => v.apiValue == raw,
        orElse: () => MpAppointmentType.main,
      );
}

/// Status of a temporary MP Incharge handover delegation.
enum MpHandoverStatus {
  pending(apiValue: 'PENDING', label: 'Pending'),
  active(apiValue: 'ACTIVE', label: 'Active'),
  rejected(apiValue: 'REJECTED', label: 'Rejected'),
  reclaimed(apiValue: 'RECLAIMED', label: 'Reclaimed'),
  expired(apiValue: 'EXPIRED', label: 'Expired');

  const MpHandoverStatus({required this.apiValue, required this.label});

  final String apiValue;
  final String label;

  static MpHandoverStatus fromApi(String? raw) =>
      MpHandoverStatus.values.firstWhere(
        (v) => v.apiValue == raw,
        orElse: () => MpHandoverStatus.pending,
      );
}

class MpActivity {
  const MpActivity({
    required this.id,
    required this.centreId,
    required this.code,
    required this.name,
    required this.displayOrder,
    required this.active,
    this.sadhanaCrossCheckCode,
  });

  final String id;
  final String centreId;
  final String code;
  final String name;
  final int displayOrder;
  final bool active;
  final String? sadhanaCrossCheckCode;

  factory MpActivity.fromJson(Map<String, dynamic> json) => MpActivity(
        id: json['id'] as String,
        centreId: json['centreId'] as String? ?? '',
        code: json['code'] as String,
        name: json['name'] as String,
        displayOrder: (json['displayOrder'] as num?)?.toInt() ?? 1,
        active: json['active'] as bool? ?? true,
        sadhanaCrossCheckCode: json['sadhanaCrossCheckCode'] as String?,
      );

  MpActivity copyWith({
    String? name,
    int? displayOrder,
    bool? active,
    String? sadhanaCrossCheckCode,
  }) =>
      MpActivity(
        id: id,
        centreId: centreId,
        code: code,
        name: name ?? this.name,
        displayOrder: displayOrder ?? this.displayOrder,
        active: active ?? this.active,
        sadhanaCrossCheckCode:
            sadhanaCrossCheckCode ?? this.sadhanaCrossCheckCode,
      );
}

class MpActivityEntry {
  const MpActivityEntry({
    required this.activityId,
    required this.activityCode,
    required this.activityName,
    required this.status,
    this.reason,
    this.customNote,
    this.updatedAt,
  });

  final String activityId;
  final String activityCode;
  final String activityName;
  final MpAttendanceStatus status;
  final MpAbsenceReason? reason;
  final String? customNote;
  final DateTime? updatedAt;

  factory MpActivityEntry.fromJson(Map<String, dynamic> json) =>
      MpActivityEntry(
        activityId: json['activityId'] as String,
        activityCode: json['activityCode'] as String? ?? '',
        activityName: json['activityName'] as String? ?? '',
        status: MpAttendanceStatus.fromApi(json['status'] as String?),
        reason: MpAbsenceReason.fromApi(json['reason'] as String?),
        customNote: json['customNote'] as String?,
        updatedAt: json['updatedAt'] != null
            ? DateTime.tryParse(json['updatedAt'] as String)
            : null,
      );

  MpActivityEntry copyWith({
    MpAttendanceStatus? status,
    MpAbsenceReason? reason,
    bool clearReason = false,
    String? customNote,
    bool clearNote = false,
    DateTime? updatedAt,
  }) =>
      MpActivityEntry(
        activityId: activityId,
        activityCode: activityCode,
        activityName: activityName,
        status: status ?? this.status,
        reason: clearReason ? null : (reason ?? this.reason),
        customNote: clearNote ? null : (customNote ?? this.customNote),
        updatedAt: updatedAt ?? this.updatedAt,
      );
}

class MpDevoteeDayRow {
  const MpDevoteeDayRow({
    required this.devoteeId,
    required this.devoteeName,
    required this.uniqueId,
    required this.groupName,
    required this.onBreakSnapshot,
    required this.isSelfRow,
    required this.entries,
    this.groupId,
  });

  final String devoteeId;
  final String devoteeName;
  final String uniqueId;
  final String? groupId;
  final String groupName;
  final bool onBreakSnapshot;
  final bool isSelfRow;
  final List<MpActivityEntry> entries;

  bool get hasAnyUnmarked =>
      !onBreakSnapshot &&
      entries.any((e) => e.status == MpAttendanceStatus.unmarked);

  bool get hasAnyPresent =>
      entries.any((e) => e.status == MpAttendanceStatus.present);

  bool get hasAnyLate => entries.any((e) => e.status == MpAttendanceStatus.late);

  bool get hasAnyAbsent =>
      entries.any((e) => e.status == MpAttendanceStatus.absent);

  bool matchesFilter(MpAttendanceFilter filter) => switch (filter) {
        MpAttendanceFilter.all => true,
        MpAttendanceFilter.unmarked => hasAnyUnmarked,
        MpAttendanceFilter.present => !onBreakSnapshot && hasAnyPresent,
        MpAttendanceFilter.late => !onBreakSnapshot && hasAnyLate,
        MpAttendanceFilter.absent => !onBreakSnapshot && hasAnyAbsent,
        MpAttendanceFilter.onBreak => onBreakSnapshot,
      };

  factory MpDevoteeDayRow.fromJson(Map<String, dynamic> json) =>
      MpDevoteeDayRow(
        devoteeId: json['devoteeId'] as String,
        devoteeName: json['devoteeName'] as String,
        uniqueId: json['uniqueId'] as String,
        groupId: json['groupId'] as String?,
        groupName: json['groupName'] as String? ?? 'Unassigned',
        onBreakSnapshot: json['onBreakSnapshot'] as bool? ?? false,
        isSelfRow: json['isSelfRow'] as bool? ?? false,
        entries: (json['entries'] as List<dynamic>? ?? const [])
            .map((e) => MpActivityEntry.fromJson(e as Map<String, dynamic>))
            .toList(growable: false),
      );
}

class MpDailySummary {
  const MpDailySummary({
    required this.totalResidents,
    required this.markedResidents,
    required this.onBreakCount,
    required this.presentCount,
    required this.lateCount,
    required this.absentCount,
    required this.unmarkedCount,
  });

  final int totalResidents;
  final int markedResidents;
  final int onBreakCount;
  final int presentCount;
  final int lateCount;
  final int absentCount;
  final int unmarkedCount;

  factory MpDailySummary.fromJson(Map<String, dynamic> json) => MpDailySummary(
        totalResidents: (json['totalResidents'] as num?)?.toInt() ?? 0,
        markedResidents: (json['markedResidents'] as num?)?.toInt() ?? 0,
        onBreakCount: (json['onBreakCount'] as num?)?.toInt() ?? 0,
        presentCount: (json['presentCount'] as num?)?.toInt() ?? 0,
        lateCount: (json['lateCount'] as num?)?.toInt() ?? 0,
        absentCount: (json['absentCount'] as num?)?.toInt() ?? 0,
        unmarkedCount: (json['unmarkedCount'] as num?)?.toInt() ?? 0,
      );
}

class MpAttendanceSheet {
  const MpAttendanceSheet({
    required this.date,
    required this.isLocked,
    required this.lockAtUtc,
    required this.activities,
    required this.summary,
    required this.rows,
  });

  final DateTime date;
  final bool isLocked;
  final DateTime lockAtUtc;
  final List<MpActivity> activities;
  final MpDailySummary summary;
  final List<MpDevoteeDayRow> rows;

  factory MpAttendanceSheet.fromJson(Map<String, dynamic> json) =>
      MpAttendanceSheet(
        date: AppDateTimeUtils.parseApiDate(json['date'] as String),
        isLocked: json['isLocked'] as bool? ?? false,
        lockAtUtc: DateTime.parse(json['lockAtUtc'] as String),
        activities: (json['activities'] as List<dynamic>? ?? const [])
            .map((e) => MpActivity.fromJson(e as Map<String, dynamic>))
            .toList(growable: false),
        summary: MpDailySummary.fromJson(
          json['summary'] as Map<String, dynamic>? ?? const {},
        ),
        rows: (json['rows'] as List<dynamic>? ?? const [])
            .map((e) => MpDevoteeDayRow.fromJson(e as Map<String, dynamic>))
            .toList(growable: false),
      );
}

class MpBulkEntryInput {
  const MpBulkEntryInput({
    required this.devoteeId,
    required this.activityId,
    required this.status,
    this.reason,
    this.customNote,
  });

  final String devoteeId;
  final String activityId;
  final MpAttendanceStatus status;
  final MpAbsenceReason? reason;
  final String? customNote;

  Map<String, dynamic> toJson() => {
        'devoteeId': devoteeId,
        'activityId': activityId,
        'status': status.apiValue,
        if (reason != null) 'reason': reason!.apiValue,
        if (customNote != null && customNote!.trim().isNotEmpty)
          'customNote': customNote!.trim(),
      };
}

class MpAppointment {
  const MpAppointment({
    required this.id,
    required this.centreId,
    required this.devoteeId,
    required this.devoteeName,
    required this.devoteeUniqueId,
    required this.appointmentType,
    required this.status,
    required this.appointedByName,
    required this.startedAt,
    this.endedAt,
    this.endReason,
  });

  final String id;
  final String centreId;
  final String devoteeId;
  final String devoteeName;
  final String devoteeUniqueId;
  final MpAppointmentType appointmentType;
  final String status;
  final String appointedByName;
  final DateTime startedAt;
  final DateTime? endedAt;
  final String? endReason;

  factory MpAppointment.fromJson(Map<String, dynamic> json) => MpAppointment(
        id: json['id'] as String,
        centreId: json['centreId'] as String? ?? '',
        devoteeId: json['devoteeId'] as String,
        devoteeName: json['devoteeName'] as String,
        devoteeUniqueId: json['devoteeUniqueId'] as String,
        appointmentType:
            MpAppointmentType.fromApi(json['appointmentType'] as String?),
        status: json['status'] as String? ?? 'ACTIVE',
        appointedByName: json['appointedByName'] as String? ?? '',
        startedAt: DateTime.parse(json['startedAt'] as String),
        endedAt: json['endedAt'] != null
            ? DateTime.tryParse(json['endedAt'] as String)
            : null,
        endReason: json['endReason'] as String?,
      );
}

class MpHandover {
  const MpHandover({
    required this.id,
    required this.centreId,
    required this.fromDevoteeId,
    required this.fromDevoteeName,
    required this.toDevoteeId,
    required this.toDevoteeName,
    required this.status,
    required this.createdAt,
    this.note,
    this.rejectionReason,
    this.decidedAt,
    this.reclaimedAt,
  });

  final String id;
  final String centreId;
  final String fromDevoteeId;
  final String fromDevoteeName;
  final String toDevoteeId;
  final String toDevoteeName;
  final MpHandoverStatus status;
  final DateTime createdAt;
  final String? note;
  final String? rejectionReason;
  final DateTime? decidedAt;
  final DateTime? reclaimedAt;

  factory MpHandover.fromJson(Map<String, dynamic> json) => MpHandover(
        id: json['id'] as String,
        centreId: json['centreId'] as String? ?? '',
        fromDevoteeId: json['fromDevoteeId'] as String,
        fromDevoteeName: json['fromDevoteeName'] as String,
        toDevoteeId: json['toDevoteeId'] as String,
        toDevoteeName: json['toDevoteeName'] as String,
        status: MpHandoverStatus.fromApi(json['status'] as String?),
        createdAt: DateTime.parse(json['createdAt'] as String),
        note: json['note'] as String?,
        rejectionReason: json['rejectionReason'] as String?,
        decidedAt: json['decidedAt'] != null
            ? DateTime.tryParse(json['decidedAt'] as String)
            : null,
        reclaimedAt: json['reclaimedAt'] != null
            ? DateTime.tryParse(json['reclaimedAt'] as String)
            : null,
      );
}

class MpCurrentAppointments {
  const MpCurrentAppointments({
    this.main,
    this.backup,
    this.activeHandover,
  });

  final MpAppointment? main;
  final MpAppointment? backup;
  final MpHandover? activeHandover;

  factory MpCurrentAppointments.fromJson(Map<String, dynamic> json) =>
      MpCurrentAppointments(
        main: json['main'] != null
            ? MpAppointment.fromJson(json['main'] as Map<String, dynamic>)
            : null,
        backup: json['backup'] != null
            ? MpAppointment.fromJson(json['backup'] as Map<String, dynamic>)
            : null,
        activeHandover: json['activeHandover'] != null
            ? MpHandover.fromJson(json['activeHandover'] as Map<String, dynamic>)
            : null,
      );
}

class MpReasonBreakdownItem {
  const MpReasonBreakdownItem({required this.reason, required this.count});

  final String reason;
  final int count;

  factory MpReasonBreakdownItem.fromJson(Map<String, dynamic> json) =>
      MpReasonBreakdownItem(
        reason: json['reason'] as String,
        count: (json['count'] as num?)?.toInt() ?? 0,
      );
}

class MpConsecutiveAbsenceAlert {
  const MpConsecutiveAbsenceAlert({
    required this.devoteeId,
    required this.devoteeName,
    required this.uniqueId,
    required this.groupName,
    required this.consecutiveDays,
  });

  final String devoteeId;
  final String devoteeName;
  final String uniqueId;
  final String groupName;
  final int consecutiveDays;

  factory MpConsecutiveAbsenceAlert.fromJson(Map<String, dynamic> json) =>
      MpConsecutiveAbsenceAlert(
        devoteeId: json['devoteeId'] as String,
        devoteeName: json['devoteeName'] as String,
        uniqueId: json['uniqueId'] as String,
        groupName: json['groupName'] as String? ?? '',
        consecutiveDays: (json['consecutiveDays'] as num?)?.toInt() ?? 0,
      );
}

class MpDevoteeInsightItem {
  const MpDevoteeInsightItem({
    required this.devoteeId,
    required this.devoteeName,
    required this.uniqueId,
    required this.groupName,
    required this.attendancePercentage,
    required this.eligibleDays,
    required this.onBreakDays,
    required this.presentCount,
    required this.lateCount,
    required this.absentCount,
  });

  final String devoteeId;
  final String devoteeName;
  final String uniqueId;
  final String groupName;
  final double attendancePercentage;
  final int eligibleDays;
  final int onBreakDays;
  final int presentCount;
  final int lateCount;
  final int absentCount;

  factory MpDevoteeInsightItem.fromJson(Map<String, dynamic> json) =>
      MpDevoteeInsightItem(
        devoteeId: json['devoteeId'] as String,
        devoteeName: json['devoteeName'] as String,
        uniqueId: json['uniqueId'] as String,
        groupName: json['groupName'] as String? ?? '',
        attendancePercentage:
            (json['attendancePercentage'] as num?)?.toDouble() ?? 0,
        eligibleDays: (json['eligibleDays'] as num?)?.toInt() ?? 0,
        onBreakDays: (json['onBreakDays'] as num?)?.toInt() ?? 0,
        presentCount: (json['presentCount'] as num?)?.toInt() ?? 0,
        lateCount: (json['lateCount'] as num?)?.toInt() ?? 0,
        absentCount: (json['absentCount'] as num?)?.toInt() ?? 0,
      );
}

class MpInsights {
  const MpInsights({
    required this.startDate,
    required this.endDate,
    required this.overallAttendancePercentage,
    required this.devoteeInsights,
    required this.consecutiveAbsenceAlerts,
    required this.reasonBreakdown,
  });

  final DateTime startDate;
  final DateTime endDate;
  final double overallAttendancePercentage;
  final List<MpDevoteeInsightItem> devoteeInsights;
  final List<MpConsecutiveAbsenceAlert> consecutiveAbsenceAlerts;
  final List<MpReasonBreakdownItem> reasonBreakdown;

  factory MpInsights.fromJson(Map<String, dynamic> json) => MpInsights(
        startDate: AppDateTimeUtils.parseApiDate(json['startDate'] as String),
        endDate: AppDateTimeUtils.parseApiDate(json['endDate'] as String),
        overallAttendancePercentage:
            (json['overallAttendancePercentage'] as num?)?.toDouble() ?? 0,
        devoteeInsights: (json['devoteeInsights'] as List<dynamic>? ?? const [])
            .map((e) => MpDevoteeInsightItem.fromJson(e as Map<String, dynamic>))
            .toList(growable: false),
        consecutiveAbsenceAlerts:
            (json['consecutiveAbsenceAlerts'] as List<dynamic>? ?? const [])
                .map((e) => MpConsecutiveAbsenceAlert.fromJson(
                    e as Map<String, dynamic>))
                .toList(growable: false),
        reasonBreakdown: (json['reasonBreakdown'] as List<dynamic>? ?? const [])
            .map((e) =>
                MpReasonBreakdownItem.fromJson(e as Map<String, dynamic>))
            .toList(growable: false),
      );
}

class MpDayHistoryRecord {
  const MpDayHistoryRecord({
    required this.date,
    required this.onBreakSnapshot,
    required this.entries,
  });

  final DateTime date;
  final bool onBreakSnapshot;
  final List<MpActivityEntry> entries;

  factory MpDayHistoryRecord.fromJson(Map<String, dynamic> json) =>
      MpDayHistoryRecord(
        date: AppDateTimeUtils.parseApiDate(json['date'] as String),
        onBreakSnapshot: json['onBreakSnapshot'] as bool? ?? false,
        entries: (json['entries'] as List<dynamic>? ?? const [])
            .map((e) => MpActivityEntry.fromJson(e as Map<String, dynamic>))
            .toList(growable: false),
      );
}

class MpDevoteeHistory {
  const MpDevoteeHistory({
    required this.attendancePercentage,
    required this.currentFullStreakDays,
    required this.bestFullStreakDays,
    required this.milestonesReached,
    required this.days,
  });

  final double attendancePercentage;
  final int currentFullStreakDays;
  final int bestFullStreakDays;
  final List<int> milestonesReached;
  final List<MpDayHistoryRecord> days;

  factory MpDevoteeHistory.fromJson(Map<String, dynamic> json) =>
      MpDevoteeHistory(
        attendancePercentage:
            (json['attendancePercentage'] as num?)?.toDouble() ?? 0,
        currentFullStreakDays:
            (json['currentFullStreakDays'] as num?)?.toInt() ?? 0,
        bestFullStreakDays: (json['bestFullStreakDays'] as num?)?.toInt() ?? 0,
        milestonesReached:
            (json['milestonesReached'] as List<dynamic>? ?? const [])
                .map((e) => (e as num).toInt())
                .toList(growable: false),
        days: (json['days'] as List<dynamic>? ?? const [])
            .map((e) => MpDayHistoryRecord.fromJson(e as Map<String, dynamic>))
            .toList(growable: false),
      );
}

class MpMismatchFlag {
  const MpMismatchFlag({
    required this.date,
    required this.activityCode,
    required this.activityName,
    required this.mpStatus,
    required this.sadhanaStatus,
  });

  final DateTime date;
  final String activityCode;
  final String activityName;
  final MpAttendanceStatus mpStatus;
  final String sadhanaStatus;

  factory MpMismatchFlag.fromJson(Map<String, dynamic> json) => MpMismatchFlag(
        date: AppDateTimeUtils.parseApiDate(json['date'] as String),
        activityCode: json['activityCode'] as String,
        activityName: json['activityName'] as String,
        mpStatus: MpAttendanceStatus.fromApi(json['mpStatus'] as String?),
        sadhanaStatus: json['sadhanaStatus'] as String? ?? 'ON_TIME',
      );
}

class MpPreacherDevoteeView {
  const MpPreacherDevoteeView({
    required this.devoteeId,
    required this.devoteeName,
    required this.uniqueId,
    required this.attendancePercentage,
    required this.currentFullStreakDays,
    required this.onBreakDays,
    required this.reasonBreakdown,
    required this.mismatchFlags,
    required this.days,
  });

  final String devoteeId;
  final String devoteeName;
  final String uniqueId;
  final double attendancePercentage;
  final int currentFullStreakDays;
  final int onBreakDays;
  final List<MpReasonBreakdownItem> reasonBreakdown;
  final List<MpMismatchFlag> mismatchFlags;
  final List<MpDayHistoryRecord> days;

  factory MpPreacherDevoteeView.fromJson(Map<String, dynamic> json) =>
      MpPreacherDevoteeView(
        devoteeId: json['devoteeId'] as String,
        devoteeName: json['devoteeName'] as String,
        uniqueId: json['uniqueId'] as String,
        attendancePercentage:
            (json['attendancePercentage'] as num?)?.toDouble() ?? 0,
        currentFullStreakDays:
            (json['currentFullStreakDays'] as num?)?.toInt() ?? 0,
        onBreakDays: (json['onBreakDays'] as num?)?.toInt() ?? 0,
        reasonBreakdown: (json['reasonBreakdown'] as List<dynamic>? ?? const [])
            .map((e) =>
                MpReasonBreakdownItem.fromJson(e as Map<String, dynamic>))
            .toList(growable: false),
        mismatchFlags: (json['mismatchFlags'] as List<dynamic>? ?? const [])
            .map((e) => MpMismatchFlag.fromJson(e as Map<String, dynamic>))
            .toList(growable: false),
        days: (json['days'] as List<dynamic>? ?? const [])
            .map((e) => MpDayHistoryRecord.fromJson(e as Map<String, dynamic>))
            .toList(growable: false),
      );
}

/// Computes the permanent Tuesday 00:00:00 IST exclusive lock UTC instant for
/// the Mon–Sun week containing [date].
DateTime mpWeekLockAtUtc(DateTime date) {
  final mondayOffset = date.weekday - DateTime.monday;
  final monday = DateTime(date.year, date.month, date.day - mondayOffset);
  final nextTuesdayIst = DateTime(monday.year, monday.month, monday.day + 8);
  // IST is UTC+05:30 with no DST.
  return DateTime.utc(
    nextTuesdayIst.year,
    nextTuesdayIst.month,
    nextTuesdayIst.day,
  ).subtract(const Duration(hours: 5, minutes: 30));
}

bool isMpDateLocked(DateTime date, DateTime serverNowUtc) {
  final lockUtc = mpWeekLockAtUtc(date);
  return !serverNowUtc.isBefore(lockUtc);
}

bool isMpFutureDate(DateTime date, DateTime todayIst) {
  final d = DateTime(date.year, date.month, date.day);
  final t = DateTime(todayIst.year, todayIst.month, todayIst.day);
  return d.isAfter(t);
}
