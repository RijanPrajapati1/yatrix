import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_colors_ext.dart';
import '../../../../app/theme/app_text_styles.dart';
import '../../../../core/enums/dashboard_category.dart';
import '../../../../shared/widgets/app_avatar.dart';
import '../../../../shared/widgets/brand_app_bar.dart';

/// The teal brand curve at the top of Home: who is signed in, a greeting,
/// and shortcuts to messages and notifications. Scrolls with the page.
class HomeHeader extends StatelessWidget {
  final String name;
  final String avatarUrl;
  final int unreadNotifications;
  final int unreadMessages;
  final VoidCallback onAvatarTap;
  final VoidCallback onNotificationsTap;
  final VoidCallback onMessagesTap;

  /// Total height, status bar included.
  final double height;

  const HomeHeader({
    super.key,
    required this.name,
    required this.avatarUrl,
    required this.unreadNotifications,
    required this.unreadMessages,
    required this.onAvatarTap,
    required this.onNotificationsTap,
    required this.onMessagesTap,
    required this.height,
  });

  String get _greeting {
    final hour = DateTime.now().hour;
    if (hour < 12) return 'Good morning';
    if (hour < 17) return 'Good afternoon';
    return 'Good evening';
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final top = MediaQuery.paddingOf(context).top;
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
        ),
        child: ClipRRect(
          borderRadius: const BorderRadius.vertical(bottom: Radius.circular(BrandBarMetrics.radius)),
          child: Stack(
            children: [
              const Positioned(left: 0, right: 0, bottom: 0, height: 64, child: BrandRidge()),
              const Positioned(right: -50, top: -70, child: BrandGlow(size: 220)),
              Positioned(
                left: 20,
                right: 14,
                top: top + 12,
                child: Row(
                  children: [
                    Semantics(
                      button: true,
                      label: 'Your profile',
                      onTap: onAvatarTap,
                      excludeSemantics: true,
                      child: GestureDetector(
                        onTap: onAvatarTap,
                        child: Container(
                          padding: const EdgeInsets.all(2),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: Colors.white.withValues(alpha: 0.4),
                          ),
                          child: AppAvatar(imageUrl: avatarUrl, name: name, size: 44),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _greeting,
                            style: AppTextStyles.labelLg.copyWith(
                              color: Colors.white.withValues(alpha: 0.86),
                              fontSize: 13,
                            ),
                          ),
                          const SizedBox(height: 1),
                          Text(
                            name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTextStyles.headlineMd.copyWith(color: Colors.white, height: 1.2),
                          ),
                        ],
                      ),
                    ),
                    BrandBarButton(
                      icon: Icons.chat_bubble_outline_rounded,
                      tooltip: 'Messages',
                      badgeCount: unreadMessages,
                      onPressed: onMessagesTap,
                    ),
                    const SizedBox(width: 8),
                    BrandBarButton(
                      icon: Icons.notifications_none_rounded,
                      tooltip: 'Notifications',
                      badgeCount: unreadNotifications,
                      onPressed: onNotificationsTap,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The four activity dashboards as tabs in the card that tucks into the
/// header, so riders see every option and switch with one tap.
class DashboardCategoryChips extends StatelessWidget {
  final DashboardCategory selected;
  final ValueChanged<DashboardCategory> onChanged;

  const DashboardCategoryChips({super.key, required this.selected, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final tokens = context.appColors;
    return Container(
      height: 66,
      padding: const EdgeInsets.symmetric(horizontal: 6),
      decoration: BoxDecoration(
        color: tokens.surface,
        borderRadius: BorderRadius.circular(20),
        boxShadow: const [
          BoxShadow(color: Color(0x1C16232B), blurRadius: 20, offset: Offset(0, 8), spreadRadius: -4),
        ],
      ),
      child: Row(
        children: [
          for (final category in DashboardCategory.values)
            Expanded(
              child: _CategoryTab(
                category: category,
                selected: category == selected,
                onTap: () => onChanged(category),
              ),
            ),
        ],
      ),
    );
  }
}

class _CategoryTab extends StatelessWidget {
  final DashboardCategory category;
  final bool selected;
  final VoidCallback onTap;

  const _CategoryTab({required this.category, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final active = isDark ? AppColors.primaryBright : AppColors.primaryDark;
    final color = selected ? active : context.appColors.textMuted;
    return Semantics(
      selected: selected,
      button: true,
      label: '${category.label} dashboard',
      onTap: onTap,
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Stack(
          alignment: Alignment.center,
          children: [
            Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(category.icon, size: 22, color: color),
                const SizedBox(height: 5),
                AnimatedDefaultTextStyle(
                  duration: const Duration(milliseconds: 150),
                  style: AppTextStyles.labelSm.copyWith(
                    color: color,
                    fontSize: 12.5,
                    fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                  ),
                  child: Text(category.label, maxLines: 1),
                ),
              ],
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: Center(
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  curve: Curves.easeOut,
                  width: selected ? 34 : 0,
                  height: 3,
                  decoration: const BoxDecoration(
                    color: AppColors.accent,
                    borderRadius: BorderRadius.vertical(top: Radius.circular(3)),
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
