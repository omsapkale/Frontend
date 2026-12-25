/// Compile-time environment configuration supplied via `--dart-define`.
///
/// Defaults:
/// - `USE_MOCK=true` until the Spring Boot backend is deployed.
/// - `API_BASE_URL=http://10.0.2.2:8080/api/v1` (Android emulator localhost).
abstract final class AppEnv {
  /// Switch between mock and real Dio repositories.
  static const bool useMock = bool.fromEnvironment(
    'USE_MOCK',
    defaultValue: true,
  );

  /// Backend API v1 base URL (no trailing slash).
  static const String apiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://10.0.2.2:8080/api/v1',
  );
}
