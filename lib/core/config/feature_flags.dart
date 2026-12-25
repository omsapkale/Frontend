/// Central toggle file for endpoints marked `x-proposed: true` / `[PROPOSED]`
/// in `api-contract/openapi.yaml` (v0.4.0).
///
/// All proposed flags stay `false` by default until explicitly approved by the
/// backend/product team and scheduled for implementation.
abstract final class FeatureFlags {
  // Sadhana
  static const bool sadhanaStats = false;
  static const bool sadhanaAuditHistory = false;

  // Seva v2 proposed endpoints
  static const bool sevaWeekStatus = false;
  static const bool sevaAvailability = false;
  static const bool sevaDirectBooking = false;
  static const bool sevaWeeklyProgress = false;
  static const bool sevaPeerReplacement = false;

  // Users / Residence / Break
  static const bool userOnBreak = false;
  static const bool residenceStatusRequests = false;

  // Counsellor proposed endpoints
  static const bool counsellorChangePendingAndWithdraw = false;

  // Registration proposed endpoints
  static const bool preacherOnboarding = false;
  static const bool registrationHistory = false;

  // Preacher proposed endpoints
  static const bool preacherDevoteeDrillDown = false;
  static const bool preacherGroupPromotion = false;
  static const bool preacherResidenceStatusQueue = false;

  // IM proposed endpoints
  static const bool imDayTable = false;
  static const bool imDevoteeLookup = false;
  static const bool imCustomSeva = false;
  static const bool imAppointments = false;

  // Centre Transfer (entire module is proposed)
  static const bool centreTransfer = false;
}
