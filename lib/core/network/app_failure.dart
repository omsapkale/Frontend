import 'dart:io';

import 'package:dio/dio.dart';

import 'problem_detail.dart';

/// Safe, human-readable error representation used across all repositories
/// and UI layers. Raw exceptions, stack traces, and JSON are never exposed.
sealed class AppFailure {
  const AppFailure({
    required this.message,
    this.code,
    this.fieldErrors = const <String, String>{},
  });

  final String message;
  final String? code;
  final Map<String, String> fieldErrors;

  bool get isOffline => this is NetworkFailure && (this as NetworkFailure).offline;

  /// Parses an HTTP `Retry-After` header (integer seconds or HTTP date) into
  /// non-negative seconds, or returns `null` if absent/invalid.
  static int? parseRetryAfterSeconds(String? headerValue) {
    if (headerValue == null) return null;
    final trimmed = headerValue.trim();
    if (trimmed.isEmpty) return null;

    final asSeconds = int.tryParse(trimmed);
    if (asSeconds != null) {
      return asSeconds < 0 ? 0 : asSeconds;
    }

    try {
      final date = HttpDate.parse(trimmed).toUtc();
      final diff = date.difference(DateTime.now().toUtc()).inSeconds;
      return diff < 0 ? 0 : diff;
    } catch (_) {
      return null;
    }
  }

  /// Maps a [DioException] (including RFC 9457 `application/problem+json`
  /// payloads and `Retry-After` headers) to a single typed [AppFailure].
  factory AppFailure.fromDioException(DioException error) {
    if (error.type == DioExceptionType.connectionError ||
        error.type == DioExceptionType.connectionTimeout ||
        error.type == DioExceptionType.sendTimeout ||
        error.type == DioExceptionType.receiveTimeout) {
      return const NetworkFailure();
    }

    final response = error.response;
    if (response == null) {
      return const NetworkFailure();
    }

    final retryAfterSeconds = parseRetryAfterSeconds(
      response.headers.value('retry-after'),
    );

    final rawData = response.data;
    if (rawData is Map<String, dynamic>) {
      final problem = ProblemDetail.fromJson(rawData);
      final normalized = ProblemDetail(
        type: problem.type,
        title: problem.title,
        status: response.statusCode ?? problem.status,
        detail: problem.detail,
        instance: problem.instance,
        code: problem.code,
        errors: problem.errors,
      );
      return AppFailure.fromProblemDetail(
        normalized,
        retryAfterSeconds: retryAfterSeconds,
      );
    }

    return AppFailure.fromProblemDetail(
      ProblemDetail(
        type: 'about:blank',
        title: response.statusMessage ?? 'Error',
        status: response.statusCode ?? 500,
        detail: '',
      ),
      retryAfterSeconds: retryAfterSeconds,
    );
  }

  factory AppFailure.fromProblemDetail(
    ProblemDetail problem, {
    int? retryAfterSeconds,
  }) {
    return switch (problem.status) {
      400 || 422 => ValidationFailure(
          message: problem.detail.isNotEmpty
              ? problem.detail
              : 'Please check the highlighted fields and try again.',
          code: problem.code,
          fieldErrors: problem.fieldErrorMap,
        ),
      401 => UnauthorizedFailure(
          message: problem.detail.isNotEmpty
              ? problem.detail
              : 'Your session has expired. Please sign in again.',
          code: problem.code,
          fieldErrors: problem.fieldErrorMap,
        ),
      403 => ForbiddenFailure(
          message: problem.detail.isNotEmpty
              ? problem.detail
              : 'You do not have permission to perform this action.',
          code: problem.code,
        ),
      404 => NotFoundFailure(
          message: problem.detail.isNotEmpty
              ? problem.detail
              : 'The requested item could not be found.',
          code: problem.code,
        ),
      409 => ConflictFailure(
          message: problem.detail.isNotEmpty
              ? problem.detail
              : 'This action conflicts with the current state.',
          code: problem.code,
          fieldErrors: problem.fieldErrorMap,
        ),
      429 => RateLimitFailure(
          message: problem.detail.isNotEmpty
              ? problem.detail
              : 'Too many requests. Please wait a moment and try again.',
          code: problem.code,
          retryAfterSeconds: retryAfterSeconds,
        ),
      _ => ServerFailure(
          message:
              'Something went wrong on the server. Please try again shortly.',
          code: problem.code,
        ),
    };
  }
}

final class NetworkFailure extends AppFailure {
  const NetworkFailure({
    super.message = 'Unable to connect. Please check your internet connection.',
    this.offline = true,
  });

  final bool offline;
}

final class ValidationFailure extends AppFailure {
  const ValidationFailure({
    required super.message,
    super.code,
    super.fieldErrors,
  });
}

final class UnauthorizedFailure extends AppFailure {
  const UnauthorizedFailure({
    required super.message,
    super.code,
    super.fieldErrors,
  });
}

final class ForbiddenFailure extends AppFailure {
  const ForbiddenFailure({required super.message, super.code});
}

final class NotFoundFailure extends AppFailure {
  const NotFoundFailure({required super.message, super.code});
}

final class ConflictFailure extends AppFailure {
  const ConflictFailure({
    required super.message,
    super.code,
    super.fieldErrors,
  });
}

final class RateLimitFailure extends AppFailure {
  const RateLimitFailure({
    required super.message,
    super.code,
    this.retryAfterSeconds,
  });

  /// Seconds parsed from HTTP `Retry-After` header when present.
  final int? retryAfterSeconds;
}

final class ServerFailure extends AppFailure {
  const ServerFailure({required super.message, super.code});
}

final class UnexpectedFailure extends AppFailure {
  const UnexpectedFailure({
    super.message = 'Something went wrong. Please try again.',
  });
}
