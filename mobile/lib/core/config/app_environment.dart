import 'package:flutter/foundation.dart';

enum Environment { dev, prod }

/// Which backend the app talks to, chosen at build time with
/// `--dart-define=ENVIRONMENT=dev|prod`:
///
/// ```bash
/// flutter run --dart-define=ENVIRONMENT=prod          # debug build, hosted API
/// flutter build apk --dart-define=ENVIRONMENT=prod    # release build, hosted API
/// ```
///
/// - `dev`: a server running on this computer (see `AppConfig.apiBaseUrl`).
/// - `prod`: the deployed API.
///
/// Without the flag, release builds use `prod` and debug/profile builds `dev`.
/// `--dart-define=API_BASE_URL=...` still overrides the URL of either one.
class AppEnvironment {
  AppEnvironment._();

  static const String _envKey = 'ENVIRONMENT';
  static const String _env = String.fromEnvironment(_envKey);

  static Environment get current {
    switch (_env.toLowerCase()) {
      case 'prod':
      case 'production':
        return Environment.prod;
      case 'dev':
      case 'development':
        return Environment.dev;
      default:
        return kReleaseMode ? Environment.prod : Environment.dev;
    }
  }

  static bool get isDev => current == Environment.dev;
  static bool get isProd => current == Environment.prod;
}
