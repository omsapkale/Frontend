import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sadhna_tracker/core/theme/app_theme.dart';
import 'package:sadhna_tracker/features/sadhana/data/mock_sadhana_analytics_repository.dart';
import 'package:sadhna_tracker/features/sadhana/data/sadhana_analytics_repository.dart';
import 'package:sadhna_tracker/features/sadhana/domain/sadhana_analytics_models.dart';
import 'package:sadhna_tracker/features/sadhana/domain/sadhana_models.dart';
import 'package:sadhna_tracker/features/sadhana/presentation/sadhana_analytics_screen.dart';

void main() {
  group('MockSadhanaAnalyticsRepository', () {
    test('returns 9 wheel slices and includes STUDY_HOURS for Arjuna', () async {
      final repo = MockSadhanaAnalyticsRepository();
      final result = await repo.fetchAnalytics(
        period: AnalyticsPeriod.eightWeeks,
        groupName: 'Arjuna',
      );
      expect(result, isA<SadhanaSuccess<SadhanaAnalyticsSnapshot>>());
      final snapshot = (result as SadhanaSuccess<SadhanaAnalyticsSnapshot>).value;
      expect(snapshot.wheelSlices.length, 9);
      expect(snapshot.activities.any((a) => a.code == 'STUDY_HOURS'), isTrue);
      expect(snapshot.lockedWeeks.length, snapshot.weeklyPoints.length - 1);
    });

    test('omits STUDY_HOURS for Yudhishtir group', () async {
      final repo = MockSadhanaAnalyticsRepository();
      final result = await repo.fetchAnalytics(
        period: AnalyticsPeriod.fourWeeks,
        groupName: 'Yudhishtir',
      );
      final snapshot = (result as SadhanaSuccess<SadhanaAnalyticsSnapshot>).value;
      expect(snapshot.wheelSlices.length, 9);
      expect(snapshot.activities.any((a) => a.code == 'STUDY_HOURS'), isFalse);
      for (final day in snapshot.dailyPoints) {
        expect(day.activities.any((a) => a.activityCode == 'STUDY_HOURS'), isFalse);
      }
    });
  });

  testWidgets('SadhanaAnalyticsScreen renders overview sections cleanly', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sadhanaAnalyticsRepositoryProvider
              .overrideWithValue(MockSadhanaAnalyticsRepository()),
        ],
        child: MaterialApp(
          theme: AppTheme.dark,
          home: const SadhanaAnalyticsScreen(),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();

    expect(find.text('Sadhana Analytics'), findsOneWidget);
    expect(find.text('Performance Overview'), findsOneWidget);
    expect(find.text('Rotate or tap a slice to inspect • Tap center for Overview'), findsOneWidget);
    expect(find.text('OVERALL SADHANA'), findsOneWidget);
    expect(find.text('CONSISTENCY'), findsOneWidget);
  });
}
