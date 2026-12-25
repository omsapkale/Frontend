import 'package:dio/dio.dart';

import '../../../core/config/feature_flags.dart';
import '../../../core/network/api_response.dart';
import '../../../core/network/app_failure.dart';
import '../../../core/network/problem_detail.dart';
import '../../../shared/models/decision_request.dart';
import '../../users/domain/user_models.dart';
import '../domain/preacher_models.dart';
import 'preacher_dtos.dart';
import 'preacher_repository.dart';

/// Real Dio implementation matching the Preacher module in `openapi.yaml` (v0.4.0).
///
/// Flag-gated endpoints (`onboarding`, etc.) never make HTTP requests when
/// their `FeatureFlags` getter is `false`.
class DioPreacherRepository implements PreacherRepository {
  DioPreacherRepository(this._dio);

  final Dio _dio;

  PreacherError<T> _featureDisabled<T>(String feature) => PreacherError<T>(
        AppFailure.fromProblemDetail(
          ProblemDetail(
            type: 'about:blank',
            title: 'Feature Disabled',
            status: 501,
            detail: '$feature is disabled by feature flag.',
            code: 'FEATURE_DISABLED',
          ),
        ),
      );

  @override
  Future<PreacherResult<PreacherDashboardData>> fetchDashboard() async {
    try {
      final response =
          await _dio.get<Map<String, dynamic>>('/preacher/dashboard');
      final body = response.data;
      if (body == null) {
        return const PreacherError<PreacherDashboardData>(
          ServerFailure(message: 'Empty response from preacher dashboard.'),
        );
      }
      final wrapped = ApiResponse<PreacherDashboardData>.fromJson(
        body,
        (raw) => PreacherDashboardDataDto.fromJson(raw as Map<String, dynamic>),
      );
      return PreacherSuccess<PreacherDashboardData>(wrapped.data);
    } on DioException catch (err) {
      return PreacherError<PreacherDashboardData>(
        AppFailure.fromDioException(err),
      );
    } catch (_) {
      return const PreacherError<PreacherDashboardData>(UnexpectedFailure());
    }
  }

  @override
  Future<PreacherResult<List<DevoteeSummary>>> fetchCounselees({
    String? groupId,
    String? search,
    int page = 0,
    int size = 50,
  }) async {
    return _fetchDevoteeList(
      '/preacher/counselees',
      groupId: groupId,
      search: search,
      page: page,
      size: size,
    );
  }

  @override
  Future<PreacherResult<List<DevoteeSummary>>> fetchCentreResidents({
    String? groupId,
    String? search,
    int page = 0,
    int size = 50,
  }) async {
    return _fetchDevoteeList(
      '/preacher/centre-residents',
      groupId: groupId,
      search: search,
      page: page,
      size: size,
    );
  }

  Future<PreacherResult<List<DevoteeSummary>>> _fetchDevoteeList(
    String path, {
    String? groupId,
    String? search,
    required int page,
    required int size,
  }) async {
    try {
      final trimmedSearch = search?.trim();
      final response = await _dio.get<Map<String, dynamic>>(
        path,
        queryParameters: <String, dynamic>{
          if (groupId != null && groupId.isNotEmpty) 'groupId': groupId,
          if (trimmedSearch != null && trimmedSearch.isNotEmpty)
            'search': trimmedSearch,
          'page': page,
          'size': size.clamp(1, 100),
        },
      );
      final body = response.data;
      if (body == null) {
        return const PreacherError<List<DevoteeSummary>>(
          ServerFailure(message: 'Empty response from devotee list.'),
        );
      }
      final wrapped = ApiResponse<List<DevoteeSummary>>.fromJson(
        body,
        (raw) => (raw as List<dynamic>? ?? const <dynamic>[])
            .whereType<Map<String, dynamic>>()
            .map(DevoteeSummaryDto.fromJson)
            .toList(growable: false),
      );
      return PreacherSuccess<List<DevoteeSummary>>(wrapped.data);
    } on DioException catch (err) {
      return PreacherError<List<DevoteeSummary>>(
        AppFailure.fromDioException(err),
      );
    } catch (_) {
      return const PreacherError<List<DevoteeSummary>>(UnexpectedFailure());
    }
  }

  @override
  Future<PreacherResult<List<MonitoredDevoteeItem>>> fetchMonitoredDevotees({
    String? groupId,
    DevoteeRelationship? relationship,
    String? search,
    int page = 0,
    int size = 50,
  }) async {
    try {
      final trimmedSearch = search?.trim();
      final response = await _dio.get<Map<String, dynamic>>(
        '/preacher/devotees',
        queryParameters: <String, dynamic>{
          if (groupId != null && groupId.isNotEmpty) 'groupId': groupId,
          if (relationship != null) 'relationship': relationship.apiValue,
          if (trimmedSearch != null && trimmedSearch.isNotEmpty)
            'search': trimmedSearch,
          'page': page,
          'size': size.clamp(1, 100),
        },
      );
      final body = response.data;
      if (body == null) {
        return const PreacherError<List<MonitoredDevoteeItem>>(
          ServerFailure(message: 'Empty response from monitored devotees.'),
        );
      }
      final wrapped = ApiResponse<List<MonitoredDevoteeItem>>.fromJson(
        body,
        (raw) => (raw as List<dynamic>? ?? const <dynamic>[])
            .whereType<Map<String, dynamic>>()
            .map(MonitoredDevoteeItemDto.fromJson)
            .toList(growable: false),
      );
      return PreacherSuccess<List<MonitoredDevoteeItem>>(wrapped.data);
    } on DioException catch (err) {
      return PreacherError<List<MonitoredDevoteeItem>>(
        AppFailure.fromDioException(err),
      );
    } catch (_) {
      return const PreacherError<List<MonitoredDevoteeItem>>(
        UnexpectedFailure(),
      );
    }
  }

  @override
  Future<PreacherResult<ApiUserProfile>> suspendDevotee(
    String devoteeId,
    SuspendDevoteeRequestDto request,
  ) async {
    try {
      final response = await _dio.post<Map<String, dynamic>>(
        '/preacher/devotees/$devoteeId/suspend',
        data: request.toJson(),
      );
      final body = response.data;
      if (body == null) {
        return const PreacherError<ApiUserProfile>(
          ServerFailure(message: 'Empty response from suspend endpoint.'),
        );
      }
      final wrapped = ApiResponse<ApiUserProfile>.fromJson(
        body,
        (raw) => ApiUserProfile.fromJson(raw as Map<String, dynamic>),
      );
      return PreacherSuccess<ApiUserProfile>(wrapped.data);
    } on DioException catch (err) {
      return PreacherError<ApiUserProfile>(AppFailure.fromDioException(err));
    } catch (_) {
      return const PreacherError<ApiUserProfile>(UnexpectedFailure());
    }
  }

  @override
  Future<PreacherResult<ApiUserProfile>> reactivateDevotee(
    String devoteeId,
  ) async {
    try {
      final response = await _dio.post<Map<String, dynamic>>(
        '/preacher/devotees/$devoteeId/reactivate',
      );
      final body = response.data;
      if (body == null) {
        return const PreacherError<ApiUserProfile>(
          ServerFailure(message: 'Empty response from reactivate endpoint.'),
        );
      }
      final wrapped = ApiResponse<ApiUserProfile>.fromJson(
        body,
        (raw) => ApiUserProfile.fromJson(raw as Map<String, dynamic>),
      );
      return PreacherSuccess<ApiUserProfile>(wrapped.data);
    } on DioException catch (err) {
      return PreacherError<ApiUserProfile>(AppFailure.fromDioException(err));
    } catch (_) {
      return const PreacherError<ApiUserProfile>(UnexpectedFailure());
    }
  }

  @override
  Future<PreacherResult<ApiUserProfile>> updateResidenceStatus(
    String devoteeId,
    DirectResidenceStatusRequestDto request,
  ) async {
    try {
      final response = await _dio.put<Map<String, dynamic>>(
        '/preacher/devotees/$devoteeId/residence-status',
        data: request.toJson(),
      );
      final body = response.data;
      if (body == null) {
        return const PreacherError<ApiUserProfile>(
          ServerFailure(
            message: 'Empty response from residence status update.',
          ),
        );
      }
      final wrapped = ApiResponse<ApiUserProfile>.fromJson(
        body,
        (raw) => ApiUserProfile.fromJson(raw as Map<String, dynamic>),
      );
      return PreacherSuccess<ApiUserProfile>(wrapped.data);
    } on DioException catch (err) {
      return PreacherError<ApiUserProfile>(AppFailure.fromDioException(err));
    } catch (_) {
      return const PreacherError<ApiUserProfile>(UnexpectedFailure());
    }
  }

  @override
  Future<PreacherResult<List<PreacherRegistrationItem>>>
      fetchPendingRegistrations({
    int page = 0,
    int size = 50,
  }) async {
    try {
      final response = await _dio.get<Map<String, dynamic>>(
        '/preacher/registrations/pending',
        queryParameters: <String, dynamic>{
          'page': page,
          'size': size.clamp(1, 100),
        },
      );
      final body = response.data;
      if (body == null) {
        return const PreacherError<List<PreacherRegistrationItem>>(
          ServerFailure(message: 'Empty response from pending registrations.'),
        );
      }
      final wrapped = ApiResponse<List<PreacherRegistrationItem>>.fromJson(
        body,
        (raw) => (raw as List<dynamic>? ?? const <dynamic>[])
            .whereType<Map<String, dynamic>>()
            .map(PreacherRegistrationItemDto.fromJson)
            .toList(growable: false),
      );
      return PreacherSuccess<List<PreacherRegistrationItem>>(wrapped.data);
    } on DioException catch (err) {
      return PreacherError<List<PreacherRegistrationItem>>(
        AppFailure.fromDioException(err),
      );
    } catch (_) {
      return const PreacherError<List<PreacherRegistrationItem>>(
        UnexpectedFailure(),
      );
    }
  }

  @override
  Future<PreacherResult<void>> decideRegistration(
    String registrationId,
    DecisionRequestDto decision,
  ) async {
    try {
      await _dio.post<Map<String, dynamic>>(
        '/preacher/registrations/$registrationId/decision',
        data: decision.toJson(),
      );
      return const PreacherSuccess<void>(null);
    } on DioException catch (err) {
      return PreacherError<void>(AppFailure.fromDioException(err));
    } catch (_) {
      return const PreacherError<void>(UnexpectedFailure());
    }
  }

  @override
  Future<PreacherResult<List<PreacherRequestItem>>> fetchPendingRequests({
    int page = 0,
    int size = 50,
  }) async {
    try {
      final response = await _dio.get<Map<String, dynamic>>(
        '/preacher/requests/pending',
        queryParameters: <String, dynamic>{
          'page': page,
          'size': size.clamp(1, 100),
        },
      );
      final body = response.data;
      if (body == null) {
        return const PreacherError<List<PreacherRequestItem>>(
          ServerFailure(message: 'Empty response from pending requests.'),
        );
      }
      final wrapped = ApiResponse<List<PreacherRequestItem>>.fromJson(
        body,
        (raw) => (raw as List<dynamic>? ?? const <dynamic>[])
            .whereType<Map<String, dynamic>>()
            .map(PreacherRequestItemDto.fromJson)
            .toList(growable: false),
      );
      return PreacherSuccess<List<PreacherRequestItem>>(wrapped.data);
    } on DioException catch (err) {
      return PreacherError<List<PreacherRequestItem>>(
        AppFailure.fromDioException(err),
      );
    } catch (_) {
      return const PreacherError<List<PreacherRequestItem>>(
        UnexpectedFailure(),
      );
    }
  }

  @override
  Future<PreacherResult<PreacherRequestItem>> decideRequest(
    String requestId,
    DecisionRequestDto decision,
  ) async {
    try {
      final response = await _dio.post<Map<String, dynamic>>(
        '/preacher/requests/$requestId/decision',
        data: decision.toJson(),
      );
      final body = response.data;
      if (body == null) {
        return const PreacherError<PreacherRequestItem>(
          ServerFailure(message: 'Empty response from request decision.'),
        );
      }
      final wrapped = ApiResponse<PreacherRequestItem>.fromJson(
        body,
        (raw) => PreacherRequestItemDto.fromJson(raw as Map<String, dynamic>),
      );
      return PreacherSuccess<PreacherRequestItem>(wrapped.data);
    } on DioException catch (err) {
      return PreacherError<PreacherRequestItem>(
        AppFailure.fromDioException(err),
      );
    } catch (_) {
      return const PreacherError<PreacherRequestItem>(UnexpectedFailure());
    }
  }

  @override
  Future<PreacherResult<List<PreacherRegistrationItem>>>
      fetchPendingOnboarding({
    int page = 0,
    int size = 50,
  }) async {
    if (!FeatureFlags.preacherOnboarding) {
      return _featureDisabled<List<PreacherRegistrationItem>>(
        'Preacher onboarding queue',
      );
    }
    try {
      final response = await _dio.get<Map<String, dynamic>>(
        '/preacher/onboarding/pending',
        queryParameters: <String, dynamic>{
          'page': page,
          'size': size.clamp(1, 100),
        },
      );
      final body = response.data;
      if (body == null) {
        return const PreacherError<List<PreacherRegistrationItem>>(
          ServerFailure(message: 'Empty response from onboarding queue.'),
        );
      }
      final wrapped = ApiResponse<List<PreacherRegistrationItem>>.fromJson(
        body,
        (raw) => (raw as List<dynamic>? ?? const <dynamic>[])
            .whereType<Map<String, dynamic>>()
            .map(
              (m) => PreacherRegistrationItemDto.fromJson(
                m,
                isPreacherOnboarding: true,
              ),
            )
            .toList(growable: false),
      );
      return PreacherSuccess<List<PreacherRegistrationItem>>(wrapped.data);
    } on DioException catch (err) {
      return PreacherError<List<PreacherRegistrationItem>>(
        AppFailure.fromDioException(err),
      );
    } catch (_) {
      return const PreacherError<List<PreacherRegistrationItem>>(
        UnexpectedFailure(),
      );
    }
  }

  @override
  Future<PreacherResult<void>> decideOnboarding(
    String onboardingId,
    DecisionRequestDto decision,
  ) async {
    if (!FeatureFlags.preacherOnboarding) {
      return _featureDisabled<void>('Preacher onboarding decision');
    }
    try {
      await _dio.post<Map<String, dynamic>>(
        '/preacher/onboarding/$onboardingId/decision',
        data: decision.toJson(),
      );
      return const PreacherSuccess<void>(null);
    } on DioException catch (err) {
      return PreacherError<void>(AppFailure.fromDioException(err));
    } catch (_) {
      return const PreacherError<void>(UnexpectedFailure());
    }
  }
}
