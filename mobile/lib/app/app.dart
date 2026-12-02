import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:in_app_debug_console/in_app_debug_console.dart';

import '../core/config/app_config.dart';
import '../core/constants/app_constants.dart';
import '../features/settings/presentation/providers/settings_providers.dart';
import 'router/app_router.dart';
import 'theme/app_theme.dart';

class YatrixApp extends ConsumerWidget {
  const YatrixApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(appRouterProvider);
    final themeMode = ref.watch(themeModeProvider);

    return MaterialApp.router(
      title: AppConstants.appName,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: themeMode,
      routerConfig: router,
      // Floating debug console button (see AppConfig.debugConsoleEnabled).
      builder: (context, child) => DebugConsoleOverlay(enabled: AppConfig.debugConsoleEnabled, child: child!),
    );
  }
}
