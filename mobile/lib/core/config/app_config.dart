import 'package:flutter/foundation.dart';

import 'app_environment.dart';

/// Build-time settings. The backend comes from [AppEnvironment]
/// (`--dart-define=ENVIRONMENT=dev|prod`); `dev` is a local server and `prod`
/// the deployed one. Point either somewhere else with `API_BASE_URL`:
///
/// ```bash
/// flutter run --dart-define=API_BASE_URL=http://192.168.1.72:4000/api/v1
/// ```
class AppConfig {
  AppConfig._();

  static const String _baseUrlOverride = String.fromEnvironment('API_BASE_URL');

  /// Whether the in-app debug console is in this build: every debug, profile
  /// and release build (APKs for testers) except Play Store app bundles, which
  /// are built with `--dart-define=STORE_BUILD=true` and get no console, no
  /// button and no traffic capture. `android/app/build.gradle.kts` refuses to
  /// build a bundle without that flag.
  static const bool debugConsoleEnabled = !bool.fromEnvironment('STORE_BUILD');

  /// Whether `--dart-define=API_BASE_URL` was given. When it was, nothing is discovered.
  static bool get hasExplicitBaseUrl => _baseUrlOverride.isNotEmpty;

  static String? _discoveredBaseUrl;

  /// Debug only: use the dev server that `DevServerDiscovery` found.
  static void useDiscoveredServer(String baseUrl) => _discoveredBaseUrl = baseUrl;

  @visibleForTesting
  static void resetDiscoveredServer() => _discoveredBaseUrl = null;

  /// The deployed API, used by the `prod` environment.
  static const String _productionBaseUrl = 'https://yatrix-api.onrender.com/api/v1';

  /// Root of the REST API, ending in `/api/v1`.
  ///
  /// `prod` uses the deployed API. `dev` points at a server on this computer:
  /// the Android emulator reaches the host machine at 10.0.2.2, everything
  /// else at localhost. A real phone needs the computer's LAN address instead
  /// (debug builds on Android find it by themselves). `API_BASE_URL`
  /// overrides both.
  static String get apiBaseUrl {
    if (_baseUrlOverride.isNotEmpty) return _baseUrlOverride;
    if (AppEnvironment.isProd) return _productionBaseUrl;
    if (_discoveredBaseUrl != null) return _discoveredBaseUrl!;
    final isAndroid = !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
    return isAndroid ? 'http://10.0.2.2:4000/api/v1' : 'http://localhost:4000/api/v1';
  }

  /// Image URLs from the API are built from the server's `PUBLIC_URL`. In
  /// development that is often `http://localhost:4000`, which a phone or the
  /// Android emulator can't reach. Such URLs are pointed at the host the app
  /// already uses for the API. Every other URL is returned unchanged.
  static String mediaUrl(String url) {
    final uri = Uri.tryParse(url);
    if (uri == null || !const {'localhost', '127.0.0.1'}.contains(uri.host)) return url;
    final api = Uri.parse(apiBaseUrl);
    if (api.host == uri.host) return url;
    return uri.replace(scheme: api.scheme, host: api.host, port: api.port).toString();
  }

  static const Duration connectTimeout = Duration(seconds: 15);
  static const Duration receiveTimeout = Duration(seconds: 30);
  static const Duration sendTimeout = Duration(seconds: 30);

  /// Release builds must talk to the API over HTTPS. Plain HTTP is only
  /// allowed while developing against a local server.
  static void assertSecureBaseUrl() {
    if (kReleaseMode && !apiBaseUrl.startsWith('https://')) {
      throw StateError('API_BASE_URL must use https:// in release builds (got $apiBaseUrl).');
    }
  }
}
