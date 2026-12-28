import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sadhna_tracker/core/session/session_controller.dart';
import 'package:sadhna_tracker/core/session/session_models.dart';
import 'package:sadhna_tracker/core/theme/app_theme.dart';
import 'package:sadhna_tracker/core/utils/server_clock.dart';
import 'package:sadhna_tracker/features/seva/data/mock_seva_repository.dart';
import 'package:sadhna_tracker/features/seva/data/seva_dtos.dart';
import 'package:sadhna_tracker/features/seva/data/seva_repository.dart';
import 'package:sadhna_tracker/features/seva/domain/seva_models.dart';
import 'package:sadhna_tracker/features/seva/presentation/seva_controller.dart';
import 'package:sadhna_tracker/features/seva/presentation/seva_day_detail_screen.dart';
import 'package:sadhna_tracker/features/seva/presentation/seva_home_screen.dart';
import 'package:sadhna_tracker/main.dart';

void main() {
  group('Seva v2 models & MockSevaRepository', () {
    test('has all 9 SevaAssignmentDataStatus values and 10 catalogue items',
        () async {
      expect(SevaAssignmentDataStatus.values.length, 9);
      expect(
        SevaAssignmentDataStatus.values.map((s) => s.apiValue).toSet(),
        <String>{
          'ASSIGNED',
          'NOT_REPORTED',
          'AWAITING_VERIFICATION',
          'VERIFIED',
          'REJECTED',
          'LATE_AWAITING_VERIFICATION',
          'LATE_VERIFIED',
          'LATE_REJECTED',
          'RELEASED',
        },
      );

      final repo = MockSevaRepository(
        simulatedDelay: Duration.zero,
        clock: () => DateTime.utc(2026, 12, 23, 6, 0),
      );
      final cat =
          (await repo.fetchCatalogue() as SevaSuccess<List<SevaCatalogueItem>>)
              .value;
      expect(cat.length, 10);
      expect(
        cat
            .firstWhere((c) => c.id == 'seva-morning-offering')
            .offeringWindow
            ?.startTimeIst,
        '05:00',
      );
    });

    test('supports completion reporting and resubmission after rejection',
        () async {
      final repo = MockSevaRepository(
        simulatedDelay: Duration.zero,
        clock: () => DateTime.utc(2026, 12, 23, 6, 0),
      );

      // asg-1 is ASSIGNED (current week) -> AWAITING_VERIFICATION
      final r1 = (await repo.reportCompletion(
        'asg-1',
        const SevaCompletionReportRequestDto(completed: true, remarks: 'Done'),
      ) as SevaSuccess<SevaCompletion>)
          .value;
      expect(r1.verificationStatus, SevaVerificationStatus.awaitingVerification);

      // asg-3 is REJECTED (previous week, locked) -> LATE_AWAITING_VERIFICATION
      final r2 = (await repo.reportCompletion(
        'asg-3',
        const SevaCompletionReportRequestDto(
          completed: true,
          remarks: 'Resubmitted after confirming with kitchen team',
        ),
      ) as SevaSuccess<SevaCompletion>)
          .value;
      expect(
        r2.verificationStatus,
        SevaVerificationStatus.lateAwaitingVerification,
      );
    });
  });

  group('Seva v2 UI & eligibility states', () {
    testWidgets(
        'renders My Sevas, Catalogue, Roster calendar cleanly on 320 dp @ 2.0x',
        (tester) async {
      tester.view.physicalSize = const Size(320, 740);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final clock = ServerClock.calibratedTo(DateTime.utc(2026, 12, 23, 6, 0));

      final container = ProviderContainer(
        overrides: [
          sevaRepositoryProvider.overrideWithValue(
            MockSevaRepository(
              simulatedDelay: Duration.zero,
              clock: clock.nowUtc,
            ),
          ),
        ],
      );
      addTearDown(container.dispose);
      container.read(serverClockProvider.notifier).setForTest(
            ServerClock.calibratedTo(DateTime.utc(2026, 12, 23, 6, 0)),
          );
      container.read(serverClockProvider.notifier).setForTest(clock);
      container.read(sessionControllerProvider.notifier).useMockDevotee();

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: AppTheme.dark,
            home: const MediaQuery(
              data: MediaQueryData(
                size: Size(320, 740),
                textScaler: TextScaler.linear(2.0),
              ),
              child: Scaffold(body: SevaHomeScreen()),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Morning Offering'), findsOneWidget);
      expect(find.text('Released'), findsOneWidget);

      final catChip = find.widgetWithText(ChoiceChip, 'Catalogue');
      await tester.ensureVisible(catChip);
      await tester.tap(catChip);
      await tester.pumpAndSettle();
      expect(find.text('Seva Catalogue'), findsOneWidget);
      expect(find.text('Max 2/wk'), findsWidgets);

      final rosterChip = find.widgetWithText(ChoiceChip, 'Roster');
      await tester.ensureVisible(rosterChip);
      await tester.tap(rosterChip);
      await tester.pumpAndSettle();
      expect(find.text('Swipe left or right below to switch days'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'assignment detail displays inclusive IST offering window from catalogue API',
        (tester) async {
      final clock = ServerClock.calibratedTo(DateTime.utc(2026, 12, 23, 6, 0));
      final container = ProviderContainer(
        overrides: [
          sevaRepositoryProvider.overrideWithValue(
            MockSevaRepository(
              simulatedDelay: Duration.zero,
              clock: clock.nowUtc,
            ),
          ),
        ],
      );
      addTearDown(container.dispose);
      container.read(serverClockProvider.notifier).setForTest(
            ServerClock.calibratedTo(DateTime.utc(2026, 12, 23, 6, 0)),
          );
      container.read(serverClockProvider.notifier).setForTest(clock);
      container.read(sessionControllerProvider.notifier).useMockDevotee();

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const SadhnaTrackerApp(),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Seva'));
      await tester.pumpAndSettle();

      final morningOffering = find.text('Morning Offering');
      await tester.ensureVisible(morningOffering);
      await tester.pumpAndSettle();
      await tester.tap(morningOffering);
      await tester.pumpAndSettle();

      expect(find.textContaining('05:00 – 10:00 IST (inclusive)'), findsOneWidget);
      expect(find.textContaining('TODO: Window boundary inclusivity'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'shows blocked banners for IM, On Break, Temporarily Inactive, and Non-resident',
        (tester) async {
      Future<void> verifyBanner(SessionUser user, String expectedText) async {
        final clock =
            ServerClock.calibratedTo(DateTime.utc(2026, 12, 23, 6, 0));
        final container = ProviderContainer(
          overrides: [
            sevaRepositoryProvider.overrideWithValue(
              MockSevaRepository(
                simulatedDelay: Duration.zero,
                clock: clock.nowUtc,
              ),
            ),
          ],
        );
        addTearDown(container.dispose);
      container.read(serverClockProvider.notifier).setForTest(
            ServerClock.calibratedTo(DateTime.utc(2026, 12, 23, 6, 0)),
          );
        container.read(serverClockProvider.notifier).setForTest(clock);
        container.read(sessionControllerProvider.notifier).completeSignIn(
              user: user,
              accessToken: 't',
              refreshToken: 'r',
            );

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: const SadhnaTrackerApp(),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('Seva'));
        await tester.pumpAndSettle();

        expect(find.text(expectedText), findsOneWidget);
      }

      await verifyBanner(
        const SessionUser(
          id: 'im-1',
          uniqueId: 'GGD-00007',
          fullName: 'IM',
          role: UserRole.devotee,
          isIm: true,
          accountStatus: AccountStatus.active,
          residenceStatus: ResidenceStatus.activeResident,
          centreName: 'GGD VOICE',
          groupName: 'Bhima',
        ),
        'Seva Exempt (Active IM)',
      );
      await verifyBanner(
        const SessionUser(
          id: 'brk-1',
          uniqueId: 'GGD-00013',
          fullName: 'Break User',
          role: UserRole.devotee,
          onBreak: true,
          accountStatus: AccountStatus.active,
          residenceStatus: ResidenceStatus.activeResident,
          centreName: 'GGD VOICE',
          groupName: 'Arjuna',
        ),
        'Seva Paused (On Break)',
      );
      await verifyBanner(
        const SessionUser(
          id: 'tmp-1',
          uniqueId: 'GGD-00014',
          fullName: 'Inactive User',
          role: UserRole.devotee,
          accountStatus: AccountStatus.active,
          residenceStatus: ResidenceStatus.temporarilyInactive,
          centreName: 'GGD VOICE',
          groupName: 'Arjuna',
        ),
        'Seva Paused (Temporarily Inactive)',
      );
      await verifyBanner(
        const SessionUser(
          id: 'nr-1',
          uniqueId: 'GGD-00015',
          fullName: 'Non Resident',
          role: UserRole.devotee,
          accountStatus: AccountStatus.active,
          residenceStatus: ResidenceStatus.nonResident,
          centreName: 'GGD VOICE',
          groupName: 'Arjuna',
        ),
        'Non-resident Account',
      );
    });

    testWidgets(
        'SevaDayDetailPane displays server vacantCount verbatim (no client math)',
        (tester) async {
      final date = DateTime(2026, 12, 21);
      final fakeRoster = WeeklySevaRosterData(
        weekStartDate: date,
        weekEndDate: date.add(const Duration(days: 6)),
        cells: <WeeklySevaRosterCell>[
          WeeklySevaRosterCell(
            sevaId: 's1',
            sevaName: 'Prasadam Hall Area',
            date: date,
            capacity: 5,
            // Intentionally 2 instead of capacity(5) - assignments(1) = 4
            // to prove client renders the server-returned vacantCount directly.
            vacantCount: 2,
            assignments: <SevaAssignmentData>[
              SevaAssignmentData(
                id: 'a1',
                devoteeId: 'u1',
                devoteeName: 'Dhruv Pr',
                sevaId: 's1',
                sevaName: 'Prasadam Hall Area',
                assignmentDate: date,
                status: SevaAssignmentDataStatus.assigned,
              ),
            ],
          ),
        ],
      );

      final container = ProviderContainer(
        overrides: [
          sevaControllerProvider.overrideWith(() => _FixedRosterController(fakeRoster)),
        ],
      );
      addTearDown(container.dispose);
      container.read(serverClockProvider.notifier).setForTest(
            ServerClock.calibratedTo(DateTime.utc(2026, 12, 21, 6, 0)),
          );

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: AppTheme.dark,
            home: Scaffold(body: SevaDayDetailPane(date: date)),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('2 open slots'), findsOneWidget);
      expect(find.text('2 open'), findsOneWidget);
      expect(find.text('Book'), findsNWidgets(2));
    });

    test('WeeklySevaRosterDataDto parses live backend flat assignments list', () {
      final parsed = WeeklySevaRosterDataDto.fromJson(const <String, dynamic>{
        'weekStartDate': '2026-12-21',
        'weekEndDate': '2026-12-27',
        'assignments': <Map<String, dynamic>>[
          <String, dynamic>{
            'id': 'a-1',
            'devoteeId': 'u-1',
            'devoteeName': 'Nakula Devotee',
            'sevaId': 's-1',
            'sevaName': 'Altar Cleaning',
            'assignmentDate': '2026-12-26',
            'status': 'ASSIGNED',
          },
        ],
      });
      expect(parsed.cells.length, 1);
      expect(parsed.cells.first.sevaName, 'Altar Cleaning');
      expect(parsed.cells.first.assignments.single.devoteeName, 'Nakula Devotee');
    });

    testWidgets('hides Book chips on past dates and shows only devotee names',
        (tester) async {
      final pastDate = DateTime(2026, 12, 14);
      final clock = ServerClock.calibratedTo(DateTime.utc(2026, 12, 28, 12, 0));
      final roster = WeeklySevaRosterData(
        weekStartDate: pastDate,
        weekEndDate: pastDate.add(const Duration(days: 6)),
        cells: <WeeklySevaRosterCell>[
          WeeklySevaRosterCell(
            sevaId: 's-1',
            sevaName: 'Altar Cleaning',
            date: pastDate,
            capacity: 2,
            vacantCount: 1,
            assignments: <SevaAssignmentData>[
              SevaAssignmentData(
                id: 'a-1',
                devoteeId: 'u-1',
                devoteeName: 'Nakula Devotee',
                sevaId: 's-1',
                sevaName: 'Altar Cleaning',
                assignmentDate: pastDate,
                status: SevaAssignmentDataStatus.verified,
              ),
            ],
          ),
        ],
      );

      final container = ProviderContainer(
        overrides: [
          sevaControllerProvider.overrideWith(
            () => _FixedRosterController(roster),
          ),
        ],
      );
      addTearDown(container.dispose);
      container.read(serverClockProvider.notifier).setForTest(
            ServerClock.calibratedTo(DateTime.utc(2026, 12, 23, 6, 0)),
          );
      container.read(serverClockProvider.notifier).setForTest(clock);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: AppTheme.dark,
            home: Scaffold(body: SevaDayDetailPane(date: pastDate)),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Book'), findsNothing);
      expect(find.text('Open'), findsNothing);
      expect(find.text('Nakula Devotee'), findsOneWidget);
    });
  });
}

class _FixedRosterController extends SevaController {
  _FixedRosterController(this._roster);

  final WeeklySevaRosterData _roster;

  @override
  SevaState build() => SevaState(
        weekStartDate: _roster.weekStartDate,
        roster: _roster,
        isLoading: false,
      );
}
