import 'dart:ui' show ImageFilter;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme/app_colors.dart';
import '../../app/theme/app_colors_ext.dart';
import '../../app/theme/app_text_styles.dart';
import '../layouts/responsive_layout.dart';
import 'app_badge.dart';

/// What sits at the start of a [BrandAppBar].
enum BrandLeading {
  /// A back arrow when the route can pop, nothing otherwise.
  auto,
  back,

  /// A close cross: forms and full-screen sheets.
  close,
  none,
}

/// Sizes of the curved brand app bar, below the status bar.
///
/// The design is 136 / 152 / 190 px tall on a phone with a 44 px status bar;
/// these are the same heights minus that inset, so the bar keeps its shape
/// on every device.
class BrandBarMetrics {
  BrandBarMetrics._();

  /// Pushed screens: back button, 18 px title.
  static const double inner = 92;

  /// Tab screens: no back button, 28 px title.
  static const double root = 108;

  /// Extra height for a row of tabs or chips inside the curve.
  static const double bottomRow = 54;

  /// How far the first card tucks up into the curve.
  static const double tuck = 28;

  static const double radius = 32;

  /// Total height of the curve on this device.
  static double heightOf(BuildContext context, {bool root = false, bool hasBottom = false}) =>
      MediaQuery.paddingOf(context).top +
      (root ? BrandBarMetrics.root : inner) +
      (hasBottom ? bottomRow : 0);
}

/// The teal curve every standard screen opens with: brand gradient, a faint
/// mountain ridge along the bottom and a soft glow at the top right.
///
/// Usually used through [BrandScaffold], which also tucks the first card of
/// the body up into the curve.
class BrandAppBar extends StatelessWidget {
  final String? title;

  /// Replaces [title] with any widget (a greeting, a search field).
  final Widget? titleWidget;
  final String? subtitle;
  final BrandLeading leading;
  final VoidCallback? onLeading;
  final List<Widget> actions;

  /// Top-level screen: taller curve and a large title.
  final bool root;

  /// A row inside the curve under the title, such as tabs.
  final Widget? bottom;
  final double height;

  const BrandAppBar({
    super.key,
    this.title,
    this.titleWidget,
    this.subtitle,
    this.leading = BrandLeading.auto,
    this.onLeading,
    this.actions = const [],
    this.root = false,
    this.bottom,
    required this.height,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final top = MediaQuery.paddingOf(context).top;
    // The route itself, not the navigator: a sheet or dialog open over the
    // screen makes the navigator poppable and would flip a tab's bar to a
    // back button.
    final canPop = ModalRoute.of(context)?.canPop ?? false;
    final showLeading = switch (leading) {
      BrandLeading.auto => canPop,
      BrandLeading.back || BrandLeading.close => true,
      BrandLeading.none => false,
    };

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Container(
        height: height,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: const Alignment(-0.9, -1),
            end: const Alignment(0.9, 1),
            colors: isDark ? AppColors.brandGradientDark : AppColors.brandGradient,
            stops: AppColors.brandGradientStops,
          ),
          borderRadius: const BorderRadius.vertical(bottom: Radius.circular(BrandBarMetrics.radius)),
          boxShadow: const [
            BoxShadow(color: AppColors.shadowBrand, blurRadius: 34, offset: Offset(0, 18), spreadRadius: -20),
          ],
        ),
        child: ClipRRect(
          borderRadius: const BorderRadius.vertical(bottom: Radius.circular(BrandBarMetrics.radius)),
          child: Stack(
            children: [
              const Positioned(left: 0, right: 0, bottom: 0, height: 64, child: BrandRidge()),
              const Positioned(right: -50, top: -70, child: BrandGlow(size: 220)),
              Padding(
                padding: EdgeInsets.fromLTRB(showLeading ? 10 : 22, top + (root ? 8 : 6), 12, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SizedBox(
                      height: root ? 60 : 48,
                      child: Row(
                        crossAxisAlignment: root ? CrossAxisAlignment.start : CrossAxisAlignment.center,
                        children: [
                          if (showLeading) ...[
                            BrandBarButton(
                              icon: leading == BrandLeading.close ? Icons.close_rounded : Icons.arrow_back_rounded,
                              tooltip: leading == BrandLeading.close ? 'Close' : 'Back',
                              onPressed: onLeading ?? () => Navigator.of(context).maybePop(),
                            ),
                            const SizedBox(width: 6),
                          ],
                          Expanded(child: _title(context)),
                          for (final action in actions) ...[const SizedBox(width: 8), action],
                        ],
                      ),
                    ),
                    if (bottom != null) ...[const SizedBox(height: 6), bottom!],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _title(BuildContext context) {
    final head = titleWidget ??
        Text(
          title ?? '',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppTextStyles.headlineMd.copyWith(
            color: Colors.white,
            fontSize: root ? 28 : 18,
            letterSpacing: root ? -0.9 : -0.3,
            height: 1.15,
          ),
        );
    return Semantics(
      header: true,
      child: Padding(
        padding: EdgeInsets.only(top: root ? 4 : 0),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            head,
            if (subtitle != null && subtitle!.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text(
                  subtitle!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.labelSm.copyWith(
                    color: Colors.white.withValues(alpha: 0.88),
                    fontSize: root ? 13 : 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// A standard screen: the curved [BrandAppBar] with the body tucked
/// [BrandBarMetrics.tuck] px up into it.
///
/// The body is clipped along a straight line inside the curve, so the first
/// card overlaps the curve with a crisp edge and scrolled content slides away
/// under it. Start the body with a card (or anything with its own surface):
/// whatever sits in its first 28 px is drawn on top of the teal.
class BrandScaffold extends StatelessWidget {
  final String? title;
  final Widget? titleWidget;
  final String? subtitle;
  final BrandLeading leading;
  final VoidCallback? onLeading;
  final List<Widget> actions;
  final bool root;
  final Widget? headerBottom;
  final Widget body;

  /// False starts the body just below the curve instead of inside it, for
  /// screens whose content has no card to tuck (a chat, a map).
  final bool tuck;
  final Widget? floatingActionButton;
  final FloatingActionButtonLocation? floatingActionButtonLocation;
  final Widget? bottomNavigationBar;
  final bool resizeToAvoidBottomInset;

  /// Constrains the body to a reading width on tablets.
  final bool constrainWidth;

  const BrandScaffold({
    super.key,
    this.title,
    this.titleWidget,
    this.subtitle,
    this.leading = BrandLeading.auto,
    this.onLeading,
    this.actions = const [],
    this.root = false,
    this.headerBottom,
    required this.body,
    this.tuck = true,
    this.floatingActionButton,
    this.floatingActionButtonLocation,
    this.bottomNavigationBar,
    this.resizeToAvoidBottomInset = true,
    this.constrainWidth = true,
  });

  @override
  Widget build(BuildContext context) {
    final height = BrandBarMetrics.heightOf(context, root: root, hasBottom: headerBottom != null);
    final bodyTop = tuck ? height - BrandBarMetrics.tuck : height + 4;
    final content = constrainWidth ? ResponsiveLayout(child: body) : body;

    return Scaffold(
      backgroundColor: context.appColors.background,
      resizeToAvoidBottomInset: resizeToAvoidBottomInset,
      floatingActionButton: floatingActionButton,
      floatingActionButtonLocation: floatingActionButtonLocation,
      bottomNavigationBar: bottomNavigationBar,
      body: Stack(
        children: [
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: BrandAppBar(
              title: title,
              titleWidget: titleWidget,
              subtitle: subtitle,
              leading: leading,
              onLeading: onLeading,
              actions: actions,
              root: root,
              bottom: headerBottom,
              height: height,
            ),
          ),
          Positioned.fill(
            top: bodyTop,
            child: ClipRect(
              // The body already sits below the status bar.
              child: MediaQuery.removePadding(context: context, removeTop: true, child: content),
            ),
          ),
        ],
      ),
    );
  }
}

/// 44 px round button for the brand app bar: frosted white on the teal, or
/// solid white for the screen's main action ([primary]).
class BrandBarButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;
  final bool primary;
  final int badgeCount;

  const BrandBarButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.primary = false,
    this.badgeCount = 0,
  });

  @override
  Widget build(BuildContext context) {
    final label = badgeCount > 0 ? '$tooltip, $badgeCount unread' : tooltip;
    return Tooltip(
      message: label,
      excludeFromSemantics: true,
      child: Semantics(
        button: true,
        label: label,
        onTap: onPressed,
        excludeSemantics: true,
        child: SizedBox(
          width: 44,
          height: 44,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Material(
                color: primary ? Colors.white : Colors.white.withValues(alpha: 0.16),
                shape: CircleBorder(
                  side: primary ? BorderSide.none : BorderSide(color: Colors.white.withValues(alpha: 0.22)),
                ),
                elevation: primary ? 4 : 0,
                shadowColor: Colors.black38,
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: onPressed,
                  child: Center(
                    child: Icon(icon, size: primary ? 24 : 22, color: primary ? AppColors.primaryDark : Colors.white),
                  ),
                ),
              ),
              if (badgeCount > 0)
                Positioned(
                  right: -3,
                  top: -3,
                  child: AppBadge(count: badgeCount, borderColor: AppColors.primaryDark),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A text action in the brand app bar, such as "Mark all read" or "Save".
class BrandBarLink extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;

  const BrandBarLink({super.key, required this.label, required this.onPressed});

  @override
  Widget build(BuildContext context) {
    return TextButton(
      onPressed: onPressed,
      style: TextButton.styleFrom(
        foregroundColor: Colors.white,
        disabledForegroundColor: Colors.white.withValues(alpha: 0.5),
        minimumSize: const Size(44, 44),
        padding: const EdgeInsets.symmetric(horizontal: 12),
        backgroundColor: Colors.white.withValues(alpha: 0.14),
        shape: const StadiumBorder(),
        textStyle: AppTextStyles.labelLg.copyWith(fontWeight: FontWeight.w700),
      ),
      child: Text(label),
    );
  }
}

/// 44 px dark glass button that reads on any photo or map: the clear app
/// bar on ride, place and journey headers.
class GlassIconButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;
  final Color? iconColor;
  final double size;

  const GlassIconButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.iconColor,
    this.size = 44,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      excludeFromSemantics: true,
      child: Semantics(
        button: true,
        label: tooltip,
        onTap: onPressed,
        excludeSemantics: true,
        child: ClipOval(
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
            child: Material(
              color: Colors.black.withValues(alpha: 0.32),
              child: InkWell(
                onTap: onPressed,
                child: SizedBox(
                  width: size,
                  height: size,
                  child: Icon(icon, size: size * 0.48, color: iconColor ?? Colors.white),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The faint mountain ridge along the bottom of the brand curve and banners.
class BrandRidge extends StatelessWidget {
  final double opacity;

  const BrandRidge({super.key, this.opacity = 0.14});

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(child: CustomPaint(painter: _RidgePainter(opacity), size: Size.infinite));
  }
}

class _RidgePainter extends CustomPainter {
  final double opacity;

  const _RidgePainter(this.opacity);

  // The design's ridge, on a 390 x 80 grid.
  static const _points = [
    Offset(0, 80), Offset(60, 34), Offset(95, 52), Offset(150, 8), Offset(205, 50),
    Offset(240, 30), Offset(300, 62), Offset(340, 40), Offset(390, 60), Offset(390, 80),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path();
    for (var i = 0; i < _points.length; i++) {
      final p = Offset(_points[i].dx / 390 * size.width, _points[i].dy / 80 * size.height);
      i == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
    }
    path.close();
    canvas.drawPath(path, Paint()..color = Colors.white.withValues(alpha: opacity));
  }

  @override
  bool shouldRepaint(_RidgePainter old) => old.opacity != opacity;
}

/// Soft white radial glow used at the corner of brand surfaces.
class BrandGlow extends StatelessWidget {
  final double size;
  final double opacity;

  const BrandGlow({super.key, required this.size, this.opacity = 0.22});

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(
            colors: [Colors.white.withValues(alpha: opacity), Colors.white.withValues(alpha: 0)],
            stops: const [0, 0.7],
          ),
        ),
      ),
    );
  }
}
