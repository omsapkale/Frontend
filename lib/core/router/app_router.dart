import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../features/auth/presentation/login_screen.dart';
import '../../features/comeback/presentation/welcome_back_screen.dart';
import '../../features/im/presentation/im_dashboard_screen.dart';
import '../../features/leaderboards/presentation/leaderboards_screen.dart';
import '../../features/morning_program/presentation/mp_incharge_screen.dart';
import '../../features/morning_program/presentation/mp_role_screen.dart';
import '../../features/morning_program/presentation/my_morning_program_screen.dart';
import '../../features/notifications/presentation/notifications_screen.dart';
import '../../features/notifications/presentation/spiritual_notification_detail_screen.dart';
import '../../features/notifications/presentation/spiritual_notification_settings_screen.dart';
import '../../features/preacher/domain/preacher_models.dart';
import '../../features/preacher/presentation/preacher_dashboard_screen.dart';
import '../../features/preacher/presentation/preacher_devotee_profile_screen.dart';
import '../../features/profile/presentation/profile_screen.dart';
import '../../features/registration/presentation/account_status_screen.dart';
import '../../features/registration/presentation/registration_screen.dart';
import '../../features/sadhana/presentation/sadhana_analytics_screen.dart';
import '../../features/sadhana/presentation/sadhana_entry_screen.dart';
import '../../features/sadhana/presentation/sadhana_home_hub_screen.dart';
import '../../features/sadhana/presentation/sadhana_history_screen.dart';
import '../../features/sadhana/presentation/sadhana_quick_entry_screen.dart';
import '../../features/sadhana/presentation/sadhana_report_screen.dart';
import '../../features/seva/presentation/seva_assignment_detail_screen.dart';
import '../../features/seva/presentation/seva_day_detail_screen.dart';
import '../../features/seva/presentation/seva_home_screen.dart';
import '../config/app_config_repository.dart';
import '../config/app_gate_screens.dart';
import '../constants/app_tokens.dart';
import '../session/session_controller.dart';
import '../session/session_models.dart';
import '../utils/date_time_utils.dart';
import 'adaptive_shell.dart';
import 'app_routes.dart';

/// Pure redirect function enforcing app config gates, auth, limited-token,
/// and role-based route guards.
///
/// Exposed for unit testing independently of widget trees.
String? computeAppRedirect({
  required AuthSessionState session,
  required String location,
  bool maintenanceMode = false,
  bool updateRequired = false,
}) {
  if (maintenanceMode) {
    return location == AppRoutes.maintenancePath
        ? null
        : AppRoutes.maintenancePath;
  }
  if (updateRequired) {
    return location == AppRoutes.updateRequiredPath
        ? null
        : AppRoutes.updateRequiredPath;
  }

  final isGateRoute = location == AppRoutes.maintenancePath ||
      location == AppRoutes.updateRequiredPath;
  if (isGateRoute) {
    return switch (session) {
      UnauthenticatedSession() => AppRoutes.loginPath,
      AuthenticatedSession(:final user) =>
        user.isActive ? AppRoutes.sadhanaPath : AppRoutes.accountStatusPath,
    };
  }

  final isPublicAuthRoute =
      location == AppRoutes.loginPath || location == AppRoutes.registerPath;
  final isAccountStatusRoute = location == AppRoutes.accountStatusPath;

  switch (session) {
    case UnauthenticatedSession():
      return isPublicAuthRoute ? null : AppRoutes.loginPath;

    case AuthenticatedSession(:final user):
      if (!user.isActive) {
        final allowResubmit = user.accountStatus == AccountStatus.rejected &&
            location == AppRoutes.registerPath;
        return (isAccountStatusRoute || allowResubmit)
            ? null
            : AppRoutes.accountStatusPath;
      }

      if (isPublicAuthRoute || isAccountStatusRoute || location == '/') {
        return AppRoutes.sadhanaPath;
      }

      // Role guards — block direct deep-link access to forbidden sections.
      if (location.startsWith(AppRoutes.preacherPath) && !user.isPreacher) {
        return AppRoutes.sadhanaPath;
      }
      if (location.startsWith(AppRoutes.imPath) && !user.isIm) {
        return AppRoutes.sadhanaPath;
      }

      return null;
  }
}

final _rootNavigatorKey = GlobalKey<NavigatorState>(debugLabel: 'root');

/// Riverpod provider creating and refreshing the declarative [GoRouter].
final appRouterProvider = Provider<GoRouter>((ref) {
  final refreshNotifier = ValueNotifier<int>(0);
  ref.listen<AuthSessionState>(
    sessionControllerProvider,
    (_, _) => refreshNotifier.value++,
  );
  ref.listen<AppConfigState>(
    appConfigControllerProvider,
    (_, _) => refreshNotifier.value++,
  );
  ref.onDispose(refreshNotifier.dispose);

  return GoRouter(
    navigatorKey: _rootNavigatorKey,
    initialLocation: AppRoutes.sadhanaPath,
    refreshListenable: refreshNotifier,
    redirect: (context, state) {
      final session = ref.read(sessionControllerProvider);
      final appConfig = ref.read(appConfigControllerProvider);
      return computeAppRedirect(
        session: session,
        location: state.matchedLocation,
        maintenanceMode: appConfig.maintenanceMode,
        updateRequired: appConfig.updateRequired,
      );
    },
    routes: [
      GoRoute(
        name: AppRoutes.maintenanceName,
        path: AppRoutes.maintenancePath,
        pageBuilder: (context, state) => _fadePage(
          context: context,
          state: state,
          child: const MaintenanceScreen(),
        ),
      ),
      GoRoute(
        name: AppRoutes.updateRequiredName,
        path: AppRoutes.updateRequiredPath,
        pageBuilder: (context, state) => _fadePage(
          context: context,
          state: state,
          child: const UpdateRequiredScreen(),
        ),
      ),
      GoRoute(
        name: AppRoutes.loginName,
        path: AppRoutes.loginPath,
        pageBuilder: (context, state) {
          final initialMobile = state.uri.queryParameters['mobile'];
          final fromRegistration =
              state.uri.queryParameters['registered'] == 'true';
          return _fadePage(
            context: context,
            state: state,
            child: LoginScreen(
              initialMobileDigits: initialMobile,
              fromRegistration: fromRegistration,
            ),
          );
        },
      ),
      GoRoute(
        name: AppRoutes.registerName,
        path: AppRoutes.registerPath,
        pageBuilder: (context, state) {
          final isResubmit = state.uri.queryParameters['mode'] == 'resubmit';
          return _fadePage(
            context: context,
            state: state,
            child: RegistrationScreen(isResubmitMode: isResubmit),
          );
        },
      ),
      GoRoute(
        name: AppRoutes.accountStatusName,
        path: AppRoutes.accountStatusPath,
        pageBuilder: (context, state) => _fadePage(
          context: context,
          state: state,
          child: const AccountStatusScreen(),
        ),
      ),
      GoRoute(
        name: AppRoutes.notificationsName,
        path: AppRoutes.notificationsPath,
        parentNavigatorKey: _rootNavigatorKey,
        pageBuilder: (context, state) => _fadePage(
          context: context,
          state: state,
          child: const NotificationsScreen(),
        ),
      ),
      GoRoute(
        name: AppRoutes.spiritualNotificationSettingsName,
        path: AppRoutes.spiritualNotificationSettingsPath,
        parentNavigatorKey: _rootNavigatorKey,
        pageBuilder: (context, state) => _fadePage(
          context: context,
          state: state,
          child: const SpiritualNotificationSettingsScreen(),
        ),
      ),
      GoRoute(
        name: AppRoutes.spiritualNotificationDetailName,
        path: AppRoutes.spiritualNotificationDetailPath,
        parentNavigatorKey: _rootNavigatorKey,
        pageBuilder: (context, state) {
          final id = state.pathParameters['id']!;
          return _fadePage(
            context: context,
            state: state,
            child: SpiritualNotificationDetailScreen(recordId: id),
          );
        },
      ),
      GoRoute(
        name: AppRoutes.sadhanaEntryName,
        path: AppRoutes.sadhanaEntryPath,
        parentNavigatorKey: _rootNavigatorKey,
        pageBuilder: (context, state) {
          final dateParam = state.uri.queryParameters['date'];
          final parsedDate = dateParam != null
              ? AppDateTimeUtils.parseApiDate(dateParam)
              : AppDateTimeUtils.todayIstDate();
          return _fadePage(
            context: context,
            state: state,
            child: SadhanaEntryScreen(entryDate: parsedDate),
          );
        },
      ),
      GoRoute(
        name: AppRoutes.sadhanaLogName,
        path: AppRoutes.sadhanaLogPath,
        parentNavigatorKey: _rootNavigatorKey,
        pageBuilder: (context, state) {
          final dateParam = state.uri.queryParameters['date'];
          final parsedDate = dateParam != null
              ? AppDateTimeUtils.parseApiDate(dateParam)
              : null;
          return _fadePage(
            context: context,
            state: state,
            child: SadhanaQuickEntryScreen(initialDate: parsedDate),
          );
        },
      ),
      GoRoute(
        name: AppRoutes.sadhanaHistoryName,
        path: AppRoutes.sadhanaHistoryPath,
        parentNavigatorKey: _rootNavigatorKey,
        pageBuilder: (context, state) => _fadePage(
          context: context,
          state: state,
          child: const SadhanaHistoryScreen(),
        ),
      ),
      GoRoute(
        name: AppRoutes.sadhanaAnalyticsName,
        path: AppRoutes.sadhanaAnalyticsPath,
        parentNavigatorKey: _rootNavigatorKey,
        pageBuilder: (context, state) => _fadePage(
          context: context,
          state: state,
          child: SadhanaAnalyticsScreen(
            devoteeId: state.uri.queryParameters['devoteeId'],
            devoteeName: state.uri.queryParameters['devoteeName'],
            devoteeGroupName: state.uri.queryParameters['groupName'],
          ),
        ),
      ),
      GoRoute(
        name: AppRoutes.sadhanaReportName,
        path: AppRoutes.sadhanaReportPath,
        parentNavigatorKey: _rootNavigatorKey,
        pageBuilder: (context, state) => _fadePage(
          context: context,
          state: state,
          child: SadhanaReportScreen(
            devoteeId: state.uri.queryParameters['devoteeId'],
            devoteeName: state.uri.queryParameters['devoteeName'],
            devoteeGroupName: state.uri.queryParameters['groupName'],
          ),
        ),
      ),
      GoRoute(
        name: AppRoutes.comebackWelcomeName,
        path: AppRoutes.comebackWelcomePath,
        parentNavigatorKey: _rootNavigatorKey,
        pageBuilder: (context, state) => _fadePage(
          context: context,
          state: state,
          child: const WelcomeBackScreen(),
        ),
      ),
      GoRoute(
        name: AppRoutes.imRoleName,
        path: AppRoutes.imRolePath,
        parentNavigatorKey: _rootNavigatorKey,
        pageBuilder: (context, state) => _fadePage(
          context: context,
          state: state,
          child: const ImRoleScreen(),
        ),
      ),
      GoRoute(
        name: AppRoutes.mpInchargeName,
        path: AppRoutes.mpInchargePath,
        parentNavigatorKey: _rootNavigatorKey,
        pageBuilder: (context, state) => _fadePage(
          context: context,
          state: state,
          child: const MpInchargeScreen(),
        ),
      ),
      GoRoute(
        name: AppRoutes.mpRoleName,
        path: AppRoutes.mpRolePath,
        parentNavigatorKey: _rootNavigatorKey,
        pageBuilder: (context, state) => _fadePage(
          context: context,
          state: state,
          child: const MpRoleScreen(),
        ),
      ),
      GoRoute(
        name: AppRoutes.myMorningProgramName,
        path: AppRoutes.myMorningProgramPath,
        parentNavigatorKey: _rootNavigatorKey,
        pageBuilder: (context, state) => _fadePage(
          context: context,
          state: state,
          child: const MyMorningProgramScreen(),
        ),
      ),
      GoRoute(
        name: AppRoutes.preacherDevoteeProfileName,
        path: AppRoutes.preacherDevoteeProfilePath,
        parentNavigatorKey: _rootNavigatorKey,
        pageBuilder: (context, state) {
          final devotee = state.extra as MonitoredDevoteeItem;
          return _fadePage(
            context: context,
            state: state,
            child: PreacherDevoteeProfileScreen(devotee: devotee),
          );
        },
      ),
      GoRoute(
        name: AppRoutes.sevaAssignmentDetailName,
        path: AppRoutes.sevaAssignmentDetailPath,
        parentNavigatorKey: _rootNavigatorKey,
        pageBuilder: (context, state) {
          final id = state.pathParameters['id']!;
          return _fadePage(
            context: context,
            state: state,
            child: SevaAssignmentDetailScreen(assignmentId: id),
          );
        },
      ),
      GoRoute(
        name: AppRoutes.sevaDayDetailName,
        path: AppRoutes.sevaDayDetailPath,
        parentNavigatorKey: _rootNavigatorKey,
        pageBuilder: (context, state) {
          final dateParam = state.pathParameters['date'];
          final parsedDate = dateParam != null
              ? AppDateTimeUtils.parseApiDate(dateParam)
              : AppDateTimeUtils.todayIstDate();
          return _fadePage(
            context: context,
            state: state,
            child: SevaDayDetailScreen(date: parsedDate),
          );
        },
      ),
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) {
          return AdaptiveAppShell(
            currentBranchIndex: navigationShell.currentIndex,
            onSelectBranch: (branchIndex) {
              navigationShell.goBranch(
                branchIndex,
                initialLocation: branchIndex == navigationShell.currentIndex,
              );
            },
            onOpenNotifications: () => context.pushNamed(
              AppRoutes.notificationsName,
            ),
            child: navigationShell,
          );
        },
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                name: AppRoutes.sadhanaName,
                path: AppRoutes.sadhanaPath,
                pageBuilder: (context, state) => const NoTransitionPage(
                  child: SadhanaHomeHubScreen(),
                ),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                name: AppRoutes.sevaName,
                path: AppRoutes.sevaPath,
                pageBuilder: (context, state) => const NoTransitionPage(
                  child: SevaHomeScreen(),
                ),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                name: AppRoutes.leaderboardsName,
                path: AppRoutes.leaderboardsPath,
                pageBuilder: (context, state) => const NoTransitionPage(
                  child: LeaderboardsScreen(),
                ),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                name: AppRoutes.preacherName,
                path: AppRoutes.preacherPath,
                pageBuilder: (context, state) => const NoTransitionPage(
                  child: PreacherDashboardScreen(),
                ),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                name: AppRoutes.imName,
                path: AppRoutes.imPath,
                pageBuilder: (context, state) => const NoTransitionPage(
                  child: ImDashboardScreen(),
                ),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                name: AppRoutes.profileName,
                path: AppRoutes.profilePath,
                pageBuilder: (context, state) => const NoTransitionPage(
                  child: ProfileScreen(),
                ),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/mp-tab',
                pageBuilder: (context, state) => const NoTransitionPage(
                  child: MpInchargeScreen(embedded: true),
                ),
              ),
            ],
          ),
        ],
      ),
    ],
  );
});

Page<void> _fadePage({
  required BuildContext context,
  required GoRouterState state,
  required Widget child,
}) {
  final reduceMotion = MediaQuery.disableAnimationsOf(context);
  if (reduceMotion) {
    return NoTransitionPage<void>(key: state.pageKey, child: child);
  }
  return CustomTransitionPage<void>(
    key: state.pageKey,
    transitionDuration: AppDurations.fast,
    reverseTransitionDuration: AppDurations.fast,
    child: child,
    transitionsBuilder: (context, animation, _, pageChild) {
      return FadeTransition(opacity: animation, child: pageChild);
    },
  );
}
