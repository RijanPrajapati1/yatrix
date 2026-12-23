import 'dart:ui' show ImageFilter;

import 'package:material_ui/material_ui.dart';

import '../../app/theme/app_colors.dart';
import '../../app/theme/app_colors_ext.dart';
import '../../app/theme/app_text_styles.dart';

class AppBottomNavItem {
  final IconData icon;
  final IconData activeIcon;
  final String label;
  final Widget? trailingBadge;

  const AppBottomNavItem({
    required this.icon,
    required this.activeIcon,
    required this.label,
    this.trailingBadge,
  });
}

/// Floating frosted tab bar with the app's main action, a rounded-square
/// create button, at its center.
///
/// Lives in [AppShell]'s `bottomNavigationBar` with `extendBody: true`, so
/// screens scroll behind the glass. The Scaffold then reports the bar's
/// height as `MediaQuery.padding.bottom`; tab screens add that to their
/// list padding (see [bottomBarInset]).
class AppBottomNavigation extends StatelessWidget {
  final int currentIndex;
  final ValueChanged<int> onTap;
  final List<AppBottomNavItem> items;
  final VoidCallback onCreate;
  final String createLabel;

  const AppBottomNavigation({
    super.key,
    required this.currentIndex,
    required this.onTap,
    required this.items,
    required this.onCreate,
    required this.createLabel,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = context.appColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final safeBottom = MediaQuery.paddingOf(context).bottom;
    final half = items.length ~/ 2;

    return Padding(
      padding: EdgeInsets.fromLTRB(12, 0, 12, safeBottom > 0 ? safeBottom : 12),
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(28),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: isDark ? 0.4 : 0.12),
              blurRadius: 30,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(28),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 22, sigmaY: 22),
            child: Container(
              height: 70,
              decoration: BoxDecoration(
                color: tokens.surface.withValues(alpha: isDark ? 0.82 : 0.86),
                borderRadius: BorderRadius.circular(28),
                border: Border.all(
                  color: isDark ? Colors.white.withValues(alpha: 0.08) : Colors.white.withValues(alpha: 0.7),
                ),
              ),
              child: Row(
                children: [
                  for (var i = 0; i < items.length; i++) ...[
                    if (i == half) _CreateButton(onTap: onCreate, label: createLabel),
                    Expanded(
                      child: _NavItem(item: items[i], selected: i == currentIndex, onTap: () => onTap(i)),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Bottom padding a tab screen's scroll view needs to clear the floating
/// tab bar, plus a little breathing room.
double bottomBarInset(BuildContext context) => MediaQuery.paddingOf(context).bottom + 24;

class _CreateButton extends StatelessWidget {
  final VoidCallback onTap;
  final String label;

  const _CreateButton({required this.onTap, required this.label});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6),
      child: Tooltip(
        message: label,
        excludeFromSemantics: true,
        child: Semantics(
          button: true,
          label: label,
          onTap: onTap,
          excludeSemantics: true,
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(19),
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: AppColors.buttonGradient,
              ),
              boxShadow: const [
                BoxShadow(color: AppColors.shadowBrand, blurRadius: 16, offset: Offset(0, 8), spreadRadius: -4),
              ],
            ),
            child: Material(
              type: MaterialType.transparency,
              child: InkWell(
                borderRadius: BorderRadius.circular(19),
                onTap: onTap,
                child: const SizedBox(
                  width: 56,
                  height: 52,
                  child: Icon(Icons.add_rounded, color: Colors.white, size: 30),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  final AppBottomNavItem item;
  final bool selected;
  final VoidCallback onTap;

  const _NavItem({required this.item, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final activeColor = isDark ? AppColors.primaryBright : AppColors.primaryDark;
    final color = selected ? activeColor : context.appColors.textMuted;
    return Semantics(
      selected: selected,
      button: true,
      label: item.label,
      onTap: onTap,
      excludeSemantics: true,
      child: InkResponse(
        onTap: onTap,
        radius: 34,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                AnimatedScale(
                  scale: selected ? 1.08 : 1,
                  duration: const Duration(milliseconds: 180),
                  curve: Curves.easeOut,
                  child: Icon(selected ? item.activeIcon : item.icon, color: color, size: 24),
                ),
                if (item.trailingBadge != null) Positioned(right: -8, top: -4, child: item.trailingBadge!),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              item.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTextStyles.caption.copyWith(
                fontSize: 11.5,
                fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
