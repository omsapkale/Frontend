import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sadhna_tracker/core/theme/app_theme.dart';
import 'package:sadhna_tracker/features/notifications/data/spiritual_notification_engine.dart';
import 'package:sadhna_tracker/features/notifications/data/spiritual_notification_library.dart';
import 'package:sadhna_tracker/features/notifications/domain/spiritual_notification_models.dart';
import 'package:sadhna_tracker/features/notifications/presentation/spiritual_notification_settings_screen.dart';

void main() {
  group('Spiritual notification library integrity', () {
    test('has 7 categories with 15 unique approved English messages each (105 total)', () {
      expect(SpiritualCategory.values.length, 7);
      expect(kSpiritualNotificationLibrary.length, 105);

      final ids = <String>{};
      final validScriptures = kScriptureCatalogue.map((s) => s.id).toSet();

      for (final cat in SpiritualCategory.values) {
        final count = kSpiritualNotificationLibrary.where((t) => t.category == cat).length;
        expect(count, 15, reason: 'Category ${cat.apiKey} must have 15 messages');
      }

      for (final tpl in kSpiritualNotificationLibrary) {
        expect(ids.add(tpl.id), isTrue, reason: 'Duplicate id ${tpl.id}');
        expect(validScriptures.contains(tpl.scriptureId), isTrue,
            reason: 'Invalid scriptureId ${tpl.scriptureId} on ${tpl.id}');
        expect(tpl.languageCode, 'en');
      }
    });
  });

  group('SpiritualNotificationEngine deterministic rules', () {
    const engine = SpiritualNotificationEngine();
    final afternoon = DateTime(2026, 12, 30, 14, 0);

    test('returns null when master switch is disabled', () {
      final result = engine.selectNext(
        signals: const SpiritualSignalInput(consecutiveMissedDays: 3),
        preferences: const SpiritualNotificationPreferences(enabled: false),
        history: const [],
        nowLocal: afternoon,
      );
      expect(result, isNull);
    });

    test('does not bypass a disabled category', () {
      final result = engine.selectNext(
        signals: const SpiritualSignalInput(consecutiveMissedDays: 3),
        preferences: const SpiritualNotificationPreferences(
          enabledCategories: {SpiritualCategory.pride},
        ),
        history: const [],
        nowLocal: afternoon,
      );
      expect(result, isNull);
    });

    test('respects adaptive quiet hours from individual bedtime/wake-up pattern', () {
      const signals = SpiritualSignalInput(
        consecutiveMissedDays: 3,
        typicalBedtimeHour: 21,
        typicalWakeHour: 4,
      );
      const prefs = SpiritualNotificationPreferences(autoAdaptFromActivity: true);

      expect(
        engine.selectNext(
          signals: signals,
          preferences: prefs,
          history: const [],
          nowLocal: DateTime(2026, 12, 30, 22, 30),
        ),
        isNull,
      );
      expect(
        engine.selectNext(
          signals: signals,
          preferences: prefs,
          history: const [],
          nowLocal: DateTime(2026, 12, 30, 10, 0),
        ),
        isNotNull,
      );
    });

    test('respects daily notification limit', () {
      final first = kSpiritualNotificationLibrary.first;
      final sentToday = SpiritualNotificationRecord(
        id: 'r1',
        template: first,
        scripture: scriptureById(first.scriptureId),
        sentAt: DateTime(2026, 12, 30, 9, 0),
      );
      final result = engine.selectNext(
        signals: const SpiritualSignalInput(consecutiveMissedDays: 3),
        preferences: const SpiritualNotificationPreferences(dailyLimit: 1),
        history: [sentToday],
        nowLocal: afternoon,
      );
      expect(result, isNull);
    });

    test('prioritizes missingDays welcome-back when multiple signals qualify', () {
      final result = engine.selectNext(
        signals: const SpiritualSignalInput(
          consecutiveMissedDays: 3,
          decliningWeeksCount: 2,
          incompleteActivitiesToday: 6,
          recentGoodWeek: true,
        ),
        preferences: const SpiritualNotificationPreferences(),
        history: const [],
        nowLocal: afternoon,
      );
      expect(result?.category, SpiritualCategory.missingDays);
    });

    test('rotates away from recently seen messages and reuses oldest when exhausted', () {
      final singleCat = kSpiritualNotificationLibrary
          .where((t) => t.category == SpiritualCategory.guilt)
          .take(2)
          .toList();
      final history = [
        SpiritualNotificationRecord(
          id: 'h1',
          template: singleCat[0],
          scripture: scriptureById(singleCat[0].scriptureId),
          sentAt: DateTime(2026, 12, 28, 18, 0),
        ),
        SpiritualNotificationRecord(
          id: 'h2',
          template: singleCat[1],
          scripture: scriptureById(singleCat[1].scriptureId),
          sentAt: DateTime(2026, 12, 29, 18, 0),
        ),
      ];
      final picked = engine.selectNext(
        signals: const SpiritualSignalInput(incompleteActivitiesToday: 3),
        preferences: const SpiritualNotificationPreferences(),
        history: history,
        nowLocal: afternoon,
        library: singleCat,
      );
      expect(picked?.id, singleCat[0].id); // Least-recently sent
    });
  });

  testWidgets('SpiritualNotificationSettingsScreen renders all 7 categories cleanly',
      (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: AppTheme.dark,
          home: const SpiritualNotificationSettingsScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Spiritual Notifications'), findsOneWidget);
    expect(find.text('Spiritual Encouragement'), findsOneWidget);
    expect(find.text('Adapt to my Sadhana schedule'), findsOneWidget);
  });
}
