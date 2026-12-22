import 'dart:ui' show ImageFilter;

import 'package:material_ui/material_ui.dart';

import '../../app/theme/app_colors.dart';
import '../../app/theme/app_colors_ext.dart';
import '../../app/theme/app_text_styles.dart';

/// Tone of a [StatusPill]; every tone pairs a dark text shade with a pale
/// tint so the label passes AA contrast.
enum PillTone { success, warning, error, info, teal, neutral }

/// Small rounded label for status: spots left, "Joined", a category.
class StatusPill extends StatelessWidget {
  final String label;
  final PillTone tone;
  final IconData? icon;

  /// Draws a small dot before the label in this color (difficulty).
  final Color? dotColor;
  final double height;

  /// Solid tone background with white text, for pills over photos.
  final bool solid;

  const StatusPill({
    super.key,
    required this.label,
    this.tone = PillTone.neutral,
    this.icon,
    this.dotColor,
    this.height = 26,
    this.solid = false,
  });

  /// "8 spots left", "3 spots left" (warning), "Full" (error).
  factory StatusPill.spots(int spotsLeft, {double height = 26}) {
    if (spotsLeft <= 0) return StatusPill(label: 'Full', tone: PillTone.error, height: height);
    final label = spotsLeft == 1 ? '1 spot left' : '$spotsLeft spots left';
    return StatusPill(label: label, tone: spotsLeft <= 3 ? PillTone.warning : PillTone.success, height: height);
  }

  static (Color fg, Color bg) colorsFor(BuildContext context, PillTone tone) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final tokens = context.appColors;
    final (Color fg, Color bg) pair = switch (tone) {
      PillTone.success => (AppColors.successDark, AppColors.successLight),
      PillTone.warning => (AppColors.warningDark, AppColors.warningLight),
      PillTone.error => (AppColors.errorDark, AppColors.errorLight),
      PillTone.info => (AppColors.infoDark, AppColors.infoLight),
      PillTone.teal => (AppColors.primaryDark, AppColors.primaryLight),
      PillTone.neutral => (tokens.textSecondary, tokens.surfaceAlt),
    };
    if (!isDark || tone == PillTone.neutral) return pair;
    // On dark surfaces flip to a light text on a deep tint of the same hue.
    final fg = Color.lerp(pair.$1, Colors.white, 0.55)!;
    return (fg, pair.$1.withValues(alpha: 0.28));
  }

  @override
  Widget build(BuildContext context) {
    final (fg, bg) = colorsFor(context, tone);
    final textColor = solid ? Colors.white : fg;
    return Container(
      height: height,
      padding: EdgeInsets.symmetric(horizontal: height * 0.42),
      decoration: BoxDecoration(
        color: solid ? (tone == PillTone.teal ? AppColors.primary : fg) : bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (dotColor != null) ...[
            Container(width: 7, height: 7, decoration: BoxDecoration(color: dotColor, shape: BoxShape.circle)),
            const SizedBox(width: 6),
          ],
          if (icon != null) ...[Icon(icon, size: height * 0.52, color: textColor), const SizedBox(width: 4)],
          Text(
            label,
            maxLines: 1,
            style: AppTextStyles.labelSm.copyWith(
              color: textColor,
              fontWeight: FontWeight.w800,
              fontSize: height >= 30 ? 13 : 11.5,
              height: 1,
            ),
          ),
        ],
      ),
    );
  }
}

/// Frosted white pill that sits on photos, e.g. the difficulty on a cover.
class GlassPill extends StatelessWidget {
  final String label;
  final Color? dotColor;
  final Color? textColor;
  final IconData? icon;

  /// Dark glass with white text instead of white glass.
  final bool dark;

  const GlassPill({super.key, required this.label, this.dotColor, this.textColor, this.icon, this.dark = false});

  @override
  Widget build(BuildContext context) {
    final fg = dark ? Colors.white : (textColor ?? AppColors.textPrimary);
    return ClipRRect(
      borderRadius: BorderRadius.circular(999),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
        child: Container(
          height: 28,
          padding: const EdgeInsets.symmetric(horizontal: 11),
          color: dark ? Colors.black.withValues(alpha: 0.42) : Colors.white.withValues(alpha: 0.9),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (dotColor != null) ...[
                Container(width: 7, height: 7, decoration: BoxDecoration(color: dotColor, shape: BoxShape.circle)),
                const SizedBox(width: 6),
              ],
              if (icon != null) ...[Icon(icon, size: 14, color: fg), const SizedBox(width: 5)],
              Text(label, style: AppTextStyles.labelSm.copyWith(color: fg, fontWeight: FontWeight.w800, height: 1)),
            ],
          ),
        ),
      ),
    );
  }
}
