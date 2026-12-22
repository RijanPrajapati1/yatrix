import 'package:material_ui/material_ui.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_colors_ext.dart';
import '../../../../core/enums/place_category.dart';
import '../../../../core/utils/geo.dart';
import '../../../../shared/widgets/app_network_image.dart';
import '../../../../shared/widgets/brand_app_bar.dart';
import '../../../../shared/widgets/status_pill.dart';
import '../../domain/entities/place.dart';
import 'rating_stars.dart';

/// Explore card: photo, category, name, where it is, how far, and how people rated it.
class PlaceCard extends StatelessWidget {
  final Place place;
  final VoidCallback onTap;
  final VoidCallback? onToggleSave;

  /// Shorter image for horizontal carousels.
  final bool compact;

  const PlaceCard({super.key, required this.place, required this.onTap, this.onToggleSave, this.compact = false});

  @override
  Widget build(BuildContext context) {
    final tokens = context.appColors;
    final theme = Theme.of(context);
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Stack(
              children: [
                AppNetworkImage(
                  url: place.coverImageUrl,
                  height: compact ? 128 : 170,
                  width: double.infinity,
                  fallbackIcon: place.category.icon,
                ),
                Positioned(left: 10, top: 10, child: _CategoryBadge(category: place.category)),
                if (onToggleSave != null)
                  Positioned(
                    right: 8,
                    top: 8,
                    child: GlassIconButton(
                      size: 40,
                      tooltip: place.isSaved ? 'Remove from saved' : 'Save',
                      onPressed: onToggleSave,
                      icon: place.isSaved ? Icons.bookmark_rounded : Icons.bookmark_border_rounded,
                    ),
                  ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    place.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleMedium?.copyWith(fontSize: 15.5, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 3),
                  Row(
                    children: [
                      Icon(Icons.location_on_outlined, size: 14, color: tokens.textMuted),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          place.locationName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall,
                        ),
                      ),
                      if (place.distanceKm != null) ...[
                        const SizedBox(width: 6),
                        Text(
                          formatDistance(place.distanceKm!),
                          style: theme.textTheme.labelSmall?.copyWith(color: AppColors.primary, fontWeight: FontWeight.w700),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 8),
                  PlaceRatingLine(place: place),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// "★★★★½ 4.5 (12) · 92% worth it", or "No reviews yet".
class PlaceRatingLine extends StatelessWidget {
  final Place place;

  const PlaceRatingLine({super.key, required this.place});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (place.averageRating == null) {
      return Text('No reviews yet — be the first', style: theme.textTheme.bodySmall);
    }
    return Row(
      children: [
        RatingStars(rating: place.averageRating!, size: 14),
        const SizedBox(width: 4),
        Text(
          '${place.averageRating!.toStringAsFixed(1)} (${place.reviewCount})',
          style: theme.textTheme.labelSmall?.copyWith(fontWeight: FontWeight.w700, color: context.appColors.textPrimary),
        ),
        if (place.worthItPercent != null) ...[
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              '· ${place.worthItPercent}% worth it',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.labelSmall?.copyWith(color: context.appColors.textMuted, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ],
    );
  }
}

class _CategoryBadge extends StatelessWidget {
  final PlaceCategory category;

  const _CategoryBadge({required this.category});

  @override
  Widget build(BuildContext context) => GlassPill(label: category.label, icon: category.icon, dark: true);
}
