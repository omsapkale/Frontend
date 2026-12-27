import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sadhna_tracker/core/config/app_env.dart';
import 'package:sadhna_tracker/main.dart';

/// Live E2E test targeting the deployed Render backend (`USE_MOCK = false`,
/// `https://voice-management.onrender.com/api/v1`).
///
/// Run on a connected Android phone or emulator:
/// ```
/// flutter test integration_test/app_e2e_test.dart
/// ```
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  Future<void> pumpUntilVisible(
    WidgetTester tester,
    Finder finder, {
    Duration timeout = const Duration(seconds: 60),
    Duration step = const Duration(milliseconds: 500),
  }) async {
    final deadline = DateTime.now().add(timeout);
    while (DateTime.now().isBefore(deadline)) {
      await tester.pump(step);
      if (finder.evaluate().isNotEmpty) {
        return;
      }
    }
    fail('Timed out after ${timeout.inSeconds}s waiting for: $finder');
  }

  void expectNoErrorScreens(String screenName) {
    expect(
      find.byType(ErrorWidget),
      findsNothing,
      reason: 'Uncaught ErrorWidget shown on $screenName',
    );
    expect(
      find.textContaining('Something went wrong'),
      findsNothing,
      reason: '"Something went wrong" error state shown on $screenName',
    );
  }

  testWidgets(
    'live Render E2E: /app/config, Yudhishtir login (+919000000014), and all tabs',
    (WidgetTester tester) async {
      expect(AppEnv.useMock, isFalse, reason: 'E2E must run with USE_MOCK=false');
      expect(
        AppEnv.apiBaseUrl,
        'https://voice-management.onrender.com/api/v1',
        reason: 'E2E must target live Render backend',
      );

      final uncaughtErrors = <String>[];
      final previousOnError = FlutterError.onError;
      FlutterError.onError = (details) {
        uncaughtErrors.add(details.exceptionAsString());
        debugPrint('[E2E FlutterError] ${details.exceptionAsString()}');
        previousOnError?.call(details);
      };
      addTearDown(() => FlutterError.onError = previousOnError);

      await tester.pumpWidget(const ProviderScope(child: SadhnaTrackerApp()));

      // 1. Wait up to 60s for Render cold-start + GET /app/config + Sign In screen.
      final sendOtpButton = find.text('Send OTP');
      await pumpUntilVisible(
        tester,
        sendOtpButton,
        timeout: const Duration(seconds: 60),
      );
      expectNoErrorScreens('Sign In');

      // 2. Login with Yudhishtir Devotee (+919000000014) and fixed OTP 123456.
      final phoneField = find.byType(TextField).first;
      await tester.enterText(phoneField, '9000000014');
      await tester.pump(const Duration(milliseconds: 200));
      await tester.tap(sendOtpButton);

      final otpField = find.byType(TextField).first;
      final verifyButton = find.text('Verify & Sign In');
      await pumpUntilVisible(
        tester,
        verifyButton,
        timeout: const Duration(seconds: 60),
      );
      await tester.enterText(otpField, '123456');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump(const Duration(milliseconds: 400));
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pump(const Duration(milliseconds: 400));
      await tester.ensureVisible(verifyButton);
      await tester.pump(const Duration(milliseconds: 200));
      await tester.tap(verifyButton);

      // 3. Sadhana tab (default landing screen after login).
      await pumpUntilVisible(
        tester,
        find.text('Sadhana'),
        timeout: const Duration(seconds: 60),
      );
      await tester.pump(const Duration(seconds: 4));
      expectNoErrorScreens('Sadhana');

      // 4. Seva tab.
      await tester.tap(find.text('Seva').last);
      await tester.pump(const Duration(seconds: 4));
      expectNoErrorScreens('Seva');

      // 5. Ranks (Leaderboards) tab.
      await tester.tap(find.text('Ranks').last);
      await tester.pump(const Duration(seconds: 4));
      expectNoErrorScreens('Ranks');

      // 6. Profile tab.
      await tester.tap(find.text('Profile').last);
      await tester.pump(const Duration(seconds: 4));
      expectNoErrorScreens('Profile');

      // 7. Notifications screen (bell icon in app bar).
      final bellButton = find.byIcon(Icons.notifications_outlined);
      if (bellButton.evaluate().isNotEmpty) {
        await tester.tap(bellButton.first);
        await tester.pump(const Duration(seconds: 4));
        expectNoErrorScreens('Notifications');
      }

      expect(
        uncaughtErrors,
        isEmpty,
        reason: 'Uncaught Flutter errors occurred:\n${uncaughtErrors.join('\n')}',
      );
    },
  );
}
