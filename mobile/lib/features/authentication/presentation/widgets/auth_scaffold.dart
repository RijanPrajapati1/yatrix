import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_colors_ext.dart';
import '../../../../app/theme/app_text_styles.dart';
import '../../../../shared/widgets/brand_app_bar.dart';
import '../../../../shared/widgets/mountain_backdrop.dart';
import '../../../../shared/widgets/status_pill.dart';

/// Layout shared by the sign-in screens.
///
/// With [hero] the page opens on a brand scene that fades into the page,
/// and the title sits over its faded lower edge (log in). Otherwise it is a
/// plain page with a back button (register, forgot password).
///
/// [footer] (the "Don't have an account?" prompt) rests at the bottom of the
/// screen while the form is short, and follows the form once it scrolls.
class AuthScaffold extends StatelessWidget {
  final String? title;
  final String? subtitle;

  /// Icon tile above the title.
  final IconData? icon;
  final bool showBack;
  final bool hero;
  final Widget child;
  final Widget? footer;

  const AuthScaffold({
    super.key,
    this.title,
    this.subtitle,
    this.icon,
    required this.child,
    this.footer,
    this.showBack = false,
    this.hero = false,
  });

  /// Page gutter of the auth screens.
  static const gutter = 24.0;

  /// Content never grows wider than this (tablets, landscape).
  static const maxContentWidth = 480.0;

  /// Height of the brand scene below the status bar, and where the title
  /// starts within it: the design's 300 / 206 px on a phone with a 44 px
  /// status bar.
  static const _heroHeight = 256.0;
  static const _heroContentTop = 162.0;

  /// White in light mode, as in the design; the app background in dark mode
  /// so the filled text fields still read as fields.
  static Color pageColor(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark ? context.appColors.background : context.appColors.surface;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final top = MediaQuery.paddingOf(context).top;
    final bottom = MediaQuery.paddingOf(context).bottom;
    final page = pageColor(context);

    final content = _Constrained(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (icon != null) ...[_IconTile(icon: icon!), const SizedBox(height: 24)],
          if (title != null)
            Semantics(
              header: true,
              child: Text(title!, style: AppTextStyles.displayLg.copyWith(color: context.appColors.textPrimary)),
            ),
          if (subtitle != null) ...[
            const SizedBox(height: 8),
            Text(
              subtitle!,
              style: AppTextStyles.bodyLg.copyWith(color: context.appColors.textSecondary, fontSize: 15),
            ),
          ],
          if (title != null || subtitle != null) const SizedBox(height: 26),
          child,
        ],
      ),
    );

    final Widget head;
    if (hero) {
      head = Stack(
        children: [
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: top + _heroHeight,
            child: _HeroScene(fadeTo: page),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(height: top + 6),
              _BackRow(show: showBack, onScene: true),
              const SizedBox(height: _heroContentTop - 6 - _BackRow.height),
              content,
            ],
          ),
        ],
      );
    } else {
      head = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(height: top + 6),
          _BackRow(show: showBack, onScene: false),
          const SizedBox(height: 10),
          content,
        ],
      );
    }

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: hero || isDark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
      child: Scaffold(
        backgroundColor: page,
        body: CustomScrollView(
          slivers: [
            SliverToBoxAdapter(child: head),
            SliverFillRemaining(
              hasScrollBody: false,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  if (footer != null) ...[
                    const SizedBox(height: 22),
                    _Constrained(child: Center(child: footer!)),
                  ],
                  SizedBox(height: (bottom > 0 ? bottom : 16) + 12),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// "Don't have an account? Create one": a quiet prompt with a link that
/// leads to the other auth screen. Wraps rather than overflowing with large
/// text sizes.
class AuthSwitchPrompt extends StatelessWidget {
  final String prompt;
  final String action;
  final VoidCallback onPressed;

  const AuthSwitchPrompt({super.key, required this.prompt, required this.action, required this.onPressed});

  @override
  Widget build(BuildContext context) {
    return Wrap(
      alignment: WrapAlignment.center,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Text(prompt, style: AppTextStyles.bodyMd.copyWith(color: context.appColors.textSecondary, fontSize: 14.5)),
        TextButton(
          onPressed: onPressed,
          style: TextButton.styleFrom(
            minimumSize: const Size(44, 44),
            padding: const EdgeInsets.symmetric(horizontal: 6),
            textStyle: AppTextStyles.button.copyWith(fontSize: 14.5),
          ),
          child: Text(action),
        ),
      ],
    );
  }
}

/// A failed sign-in, shown next to the form until the user edits it, so the
/// reason does not vanish with a snackbar. Announced to screen readers.
class AuthErrorBanner extends StatelessWidget {
  final String message;

  const AuthErrorBanner({super.key, required this.message});

  @override
  Widget build(BuildContext context) {
    final (fg, bg) = StatusPill.colorsFor(context, PillTone.error);
    return Semantics(
      liveRegion: true,
      container: true,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(16)),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.error_outline_rounded, size: 20, color: fg),
            const SizedBox(width: 10),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(top: 1),
                child: Text(
                  message,
                  style: AppTextStyles.labelLg.copyWith(color: fg, fontSize: 13.5, height: 1.4),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The page gutter, widened on large screens to keep the content at
/// [AuthScaffold.maxContentWidth]. Padding rather than a max-width box, so
/// the footer's intrinsic height (used by [SliverFillRemaining]) is measured
/// at the width it is laid out at.
class _Constrained extends StatelessWidget {
  final Widget child;

  const _Constrained({required this.child});

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final side = (width - AuthScaffold.maxContentWidth) / 2;
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: side > AuthScaffold.gutter ? side : AuthScaffold.gutter),
      child: child,
    );
  }
}

/// The back button row: frosted on the brand scene, a soft round button on
/// the plain page. Keeps its height when hidden so titles line up.
class _BackRow extends StatelessWidget {
  static const height = 48.0;

  final bool show;
  final bool onScene;

  const _BackRow({required this.show, required this.onScene});

  @override
  Widget build(BuildContext context) {
    if (!show) return const SizedBox(height: height);
    void back() => Navigator.of(context).maybePop();
    final tooltip = MaterialLocalizations.of(context).backButtonTooltip;
    final tokens = context.appColors;
    return SizedBox(
      height: height,
      child: Padding(
        padding: const EdgeInsets.only(left: 12),
        child: Align(
          alignment: Alignment.centerLeft,
          child: onScene
              ? BrandBarButton(icon: Icons.arrow_back_rounded, tooltip: tooltip, onPressed: back)
              : IconButton(
                  onPressed: back,
                  tooltip: tooltip,
                  style: IconButton.styleFrom(
                    backgroundColor: tokens.surfaceAlt,
                    foregroundColor: tokens.textPrimary,
                    fixedSize: const Size(44, 44),
                  ),
                  icon: const Icon(Icons.arrow_back_rounded, size: 22),
                ),
        ),
      ),
    );
  }
}

/// Rounded-square tile with a large icon, above a title.
class _IconTile extends StatelessWidget {
  final IconData icon;

  const _IconTile({required this.icon});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      width: 68,
      height: 68,
      decoration: BoxDecoration(color: context.appColors.primaryLight, borderRadius: BorderRadius.circular(22)),
      child: Icon(icon, size: 32, color: isDark ? AppColors.primaryBright : AppColors.primary),
    );
  }
}

/// The brand scene behind the log-in header: the teal of the app bar with
/// its mountains and glow, fading into the page so the title can sit on it.
class _HeroScene extends StatelessWidget {
  final Color fadeTo;

  const _HeroScene({required this.fadeTo});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return IgnorePointer(
      child: Stack(
        fit: StackFit.expand,
        children: [
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: const Alignment(-0.9, -1),
                end: const Alignment(0.9, 1),
                colors: isDark ? AppColors.brandGradientDark : AppColors.brandGradient,
                stops: AppColors.brandGradientStops,
              ),
            ),
          ),
          const Positioned(right: -70, top: -90, child: BrandGlow(size: 300)),
          const MountainBackdrop(height: 0.7, showSun: true),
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
                  fadeTo.withValues(alpha: 0.42),
                  fadeTo.withValues(alpha: 0.76),
                  fadeTo,
                ],
                stops: const [0, 0.36, 0.5, 0.64, 0.8, 0.97],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
