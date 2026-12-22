import 'package:material_ui/material_ui.dart';

import '../../../../app/theme/app_colors_ext.dart';
import '../../../../app/theme/app_text_styles.dart';
import '../../../../core/extensions/date_time_extensions.dart';
import '../../../../shared/widgets/app_avatar.dart';
import '../../../../shared/widgets/status_pill.dart';
import '../../domain/entities/place_review.dart';
import 'rating_stars.dart';

/// One review as a card: who, when, worth it or not, stars and their words.
class ReviewTile extends StatelessWidget {
  final PlaceReview review;
  final VoidCallback? onAuthorTap;

  const ReviewTile({super.key, required this.review, this.onAuthorTap});

  @override
  Widget build(BuildContext context) {
    final tokens = context.appColors;
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: InkWell(
                    onTap: onAuthorTap,
                    borderRadius: BorderRadius.circular(12),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 2),
                      child: Row(
                        children: [
                          AppAvatar(imageUrl: review.userAvatarUrl, name: review.userName, size: 32),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  review.isMine ? '${review.userName} (you)' : review.userName,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTextStyles.labelLg.copyWith(color: tokens.textPrimary, fontWeight: FontWeight.w800),
                                ),
                                Text(
                                  review.createdAt.timeAgo,
                                  style: AppTextStyles.bodySm.copyWith(color: tokens.textMuted),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                StatusPill(
                  label: review.worthIt ? 'Worth it' : 'Not worth it',
                  icon: review.worthIt ? Icons.thumb_up_alt_outlined : Icons.thumb_down_alt_outlined,
                  tone: review.worthIt ? PillTone.success : PillTone.error,
                  height: 28,
                ),
              ],
            ),
            const SizedBox(height: 10),
            Semantics(
              label: '${review.rating} out of 5 stars',
              excludeSemantics: true,
              child: RatingStars(rating: review.rating.toDouble(), size: 16),
            ),
            if (review.text.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(review.text, style: AppTextStyles.bodyMd.copyWith(color: tokens.textSecondary, height: 1.5)),
            ],
            if (review.visitedOn != null) ...[
              const SizedBox(height: 6),
              Text(
                'Visited ${review.visitedOn!.toMonthDay}',
                style: AppTextStyles.bodySm.copyWith(color: tokens.textMuted),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
