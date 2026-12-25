import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/app_env.dart';
import '../../../core/network/dio_client.dart';
import '../../../shared/models/decision_request.dart';
import '../../users/domain/user_models.dart';
import '../domain/preacher_models.dart';
import 'dio_preacher_repository.dart';
import 'mock_preacher_repository.dart';
import 'preacher_dtos.dart';

/// Repository contract matching the Preacher module in `openapi.yaml` (v0.4.0).
///
/// Preachers are strictly view-only for Sadhana entries/scores, Seva
/// completions, and IM Seva allocations. A preacher can never be an IM.
///
/// Optional/proposed endpoints (`onboarding`, `devotee drill-down`,
/// `group promotion`, `residence-status queues`) stay gated behind
/// `FeatureFlags`.
abstract interface class PreacherRepository {
  /// `GET /preacher/dashboard`
  Future<PreacherResult<PreacherDashboardData>> fetchDashboard();

  /// `GET /preacher/counselees`
  Future<PreacherResult<List<DevoteeSummary>>> fetchCounselees({
    String? groupId,
    String? search,
    int page = 0,
    int size = 50,
  });

  /// `GET /preacher/centre-residents`
  Future<PreacherResult<List<DevoteeSummary>>> fetchCentreResidents({
    String? groupId,
    String? search,
    int page = 0,
    int size = 50,
  });

  /// `GET /preacher/devotees` (deduplicated with `relationship`)
  Future<PreacherResult<List<MonitoredDevoteeItem>>> fetchMonitoredDevotees({
    String? groupId,
    DevoteeRelationship? relationship,
    String? search,
    int page = 0,
    int size = 50,
  });

  /// `POST /preacher/devotees/{id}/suspend` (reason mandatory)
  Future<PreacherResult<ApiUserProfile>> suspendDevotee(
    String devoteeId,
    SuspendDevoteeRequestDto request,
  );

  /// `POST /preacher/devotees/{id}/reactivate`
  Future<PreacherResult<ApiUserProfile>> reactivateDevotee(String devoteeId);

  /// `PUT /preacher/devotees/{id}/residence-status`
  /// Setting `NON_RESIDENT` releases future booked Sevas.
  Future<PreacherResult<ApiUserProfile>> updateResidenceStatus(
    String devoteeId,
    DirectResidenceStatusRequestDto request,
  );

  /// `GET /preacher/registrations/pending`
  Future<PreacherResult<List<PreacherRegistrationItem>>>
      fetchPendingRegistrations({
    int page = 0,
    int size = 50,
  });

  /// `POST /preacher/registrations/{id}/decision`
  Future<PreacherResult<void>> decideRegistration(
    String registrationId,
    DecisionRequestDto decision,
  );

  /// `GET /preacher/requests/pending`
  Future<PreacherResult<List<PreacherRequestItem>>> fetchPendingRequests({
    int page = 0,
    int size = 50,
  });

  /// `POST /preacher/requests/{id}/decision`
  Future<PreacherResult<PreacherRequestItem>> decideRequest(
    String requestId,
    DecisionRequestDto decision,
  );

  // ── Proposed / flag-gated endpoints ────────────────────────────────────────

  /// `GET /preacher/onboarding/pending` (`FeatureFlags.preacherOnboarding`)
  Future<PreacherResult<List<PreacherRegistrationItem>>>
      fetchPendingOnboarding({
    int page = 0,
    int size = 50,
  });

  /// `POST /preacher/onboarding/{id}/decision` (`FeatureFlags.preacherOnboarding`)
  Future<PreacherResult<void>> decideOnboarding(
    String onboardingId,
    DecisionRequestDto decision,
  );
}

final preacherRepositoryProvider = Provider<PreacherRepository>((ref) {
  if (AppEnv.useMock) {
    return MockPreacherRepository();
  }
  return DioPreacherRepository(ref.watch(dioProvider));
});
