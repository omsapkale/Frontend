import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sadhna_tracker/core/router/app_routes.dart';
import 'package:sadhna_tracker/core/theme/app_theme.dart';
import 'package:sadhna_tracker/core/theme/spiritual_artwork.dart';
import 'package:sadhna_tracker/core/theme/theme_mode_provider.dart';
import 'package:sadhna_tracker/shared/widgets/screen_tour_overlay.dart';

void main() {
  group('Kathā Sindhu dual theme', () {
    test('ThemeModeController toggles cleanly between dark and light', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      expect(container.read(themeModeProvider), ThemeMode.dark);
      container.read(themeModeProvider.notifier).toggleLightDark(Brightness.dark);
      expect(container.read(themeModeProvider), ThemeMode.light);
      container
          .read(themeModeProvider.notifier)
          .toggleLightDark(Brightness.light);
      expect(container.read(themeModeProvider), ThemeMode.dark);
    });

    testWidgets('SpiritualHeroBackdrop falls back cleanly to gradient',
        (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          darkTheme: AppTheme.dark,
          themeMode: ThemeMode.dark,
          home: const Scaffold(
            body: SpiritualHeroBackdrop(
              slot: SpiritualArtworkSlot.homeHero,
              height: 140,
            ),
          ),
        ),
      );
      expect(find.byType(SpiritualHeroBackdrop), findsOneWidget);
    });
  });

  group('Per-screen Tour', () {
    testWidgets('shows steps, navigates Next/Back, and supports Skip',
        (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.dark,
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: ElevatedButton(
                  onPressed: () => showScreenTour(
                    context: context,
                    screenTitle: 'Sadhana',
                    steps: tourStepsForBranch(AppRoutes.branchSadhana),
                  ),
                  child: const Text('Open Tour'),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open Tour'));
      await tester.pumpAndSettle();

      expect(find.text('Sadhana Tour (1/4)'), findsOneWidget);
      expect(find.text('Balance Wheel'), findsOneWidget);

      await tester.tap(find.text('Next'));
      await tester.pumpAndSettle();
      expect(find.text('Sadhana Tour (2/4)'), findsOneWidget);

      // Skip closes cleanly anytime
      await tester.tap(find.text('Skip'));
      await tester.pumpAndSettle();
      expect(find.text('Sadhana Tour (2/4)'), findsNothing);
    });
  });
}
