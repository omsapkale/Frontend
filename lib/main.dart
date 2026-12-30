import 'dart:async';
import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'core/config/app_env.dart';
import 'core/router/app_router.dart';
import 'core/router/app_routes.dart';
import 'core/session/session_controller.dart';
import 'core/session/session_models.dart';
import 'core/theme/app_theme.dart';
import 'core/theme/theme_mode_provider.dart';
import 'features/notifications/data/fcm_service.dart';
import 'features/notifications/presentation/notifications_controller.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Global crash logging for uncaught widget, layout, or JSON parsing errors.
  FlutterError.onError = (FlutterErrorDetails details) {
    debugPrint(
      '[FlutterError] ${details.exceptionAsString()}\n'
      'context=${details.context}\n'
      'library=${details.library}\n'
      '${details.stack ?? ''}',
    );
    FlutterError.presentError(details);
  };

  PlatformDispatcher.instance.onError = (Object error, StackTrace stack) {
    debugPrint(
      '[UncaughtError] ${error.runtimeType}: $error\n$stack',
    );
    return false;
  };

  runApp(
    const ProviderScope(child: SadhnaTrackerApp(showSplash: true)),
  );
}

class SadhnaTrackerApp extends ConsumerWidget {
  const SadhnaTrackerApp({super.key, this.showSplash = false});

  /// Shows the brief spiritual sunrise splash overlay on real app launch.
  final bool showSplash;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(appRouterProvider);
    final themeMode = ref.watch(themeModeProvider);

    // Wire safe FCM lifecycle when running against the real backend.
    ref.listen<AuthSessionState>(sessionControllerProvider, (previous, next) {
      if (AppEnv.useMock) return;
      final fcm = ref.read(fcmServiceProvider);
      if (next is AuthenticatedSession && next.user.isActive) {
        final wasActive =
            previous is AuthenticatedSession && previous.user.isActive;
        if (!wasActive) {
          unawaited(
            fcm.setupAndRegisterToken(
              onForegroundMessage: (_) {
                unawaited(
                  ref.read(notificationsControllerProvider.notifier).refresh(),
                );
              },
              onNotificationTap: (_) {
                router.push(AppRoutes.notificationsPath);
              },
            ),
          );
        }
      } else if (next is UnauthenticatedSession &&
          previous is AuthenticatedSession) {
        unawaited(fcm.unregisterCurrentToken());
      }
    });

    return MaterialApp.router(
      title: 'VOICE Sadhana Tracker',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: themeMode,
      routerConfig: router,
      builder: showSplash
          ? (context, child) => _SpiritualSplashOverlay(
                child: child ?? const SizedBox.shrink(),
              )
          : null,
    );
  }
}

/// Shows the serene Prabhupāda sunrise painting briefly on app open,
/// fading smoothly into the active screen without blocking navigation.
class _SpiritualSplashOverlay extends StatefulWidget {
  const _SpiritualSplashOverlay({required this.child});

  final Widget child;

  @override
  State<_SpiritualSplashOverlay> createState() =>
      _SpiritualSplashOverlayState();
}

class _SpiritualSplashOverlayState extends State<_SpiritualSplashOverlay> {
  bool _visible = true;
  bool _dismissed = false;
  Timer? _fadeTimer;
  Timer? _removeTimer;

  @override
  void initState() {
    super.initState();
    _fadeTimer = Timer(const Duration(milliseconds: 1600), () {
      if (!mounted) return;
      setState(() => _visible = false);
      _removeTimer = Timer(const Duration(milliseconds: 550), () {
        if (mounted) setState(() => _dismissed = true);
      });
    });
  }

  @override
  void dispose() {
    _fadeTimer?.cancel();
    _removeTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        widget.child,
        if (!_dismissed)
          Positioned.fill(
            child: IgnorePointer(
              ignoring: !_visible,
              child: AnimatedOpacity(
                opacity: _visible ? 1.0 : 0.0,
                duration: const Duration(milliseconds: 500),
                curve: Curves.easeOut,
                child: Image.asset(
                  'assets/images/spiritual_splash.jpg',
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) => const SizedBox.shrink(),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
