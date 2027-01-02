/// Central named route identifiers and paths (deep-link ready).
abstract final class AppRoutes {
  // App config gates (driven by GET /app/config)
  static const String maintenanceName = 'maintenance';
  static const String maintenancePath = '/maintenance';

  static const String updateRequiredName = 'update-required';
  static const String updateRequiredPath = '/update-required';

  // Public / pre-active routes
  static const String loginName = 'login';
  static const String loginPath = '/login';

  static const String registerName = 'register';
  static const String registerPath = '/register';

  static const String accountStatusName = 'account-status';
  static const String accountStatusPath = '/account-status';

  // Active shell tab routes
  static const String sadhanaName = 'sadhana';
  static const String sadhanaPath = '/sadhana';

  static const String sadhanaEntryName = 'sadhana-entry';
  static const String sadhanaEntryPath = '/sadhana/entry';

  static const String sadhanaLogName = 'sadhana-log';
  static const String sadhanaLogPath = '/sadhana/log';

  static const String sadhanaHistoryName = 'sadhana-history';
  static const String sadhanaHistoryPath = '/sadhana/history';

  static const String sadhanaAnalyticsName = 'sadhana-analytics';
  static const String sadhanaAnalyticsPath = '/sadhana/analytics';

  static const String sadhanaReportName = 'sadhana-report';
  static const String sadhanaReportPath = '/sadhana/report';

  static const String sevaName = 'seva';
  static const String sevaPath = '/seva';

  static const String sevaAssignmentDetailName = 'seva-assignment-detail';
  static const String sevaAssignmentDetailPath = '/seva/assignments/:id';

  static const String sevaDayDetailName = 'seva-day-detail';
  static const String sevaDayDetailPath = '/seva/roster/:date';

  static const String leaderboardsName = 'leaderboards';
  static const String leaderboardsPath = '/leaderboards';

  static const String preacherName = 'preacher';
  static const String preacherPath = '/preacher';

  static const String preacherDevoteeProfileName = 'preacher-devotee-profile';
  static const String preacherDevoteeProfilePath = '/preacher/devotees/:id';

  static const String imName = 'im';
  static const String imPath = '/im';

  static const String imRoleName = 'im-role';
  static const String imRolePath = '/im/role';

  static const String mpInchargeName = 'mp-incharge';
  static const String mpInchargePath = '/mp-incharge';

  static const String mpRoleName = 'mp-role';
  static const String mpRolePath = '/mp-incharge/role';

  static const String myMorningProgramName = 'my-morning-program';
  static const String myMorningProgramPath = '/morning-program/me';

  static const String profileName = 'profile';
  static const String profilePath = '/profile';

  // Pushed utility routes (accessible to all active roles)
  static const String notificationsName = 'notifications';
  static const String notificationsPath = '/notifications';

  static const String spiritualNotificationSettingsName =
      'spiritual-notification-settings';
  static const String spiritualNotificationSettingsPath =
      '/notifications/settings';

  static const String spiritualNotificationDetailName =
      'spiritual-notification-detail';
  static const String spiritualNotificationDetailPath =
      '/notifications/spiritual/:id';

  static const String comebackWelcomeName = 'comeback-welcome';
  static const String comebackWelcomePath = '/comeback/welcome';

  // Branch indices matching StatefulShellRoute.indexedStack order.
  static const int branchSadhana = 0;
  static const int branchSeva = 1;
  static const int branchLeaderboards = 2;
  static const int branchPreacher = 3;
  static const int branchIm = 4;
  static const int branchProfile = 5;
  static const int branchMpIncharge = 6;
}
