import 'package:material_ui/material_ui.dart';

import '../../app/theme/app_colors.dart';
import '../../app/theme/app_colors_ext.dart';
import '../../app/theme/app_dimensions.dart';
import '../../app/theme/app_text_styles.dart';

/// Filter or choice chip, 40 px tall so it is easy to hit.
///
/// Unselected chips sit on the surface with a hairline; the selected one
/// takes a teal wash with dark teal text. [dotColor] puts a colored dot
/// before the label, as on difficulty filters.
class AppChip extends StatelessWidget {
  final String label;
  final IconData? icon;

  /// Accent of the selected state; defaults to brand teal.
  final Color? color;
  final Color? dotColor;
  final bool selected;
  final VoidCallback? onTap;

  const AppChip({
    super.key,
    required this.label,
    this.icon,
    this.color,
    this.dotColor,
    this.selected = false,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = context.appColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final accent = color ?? AppColors.primaryDark;
    final background = selected
        ? (isDark ? accent.withValues(alpha: 0.28) : Color.alphaBlend(accent.withValues(alpha: 0.12), tokens.surface))
        : tokens.surface;
    final foreground = selected
        ? (isDark ? Color.lerp(accent, Colors.white, 0.6)! : accent)
        : tokens.textPrimary;
    final borderColor = selected ? accent.withValues(alpha: isDark ? 0.7 : 0.55) : tokens.border;

    return Semantics(
      selected: selected,
      button: onTap != null,
      child: Material(
        color: background,
        shape: StadiumBorder(side: BorderSide(color: borderColor, width: selected ? 1.4 : 1)),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Container(
            // No alignment here: that would make the chip fill any width it
            // is offered (inside a Wrap or Column); it hugs its label.
            height: 40,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (dotColor != null) ...[
                  Container(width: 8, height: 8, decoration: BoxDecoration(color: dotColor, shape: BoxShape.circle)),
                  const SizedBox(width: 7),
                ],
                if (icon != null) ...[
                  Icon(icon, size: 16, color: selected ? foreground : tokens.textSecondary),
                  const SizedBox(width: 6),
                ],
                Text(
                  label,
                  style: AppTextStyles.labelLg.copyWith(
                    color: foreground,
                    fontSize: 13.5,
                    fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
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

/// Horizontally scrolling row of chips with the screen gutter.
class ChipRow extends StatelessWidget {
  final List<Widget> children;
  final EdgeInsetsGeometry padding;

  const ChipRow({
    super.key,
    required this.children,
    this.padding = const EdgeInsets.symmetric(horizontal: 20),
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 44,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: padding,
        clipBehavior: Clip.none,
        itemCount: children.length,
        separatorBuilder: (_, _) => const SizedBox(width: AppDimensions.spaceXs),
        itemBuilder: (_, i) => Center(child: children[i]),
      ),
    );
  }
}
