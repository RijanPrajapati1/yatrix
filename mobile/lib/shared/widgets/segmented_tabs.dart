import 'package:material_ui/material_ui.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_colors_ext.dart';
import '../../../../app/theme/app_text_styles.dart';

/// One option of a [SegmentedTabs].
class SegmentedTab<T> {
  final T value;
  final String label;
  final IconData? icon;

  const SegmentedTab({required this.value, required this.label, this.icon});
}

/// The redesign's segmented control: a soft grey track with the selected
/// option raised on a white pill. Used for single choices with a few short
/// options (theme, experience level, followers / following).
class SegmentedTabs<T> extends StatelessWidget {
  final List<SegmentedTab<T>> tabs;
  final T selected;
  final ValueChanged<T>? onChanged;

  const SegmentedTabs({super.key, required this.tabs, required this.selected, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final tokens = context.appColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: isDark ? tokens.surfaceAlt : const Color(0xFFE6ECED),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          for (final tab in tabs)
            Expanded(child: _Segment(tab: tab, selected: tab.value == selected, onTap: onChanged)),
        ],
      ),
    );
  }
}

class _Segment<T> extends StatelessWidget {
  final SegmentedTab<T> tab;
  final bool selected;
  final ValueChanged<T>? onTap;

  const _Segment({required this.tab, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final tokens = context.appColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final foreground = selected ? (isDark ? AppColors.primaryBright : AppColors.primaryDark) : tokens.textSecondary;
    return Semantics(
      button: true,
      selected: selected,
      inMutuallyExclusiveGroup: true,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOut,
        height: 40,
        decoration: BoxDecoration(
          // Raised in both themes: white on the light track, a lighter
          // slate on the dark one.
          color: selected
              ? (isDark ? Color.lerp(tokens.surfaceAlt, Colors.white, 0.1) : tokens.surface)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(12),
          boxShadow: selected && !isDark
              ? const [BoxShadow(color: Color(0x1F16232B), blurRadius: 10, offset: Offset(0, 3), spreadRadius: -2)]
              : null,
        ),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: onTap == null ? null : () => onTap!(tab.value),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 3),
              child: Center(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (tab.icon != null) ...[
                        Icon(tab.icon, size: 17, color: foreground),
                        const SizedBox(width: 6),
                      ],
                      Text(
                        tab.label,
                        maxLines: 1,
                        style: AppTextStyles.labelLg.copyWith(
                          color: foreground,
                          fontSize: 13,
                          fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
