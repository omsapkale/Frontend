import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/app_env.dart';
import '../../../core/network/api_response.dart';
import '../../../core/network/app_failure.dart';
import '../../../core/network/dio_client.dart';
import '../../centres/domain/centre_models.dart';
import '../../counsellor/domain/counsellor_models.dart';
import '../../groups/domain/group_models.dart';
import '../../registration/data/dio_registration_repository.dart';
import '../domain/user_models.dart';

/// Repository contract matching non-proposed Users endpoints in `openapi.yaml` (v0.4.0).
abstract interface class UserRepository {
  /// `GET /users/me`
  Future<UserResult<ApiUserProfile>> fetchMe();

  /// `PATCH /users/me`
  Future<UserResult<ApiUserProfile>> updateMe({
    String? fullName,
    String? email,
    String? profilePhotoUrl,
  });

  /// `PUT /users/me/notification-settings`
  Future<UserResult<NotificationSettingsPayload>> updateNotificationSettings(
    NotificationSettingsPayload settings,
  );

  /// `POST /users/me/profile-photo` (multipart, max 5 MB JPEG/PNG/WebP)
  Future<UserResult<String>> uploadProfilePhoto({
    required Uint8List bytes,
    required String filename,
    required String contentType,
  });
}

class MockUserRepository implements UserRepository {
  MockUserRepository({
    this.simulatedDelay = Duration.zero,
  });

  final Duration simulatedDelay;

  ApiUserProfile _me = ApiUserProfile(
    id: '00000000-0000-4000-8000-000000000001',
    uniqueId: 'GGD-00012',
    fullName: 'Mock Devotee',
    email: 'devotee@example.com',
    mobileNumber: '+919876543210',
    role: 'DEVOTEE',
    isIm: false,
    onBreak: false,
    dailySadhanaReminderEnabled: true,
    centre: const CentreSummary(id: 'c-ggd', name: 'GGD VOICE'),
    group: const GroupSummary(id: 'grp-arjuna', name: 'Arjuna'),
    counsellor: const CounsellorSummary(
      id: 'preacher-1',
      name: 'HG Madhava Pr',
      centreId: 'c-ggd',
      centreName: 'GGD VOICE',
    ),
    residenceStatus: 'ACTIVE_RESIDENT',
    accountStatus: 'ACTIVE',
    createdAt: DateTime.utc(2026, 6, 1),
  );

  Future<void> _delay() async {
    if (simulatedDelay > Duration.zero) {
      await Future<void>.delayed(simulatedDelay);
    }
  }

  @override
  Future<UserResult<ApiUserProfile>> fetchMe() async {
    await _delay();
    return UserSuccess<ApiUserProfile>(_me);
  }

  @override
  Future<UserResult<ApiUserProfile>> updateMe({
    String? fullName,
    String? email,
    String? profilePhotoUrl,
  }) async {
    await _delay();
    _me = _me.copyWith(
      fullName: fullName ?? _me.fullName,
      email: email ?? _me.email,
      profilePhotoUrl: profilePhotoUrl ?? _me.profilePhotoUrl,
    );
    return UserSuccess<ApiUserProfile>(_me);
  }

  @override
  Future<UserResult<NotificationSettingsPayload>> updateNotificationSettings(
    NotificationSettingsPayload settings,
  ) async {
    await _delay();
    _me = _me.copyWith(
      dailySadhanaReminderEnabled: settings.dailySadhanaReminderEnabled,
    );
    return UserSuccess<NotificationSettingsPayload>(settings);
  }

  @override
  Future<UserResult<String>> uploadProfilePhoto({
    required Uint8List bytes,
    required String filename,
    required String contentType,
  }) async {
    await _delay();
    final err = validateProfilePhotoUpload(
      bytes: bytes,
      contentType: contentType,
    );
    if (err != null) return UserError<String>(err);
    final url = 'https://mock.storage.local/profile-photos/$filename';
    _me = _me.copyWith(profilePhotoUrl: url);
    return UserSuccess<String>(url);
  }
}

class DioUserRepository implements UserRepository {
  DioUserRepository(this._dio);

  final Dio _dio;

  @override
  Future<UserResult<ApiUserProfile>> fetchMe() async {
    try {
      final response = await _dio.get<Map<String, dynamic>>('/users/me');
      final body = response.data;
      if (body == null) {
        return const UserError<ApiUserProfile>(
          ServerFailure(message: 'Empty response from user profile endpoint.'),
        );
      }
      final wrapped = ApiResponse<ApiUserProfile>.fromJson(
        body,
        (raw) => ApiUserProfile.fromJson(raw as Map<String, dynamic>),
      );
      return UserSuccess<ApiUserProfile>(wrapped.data);
    } on DioException catch (err) {
      return UserError<ApiUserProfile>(AppFailure.fromDioException(err));
    } catch (_) {
      return const UserError<ApiUserProfile>(UnexpectedFailure());
    }
  }

  @override
  Future<UserResult<ApiUserProfile>> updateMe({
    String? fullName,
    String? email,
    String? profilePhotoUrl,
  }) async {
    try {
      final response = await _dio.patch<Map<String, dynamic>>(
        '/users/me',
        data: <String, dynamic>{
          if (fullName != null) 'fullName': fullName,
          if (email != null) 'email': email,
          if (profilePhotoUrl != null) 'profilePhotoUrl': profilePhotoUrl,
        },
      );
      final body = response.data;
      if (body == null) {
        return const UserError<ApiUserProfile>(
          ServerFailure(message: 'Empty response from update profile endpoint.'),
        );
      }
      final wrapped = ApiResponse<ApiUserProfile>.fromJson(
        body,
        (raw) => ApiUserProfile.fromJson(raw as Map<String, dynamic>),
      );
      return UserSuccess<ApiUserProfile>(wrapped.data);
    } on DioException catch (err) {
      return UserError<ApiUserProfile>(AppFailure.fromDioException(err));
    } catch (_) {
      return const UserError<ApiUserProfile>(UnexpectedFailure());
    }
  }

  @override
  Future<UserResult<NotificationSettingsPayload>> updateNotificationSettings(
    NotificationSettingsPayload settings,
  ) async {
    try {
      final response = await _dio.put<Map<String, dynamic>>(
        '/users/me/notification-settings',
        data: settings.toJson(),
      );
      final body = response.data;
      if (body == null) {
        return const UserError<NotificationSettingsPayload>(
          ServerFailure(
            message: 'Empty response from notification settings endpoint.',
          ),
        );
      }
      final wrapped = ApiResponse<NotificationSettingsPayload>.fromJson(
        body,
        (raw) => NotificationSettingsPayload.fromJson(
          raw as Map<String, dynamic>,
        ),
      );
      return UserSuccess<NotificationSettingsPayload>(wrapped.data);
    } on DioException catch (err) {
      return UserError<NotificationSettingsPayload>(
        AppFailure.fromDioException(err),
      );
    } catch (_) {
      return const UserError<NotificationSettingsPayload>(UnexpectedFailure());
    }
  }

  @override
  Future<UserResult<String>> uploadProfilePhoto({
    required Uint8List bytes,
    required String filename,
    required String contentType,
  }) async {
    final validationError = validateProfilePhotoUpload(
      bytes: bytes,
      contentType: contentType,
    );
    if (validationError != null) {
      return UserError<String>(validationError);
    }

    try {
      final formData = FormData.fromMap(<String, dynamic>{
        'file': MultipartFile.fromBytes(
          bytes,
          filename: filename,
          contentType: DioMediaType.parse(contentType),
        ),
      });
      final response = await _dio.post<Map<String, dynamic>>(
        '/users/me/profile-photo',
        data: formData,
        options: Options(contentType: Headers.multipartFormDataContentType),
      );
      final body = response.data;
      if (body == null) {
        return const UserError<String>(
          ServerFailure(
            message: 'Empty response from profile photo upload endpoint.',
          ),
        );
      }
      final wrapped = ApiResponse<Map<String, dynamic>>.fromJson(
        body,
        (raw) => raw as Map<String, dynamic>,
      );
      final url = wrapped.data['profilePhotoUrl'] as String?;
      if (url == null || url.isEmpty) {
        return const UserError<String>(
          ServerFailure(message: 'Photo upload did not return a URL.'),
        );
      }
      return UserSuccess<String>(url);
    } on DioException catch (err) {
      return UserError<String>(AppFailure.fromDioException(err));
    } catch (_) {
      return const UserError<String>(UnexpectedFailure());
    }
  }
}

final userRepositoryProvider = Provider<UserRepository>((ref) {
  if (AppEnv.useMock) {
    return MockUserRepository();
  }
  return DioUserRepository(ref.watch(dioProvider));
});
