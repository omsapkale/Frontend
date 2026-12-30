import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/app_env.dart';
import '../../../core/network/dio_client.dart';
import '../domain/comeback_models.dart';

/// Repository contract for the server-driven Comeback Mechanism.
///
/// Inactivity detection, Day 1–7 progression, and milestones are all computed
/// on the server in IST. The client only displays what the server returns.
abstract interface class ComebackRepository {
  Future<ComebackStatusData> fetchStatus();
  Future<void> markWelcomeShown();
  Future<void> markWelcomeDismissed();
  Future<void> markStarted(ComebackStartMode mode);
}

final comebackRepositoryProvider = Provider<ComebackRepository>((ref) {
  if (AppEnv.useMock) {
    return MockComebackRepository();
  }
  return DioComebackRepository(ref.watch(dioProvider));
});

/// Reactive controller holding the latest server-supplied comeback state.
class ComebackStatusController extends Notifier<AsyncValue<ComebackStatusData>> {
  @override
  AsyncValue<ComebackStatusData> build() {
    Future.microtask(refresh);
    return const AsyncValue.loading();
  }

  Future<void> refresh() async {
    try {
      final data = await ref.read(comebackRepositoryProvider).fetchStatus();
      state = AsyncValue.data(data);
    } catch (err, stack) {
      state = AsyncValue.error(err, stack);
    }
  }

  Future<void> markShown() async {
    final current = state.asData?.value;
    if (current != null && current.showWelcomeScreen) {
      state = AsyncValue.data(current.copyWith(showWelcomeScreen: false));
    }
    try {
      await ref.read(comebackRepositoryProvider).markWelcomeShown();
    } catch (_) {
      // Best-effort telemetry; never block returning devotees.
    }
  }

  Future<void> markDismissed() async {
    final current = state.asData?.value;
    if (current != null && current.showWelcomeScreen) {
      state = AsyncValue.data(current.copyWith(showWelcomeScreen: false));
    }
    try {
      await ref.read(comebackRepositoryProvider).markWelcomeDismissed();
    } catch (_) {
      // Best-effort telemetry.
    }
  }

  Future<void> markStarted(ComebackStartMode mode) async {
    final current = state.asData?.value;
    if (current != null && current.showWelcomeScreen) {
      state = AsyncValue.data(current.copyWith(showWelcomeScreen: false));
    }
    try {
      await ref.read(comebackRepositoryProvider).markStarted(mode);
    } catch (_) {
      // Best-effort telemetry.
    }
  }
}

final comebackStatusControllerProvider =
    NotifierProvider<ComebackStatusController, AsyncValue<ComebackStatusData>>(
  ComebackStatusController.new,
);

/// Realistic mock implementation for `USE_MOCK=true` builds and tests.
class MockComebackRepository implements ComebackRepository {
  MockComebackRepository({ComebackStatusData? initial})
      : _state = initial ??
            const ComebackStatusData(
              journeyId: 'mock-comeback-1',
              status: ComebackStatus.active,
              showWelcomeScreen: false,
              inactivityThresholdDays: 3,
              journeyDay: 0,
              completedMilestones: [],
              totalPracticeDays: 42,
              previousWeeklyPercent: 78.0,
            );

  ComebackStatusData _state;

  @override
  Future<ComebackStatusData> fetchStatus() async => _state;

  @override
  Future<void> markWelcomeShown() async {
    _state = _state.copyWith(showWelcomeScreen: false);
  }

  @override
  Future<void> markWelcomeDismissed() async {
    _state = _state.copyWith(showWelcomeScreen: false);
  }

  @override
  Future<void> markStarted(ComebackStartMode mode) async {
    _state = _state.copyWith(showWelcomeScreen: false);
  }
}

/// Real Dio implementation wired to `/api/v1/comeback/**`.
class DioComebackRepository implements ComebackRepository {
  DioComebackRepository(this._dio);
  final Dio _dio;

  @override
  Future<ComebackStatusData> fetchStatus() async {
    final res = await _dio.get<Map<String, dynamic>>('/comeback/status');
    final data = res.data?['data'];
    if (data is Map<String, dynamic>) {
      return ComebackStatusData.fromJson(data);
    }
    return const ComebackStatusData(
      status: ComebackStatus.active,
      showWelcomeScreen: false,
    );
  }

  @override
  Future<void> markWelcomeShown() async {
    await _dio.post<void>('/comeback/welcome-shown');
  }

  @override
  Future<void> markWelcomeDismissed() async {
    await _dio.post<void>('/comeback/welcome-dismissed');
  }

  @override
  Future<void> markStarted(ComebackStartMode mode) async {
    await _dio.post<void>(
      '/comeback/start',
      data: {'mode': mode.apiValue},
    );
  }
}
