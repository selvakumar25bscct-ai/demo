import 'package:strayspark/constants/app_constants.dart';

/// Supported runtime environments for the application.
enum AppEnvironment {
  development,
  staging,
  production;

  /// Parses an environment name from `--dart-define=APP_ENV=<value>`.
  ///
  /// Defaults to [AppEnvironment.development] when empty or unrecognized.
  static AppEnvironment fromName(String value) {
    return switch (value.trim().toLowerCase()) {
      'staging' => .staging,
      'prod' || 'production' => .production,
      _ => .development,
    };
  }
}

/// Immutable runtime configuration passed to services and providers.
///
/// Supports compile-time overrides via `--dart-define`:
/// - `APP_ENV` (`development`, `staging`, `production`)
/// - `APP_NAME` (defaults to [AppConstants.appName])
/// - `API_BASE_URL` (empty until a backend endpoint is configured)
/// - `ENABLE_LOGGING` (`true` / `false`)
final class AppConfig {
  const AppConfig({
    required this.environment,
    this.appName = AppConstants.appName,
    this.apiBaseUrl = '',
    this.enableLogging = true,
  });

  final AppEnvironment environment;
  final String appName;
  final String apiBaseUrl;
  final bool enableLogging;

  bool get isDevelopment => environment == .development;
  bool get isStaging => environment == .staging;
  bool get isProduction => environment == .production;
  bool get hasApiBaseUrl => apiBaseUrl.trim().isNotEmpty;

  static const AppConfig development = AppConfig(environment: .development);

  /// Builds configuration from compile-time `--dart-define` values.
  factory AppConfig.fromEnvironment() {
    const rawEnv = String.fromEnvironment(
      'APP_ENV',
      defaultValue: 'development',
    );
    const rawName = String.fromEnvironment(
      'APP_NAME',
      defaultValue: AppConstants.appName,
    );
    const rawBaseUrl = String.fromEnvironment('API_BASE_URL');
    const rawLogging = String.fromEnvironment('ENABLE_LOGGING');

    final environment = AppEnvironment.fromName(rawEnv);
    final enableLogging = switch (rawLogging.trim().toLowerCase()) {
      'true' || '1' => true,
      'false' || '0' => false,
      _ => environment != .production,
    };

    return AppConfig(
      environment: environment,
      appName: rawName.trim().isEmpty ? AppConstants.appName : rawName,
      apiBaseUrl: rawBaseUrl.trim(),
      enableLogging: enableLogging,
    );
  }
}
