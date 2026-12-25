import 'package:flutter/foundation.dart';

import 'app_env.dart';

/// Central toggle file for endpoints marked `x-proposed: true` / `[PROPOSED]`
/// in `api-contract/openapi.yaml` (v0.4.0).
///
/// All proposed flags stay `false` by default until explicitly approved by the
/// backend/product team and scheduled for implementation.
///
/// Debug-only override: pass `--dart-define=ENABLE_PROPOSED=true` (honoured
/// ONLY when `USE_MOCK=true` AND in debug builds).
abstract final class FeatureFlags {
  /// True only in debug builds with `USE_MOCK=true` and `ENABLE_PROPOSED=true`.
  static bool get proposedOverrideActive =>
      kDebugMode && AppEnv.useMock && AppEnv.enableProposed;

  static bool _flag(bool defaultValue) =>
      proposedOverrideActive || defaultValue;

  // Sadhana
  static bool get sadhanaStats => _flag(false);
  static bool get sadhanaAuditHistory => _flag(false);

  // Seva v2 proposed endpoints
  static bool get sevaWeekStatus => _flag(false);
  static bool get sevaAvailability => _flag(false);
  static bool get sevaDirectBooking => _flag(false);
  static bool get sevaWeeklyProgress => _flag(false);
  static bool get sevaPeerReplacement => _flag(false);

  // Users / Residence / Break
  static bool get userOnBreak => _flag(false);
  static bool get residenceStatusRequests => _flag(false);

  // Counsellor proposed endpoints
  static bool get counsellorChangePendingAndWithdraw => _flag(false);

  // Registration proposed endpoints
  static bool get preacherOnboarding => _flag(false);
  static bool get registrationHistory => _flag(false);

  // Preacher proposed endpoints
  static bool get preacherDevoteeDrillDown => _flag(false);
  static bool get preacherGroupPromotion => _flag(false);
  static bool get preacherResidenceStatusQueue => _flag(false);

  // IM proposed endpoints
  static bool get imDayTable => _flag(false);
  static bool get imDevoteeLookup => _flag(false);
  static bool get imCustomSeva => _flag(false);
  static bool get imAppointments => _flag(false);

  // Centre Transfer (entire module is proposed)
  static bool get centreTransfer => _flag(false);
}
