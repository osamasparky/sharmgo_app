import 'package:modeef/core/network/api_endpoints.dart';

enum Environment { dev, staging, prod }

class AppConfig {
  AppConfig._();

  static Environment currentEnvironment = Environment.staging;

  static String get baseUrl {
    switch (currentEnvironment) {
      case Environment.dev:
        return ApiEndpoints
            .baseUrl; // Use the same base URL for dev as staging for now
      case Environment.staging:
        return ApiEndpoints.baseUrl;
      case Environment.prod:
        return ApiEndpoints.baseUrl;
    }
  }

  static const Duration connectTimeout = Duration(seconds: 10);
  static const Duration receiveTimeout = Duration(seconds: 10);

  /// Moyasar API key used by the SDK (Basic auth for /v1/payments).
  /// Supply it at build/run time via --dart-define:
  /// `flutter run --dart-define=MOYASAR_API_KEY=sk_test_xxxxxxxxxxxxx`
  /// Never hard-code it: the repository is public.
  static const String moyasarApiKey = String.fromEnvironment('MOYASAR_API_KEY');
}
