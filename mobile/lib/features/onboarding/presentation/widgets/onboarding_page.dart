import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:material_ui/material_ui.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_colors_ext.dart';
import '../../../../app/theme/app_text_styles.dart';
import '../../../../shared/widgets/brand_app_bar.dart';
import '../../../../shared/widgets/mountain_backdrop.dart';

class OnboardingPageData {
  final IconData icon;
  final String title;
  final String description;

  /// Sky of the scene, top to bottom.
  final List<Color> gradient;

  /// Small sample cards floating on the scene, hinting at what the feature
  /// looks like in use.
  final List<({IconData icon, String label})> highlights;

  /// Where each highlight card sits, as a fraction of the scene height.
  final List<double> highlightTops;

  const OnboardingPageData({
    required this.icon,
    required this.title,
    required this.description,
    required this.gradient,
    this.highlights = const [],
    this.highlightTops = const [0.32, 0.54],
  });
}

/// Where the parts of an onboarding page sit; shared with the screen so the
/// fixed progress dots line up with the text that scrolls under them.
class OnboardingLayout {
  /// Height of the scene, from the top of the screen.
  final double sceneHeight;

  /// Space kept free at the bottom for the main button.
  final double bottomReserve;

  const OnboardingLayout({required this.sceneHeight, required this.bottomReserve});

  /// The dots overlap the faded foot of the scene.
  double get dotsTop => sceneHeight - 20;

  double get textTop => dotsTop + 6 + 18;
}

/// One onboarding page: a full-bleed scene with sample cards, fading into
/// the page, and the title and description below it.
class OnboardingPage extends StatelessWidget {
  final OnboardingPageData data;
  final OnboardingLayout layout;

  const OnboardingPage({super.key, required this.data, required this.layout});

  @override
  Widget build(BuildContext context) {
    final tokens = context.appColors;
    final h = layout.sceneHeight;

    // Cards keep clear of the top bar and of each other, and a card that
    // would run into the text is left out (short phones, large text).
    final textScale = MediaQuery.textScalerOf(context).scale(14) / 14;
    final cardHeight = 56 * textScale;
    final cards = <({double top, int index})>[];
    var minTop = MediaQuery.paddingOf(context).top + 64;
    for (var i = 0; i < data.highlights.length; i++) {
      final top = math.max(minTop, h * data.highlightTops[i % data.highlightTops.length]);
      if (top + cardHeight > layout.dotsTop - 12) break;
      cards.add((top: top, index: i));
      minTop = top + cardHeight + 12;
    }

    return Stack(
      children: [
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          height: h,
          child: _Scene(colors: data.gradient, fadeTo: tokens.background),
        ),
        for (final card in cards)
          Positioned(
            top: card.top,
            left: card.index.isEven ? 28 : null,
            right: card.index.isOdd ? 24 : null,
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width - 52),
              child: _HighlightCard(
                icon: data.highlights[card.index].icon,
                label: data.highlights[card.index].label,
                orange: card.index.isOdd,
              ),
            ),
          ),
        Positioned(
          top: layout.textTop,
          left: 24,
          right: 24,
          bottom: layout.bottomReserve,
          // Scrolls only when a large text size would not fit.
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Semantics(
                  header: true,
                  child: Text(data.title, style: AppTextStyles.displayLg.copyWith(color: tokens.textPrimary)),
                ),
                const SizedBox(height: 12),
                Text(
                  data.description,
                  style: AppTextStyles.bodyLg.copyWith(color: tokens.textSecondary, fontSize: 16, height: 1.5),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// Stand-in for a photo: a sky in the page's colors, the brand glow and
/// mountain ridges, fading into the page at the bottom.
class _Scene extends StatelessWidget {
  final List<Color> colors;
  final Color fadeTo;

  const _Scene({required this.colors, required this.fadeTo});

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Stack(
        fit: StackFit.expand,
        children: [
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: colors),
            ),
          ),
          const Positioned(right: -80, top: -60, child: BrandGlow(size: 320)),
          const MountainBackdrop(height: 0.62, showSun: true),
          // Dims the sky in dark mode so it does not glare.
          if (Theme.of(context).brightness == Brightness.dark) ColoredBox(color: Colors.black.withValues(alpha: 0.3)),
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                // Eased, so the fade has no visible starting line.
                colors: [
                  fadeTo.withValues(alpha: 0),
                  fadeTo.withValues(alpha: 0),
                  fadeTo.withValues(alpha: 0.14),
                  fadeTo.withValues(alpha: 0.45),
                  fadeTo.withValues(alpha: 0.8),
                  fadeTo,
                ],
                stops: const [0, 0.5, 0.62, 0.75, 0.88, 1],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Frosted sample card on the scene: a colored icon tile and a short label.
class _HighlightCard extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool orange;

  const _HighlightCard({required this.icon, required this.label, required this.orange});

  @override
  Widget build(BuildContext context) {
    final tokens = context.appColors;
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        boxShadow: const [BoxShadow(color: Color(0x290B2A2A), blurRadius: 24, offset: Offset(0, 10), spreadRadius: -8)],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(18),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
          child: Container(
            padding: const EdgeInsets.fromLTRB(10, 10, 14, 10),
            color: tokens.surface.withValues(alpha: 0.86),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(11),
                    // Gradients keep the white icon above 3:1 on both tiles.
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: orange
                          ? const [AppColors.secondary, AppColors.secondaryDark]
                          : const [AppColors.accent, AppColors.primaryDark],
                    ),
                  ),
                  child: Icon(icon, size: 18, color: Colors.white),
                ),
                const SizedBox(width: 10),
                Flexible(
                  child: Text(
                    label,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.labelLg.copyWith(color: tokens.textPrimary, fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
