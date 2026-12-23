import 'package:material_ui/material_ui.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_colors_ext.dart';
import '../../../../app/theme/app_dimensions.dart';
import '../../../../app/theme/app_text_styles.dart';
import '../../../../core/enums/ride_enums.dart';
import '../../../../shared/widgets/app_avatar.dart';
import '../../../profile/domain/entities/user_profile.dart';

class RecommendedRiderCard extends StatelessWidget {
  final UserProfile rider;
  final VoidCallback onTap;
  final VoidCallback onFollow;

  const RecommendedRiderCard({
    super.key,
    required this.rider,
    required this.onTap,
    required this.onFollow,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = context.appColors;
    final theme = Theme.of(context);
    final following = rider.isFollowing;
    return SizedBox(
      width: 150,
      child: Card(
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 18, 12, 14),
            child: Column(
              children: [
                AppAvatar(imageUrl: rider.avatarUrl, name: rider.name, size: 64),
                const SizedBox(height: 10),
                Text(
                  rider.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleMedium?.copyWith(fontSize: 14.5, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 2),
                Text(
                  rider.location.isNotEmpty ? rider.location : rider.experienceLevel.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall,
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  height: 40,
                  child: following
                      ? OutlinedButton(
                          onPressed: onFollow,
                          style: OutlinedButton.styleFrom(
                            padding: EdgeInsets.zero,
                            minimumSize: const Size(0, 40),
                            foregroundColor: tokens.textPrimary,
                            side: BorderSide(color: tokens.border, width: 1.2),
                            textStyle: AppTextStyles.labelSm.copyWith(fontWeight: FontWeight.w700),
                          ),
                          child: const Text('Following'),
                        )
                      : FilledButton.icon(
                          onPressed: onFollow,
                          style: FilledButton.styleFrom(
                            padding: EdgeInsets.zero,
                            minimumSize: const Size(0, 40),
                            backgroundColor: AppColors.primary,
                            foregroundColor: Colors.white,
                            textStyle: AppTextStyles.labelSm.copyWith(fontWeight: FontWeight.w700),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppDimensions.radiusMd)),
                          ),
                          icon: const Icon(Icons.person_add_alt_1_rounded, size: 16),
                          label: const Text('Follow'),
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
