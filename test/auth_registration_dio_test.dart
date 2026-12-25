import 'dart:async';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sadhna_tracker/core/network/app_failure.dart';
import 'package:sadhna_tracker/core/session/session_models.dart';
import 'package:sadhna_tracker/features/auth/data/auth_dtos.dart';
import 'package:sadhna_tracker/features/auth/data/auth_repository.dart';
import 'package:sadhna_tracker/features/auth/data/dio_auth_repository.dart';
import 'package:sadhna_tracker/features/auth/data/mock_auth_repository.dart';
import 'package:sadhna_tracker/features/auth/domain/auth_models.dart';
import 'package:sadhna_tracker/features/registration/data/dio_registration_repository.dart';
import 'package:sadhna_tracker/features/registration/data/mock_registration_repository.dart';
import 'package:sadhna_tracker/features/registration/domain/registration_models.dart';
import 'package:sadhna_tracker/features/registration/presentation/registration_controller.dart';

class _FakeAdapter implements HttpClientAdapter {
  _FakeAdapter(this._handler);

  final Future<ResponseBody> Function(RequestOptions options) _handler;

  @override
  void close({bool force = false}) {}

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) =>
      _handler(options);
}

void main() {
  group('DioAuthRepository', () {
    test('maps OTP 429 Retry-After, login tokens, and UserProfile role+isIm',
        () async {
      final dio = Dio(BaseOptions(baseUrl: 'http://10.0.2.2:8080/api/v1'));
      dio.httpClientAdapter = _FakeAdapter((options) async {
        if (options.path == '/auth/otp/request') {
          return ResponseBody.fromString(
            '{"type":"about:blank","title":"Too Many Requests","status":429,"detail":"Cooldown active"}',
            429,
            headers: <String, List<String>>{
              Headers.contentTypeHeader: <String>['application/problem+json'],
              'retry-after': <String>['33'],
            },
          );
        }
        if (options.path == '/auth/login') {
          return ResponseBody.fromString(
            '{"success":true,"message":"OK","data":{"accessToken":"a1","refreshToken":"r1","tokenType":"Bearer","expiresAt":"2026-12-25T12:00:00Z"},"meta":null}',
            200,
            headers: <String, List<String>>{
              Headers.contentTypeHeader: <String>['application/json'],
            },
          );
        }
        if (options.path == '/users/me') {
          return ResponseBody.fromString(
            '{"success":true,"message":"OK","data":{"id":"u1","uniqueId":"GGD-00007","fullName":"IM Devotee","role":"DEVOTEE","isIm":true,"onBreak":true,"dailySadhanaReminderEnabled":false,"accountStatus":"ACTIVE","residenceStatus":"ACTIVE_RESIDENT","centre":{"id":"c1","name":"GGD VOICE"},"group":null,"counsellor":null},"meta":null}',
            200,
            headers: <String, List<String>>{
              Headers.contentTypeHeader: <String>['application/json'],
            },
          );
        }
        return ResponseBody.fromString('{}', 404);
      });

      final repo = DioAuthRepository(dio);
      final otpRes = await repo.requestOtp(
        const OtpRequestDto(
          mobileNumber: '+919876543210',
          purpose: OtpPurpose.login,
        ),
      );
      final failure = (otpRes as AuthError<OtpRequestResult>).failure;
      expect(failure, isA<RateLimitFailure>());
      expect((failure as RateLimitFailure).retryAfterSeconds, 33);

      final loginRes = await repo.login(
        const LoginRequestDto(
          mobileNumber: '+919876543210',
          verificationToken: 'vt',
        ),
      );
      expect((loginRes as AuthSuccess<AuthTokens>).value.refreshToken, 'r1');

      final userRes = await repo.fetchCurrentUser(
        accessToken: 'a1',
        mobileNumber: '+919876543210',
      );
      final user = (userRes as AuthSuccess<SessionUser>).value;
      expect(user.role, UserRole.devotee);
      expect(user.isIm, isTrue);
      expect(user.onBreak, isTrue);
      expect(user.dailySadhanaReminderEnabled, isFalse);
      expect(user.groupName, '');
    });
  });

  group('DioRegistrationRepository & multipart photo upload', () {
    test('sends X-Verification-Token and validates size/type constraints',
        () async {
      String? capturedToken;
      final dio = Dio(BaseOptions(baseUrl: 'http://10.0.2.2:8080/api/v1'));
      dio.httpClientAdapter = _FakeAdapter((options) async {
        capturedToken = options.headers['X-Verification-Token'] as String?;
        return ResponseBody.fromString(
          '{"success":true,"message":"OK","data":{"profilePhotoUrl":"https://cdn.example/p.jpg"},"meta":null}',
          200,
          headers: <String, List<String>>{
            Headers.contentTypeHeader: <String>['application/json'],
          },
        );
      });

      final repo = DioRegistrationRepository(dio);
      final badType = await repo.uploadProfilePhoto(
        bytes: Uint8List.fromList(<int>[1, 2, 3]),
        filename: 'avatar.gif',
        contentType: 'image/gif',
      );
      expect(badType, isA<RegistrationError<String>>());

      final tooBig = await repo.uploadProfilePhoto(
        bytes: Uint8List(kMaxProfilePhotoBytes + 1),
        filename: 'big.jpg',
        contentType: 'image/jpeg',
      );
      expect(tooBig, isA<RegistrationError<String>>());

      final ok = await repo.uploadProfilePhoto(
        bytes: Uint8List.fromList(<int>[1, 2, 3]),
        filename: 'avatar.jpg',
        contentType: 'image/jpeg',
        verificationToken: 'vt-123',
      );
      expect(ok, isA<RegistrationSuccess<String>>());
      expect(capturedToken, 'vt-123');
    });

    test('MockRegistrationRepository enforces photo validation', () async {
      final repo = MockRegistrationRepository(simulatedDelay: Duration.zero);
      final res = await repo.uploadProfilePhoto(
        bytes: Uint8List.fromList(<int>[1, 2, 3]),
        filename: 'avatar.png',
        contentType: 'image/png',
      );
      expect(res, isA<RegistrationSuccess<String>>());
    });

    test('RegistrationController applies Retry-After countdown on 429',
        () async {
      final container = ProviderContainer(
        overrides: [
          authRepositoryProvider.overrideWithValue(
            MockAuthRepository(simulatedDelay: Duration.zero),
          ),
        ],
      );
      addTearDown(container.dispose);

      final provider = registrationControllerProvider(false);
      final controller = container.read(provider.notifier);
      controller.updateMobileDigits('8888888888');
      await controller.requestRegistrationOtp();

      final state = container.read(provider);
      expect(state.resendSecondsRemaining, greaterThan(0));
      expect(state.generalError, isNotNull);
    });
  });
}
