import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/router/route_names.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_colors_ext.dart';
import '../../../../app/theme/app_text_styles.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/app_logo.dart';
import '../providers/onboarding_providers.dart';
import '../widgets/onboarding_page.dart';

const _pages = [
  OnboardingPageData(
    icon: Icons.explore_rounded,
    title: 'Find your next adventure',
    description: 'Group rides, treks, hikes and motorbike meetups happening near you.',
    gradient: [AppColors.primaryBright, AppColors.primaryDark],
    highlights: [
      (icon: Icons.wb_twilight_rounded, label: 'Sunrise ride · Sat 5:00 AM'),
      (icon: Icons.groups_rounded, label: '12 riders going'),
    ],
    highlightTops: [0.32, 0.54],
  ),
  OnboardingPageData(
    icon: Icons.groups_rounded,
    title: 'Ride with your crew',
    description: 'Ask to join with one tap, chat with the group and share your trip photos.',
    gradient: [AppColors.infoDark, AppColors.primaryDark],
    highlights: [
      (icon: Icons.check_circle_rounded, label: "You're in! See you Saturday"),
      (icon: Icons.chat_bubble_rounded, label: 'Meet at the gate, 6:45'),
    ],
    highlightTops: [0.27, 0.59],
  ),
  OnboardingPageData(
    icon: Icons.landscape_rounded,
    title: 'Discover hidden gems',
    description: 'Viewpoints, waterfalls and tea stops that locals share and review.',
    gradient: [AppColors.secondary, AppColors.violet],
    highlights: [
      (icon: Icons.star_rounded, label: '4.9 · Lakeside viewpoint'),
      (icon: Icons.bookmark_rounded, label: 'Saved for your next trip'),
    ],
    highlightTops: [0.375, 0.52],
  ),
];

class OnboardingScreen extends ConsumerStatefulWidget {
  /// Opens on this page instead of the first. For screenshots and tests.
  @visibleForTesting
  final int initialPage;

  const OnboardingScreen({super.key, this.initialPage = 0});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  late final _controller = PageController(initialPage: widget.initialPage);
  late int _index = widget.initialPage;

  /// Room the title and description need under the scene (two-line title,
  /// three-line description), so the scene shrinks on short phones instead
  /// of the text running into the button.
  static const _textReserve = 196.0;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _finish() async {
    await ref.read(onboardingControllerProvider).complete();
    if (mounted) context.go(RouteNames.login);
  }

  @override
  Widget build(BuildContext context) {
    final isLast = _index == _pages.length - 1;
    final tokens = context.appColors;
    final padding = MediaQuery.paddingOf(context);
    final buttonBottom = math.max(padding.bottom, 16.0) + 12;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: tokens.background,
        body: LayoutBuilder(
          builder: (context, constraints) {
            final height = constraints.maxHeight;
            final bottomReserve = buttonBottom + 52 + 20;
            final textReserve = MediaQuery.textScalerOf(context).scale(_textReserve);
            final layout = OnboardingLayout(
              sceneHeight: math.max(220, math.min(height * 0.66, height - bottomReserve - textReserve)),
              bottomReserve: bottomReserve,
            );
            return Stack(
              children: [
                PageView.builder(
                  controller: _controller,
                  itemCount: _pages.length,
                  onPageChanged: (i) => setState(() => _index = i),
                  itemBuilder: (context, i) => OnboardingPage(data: _pages[i], layout: layout),
                ),
                Positioned(
                  top: padding.top + 8,
                  left: 20,
                  right: 20,
                  child: Row(
                    children: [
                      const _BrandPill(),
                      const Spacer(),
                      // Hidden on the last page, where the main button finishes.
                      if (!isLast) _GlassButton(label: 'Skip', onPressed: _finish),
                    ],
                  ),
                ),
                Positioned(
                  top: layout.dotsTop,
                  left: 24,
                  child: _Dots(count: _pages.length, index: _index),
                ),
                Positioned(
                  left: 24,
                  right: 24,
                  bottom: buttonBottom,
                  child: AppButton(
                    label: isLast ? 'Get Started' : 'Continue',
                    onPressed: () {
                      if (isLast) {
                        _finish();
                      } else {
                        _controller.nextPage(duration: const Duration(milliseconds: 300), curve: Curves.easeOut);
                      }
                    },
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// Page progress: the current page is a long teal bar.
class _Dots extends StatelessWidget {
  final int count;
  final int index;

  const _Dots({required this.count, required this.index});

  @override
  Widget build(BuildContext context) {
    final tokens = context.appColors;
    return Semantics(
      label: 'Step ${index + 1} of $count',
      child: Row(
        children: [
          for (var i = 0; i < count; i++)
            AnimatedContainer(
              duration: const Duration(milliseconds: 250),
              curve: Curves.easeOut,
              margin: EdgeInsets.only(right: i == count - 1 ? 0 : 6),
              width: i == index ? 28 : 8,
              height: 6,
              decoration: BoxDecoration(
                color: i == index ? AppColors.accent : tokens.inactiveDot,
                borderRadius: BorderRadius.circular(999),
              ),
            ),
        ],
      ),
    );
  }
}

/// Frosted surface for the pills on the scene.
class _Glass extends StatelessWidget {
  final Widget child;

  const _Glass({required this.child});

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(999),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
        child: Material(
          color: context.appColors.surface.withValues(alpha: 0.86),
          child: child,
        ),
      ),
    );
  }
}

/// The app's mark and name, on the scene.
class _BrandPill extends StatelessWidget {
  const _BrandPill();

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return _Glass(
      child: Container(
        height: 44,
        padding: const EdgeInsets.fromLTRB(10, 0, 16, 0),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            ClipRRect(borderRadius: BorderRadius.circular(7), child: const AppLogo(size: 24)),
            const SizedBox(width: 8),
            Text(
              AppConstants.appName,
              style: AppTextStyles.labelLg.copyWith(
                color: isDark ? AppColors.primaryBright : AppColors.primaryDark,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A frosted text button on the scene, such as "Skip".
class _GlassButton extends StatelessWidget {
  final String label;
  final VoidCallback onPressed;

  const _GlassButton({required this.label, required this.onPressed});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      child: _Glass(
        child: InkWell(
          onTap: onPressed,
          child: Container(
            height: 44,
            padding: const EdgeInsets.symmetric(horizontal: 18),
            alignment: Alignment.center,
            child: Text(
              label,
              style: AppTextStyles.labelLg.copyWith(color: context.appColors.textPrimary, fontWeight: FontWeight.w700),
            ),
          ),
        ),
      ),
    );
  }
}
