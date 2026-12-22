import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sadhna_tracker/core/network/app_failure.dart';
import 'package:sadhna_tracker/core/router/app_router.dart';
import 'package:sadhna_tracker/core/router/app_routes.dart';
import 'package:sadhna_tracker/core/session/session_controller.dart';
import 'package:sadhna_tracker/core/session/session_models.dart';
import 'package:sadhna_tracker/core/theme/app_theme.dart';
import 'package:sadhna_tracker/core/utils/date_time_utils.dart';
import 'package:sadhna_tracker/features/seva/data/mock_seva_repository.dart';
import 'package:sadhna_tracker/features/seva/data/seva_dtos.dart';
import 'package:sadhna_tracker/features/seva/data/seva_repository.dart';
import 'package:sadhna_tracker/features/seva/domain/seva_models.dart';
import 'package:sadhna_tracker/features/seva/presentation/seva_day_detail_screen.dart';
import 'package:sadhna_tracker/features/seva/presentation/seva_home_screen.dart';
import 'package:sadhna_tracker/shared/widgets/app_month_calendar.dart';

class _MissingCapacitySevaRepository extends MockSevaRepository {
  _MissingCapacitySevaRepository() : super(simulatedDelay: Duration.zero);

  @override
  Future<SevaResult<List<SevaSlot>>> fetchSlots({
    DateTime? fromDate,
    DateTime? toDate,
  }) async {
    return const SevaSuccess<List<SevaSlot>>(<SevaSlot>[
      SevaSlot(
        id: 'slot-morning',
        name: 'Morning',
        startTime: '05:00',
        endTime: '10:00',
        capacity: null,
        assignedCount: null,
        active: true,
      ),
      SevaSlot(
        id: 'slot-noon',
        name: 'Noon',
        startTime: '11:00',
        endTime: '15:00',
        capacity: null,
        assignedCount: null,
        active: true,
      ),
      SevaSlot(
        id: 'slot-evening',
        name: 'Evening',
        startTime: '17:00',
        endTime: '21:00',
        capacity: null,
        assignedCount: null,
        active: true,
      ),
    ]);
  }
}

void main() {
  group('MockSevaRepository rules', () {
    late MockSevaRepository repo;

    setUp(() {
      repo = MockSevaRepository(simulatedDelay: Duration.zero);
    });

    test('create, update, and withdraw pending request succeed', () async {
      final createdRes = await repo.createRequest(
        SevaRequestCreateDto(
          sevaId: 'seva-altar',
          slotId: 'slot-morning',
          requestedDate: AppDateTimeUtils.todayIstDate(),
          remarks: 'Initial note',
        ),
      );
      expect(createdRes, isA<SevaSuccess<SevaRequest>>());
      final created = (createdRes as SevaSuccess<SevaRequest>).value;
      expect(created.status, SevaRequestStatus.pending);
      expect(created.sevaName, 'Altar Cleaning');

      final updatedRes = await repo.updateRequest(
        created.id,
        const SevaRequestUpdateDto(
          slotId: 'slot-evening',
          remarks: 'Updated note',
        ),
      );
      expect(updatedRes, isA<SevaSuccess<SevaRequest>>());
      final updated = (updatedRes as SevaSuccess<SevaRequest>).value;
      expect(updated.slotId, 'slot-evening');
      expect(updated.remarks, 'Updated note');

      final withdrawRes = await repo.withdrawRequest(created.id);
      expect(withdrawRes, isA<SevaSuccess<void>>());

      final editAfterWithdraw = await repo.updateRequest(
        created.id,
        const SevaRequestUpdateDto(remarks: 'Should fail'),
      );
      expect(editAfterWithdraw, isA<SevaError<SevaRequest>>());
      expect(
        (editAfterWithdraw as SevaError<SevaRequest>).failure,
        isA<ConflictFailure>(),
      );
    });

    test('blocks editing and withdrawing non-pending request with 409',
        () async {
      final editRes = await repo.updateRequest(
        'req-2',
        const SevaRequestUpdateDto(remarks: 'Blocked edit'),
      );
      expect(editRes, isA<SevaError<SevaRequest>>());
      expect(
          (editRes as SevaError<SevaRequest>).failure, isA<ConflictFailure>());

      final withdrawRes = await repo.withdrawRequest('req-2');
      expect(withdrawRes, isA<SevaError<void>>());
      expect((withdrawRes as SevaError<void>).failure, isA<ConflictFailure>());
    });

    test('change request enforces mandatory reason (400 field error)',
        () async {
      final res = await repo.createChangeRequest(
        'asg-1',
        const SevaAssignmentChangeRequestCreateDto(reason: 'no'),
      );
      expect(res, isA<SevaError<SevaChangeRequest>>());
      final failure = (res as SevaError<SevaChangeRequest>).failure;
      expect(failure, isA<ValidationFailure>());
      expect(failure.fieldErrors['reason'], isNotEmpty);

      final okRes = await repo.createChangeRequest(
        'asg-1',
        const SevaAssignmentChangeRequestCreateDto(
          requestedSlotId: 'slot-evening',
          reason: 'Morning exam conflict',
        ),
      );
      expect(okRes, isA<SevaSuccess<SevaChangeRequest>>());
    });

    test(
        'completion report sets AWAITING_VERIFICATION / LATE_AWAITING_VERIFICATION',
        () async {
      final onTimeRes = await repo.reportCompletion(
        'asg-1',
        const SevaCompletionReportRequestDto(
          completed: true,
          remarks: 'Finished on time',
        ),
      );
      expect(onTimeRes, isA<SevaSuccess<SevaCompletion>>());
      expect(
        (onTimeRes as SevaSuccess<SevaCompletion>).value.verificationStatus,
        SevaVerificationStatus.awaitingVerification,
      );

      final lateRes = await repo.reportCompletion(
        'asg-3',
        const SevaCompletionReportRequestDto(
          completed: true,
          remarks: 'Resubmitting late',
        ),
      );
      expect(lateRes, isA<SevaSuccess<SevaCompletion>>());
      expect(
        (lateRes as SevaSuccess<SevaCompletion>).value.verificationStatus,
        SevaVerificationStatus.lateAwaitingVerification,
      );
    });
  });

  group('Seva redesigned UI & navigation checks', () {
    testWidgets(
      'simple cards, 3 tabs, and calendar render on 320 dp @ 2.0x with zero overflow',
      (tester) async {
        tester.view.physicalSize = const Size(320, 740);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final container = ProviderContainer(
          overrides: [
            sevaRepositoryProvider.overrideWithValue(
              MockSevaRepository(simulatedDelay: Duration.zero),
            ),
          ],
        );
        addTearDown(container.dispose);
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

        // My Sevas cards stay concise: no offering TODO note or Request Change button.
        expect(find.text('Assigned Sevas'), findsOneWidget);
        expect(find.text('Morning Offering'), findsOneWidget);
        expect(find.textContaining('TODO: Window boundary'), findsNothing);
        expect(find.text('Request Change'), findsNothing);
        expect(find.text('Report Completion'), findsOneWidget);
        expect(find.text('Completion History'), findsOneWidget);

        // Requests cards omit remarks, submitted time, and Edit/Withdraw buttons.
        await tester.tap(find.text('Requests'));
        await tester.pumpAndSettle();
        expect(find.text('My Seva Requests'), findsOneWidget);
        expect(find.text('New Seva Request'), findsOneWidget);
        expect(find.text('Alternative Assigned'), findsOneWidget);
        expect(find.textContaining('Submitted:'), findsNothing);
        expect(find.textContaining('Remarks:'), findsNothing);
        expect(find.text('Withdraw'), findsNothing);

        // Roster shows simple month calendar header and legend.
        await tester.tap(find.text('Roster'));
        await tester.pumpAndSettle();
        final today = AppDateTimeUtils.todayIstDate();
        expect(
          find.text(AppDateTimeUtils.formatMonthFriendly(today)),
          findsOneWidget,
        );
        expect(find.byType(AppMonthCalendar), findsOneWidget);
        expect(find.text('Open slots'), findsOneWidget);
        expect(find.text('Full'), findsOneWidget);
        expect(find.text('None scheduled'), findsOneWidget);

        // Loaded week dates include non-colour markers in Semantics.
        final calendar =
            tester.widget<AppMonthCalendar>(find.byType(AppMonthCalendar));
        final weekStart = AppDateTimeUtils.weekStartMonday(today);
        final monKey = AppDateTimeUtils.formatDateForApi(weekStart);
        expect(calendar.dayMarkers?.containsKey(monKey), isTrue);
        final nextMonthOutside = AppDateTimeUtils.formatDateForApi(
          weekStart.add(const Duration(days: 14)),
        );
        expect(calendar.dayMarkers?.containsKey(nextMonthOutside), isFalse);

        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'card tap-through opens assignment & request detail pages and preserves tab',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final container = ProviderContainer(
          overrides: [
            sevaRepositoryProvider.overrideWithValue(
              MockSevaRepository(simulatedDelay: Duration.zero),
            ),
          ],
        );
        addTearDown(container.dispose);
        container.read(sessionControllerProvider.notifier).useMockDevotee();
        final router = container.read(appRouterProvider);
        router.go(AppRoutes.sevaPath);

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: MaterialApp.router(
              theme: AppTheme.dark,
              routerConfig: router,
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Tap assigned Seva card -> Assignment Detail page.
        await tester.tap(find.text('Morning Offering').first);
        await tester.pumpAndSettle();
        expect(find.text('Seva Details'), findsOneWidget);
        expect(
          find.textContaining('5:00 AM – 10:00 AM IST'),
          findsAtLeastNWidgets(1),
        );
        expect(
          find.textContaining('TODO: Window boundary inclusivity TBD.'),
          findsOneWidget,
        );
        expect(find.text('Request Change'), findsOneWidget);
        expect(find.text('Completion History'), findsOneWidget);

        // Pop back -> returns to Seva tab cleanly.
        router.pop();
        await tester.pumpAndSettle();
        expect(find.text('Assigned Sevas'), findsOneWidget);

        // Switch to Requests tab and tap ALTERNATIVE_SEVA_ASSIGNED card.
        await tester.tap(find.text('Requests'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Temple Hall Morning'));
        await tester.pumpAndSettle();
        expect(find.text('Request Details'), findsOneWidget);
        expect(find.textContaining('Submitted:'), findsOneWidget);
        expect(
          find.textContaining('An alternative Seva was assigned by the IM.'),
          findsOneWidget,
        );

        router.pop();
        await tester.pumpAndSettle();
        expect(find.text('My Seva Requests'), findsOneWidget);

        // Tap pending request -> Edit Request & Withdraw visible.
        await tester.tap(find.text('Morning Offering').first);
        await tester.pumpAndSettle();
        expect(find.text('Edit Request'), findsOneWidget);
        expect(find.text('Withdraw'), findsOneWidget);

        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'Day Detail open chips prefill request sheet for eligible devotee',
      (tester) async {
        tester.view.physicalSize = const Size(360, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final today = AppDateTimeUtils.todayIstDate();
        final weekStart = AppDateTimeUtils.weekStartMonday(today);
        final container = ProviderContainer(
          overrides: [
            sevaRepositoryProvider.overrideWithValue(
              MockSevaRepository(simulatedDelay: Duration.zero),
            ),
          ],
        );
        addTearDown(container.dispose);
        container.read(sessionControllerProvider.notifier).useMockDevotee();

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: MaterialApp(
              theme: AppTheme.dark,
              home: SevaDayDetailScreen(date: weekStart),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Dhruv Pr'), findsOneWidget);
        expect(find.text('Open'), findsWidgets);

        await tester.tap(find.byIcon(Icons.add_rounded).first);
        await tester.pumpAndSettle();
        expect(find.text('New Seva Request'), findsOneWidget);
        expect(find.text('Submit Request'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'IM hides request actions and Temporarily Inactive shows paused notice in Day Detail',
      (tester) async {
        tester.view.physicalSize = const Size(360, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final weekStart =
            AppDateTimeUtils.weekStartMonday(AppDateTimeUtils.todayIstDate());

        // Active IM case.
        final imContainer = ProviderContainer(
          overrides: [
            sevaRepositoryProvider.overrideWithValue(
              MockSevaRepository(simulatedDelay: Duration.zero),
            ),
          ],
        );
        addTearDown(imContainer.dispose);
        imContainer.read(sessionControllerProvider.notifier).useMockIm();

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: imContainer,
            child: MaterialApp(
              theme: AppTheme.dark,
              home: SevaDayDetailScreen(date: weekStart),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byIcon(Icons.add_rounded), findsNothing);
        expect(find.text('Open'), findsWidgets);

        // Temporarily Inactive case.
        final pausedContainer = ProviderContainer(
          overrides: [
            sevaRepositoryProvider.overrideWithValue(
              MockSevaRepository(simulatedDelay: Duration.zero),
            ),
          ],
        );
        addTearDown(pausedContainer.dispose);
        pausedContainer.read(sessionControllerProvider.notifier).completeSignIn(
              accessToken: 'tok',
              refreshToken: 'ref',
              user: const SessionUser(
                id: 'u-paused',
                uniqueId: 'GGD-00099',
                fullName: 'Paused Devotee',
                role: UserRole.devotee,
                centreName: 'GGD VOICE',
                groupName: 'Nakula',
                residenceStatus: ResidenceStatus.temporarilyInactive,
                accountStatus: AccountStatus.active,
              ),
            );

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: pausedContainer,
            child: MaterialApp(
              theme: AppTheme.dark,
              home: SevaDayDetailScreen(date: weekStart),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          find.text('Seva Paused (Temporarily Inactive)'),
          findsOneWidget,
        );
        expect(find.byIcon(Icons.add_rounded), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'missing capacity/assignedCount renders no chips and no open count',
      (tester) async {
        final weekStart =
            AppDateTimeUtils.weekStartMonday(AppDateTimeUtils.todayIstDate());
        final container = ProviderContainer(
          overrides: [
            sevaRepositoryProvider
                .overrideWithValue(_MissingCapacitySevaRepository()),
          ],
        );
        addTearDown(container.dispose);
        container.read(sessionControllerProvider.notifier).useMockDevotee();

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: MaterialApp(
              theme: AppTheme.dark,
              home: SevaDayDetailScreen(date: weekStart),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Altar Cleaning'), findsOneWidget);
        expect(find.text('Open'), findsNothing);
        expect(find.textContaining('open slot'), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'expanded 1000 dp renders Roster calendar and Day Detail side by side',
      (tester) async {
        tester.view.physicalSize = const Size(1000, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final container = ProviderContainer(
          overrides: [
            sevaRepositoryProvider.overrideWithValue(
              MockSevaRepository(simulatedDelay: Duration.zero),
            ),
          ],
        );
        addTearDown(container.dispose);
        container.read(sessionControllerProvider.notifier).useMockDevotee();

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: MaterialApp(
              theme: AppTheme.dark,
              home: const MediaQuery(
                data: MediaQueryData(size: Size(1000, 800)),
                child: Scaffold(body: SevaHomeScreen()),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text('Roster'));
        await tester.pumpAndSettle();
        expect(find.byType(AppMonthCalendar), findsOneWidget);
        expect(find.byType(SevaDayDetailPane), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'active IM sees Seva Exempt banner and cannot create new Seva requests',
      (tester) async {
        tester.view.physicalSize = const Size(360, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final container = ProviderContainer(
          overrides: [
            sevaRepositoryProvider.overrideWithValue(
              MockSevaRepository(simulatedDelay: Duration.zero),
            ),
          ],
        );
        addTearDown(container.dispose);
        container.read(sessionControllerProvider.notifier).useMockIm();

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: MaterialApp(
              theme: AppTheme.dark,
              home: const Scaffold(body: SevaHomeScreen()),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Seva Exempt (Active IM)'), findsOneWidget);
        expect(find.text('Report Completion'), findsNothing);

        await tester.tap(find.text('Requests'));
        await tester.pumpAndSettle();
        expect(find.text('New Seva Request'), findsNothing);

        expect(tester.takeException(), isNull);
      },
    );
  });
}
