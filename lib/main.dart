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

  // Replace Flutter's harsh red screen with a calm, plain-English fallback.
  ErrorWidget.builder = (FlutterErrorDetails details) {
    return Material(
      color: const Color(0xFF09090B),
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.error_outline_rounded,
                size: 48,
                color: Color(0xFFF2B84B),
              ),
              const SizedBox(height: 12),
              const Text(
                'Something went wrong on this screen',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Color(0xFFF4F4F6),
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Your data is safe. Please switch tabs or reopen the screen to try again.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Color(0xFFA8A8B3),
                  fontSize: 14,
                  height: 1.45,
                ),
              ),
              if (kDebugMode) ...[
                const SizedBox(height: 14),
                Text(
                  details.exceptionAsString(),
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Color(0xFF6B83A0),
                    fontSize: 11,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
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
