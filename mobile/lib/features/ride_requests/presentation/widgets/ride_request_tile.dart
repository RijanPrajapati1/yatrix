import 'package:material_ui/material_ui.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_colors_ext.dart';
import '../../../../app/theme/app_text_styles.dart';
import '../../../../core/enums/ride_enums.dart';
import '../../../../core/extensions/date_time_extensions.dart';
import '../../../../shared/widgets/app_avatar.dart';
import '../../../rides/presentation/widgets/ride_flow_widgets.dart';
import '../../domain/entities/ride_request.dart';

/// One join request: who is asking, their note, and Approve / Decline while
/// it is pending.
class RideRequestTile extends StatelessWidget {
  final RideRequest request;
  final VoidCallback? onApprove;
  final VoidCallback? onDecline;
  final VoidCallback? onTap;

  /// Opens the requester's profile (tapping their avatar or name).
  final VoidCallback? onViewProfile;

  const RideRequestTile({
    super.key,
    required this.request,
    this.onApprove,
    this.onDecline,
    this.onTap,
    this.onViewProfile,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = context.appColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final message = request.message?.trim() ?? '';
    // userBio carries the note when there is one; otherwise it is the
    // rider's profile bio, shown plain rather than as a quote.
    final bio = request.userBio.trim();
    final showBio = message.isEmpty && bio.isNotEmpty;
    final reason = request.declineReason?.trim() ?? '';
    final canAct = request.status == RideRequestStatus.pending && (onApprove != null || onDecline != null);

    return DecoratedBox(
      decoration: BoxDecoration(
        color: tokens.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: isDark ? tokens.border : tokens.border.withValues(alpha: 0.6)),
        boxShadow: const [
          BoxShadow(color: Color(0x1F16232B), blurRadius: 20, offset: Offset(0, 8), spreadRadius: -6),
        ],
      ),
      child: Material(
        type: MaterialType.transparency,
        borderRadius: BorderRadius.circular(20),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                InkWell(
                  onTap: onViewProfile,
                  borderRadius: BorderRadius.circular(14),
                  child: Row(
                    children: [
                      AppAvatar(imageUrl: request.userAvatarUrl, name: request.userName, size: 46),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              request.userName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTextStyles.titleMd.copyWith(
                                color: tokens.textPrimary,
                                fontSize: 15.5,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 1),
                            Text(
                              '${request.experienceLevel.label} · ${request.requestedAt.timeAgo}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTextStyles.bodySm.copyWith(color: tokens.textMuted, fontSize: 12.5),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                if (message.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    decoration: BoxDecoration(
                      color: tokens.surfaceAlt,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: tokens.border),
                    ),
                    child: Text(
                      '\u201C$message\u201D',
                      style: AppTextStyles.bodyMd.copyWith(color: tokens.textSecondary, height: 1.5),
                    ),
                  ),
                ] else if (showBio) ...[
                  const SizedBox(height: 10),
                  Text(bio, style: AppTextStyles.bodyMd.copyWith(color: tokens.textSecondary, height: 1.5)),
                ],
                if (request.status == RideRequestStatus.declined && reason.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(top: 1),
                        child: Icon(Icons.info_outline_rounded, size: 16, color: dangerColor(context)),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          'Reason: $reason',
                          style: AppTextStyles.bodySm.copyWith(color: tokens.textSecondary, fontSize: 13, height: 1.4),
                        ),
                      ),
                    ],
                  ),
                ],
                if (canAct) ...[
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: onDecline,
                          style: OutlinedButton.styleFrom(
                            foregroundColor: dangerColor(context),
                            minimumSize: const Size(0, 46),
                          ),
                          child: const Text('Decline'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: onApprove,
                          style: FilledButton.styleFrom(
                            backgroundColor: AppColors.primary,
                            foregroundColor: Colors.white,
                            minimumSize: const Size(0, 46),
                          ),
                          icon: const Icon(Icons.check_rounded, size: 18),
                          label: const Text('Approve'),
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
