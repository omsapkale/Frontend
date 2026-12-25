import 'package:flutter/foundation.dart';

import 'app_env.dart';

/// Central toggle file for endpoints from `api-contract/openapi.yaml` (v0.4.0).
///
/// Zero endpoints remain marked `x-proposed: true` in `openapi.yaml` v0.4.0,
/// so every finalized endpoint flag below defaults to `true` (works with
/// `USE_MOCK=false` and in release builds `!kDebugMode`). Keeping one flag per
/// endpoint area lets any endpoint be disabled in a single line if needed.
///
/// Debug-only override: `--dart-define=ENABLE_PROPOSED=true` (honoured ONLY
/// when `USE_MOCK=true` AND in debug builds) remains available for future
/// `x-proposed` endpoints.
abstract final class FeatureFlags {
  /// True only in debug builds with `USE_MOCK=true` and `ENABLE_PROPOSED=true`.
  static bool get proposedOverrideActive =>
      kDebugMode && AppEnv.useMock && AppEnv.enableProposed;

  static bool _flag(bool defaultValue) =>
      proposedOverrideActive || defaultValue;

  // Sadhana (finalized in v0.4.0 — no longer x-proposed)
  static bool get sadhanaStats => _flag(true);
  static bool get sadhanaAuditHistory => _flag(true);

  // Seva v2 (finalized in v0.4.0 — no longer x-proposed)
  static bool get sevaWeekStatus => _flag(true);
  static bool get sevaAvailability => _flag(true);
  static bool get sevaDirectBooking => _flag(true);
  static bool get sevaWeeklyProgress => _flag(true);
  static bool get sevaPeerReplacement => _flag(true);

  // Users / Residence / Break (finalized in v0.4.0 — no longer x-proposed)
  static bool get userOnBreak => _flag(true);
  static bool get residenceStatusRequests => _flag(true);

  // Counsellor (finalized in v0.4.0 — no longer x-proposed)
  static bool get counsellorChangePendingAndWithdraw => _flag(true);

  // Registration (no longer x-proposed in v0.4.0; see report for summary label note)
  static bool get preacherOnboarding => _flag(true);
  static bool get registrationHistory => _flag(true);

  // Preacher v0.4.0 controls (finalized — no longer x-proposed)
  static bool get preacherDevoteeDrillDown => _flag(true);
  static bool get preacherGroupPromotion => _flag(true);
  static bool get preacherResidenceStatusQueue => _flag(true);

  // IM v0.4.0 controls (no longer x-proposed; see report for appointment summary label note)
  static bool get imDayTable => _flag(true);
  static bool get imDevoteeLookup => _flag(true);
  static bool get imCustomSeva => _flag(true);
  static bool get imAppointments => _flag(true);

  // Centre Transfer (no longer x-proposed; see report for summary label note)
  static bool get centreTransfer => _flag(true);
}
