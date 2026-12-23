import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../core/constants/app_constants.dart';
import '../shared/widgets/app_logo.dart';
import '../shared/widgets/brand_app_bar.dart';
import '../shared/widgets/mountain_backdrop.dart';
import 'theme/app_colors.dart';
import 'theme/app_text_styles.dart';

/// Shown while the session and onboarding state load: the brand scene, the
/// logo and a quiet spinner so a slow network never looks like a frozen app.
class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bottom = MediaQuery.paddingOf(context).bottom;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: AppColors.primaryDark,
        body: Stack(
          fit: StackFit.expand,
          children: [
            // The brand scene: deep teal at the top and bottom, brighter in
            // the middle where the logo sits.
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: isDark
                      ? [AppColors.brandGradientDark[1], AppColors.brandGradientDark[0], AppColors.brandGradientDark[2]]
                      : const [AppColors.primaryDark, AppColors.accent, AppColors.primaryDeep],
                  stops: const [0, 0.45, 1],
                ),
              ),
            ),
            const Positioned(right: -90, top: -60, child: BrandGlow(size: 360, opacity: 0.18)),
            const MountainBackdrop(height: 0.42),
            // Deepens the foot of the ridges so the spinner reads.
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    AppColors.primaryDeep.withValues(alpha: 0),
                    AppColors.primaryDeep.withValues(alpha: 0),
                    AppColors.primaryDeep.withValues(alpha: 0.85),
                  ],
                  stops: const [0, 0.55, 1],
                ),
              ),
            ),
            Align(
              alignment: const Alignment(0, -0.1),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // The border is drawn over the logo's edge, so no gap opens
                  // between the two at any size.
                  Container(
                    width: 104,
                    height: 104,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(30),
                      boxShadow: const [
                        BoxShadow(color: Color(0x66000000), blurRadius: 36, offset: Offset(0, 14), spreadRadius: -10),
                      ],
                    ),
                    foregroundDecoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(30),
                      border: Border.all(color: Colors.white.withValues(alpha: 0.7), width: 2.5),
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(30),
                      child: const AppLogo(size: 104),
                    ),
                  ),
                  const SizedBox(height: 22),
                  Text(
                    AppConstants.appName,
                    style: AppTextStyles.displayLg.copyWith(color: Colors.white, fontSize: 40, letterSpacing: -1.2),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    AppConstants.appTagline,
                    textAlign: TextAlign.center,
                    style: AppTextStyles.bodyLg.copyWith(
                      color: Colors.white.withValues(alpha: 0.92),
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 0.16,
                    ),
                  ),
                ],
              ),
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: (bottom > 0 ? bottom : 16) + 22,
              child: Center(
                child: SizedBox(
                  width: 28,
                  height: 28,
                  child: CircularProgressIndicator(
                    strokeWidth: 3,
                    color: Colors.white,
                    backgroundColor: Colors.white.withValues(alpha: 0.3),
                    semanticsLabel: 'Loading',
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
