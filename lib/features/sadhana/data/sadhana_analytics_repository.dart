import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/app_env.dart';
import '../../../core/network/dio_client.dart';
import '../../../core/session/session_controller.dart';
import '../../../core/session/session_models.dart';
import '../domain/sadhana_analytics_models.dart';
import '../domain/sadhana_models.dart';
import 'dio_sadhana_analytics_repository.dart';
import 'mock_sadhana_analytics_repository.dart';

/// Repository contract for the Sadhana Analytical Dashboard.
///
/// NOTE: All percentages, averages, streaks, deltas, rank history, and
/// rule-based insights are computed server-side.
abstract interface class SadhanaAnalyticsRepository {
  Future<SadhanaResult<SadhanaAnalyticsSnapshot>> fetchAnalytics({
    required AnalyticsPeriod period,
    String? groupName,
  });

  /// Preacher/counsellor read-only view of an in-scope devotee's analytics.
  Future<SadhanaResult<SadhanaAnalyticsSnapshot>> fetchDevoteeAnalytics({
    required String devoteeId,
    required AnalyticsPeriod period,
    String? groupName,
  });
}

final sadhanaAnalyticsRepositoryProvider =
    Provider<SadhanaAnalyticsRepository>((ref) {
  if (AppEnv.useMock) {
    return MockSadhanaAnalyticsRepository();
  }
  return DioSadhanaAnalyticsRepository(ref.watch(dioProvider));
});

/// Helper provider returning the active user's group name (e.g. "Arjuna" or "Yudhishtir").
final currentSadhanaGroupNameProvider = Provider<String>((ref) {
  final session = ref.watch(sessionControllerProvider);
  if (session is AuthenticatedSession) {
    return session.user.groupName;
  }
  return 'Arjuna';
});
