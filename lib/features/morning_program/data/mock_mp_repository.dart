import '../../../core/network/app_failure.dart';
import '../../../core/utils/date_time_utils.dart';
import '../../../core/utils/server_clock.dart';
import '../domain/mp_models.dart';
import '../domain/mp_notification_engine.dart';
import 'mp_repository.dart';

class _MockResident {
  const _MockResident({
    required this.id,
    required this.name,
    required this.uniqueId,
    required this.groupId,
    required this.groupName,
    this.isSelf = false,
    this.defaultOnBreak = false,
  });

  final String id;
  final String name;
  final String uniqueId;
  final String groupId;
  final String groupName;
  final bool isSelf;
  final bool defaultOnBreak;
  final bool hasExistingDesignation = false;
}

class MockMorningProgramRepository implements MorningProgramRepository {
  MockMorningProgramRepository({
    required ServerClock serverClock,
    required MpNotificationEngine notificationEngine,
  })  : _clock = serverClock,
        _notifier = notificationEngine {
    _seedInitialData();
  }

  final ServerClock _clock;
  final MpNotificationEngine _notifier;

  static const String _centreId = 'centre-ggd';

  late List<MpActivity> _activities;
  late List<_MockResident> _residents;
  // dateKey -> devoteeId -> activityId -> MpActivityEntry
  final Map<String, Map<String, Map<String, MpActivityEntry>>> _records = {};
  // dateKey -> Set<devoteeId> snapshotted as onBreak at start of day
  final Map<String, Set<String>> _onBreakSnapshots = {};
  final List<MpAppointment> _appointments = [];
  final List<MpHandover> _handovers = [];
  int _seq = 10;

  void _seedInitialData() {
    _activities = [
      const MpActivity(
        id: 'act-mangal',
        centreId: _centreId,
        code: 'MANGAL_ARTI',
        name: 'Mangal Arati',
        sadhanaCrossCheckCode: 'MANGAL_ARTI_NA_TA',
        displayOrder: 1,
        active: true,
      ),
      const MpActivity(
        id: 'act-narasimha',
        centreId: _centreId,
        code: 'NARASIMHA_ARTI',
        name: 'Narasimha Arati',
        displayOrder: 2,
        active: true,
      ),
      const MpActivity(
        id: 'act-tulsi',
        centreId: _centreId,
        code: 'TULSI_ARTI',
        name: 'Tulsi Arati',
        displayOrder: 3,
        active: true,
      ),
      const MpActivity(
        id: 'act-sa',
        centreId: _centreId,
        code: 'SHIKSHA_ASHTAKAM',
        name: 'Shiksha Ashtakam',
        sadhanaCrossCheckCode: 'SHIKSHASHTAKAM_REPORTING',
        displayOrder: 4,
        active: true,
      ),
      const MpActivity(
        id: 'act-class',
        centreId: _centreId,
        code: 'MORNING_CLASS',
        name: 'Morning Class',
        sadhanaCrossCheckCode: 'MORNING_CLASS',
        displayOrder: 5,
        active: true,
      ),
    ];

    _residents = const [
      _MockResident(
        id: 'dev-1',
        name: 'Arjun Sharma',
        uniqueId: 'GGD-00012',
        groupId: 'grp-arjuna',
        groupName: 'Arjuna',
        isSelf: true,
      ),
      _MockResident(
        id: 'dev-2',
        name: 'Rohan Patil',
        uniqueId: 'GGD-00018',
        groupId: 'grp-arjuna',
        groupName: 'Arjuna',
      ),
      _MockResident(
        id: 'dev-3',
        name: 'Siddharth Joshi',
        uniqueId: 'GGD-00021',
        groupId: 'grp-bhima',
        groupName: 'Bhima',
      ),
      _MockResident(
        id: 'dev-4',
        name: 'Pranav Kulkarni',
        uniqueId: 'GGD-00025',
        groupId: 'grp-nakula',
        groupName: 'Nakula',
        defaultOnBreak: true,
      ),
      _MockResident(
        id: 'dev-5',
        name: 'Nikhil Deshmukh',
        uniqueId: 'GGD-00031',
        groupId: 'grp-yudhishtir',
        groupName: 'Yudhishtir',
      ),
      _MockResident(
        id: 'dev-6',
        name: 'Omkar Verma',
        uniqueId: 'GGD-00034',
        groupId: 'grp-nakula',
        groupName: 'Nakula',
      ),
    ];

    final today = _todayIst();
    // Seed past 6 days of history (leave today mostly UNMARKED so UX shows fresh day).
    for (int i = 1; i <= 6; i++) {
      final d = DateTime(today.year, today.month, today.day - i);
      final key = AppDateTimeUtils.formatDateForApi(d);
      _onBreakSnapshots[key] = {'dev-4'};
      final dayMap = _records.putIfAbsent(key, () => {});
      for (final r in _residents) {
        if (r.defaultOnBreak) continue;
        final actMap = dayMap.putIfAbsent(r.id, () => {});
        for (final act in _activities) {
          MpAttendanceStatus st = MpAttendanceStatus.present;
          MpAbsenceReason? reason;
          if (r.id == 'dev-3' && i <= 3) {
            st = MpAttendanceStatus.absent;
            reason = MpAbsenceReason.healthIssue;
          } else if (r.id == 'dev-2' && act.code == 'MANGAL_ARTI' && i == 1) {
            st = MpAttendanceStatus.absent;
            reason = MpAbsenceReason.goneToTemple;
          } else if (r.id == 'dev-5' && act.code == 'MORNING_CLASS' && i % 2 == 0) {
            st = MpAttendanceStatus.late;
            reason = MpAbsenceReason.examStudy;
          } else if (r.id == 'dev-6' && i == 2) {
            st = MpAttendanceStatus.late;
            reason = MpAbsenceReason.goneForWork;
          }
          actMap[act.id] = MpActivityEntry(
            activityId: act.id,
            activityCode: act.code,
            activityName: act.name,
            status: st,
            reason: reason,
            updatedAt: _clock.nowUtc(),
          );
        }
      }
    }

    // Seed today's onBreak snapshot
    _onBreakSnapshots[AppDateTimeUtils.formatDateForApi(today)] = {'dev-4'};

    _appointments.add(
      MpAppointment(
        id: 'mp-appt-1',
        centreId: _centreId,
        devoteeId: 'dev-1',
        devoteeName: 'Arjun Sharma',
        devoteeUniqueId: 'GGD-00012',
        appointmentType: MpAppointmentType.main,
        status: 'ACTIVE',
        appointedByName: 'HG Radheshyam Das',
        startedAt: today.subtract(const Duration(days: 30)).toUtc(),
      ),
    );
  }

  DateTime _todayIst() {
    final w = AppDateTimeUtils.toIstWallClock(_clock.nowUtc());
    return DateTime(w.year, w.month, w.day);
  }

  MpAttendanceSheet _buildSheet(
    DateTime date, {
    String? groupId,
    MpAttendanceFilter filter = MpAttendanceFilter.all,
  }) {
    final key = AppDateTimeUtils.formatDateForApi(date);
    final activeActs = _activities.where((a) => a.active).toList()
      ..sort((a, b) => a.displayOrder.compareTo(b.displayOrder));
    final breakSet = _onBreakSnapshots[key] ??
        _residents.where((r) => r.defaultOnBreak).map((r) => r.id).toSet();
    final dayMap = _records[key] ?? const {};

    final allRows = <MpDevoteeDayRow>[];
    for (final r in _residents) {
      if (groupId != null && r.groupId != groupId) continue;
      final onBreak = breakSet.contains(r.id);
      final devMap = dayMap[r.id] ?? const {};
      final entries = activeActs.map((act) {
        if (onBreak) {
          return MpActivityEntry(
            activityId: act.id,
            activityCode: act.code,
            activityName: act.name,
            status: MpAttendanceStatus.onBreak,
          );
        }
        return devMap[act.id] ??
            MpActivityEntry(
              activityId: act.id,
              activityCode: act.code,
              activityName: act.name,
              status: MpAttendanceStatus.unmarked,
            );
      }).toList(growable: false);

      allRows.add(
        MpDevoteeDayRow(
          devoteeId: r.id,
          devoteeName: r.name,
          uniqueId: r.uniqueId,
          groupId: r.groupId,
          groupName: r.groupName,
          onBreakSnapshot: onBreak,
          isSelfRow: r.isSelf,
          entries: entries,
        ),
      );
    }

    final onBreakCount = allRows.where((r) => r.onBreakSnapshot).length;
    final markedResidents = allRows
        .where((r) => !r.onBreakSnapshot && !r.hasAnyUnmarked)
        .length;
    final unmarkedCount = allRows.where((r) => r.hasAnyUnmarked).length;
    // Count of devotees (matches row filter counts exactly, not activity slots)
    final presentCount =
        allRows.where((r) => !r.onBreakSnapshot && r.hasAnyPresent).length;
    final lateCount =
        allRows.where((r) => !r.onBreakSnapshot && r.hasAnyLate).length;
    final absentCount =
        allRows.where((r) => !r.onBreakSnapshot && r.hasAnyAbsent).length;

    final filtered =
        allRows.where((r) => r.matchesFilter(filter)).toList(growable: false);

    return MpAttendanceSheet(
      date: date,
      isLocked: isMpDateLocked(date, _clock.nowUtc()),
      lockAtUtc: mpWeekLockAtUtc(date),
      activities: activeActs,
      summary: MpDailySummary(
        totalResidents: allRows.length,
        markedResidents: markedResidents,
        onBreakCount: onBreakCount,
        presentCount: presentCount,
        lateCount: lateCount,
        absentCount: absentCount,
        unmarkedCount: unmarkedCount,
      ),
      rows: filtered,
    );
  }

  @override
  Future<MpResult<MpAttendanceSheet>> fetchAttendanceSheet({
    required DateTime date,
    String? groupId,
    MpAttendanceFilter filter = MpAttendanceFilter.all,
  }) async {
    return MpSuccess(_buildSheet(date, groupId: groupId, filter: filter));
  }

  @override
  Future<MpResult<MpAttendanceSheet>> saveAttendanceBulk({
    required DateTime date,
    required List<MpBulkEntryInput> entries,
    bool sendNotifications = true,
  }) async {
    if (isMpFutureDate(date, _todayIst())) {
      return const MpError(
        ValidationFailure(
          code: 'FUTURE_DATE_NOT_ALLOWED',
          message:
              'Morning Program attendance cannot be recorded for future dates.',
        ),
      );
    }
    if (isMpDateLocked(date, _clock.nowUtc())) {
      return const MpError(
        ConflictFailure(
          code: 'WEEK_PERMANENTLY_LOCKED',
          message:
              'This week locked permanently on Tuesday 12:00 AM IST and is read-only.',
        ),
      );
    }

    final key = AppDateTimeUtils.formatDateForApi(date);
    final breakSet = _onBreakSnapshots.putIfAbsent(
      key,
      () => _residents.where((r) => r.defaultOnBreak).map((r) => r.id).toSet(),
    );
    final dayMap = _records.putIfAbsent(key, () => {});
    final touchedDevotees = <String>{};

    for (final input in entries) {
      if (breakSet.contains(input.devoteeId)) {
        return const MpError(
          ConflictFailure(
            code: 'DEVOTEE_ON_BREAK_LOCKED',
            message:
                'This devotee is on break for this date; attendance is locked as ON_BREAK.',
          ),
        );
      }
      final act = _activities.firstWhere((a) => a.id == input.activityId);
      final devMap = dayMap.putIfAbsent(input.devoteeId, () => {});
      devMap[input.activityId] = MpActivityEntry(
        activityId: act.id,
        activityCode: act.code,
        activityName: act.name,
        status: input.status,
        reason: input.status == MpAttendanceStatus.present ? null : input.reason,
        customNote:
            input.status == MpAttendanceStatus.present ? null : input.customNote,
        updatedAt: _clock.nowUtc(),
      );
      touchedDevotees.add(input.devoteeId);
    }

    final generated = <MpNotificationMessage>[];
    if (sendNotifications) {
      final activeActs = _activities.where((a) => a.active).toList()
        ..sort((a, b) => a.displayOrder.compareTo(b.displayOrder));
      for (final devId in touchedDevotees) {
        final resident = _residents.firstWhere((r) => r.id == devId);
        final devMap = dayMap[devId] ?? const {};
        final list = activeActs
            .map(
              (a) =>
                  devMap[a.id] ??
                  MpActivityEntry(
                    activityId: a.id,
                    activityCode: a.code,
                    activityName: a.name,
                    status: MpAttendanceStatus.unmarked,
                  ),
            )
            .toList(growable: false);
        final msg = _notifier.buildForSubmission(
          devoteeId: devId,
          devoteeName: resident.name,
          dateKey: key,
          entries: list,
        );
        if (msg != null) generated.add(msg);
      }
    }

    return MpSuccess(_buildSheet(date), notifications: generated);
  }

  @override
  Future<MpResult<List<MpActivity>>> fetchActivities({
    required String centreId,
    bool includeInactive = false,
  }) async {
    final list = includeInactive
        ? List<MpActivity>.from(_activities)
        : _activities.where((a) => a.active).toList();
    list.sort((a, b) => a.displayOrder.compareTo(b.displayOrder));
    return MpSuccess(list);
  }

  @override
  Future<MpResult<MpActivity>> addActivity({
    required String centreId,
    required String code,
    required String name,
    String? sadhanaCrossCheckCode,
    int? displayOrder,
  }) async {
    final act = MpActivity(
      id: 'act-${_seq++}',
      centreId: centreId,
      code: code.trim().toUpperCase().replaceAll(' ', '_'),
      name: name.trim(),
      sadhanaCrossCheckCode: sadhanaCrossCheckCode,
      displayOrder: displayOrder ?? (_activities.length + 1),
      active: true,
    );
    _activities.add(act);
    return MpSuccess(act);
  }

  @override
  Future<MpResult<MpActivity>> updateActivity({
    required String centreId,
    required String activityId,
    String? name,
    int? displayOrder,
    bool? active,
  }) async {
    final idx = _activities.indexWhere((a) => a.id == activityId);
    if (idx < 0) {
      return const MpError(
        NotFoundFailure(
          code: 'RESOURCE_NOT_FOUND',
          message: 'Morning Program activity does not exist.',
        ),
      );
    }
    final updated = _activities[idx].copyWith(
      name: name,
      displayOrder: displayOrder,
      active: active,
    );
    _activities[idx] = updated;
    return MpSuccess(updated);
  }

  @override
  Future<MpResult<MpCurrentAppointments>> fetchCurrentAppointments({
    String? centreId,
  }) async {
    MpAppointment? main;
    MpAppointment? backup;
    for (final a in _appointments) {
      if (a.status != 'ACTIVE') continue;
      if (a.appointmentType == MpAppointmentType.main) main = a;
      if (a.appointmentType == MpAppointmentType.backup) backup = a;
    }
    MpHandover? activeHandover;
    for (final h in _handovers) {
      if (h.status == MpHandoverStatus.active) {
        activeHandover = h;
        break;
      }
    }
    return MpSuccess(
      MpCurrentAppointments(
        main: main,
        backup: backup,
        activeHandover: activeHandover,
      ),
    );
  }

  @override
  Future<MpResult<List<MpAppointment>>> fetchAppointmentHistory({
    String? centreId,
  }) async =>
      MpSuccess(List<MpAppointment>.from(_appointments));

  @override
  Future<MpResult<List<MpHandover>>> fetchHandovers() async =>
      MpSuccess(List<MpHandover>.from(_handovers.reversed));

  @override
  Future<MpResult<MpHandover>> createHandover({
    required String toDevoteeId,
    String? note,
  }) async {
    final target = _residents.where((r) => r.id == toDevoteeId).firstOrNull;
    if (target == null) {
      return const MpError(
        NotFoundFailure(
          code: 'RESOURCE_NOT_FOUND',
          message: 'Target resident devotee not found in your centre.',
        ),
      );
    }
    if (target.hasExistingDesignation) {
      return const MpError(
        ConflictFailure(
          code: 'DESIGNATION_CONFLICT',
          message:
              'This devotee already holds another centre designation. Only one designation is allowed at a time.',
        ),
      );
    }
    final h = MpHandover(
      id: 'h-${_seq++}',
      centreId: _centreId,
      fromDevoteeId: 'dev-1',
      fromDevoteeName: 'Arjun Sharma',
      toDevoteeId: target.id,
      toDevoteeName: target.name,
      status: MpHandoverStatus.active,
      note: note,
      createdAt: _clock.nowUtc(),
      decidedAt: _clock.nowUtc(),
    );
    _handovers.add(h);
    return MpSuccess(h);
  }

  @override
  Future<MpResult<MpHandover>> decideHandover({
    required String handoverId,
    required bool approve,
    String? reason,
  }) async {
    final idx = _handovers.indexWhere((h) => h.id == handoverId);
    if (idx < 0) {
      return const MpError(
        NotFoundFailure(
          code: 'RESOURCE_NOT_FOUND',
          message: 'Handover request does not exist.',
        ),
      );
    }
    final old = _handovers[idx];
    final updated = MpHandover(
      id: old.id,
      centreId: old.centreId,
      fromDevoteeId: old.fromDevoteeId,
      fromDevoteeName: old.fromDevoteeName,
      toDevoteeId: old.toDevoteeId,
      toDevoteeName: old.toDevoteeName,
      status: approve ? MpHandoverStatus.active : MpHandoverStatus.rejected,
      note: old.note,
      rejectionReason: approve ? null : reason,
      createdAt: old.createdAt,
      decidedAt: _clock.nowUtc(),
    );
    _handovers[idx] = updated;
    return MpSuccess(updated);
  }

  @override
  Future<MpResult<MpHandover>> reclaimHandover(String handoverId) async {
    final idx = _handovers.indexWhere((h) => h.id == handoverId);
    if (idx < 0) {
      return const MpError(
        NotFoundFailure(
          code: 'RESOURCE_NOT_FOUND',
          message: 'Handover request does not exist.',
        ),
      );
    }
    final old = _handovers[idx];
    final updated = MpHandover(
      id: old.id,
      centreId: old.centreId,
      fromDevoteeId: old.fromDevoteeId,
      fromDevoteeName: old.fromDevoteeName,
      toDevoteeId: old.toDevoteeId,
      toDevoteeName: old.toDevoteeName,
      status: MpHandoverStatus.reclaimed,
      note: old.note,
      createdAt: old.createdAt,
      decidedAt: old.decidedAt,
      reclaimedAt: _clock.nowUtc(),
    );
    _handovers[idx] = updated;
    return MpSuccess(updated);
  }

  @override
  Future<MpResult<MpInsights>> fetchInsights({
    required DateTime startDate,
    required DateTime endDate,
    String? groupId,
  }) async {
    final reasonCounts = <String, int>{};
    final insights = <MpDevoteeInsightItem>[];
    final alerts = <MpConsecutiveAbsenceAlert>[];

    int totalPresent = 0;
    int totalEligible = 0;

    for (final r in _residents) {
      if (groupId != null && r.groupId != groupId) continue;
      int present = 0;
      int late = 0;
      int absent = 0;
      int onBreakDays = 0;
      int eligibleDays = 0;
      int consecutiveAbsent = 0;

      for (DateTime d = startDate;
          !d.isAfter(endDate);
          d = DateTime(d.year, d.month, d.day + 1)) {
        final key = AppDateTimeUtils.formatDateForApi(d);
        final isBreak = (_onBreakSnapshots[key] ?? const {}).contains(r.id);
        if (isBreak) {
          onBreakDays++;
          continue;
        }
        final devMap = _records[key]?[r.id];
        if (devMap == null || devMap.isEmpty) continue;
        eligibleDays++;
        final statuses = devMap.values.map((e) => e.status).toList();
        for (final e in devMap.values) {
          if (e.status == MpAttendanceStatus.present) {
            present++;
          } else if (e.status == MpAttendanceStatus.late) {
            late++;
          } else if (e.status == MpAttendanceStatus.absent) {
            absent++;
          }
          if (e.reason != null) {
            reasonCounts[e.reason!.label] =
                (reasonCounts[e.reason!.label] ?? 0) + 1;
          }
        }
        if (statuses.every((s) => s == MpAttendanceStatus.absent)) {
          consecutiveAbsent++;
        } else {
          consecutiveAbsent = 0;
        }
      }

      final denom = present + late + absent;
      final pct = denom == 0 ? 0.0 : ((present + late * 0.5) / denom) * 100;
      totalPresent += present + late;
      totalEligible += denom;

      insights.add(
        MpDevoteeInsightItem(
          devoteeId: r.id,
          devoteeName: r.name,
          uniqueId: r.uniqueId,
          groupName: r.groupName,
          attendancePercentage: double.parse(pct.toStringAsFixed(1)),
          eligibleDays: eligibleDays,
          onBreakDays: onBreakDays,
          presentCount: present,
          lateCount: late,
          absentCount: absent,
        ),
      );
      if (consecutiveAbsent >= 3) {
        alerts.add(
          MpConsecutiveAbsenceAlert(
            devoteeId: r.id,
            devoteeName: r.name,
            uniqueId: r.uniqueId,
            groupName: r.groupName,
            consecutiveDays: consecutiveAbsent,
          ),
        );
      }
    }

    final overallPct =
        totalEligible == 0 ? 0.0 : (totalPresent / totalEligible) * 100;

    return MpSuccess(
      MpInsights(
        startDate: startDate,
        endDate: endDate,
        overallAttendancePercentage: double.parse(overallPct.toStringAsFixed(1)),
        devoteeInsights: insights,
        consecutiveAbsenceAlerts: alerts,
        reasonBreakdown: reasonCounts.entries
            .map((e) => MpReasonBreakdownItem(reason: e.key, count: e.value))
            .toList()
          ..sort((a, b) => b.count.compareTo(a.count)),
      ),
    );
  }

  @override
  Future<MpResult<MpDevoteeHistory>> fetchMyMorningProgram({
    DateTime? startDate,
    DateTime? endDate,
  }) async {
    final days = _historyForDevotee('dev-1');
    return MpSuccess(
      MpDevoteeHistory(
        attendancePercentage: 95.8,
        currentFullStreakDays: 6,
        bestFullStreakDays: 15,
        milestonesReached: const [7, 15],
        days: days,
      ),
    );
  }

  @override
  Future<MpResult<MpPreacherDevoteeView>> fetchPreacherDevoteeView({
    required String devoteeId,
    DateTime? startDate,
    DateTime? endDate,
  }) async {
    final resident = _residents.where((r) => r.id == devoteeId).firstOrNull ??
        _residents[1];
    final days = _historyForDevotee(resident.id);

    final reasonCounts = <String, int>{};
    int present = 0;
    int late = 0;
    int absent = 0;
    int onBreakDays = 0;
    for (final day in days) {
      if (day.onBreakSnapshot) {
        onBreakDays++;
        continue;
      }
      for (final e in day.entries) {
        if (e.status == MpAttendanceStatus.present) present++;
        if (e.status == MpAttendanceStatus.late) late++;
        if (e.status == MpAttendanceStatus.absent) absent++;
        if (e.reason != null) {
          reasonCounts[e.reason!.label] =
              (reasonCounts[e.reason!.label] ?? 0) + 1;
        }
      }
    }
    final denom = present + late + absent;
    final pct = denom == 0 ? 0.0 : ((present + late * 0.5) / denom) * 100;

    // Seed a silent mismatch flag so preachers can see the UI clearly in mock mode.
    final today = _todayIst();
    final mismatchFlags = <MpMismatchFlag>[
      if (absent > 0 || late > 0)
        MpMismatchFlag(
          date: DateTime(today.year, today.month, today.day - 1),
          activityCode: 'MANGAL_ARTI',
          activityName: 'Mangal Arati',
          mpStatus: MpAttendanceStatus.absent,
          sadhanaStatus: 'ON_TIME',
        ),
    ];

    return MpSuccess(
      MpPreacherDevoteeView(
        devoteeId: resident.id,
        devoteeName: resident.name,
        uniqueId: resident.uniqueId,
        attendancePercentage: double.parse(pct.toStringAsFixed(1)),
        currentFullStreakDays: absent == 0 ? 6 : 0,
        onBreakDays: onBreakDays,
        reasonBreakdown: reasonCounts.entries
            .map((e) => MpReasonBreakdownItem(reason: e.key, count: e.value))
            .toList(),
        mismatchFlags: mismatchFlags,
        days: days,
      ),
    );
  }

  List<MpDayHistoryRecord> _historyForDevotee(String devoteeId) {
    final keys = _records.keys.toList()..sort((a, b) => b.compareTo(a));
    final activeActs = _activities.where((a) => a.active).toList()
      ..sort((a, b) => a.displayOrder.compareTo(b.displayOrder));
    final out = <MpDayHistoryRecord>[];
    for (final key in keys) {
      final isBreak = (_onBreakSnapshots[key] ?? const {}).contains(devoteeId);
      final devMap = _records[key]?[devoteeId] ?? const {};
      final entries = activeActs.map((act) {
        if (isBreak) {
          return MpActivityEntry(
            activityId: act.id,
            activityCode: act.code,
            activityName: act.name,
            status: MpAttendanceStatus.onBreak,
          );
        }
        return devMap[act.id] ??
            MpActivityEntry(
              activityId: act.id,
              activityCode: act.code,
              activityName: act.name,
              status: MpAttendanceStatus.unmarked,
            );
      }).toList(growable: false);
      out.add(
        MpDayHistoryRecord(
          date: AppDateTimeUtils.parseApiDate(key),
          onBreakSnapshot: isBreak,
          entries: entries,
        ),
      );
    }
    return out;
  }
}
