import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:in_app_debug_console/in_app_debug_console.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app/app.dart';
import 'app/providers/app_providers.dart';
import 'core/config/app_config.dart';
import 'core/config/app_environment.dart';
import 'core/config/dev_server_discovery.dart';

// Runs the app inside the debug console's zone so it records print(), errors
// and HTTP requests (see AppConfig.debugConsoleEnabled for which builds).
void main() => DebugConsole.runGuarded(_main, captureNetwork: AppConfig.debugConsoleEnabled);

Future<void> _main() async {
  WidgetsFlutterBinding.ensureInitialized();
  AppConfig.assertSecureBaseUrl();
  // Firebase is only configured for Android so far (android/app/
  // google-services.json). Add GoogleService-Info.plist (or run
  // `flutterfire configure`) before enabling it on other platforms.
  if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
    await Firebase.initializeApp();
  }
  final sharedPreferences = await SharedPreferences.getInstance();
  // Debug builds on Android in the dev environment find the local server by
  // themselves, so it doesn't matter whether the app was started with
  // --dart-define or not.
  if (kDebugMode && AppEnvironment.isDev && !kIsWeb && defaultTargetPlatform == TargetPlatform.android && !AppConfig.hasExplicitBaseUrl) {
    await DevServerDiscovery.apply(sharedPreferences);
  }

  runApp(
    ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(sharedPreferences),
      ],
      child: const YatrixApp(),
    ),
  );
}
