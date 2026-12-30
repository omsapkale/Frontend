import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sadhna_tracker/core/router/app_routes.dart';
import 'package:sadhna_tracker/features/comeback/data/comeback_repository.dart';
import 'package:sadhna_tracker/features/comeback/domain/comeback_models.dart';
import 'package:sadhna_tracker/features/comeback/presentation/comeback_journey_card.dart';
import 'package:sadhna_tracker/features/comeback/presentation/welcome_back_screen.dart';

void main() {
  group('ComebackStatusData', () {
    test('parses server JSON accurately', () {
      final data = ComebackStatusData.fromJson({
        'journeyId': 'j-1',
        'status': 'COMEBACK_IN_PROGRESS',
        'showWelcomeScreen': false,
        'inactivityThresholdDays': 3,
        'lastActivityDate': '2026-12-15',
        'journeyDay': 2,
        'journeyMessage':
            "You're taking another step towards consistency. Keep going.",
        'consecutiveDaysCount': 2,
        'completedMilestones': ['FIRST_RETURN', 'FINDING_RHYTHM'],
        'totalPracticeDays': 42,
        'previousWeeklyPercent': 78.5,
        'scriptureRefs': ['BG 2.40', 'BG 6.40', 'BG 9.31', 'NOI 3', 'SB 1.2.6'],
      });

      expect(data.status, ComebackStatus.inProgress);
      expect(data.isInProgress, isTrue);
      expect(data.journeyDay, 2);
      expect(data.completedMilestones, ['FIRST_RETURN', 'FINDING_RHYTHM']);
      expect(data.previousWeeklyPercent, 78.5);
    });
  });

  group('WelcomeBackScreen', () {
    testWidgets('renders compassionate copy, previous stats, and optional mode',
        (tester) async {
      final mockRepo = MockComebackRepository(
        initial: const ComebackStatusData(
          journeyId: 'j-welcome',
          status: ComebackStatus.returning,
          showWelcomeScreen: true,
          totalPracticeDays: 28,
          previousWeeklyPercent: 78.0,
        ),
      );

      final router = GoRouter(
        initialLocation: AppRoutes.comebackWelcomePath,
        routes: [
          GoRoute(
            path: AppRoutes.comebackWelcomePath,
            builder: (_, _) => const WelcomeBackScreen(),
          ),
          GoRoute(
            path: AppRoutes.sadhanaLogPath,
            builder: (_, _) => const Scaffold(body: Text('LOG_SCREEN')),
          ),
          GoRoute(
            path: AppRoutes.sadhanaPath,
            builder: (_, _) => const Scaffold(body: Text('ANALYTICS_SCREEN')),
          ),
        ],
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            comebackRepositoryProvider.overrideWithValue(mockRepo),
          ],
          child: MaterialApp.router(routerConfig: router),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Welcome back 🙏'), findsOneWidget);
      expect(
        find.text(
          "It's okay. Your journey doesn't end because of a few missed days.",
        ),
        findsOneWidget,
      );
      expect(find.text('Previous weekly achievement: 78%'), findsOneWidget);
      expect(find.text('28 practice days recorded'), findsOneWidget);
      expect(find.text('Complete Sadhana'), findsOneWidget);
      expect(find.text('One Activity'), findsOneWidget);

      // Select One Activity (UI focus only) and tap Start Today's Sadhana
      await tester.ensureVisible(find.text('One Activity'));
      await tester.tap(find.text('One Activity'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text("Start Today's Sadhana"));
      await tester.tap(find.text("Start Today's Sadhana"));
      await tester.pumpAndSettle();

      expect(find.text('LOG_SCREEN'), findsOneWidget);
    });
  });

  group('ComebackJourneyCard', () {
    testWidgets('shows Day N of 7, message, and earned milestones',
        (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: ComebackJourneyCard(
              data: ComebackStatusData(
                status: ComebackStatus.inProgress,
                showWelcomeScreen: false,
                journeyDay: 3,
                journeyMessage:
                    "You're finding your rhythm again. Continue with patience.",
                completedMilestones: ['FIRST_RETURN', 'FINDING_RHYTHM'],
              ),
            ),
          ),
        ),
      );

      expect(find.text('Day 3 of 7'), findsOneWidget);
      expect(find.text('First Return'), findsOneWidget);
      expect(find.text('Finding Rhythm'), findsOneWidget);
    });

    testWidgets('hides when not in progress', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: ComebackJourneyCard(
              data: ComebackStatusData(
                status: ComebackStatus.active,
                showWelcomeScreen: false,
              ),
            ),
          ),
        ),
      );

      expect(find.textContaining('Day '), findsNothing);
    });
  });
}
