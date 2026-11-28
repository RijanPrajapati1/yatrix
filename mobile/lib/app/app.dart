import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:skeletonizer/skeletonizer.dart';

import '../core/constants/app_constants.dart';
import '../features/settings/presentation/providers/settings_providers.dart';
import 'router/app_router.dart';
import 'theme/app_colors_ext.dart';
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
      // App-wide skeleton colours, themed for light and dark.
      builder: (context, child) {
        final colors = context.appColors;
        return SkeletonizerConfig(
          data: SkeletonizerConfigData(
            effectResolver: (_) => ShimmerEffect(baseColor: colors.divider, highlightColor: colors.surfaceAlt),
          ),
          child: child ?? const SizedBox.shrink(),
        );
      },
    );
  }
}
