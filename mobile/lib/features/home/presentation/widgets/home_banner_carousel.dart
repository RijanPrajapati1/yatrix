import 'package:material_ui/material_ui.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_colors_ext.dart';
import '../../../../app/theme/app_dimensions.dart';
import '../../../../app/theme/app_text_styles.dart';
import '../../../../core/enums/dashboard_category.dart';
import '../../../../shared/widgets/brand_app_bar.dart';

class HomeBanner {
  final IconData icon;
  final String title;
  final String subtitle;
  final String ctaLabel;
  final List<Color> gradient;
  final VoidCallback? onTap;

  const HomeBanner({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.ctaLabel,
    required this.gradient,
    this.onTap,
  });
}

String _safetyTip(DashboardCategory category) => switch (category) {
      DashboardCategory.cycling => 'Helmet on, lights charged, brakes checked.',
      DashboardCategory.trekking => 'Climb slowly and share your route before you go.',
      DashboardCategory.hiking => 'Carry enough water and tell someone your plan.',
      DashboardCategory.riding => 'Full gear, a checked bike and a safe gap.',
    };

/// Every banner leads somewhere real: plan a ride, explore places, or the
/// safety checklist for the active activity.
List<HomeBanner> homeBannersFor(
  DashboardCategory category, {
  required VoidCallback onCreate,
  required VoidCallback onExplore,
  required VoidCallback onSafety,
}) {
  final singular = category.activitySingular.toLowerCase();
  return [
    HomeBanner(
      icon: Icons.route_rounded,
      title: 'Plan your next $singular',
      subtitle: 'Pick a route and a date. Riders nearby can ask to join you.',
      ctaLabel: 'Create a $singular',
      gradient: const [AppColors.primaryBright, AppColors.primaryDark],
      onTap: onCreate,
    ),
    HomeBanner(
      icon: Icons.travel_explore_rounded,
      title: 'Find hidden gems',
      subtitle: 'Viewpoints, waterfalls and tea stops that locals share.',
      ctaLabel: 'Explore places',
      gradient: const [Color(0xFF4C8EF2), AppColors.infoDark],
      onTap: onExplore,
    ),
    HomeBanner(
      icon: Icons.health_and_safety_rounded,
      title: 'Safety first',
      subtitle: _safetyTip(category),
      ctaLabel: 'See the checklist',
      gradient: const [Color(0xFFFF8A5B), AppColors.secondaryDark],
      onTap: onSafety,
    ),
  ];
}

/// Swipeable banners near the top of Home: plan a ride, explore places, and
/// a category-aware safety checklist.
class HomeBannerCarousel extends StatefulWidget {
  final List<HomeBanner> banners;

  const HomeBannerCarousel({super.key, required this.banners});

  @override
  State<HomeBannerCarousel> createState() => _HomeBannerCarouselState();
}

class _HomeBannerCarouselState extends State<HomeBannerCarousel> {
  final _controller = PageController(viewportFraction: 0.9);
  int _page = 0;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.banners.isEmpty) return const SizedBox.shrink();
    return Column(
      children: [
        SizedBox(
          height: 160,
          child: PageView.builder(
            controller: _controller,
            itemCount: widget.banners.length,
            onPageChanged: (i) => setState(() => _page = i),
            itemBuilder: (context, index) {
              final banner = widget.banners[index];
              return Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6),
                child: _BannerCard(banner: banner),
              );
            },
          ),
        ),
        const SizedBox(height: 10),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: List.generate(widget.banners.length, (i) {
            final active = i == _page;
            return AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              margin: const EdgeInsets.symmetric(horizontal: 3),
              width: active ? 20 : 6,
              height: 6,
              decoration: BoxDecoration(
                color: active ? AppColors.accent : context.appColors.inactiveDot,
                borderRadius: BorderRadius.circular(AppDimensions.radiusPill),
              ),
            );
          }),
        ),
      ],
    );
  }
}

class _BannerCard extends StatelessWidget {
  final HomeBanner banner;

  const _BannerCard({required this.banner});

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(24);
    final deep = banner.gradient.last;
    return Semantics(
      button: true,
      label: '${banner.title}. ${banner.subtitle} ${banner.ctaLabel}',
      onTap: banner.onTap,
      excludeSemantics: true,
      child: Material(
        borderRadius: radius,
        clipBehavior: Clip.antiAlias,
        child: Ink(
          decoration: BoxDecoration(
            gradient: LinearGradient(colors: banner.gradient, begin: Alignment.topLeft, end: Alignment.bottomRight),
          ),
          child: InkWell(
            onTap: banner.onTap,
            child: Stack(
              children: [
                const Positioned(right: -40, top: -50, child: BrandGlow(size: 200, opacity: 0.28)),
                const Positioned(right: 0, bottom: 0, width: 210, height: 84, child: BrandRidge(opacity: 0.22)),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 18, 20, 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 38,
                            height: 38,
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.2),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Icon(banner.icon, color: Colors.white, size: 20),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              banner.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTextStyles.titleLg.copyWith(color: Colors.white, fontWeight: FontWeight.w800, letterSpacing: -0.4),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      SizedBox(
                        width: 270,
                        child: Text(
                          banner.subtitle,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: AppTextStyles.bodySm.copyWith(
                            color: Colors.white.withValues(alpha: 0.94),
                            fontSize: 13.5,
                            height: 1.4,
                          ),
                        ),
                      ),
                      const Spacer(),
                      Container(
                        height: 34,
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(AppDimensions.radiusPill),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              banner.ctaLabel,
                              style: AppTextStyles.labelSm.copyWith(color: deep, fontSize: 13, fontWeight: FontWeight.w800),
                            ),
                            const SizedBox(width: 4),
                            Icon(Icons.chevron_right_rounded, color: deep, size: 18),
                          ],
                        ),
                      ),
                    ],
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
