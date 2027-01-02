import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sadhna_tracker/core/utils/server_clock.dart';
import 'package:sadhna_tracker/features/morning_program/data/mock_mp_repository.dart';
import 'package:sadhna_tracker/features/morning_program/data/mp_repository.dart';
import 'package:sadhna_tracker/features/morning_program/domain/mp_models.dart';
import 'package:sadhna_tracker/features/morning_program/domain/mp_notification_engine.dart';
import 'package:sadhna_tracker/features/preacher/domain/devotee_centre_role.dart';

List<MpActivityEntry> _entries(List<MpAttendanceStatus> statuses) {
  const names = [
    ('MANGAL_ARTI', 'Mangal Arati'),
    ('NARASIMHA_ARTI', 'Narasimha Arati'),
    ('TULSI_ARTI', 'Tulsi Arati'),
    ('SHIKSHA_ASHTAKAM', 'Shiksha Ashtakam'),
    ('MORNING_CLASS', 'Morning Class'),
  ];
  return List.generate(
    statuses.length,
    (i) => MpActivityEntry(
      activityId: 'act-$i',
      activityCode: names[i].$1,
      activityName: names[i].$2,
      status: statuses[i],
    ),
  );
}

void main() {
  group('MpNotificationEngine', () {
    test('classifies all 7 notification categories accurately', () {
      expect(
        MpNotificationEngine.classify(_entries([
          MpAttendanceStatus.present,
          MpAttendanceStatus.present,
          MpAttendanceStatus.present,
          MpAttendanceStatus.present,
        ])),
        MpNotificationCategory.fullAttendance,
      );
      expect(
        MpNotificationEngine.classify(_entries([
          MpAttendanceStatus.present,
          MpAttendanceStatus.present,
          MpAttendanceStatus.present,
          MpAttendanceStatus.absent,
        ])),
        MpNotificationCategory.oneAbsent,
      );
      expect(
        MpNotificationEngine.classify(_entries([
          MpAttendanceStatus.present,
          MpAttendanceStatus.absent,
          MpAttendanceStatus.present,
          MpAttendanceStatus.absent,
        ])),
        MpNotificationCategory.twoOrMoreAbsent,
      );
      expect(
        MpNotificationEngine.classify(_entries([
          MpAttendanceStatus.present,
          MpAttendanceStatus.late,
          MpAttendanceStatus.present,
          MpAttendanceStatus.present,
        ])),
        MpNotificationCategory.oneLate,
      );
      expect(
        MpNotificationEngine.classify(_entries([
          MpAttendanceStatus.present,
          MpAttendanceStatus.late,
          MpAttendanceStatus.present,
          MpAttendanceStatus.absent,
        ])),
        MpNotificationCategory.mixed,
      );
      expect(
        MpNotificationEngine.classify(_entries([
          MpAttendanceStatus.late,
          MpAttendanceStatus.late,
          MpAttendanceStatus.late,
          MpAttendanceStatus.late,
        ])),
        MpNotificationCategory.allLate,
      );
      expect(
        MpNotificationEngine.classify(_entries([
          MpAttendanceStatus.absent,
          MpAttendanceStatus.absent,
          MpAttendanceStatus.absent,
          MpAttendanceStatus.absent,
        ])),
        MpNotificationCategory.allAbsent,
      );
    });

    test('rotates templates and suppresses duplicate/edit notifications', () {
      final engine = MpNotificationEngine();
      final full = _entries([
        MpAttendanceStatus.present,
        MpAttendanceStatus.present,
        MpAttendanceStatus.present,
        MpAttendanceStatus.present,
      ]);

      final first = engine.buildForSubmission(
        devoteeId: 'd1',
        devoteeName: 'Arjun Sharma',
        dateKey: '2026-12-30',
        entries: full,
      );
      final duplicate = engine.buildForSubmission(
        devoteeId: 'd1',
        devoteeName: 'Arjun Sharma',
        dateKey: '2026-12-30',
        entries: full,
      );
      final nextDay = engine.buildForSubmission(
        devoteeId: 'd1',
        devoteeName: 'Arjun Sharma',
        dateKey: '2026-12-31',
        entries: full,
      );

      expect(first, isNotNull);
      expect(duplicate, isNull);
      expect(nextDay, isNotNull);
      expect(nextDay!.templateIndex, isNot(first!.templateIndex));
    });

    test('never notifies when any activity is unmarked', () {
      final engine = MpNotificationEngine();
      final msg = engine.buildForSubmission(
        devoteeId: 'd1',
        devoteeName: 'Arjun',
        dateKey: '2026-12-31',
        entries: _entries([
          MpAttendanceStatus.present,
          MpAttendanceStatus.present,
          MpAttendanceStatus.unmarked,
          MpAttendanceStatus.present,
        ]),
      );
      expect(msg, isNull);
    });

    test('milestone notification sent at most once per milestone', () {
      final engine = MpNotificationEngine();
      expect(
        engine.buildMilestoneIfNew(devoteeId: 'd1', consecutiveFullDays: 7),
        isNotNull,
      );
      expect(
        engine.buildMilestoneIfNew(devoteeId: 'd1', consecutiveFullDays: 7),
        isNull,
      );
      expect(
        engine.buildMilestoneIfNew(devoteeId: 'd1', consecutiveFullDays: 15),
        isNotNull,
      );
      expect(
        engine.buildMilestoneIfNew(devoteeId: 'd1', consecutiveFullDays: 30),
        isNotNull,
      );
    });
  });

  group('MockMorningProgramRepository rules', () {
    late ServerClock clock;
    late MockMorningProgramRepository repo;

    setUp(() {
      clock = ServerClock.calibratedTo(DateTime.utc(2026, 12, 31, 6, 0));
      repo = MockMorningProgramRepository(
        serverClock: clock,
        notificationEngine: MpNotificationEngine(),
      );
    });

    test('blocks future dates', () async {
      final res = await repo.saveAttendanceBulk(
        date: DateTime(2027, 1, 5),
        entries: const [
          MpBulkEntryInput(
            devoteeId: 'dev-1',
            activityId: 'act-mangal',
            status: MpAttendanceStatus.present,
          ),
        ],
      );
      expect(res, isA<MpError<MpAttendanceSheet>>());
      expect(
        (res as MpError<MpAttendanceSheet>).failure.code,
        'FUTURE_DATE_NOT_ALLOWED',
      );
    });

    test('blocks locked weeks past Tuesday 00:00:00 IST', () async {
      final res = await repo.saveAttendanceBulk(
        date: DateTime(2026, 12, 21), // Previous Mon–Sun week
        entries: const [
          MpBulkEntryInput(
            devoteeId: 'dev-1',
            activityId: 'act-mangal',
            status: MpAttendanceStatus.present,
          ),
        ],
      );
      expect(res, isA<MpError<MpAttendanceSheet>>());
      expect(
        (res as MpError<MpAttendanceSheet>).failure.code,
        'WEEK_PERMANENTLY_LOCKED',
      );
    });

    test('locks ON_BREAK rows and prevents marking absent', () async {
      final res = await repo.saveAttendanceBulk(
        date: DateTime(2026, 12, 31),
        entries: const [
          MpBulkEntryInput(
            devoteeId: 'dev-4', // seeded on break
            activityId: 'act-mangal',
            status: MpAttendanceStatus.absent,
          ),
        ],
      );
      expect(res, isA<MpError<MpAttendanceSheet>>());
      expect(
        (res as MpError<MpAttendanceSheet>).failure.code,
        'DEVOTEE_ON_BREAK_LOCKED',
      );
    });

    test('single save produces one combined notification per devotee', () async {
      final res = await repo.saveAttendanceBulk(
        date: DateTime(2026, 12, 31),
        entries: const [
          MpBulkEntryInput(
            devoteeId: 'dev-2',
            activityId: 'act-mangal',
            status: MpAttendanceStatus.present,
          ),
          MpBulkEntryInput(
            devoteeId: 'dev-2',
            activityId: 'act-narasimha',
            status: MpAttendanceStatus.present,
          ),
          MpBulkEntryInput(
            devoteeId: 'dev-2',
            activityId: 'act-tulsi',
            status: MpAttendanceStatus.present,
          ),
          MpBulkEntryInput(
            devoteeId: 'dev-2',
            activityId: 'act-sa',
            status: MpAttendanceStatus.present,
          ),
          MpBulkEntryInput(
            devoteeId: 'dev-2',
            activityId: 'act-class',
            status: MpAttendanceStatus.present,
          ),
        ],
      );
      expect(res, isA<MpSuccess<MpAttendanceSheet>>());
      final ok = res as MpSuccess<MpAttendanceSheet>;
      expect(ok.notifications.length, 1);
      expect(
        ok.notifications.first.category,
        MpNotificationCategory.fullAttendance,
      );
    });

    test('temporary handover can be created and reclaimed', () async {
      final created = await repo.createHandover(
        toDevoteeId: 'dev-2',
        note: 'Travelling for exams',
      );
      expect(created, isA<MpSuccess<MpHandover>>());
      final handover = (created as MpSuccess<MpHandover>).data;
      expect(handover.status, MpHandoverStatus.active);

      final reclaimed = await repo.reclaimHandover(handover.id);
      expect(reclaimed, isA<MpSuccess<MpHandover>>());
      expect(
        (reclaimed as MpSuccess<MpHandover>).data.status,
        MpHandoverStatus.reclaimed,
      );
    });
  });

  group('DevoteeCentreRolesNotifier (single designation rule)', () {
    test('replaces previous designation instead of allowing multiple', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final notifier = container.read(devoteeCentreRolesProvider.notifier);
      notifier.setRole('dev-1', DevoteeCentreRole.im);
      expect(notifier.roleFor('dev-1'), DevoteeCentreRole.im);

      notifier.setRole('dev-1', DevoteeCentreRole.morningProgramIncharge);
      expect(
        notifier.roleFor('dev-1'),
        DevoteeCentreRole.morningProgramIncharge,
      );

      notifier.clearRole('dev-1');
      expect(notifier.roleFor('dev-1'), isNull);
    });
  });
}
