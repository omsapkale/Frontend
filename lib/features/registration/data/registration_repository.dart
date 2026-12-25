import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/app_env.dart';
import '../../../core/network/dio_client.dart';
import '../domain/registration_models.dart';
import 'dio_registration_repository.dart';
import 'mock_registration_repository.dart';
import 'registration_dtos.dart';

/// Repository contract matching the Devotee Registration module in
/// `openapi.yaml` (v0.2.0).
///
/// NOTE: Preacher self-registration (`POST /registrations/preachers`) is
/// intentionally NOT included yet because it is marked `x-proposed: true`
/// with `Option A` fields still `TODO`.
abstract interface class RegistrationRepository {
  /// `GET /registrations/options` (public)
  Future<RegistrationResult<RegistrationOptions>> fetchOptions();

  /// `POST /registrations/devotees` (public, requires OTP `verificationToken`)
  Future<RegistrationResult<RegistrationStatusRecord>> submitDevotee(
    DevoteeRegistrationRequestDto request,
  );

  /// `GET /registrations/me/status`
  ///
  /// TODO: Confirm pre-login verification mechanism vs JWT-authenticated
  /// access with the backend team before replacing the mock implementation.
  Future<RegistrationResult<RegistrationStatusRecord>> fetchMyStatus();

  /// `POST /registrations/me/resubmit`
  ///
  /// TODO: Confirm pre-login verification mechanism vs JWT-authenticated
  /// access with the backend team before replacing the mock implementation.
  Future<RegistrationResult<RegistrationStatusRecord>> resubmit(
    DevoteeRegistrationResubmitRequestDto request,
  );

  /// `POST /users/me/profile-photo` (multipart, max 5 MB JPEG/PNG/WebP).
  /// Pass [verificationToken] via `X-Verification-Token` header during
  /// registration before login.
  Future<RegistrationResult<String>> uploadProfilePhoto({
    required Uint8List bytes,
    required String filename,
    required String contentType,
    String? verificationToken,
  });

  /// Returns the latest client draft for pre-filling rejected resubmissions.
  /// TODO(contract): Confirm whether backend returns rejected applicant draft
  /// fields directly on `GET /registrations/me/status` or `GET /users/me`.
  RegistrationDraft getCurrentDraft();
}

final registrationRepositoryProvider = Provider<RegistrationRepository>((ref) {
  if (AppEnv.useMock) {
    return MockRegistrationRepository();
  }
  return DioRegistrationRepository(ref.watch(dioProvider));
});
