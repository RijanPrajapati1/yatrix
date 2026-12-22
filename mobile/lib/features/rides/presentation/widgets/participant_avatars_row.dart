import 'package:material_ui/material_ui.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_colors_ext.dart';
import '../../../../app/theme/app_text_styles.dart';
import '../../../../shared/widgets/app_avatar.dart';

/// Overlapping avatars of the riders going, ringed in the page color, with a
/// "+N" bubble for everyone not shown.
class ParticipantAvatarsRow extends StatelessWidget {
  final List<String> avatarUrls;
  final int totalCount;
  final VoidCallback? onTap;
  final double size;

  /// At most this many faces; the rest fold into the "+N" bubble.
  final int maxShown;

  const ParticipantAvatarsRow({
    super.key,
    required this.avatarUrls,
    required this.totalCount,
    this.onTap,
    this.size = 38,
    this.maxShown = 4,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = context.appColors;
    final shown = avatarUrls.take(maxShown).toList();
    final remaining = totalCount - shown.length;
    // Without any photos, a single group bubble stands in for the faces.
    final bubbles = <Widget>[
      for (final url in shown) AppAvatar(imageUrl: url, name: 'Rider', size: size - 6),
      if (shown.isEmpty)
        _Bubble(
          size: size - 6,
          color: tokens.primaryLight,
          child: Icon(Icons.groups_rounded, size: size * 0.48, color: AppColors.primary),
        )
      else if (remaining > 0)
        _Bubble(
          size: size - 6,
          color: tokens.surfaceAlt,
          child: Text(
            '+${remaining > 99 ? 99 : remaining}',
            style: AppTextStyles.labelSm.copyWith(color: tokens.textSecondary, fontWeight: FontWeight.w800, fontSize: 12),
          ),
        ),
    ];
    const overlap = 10.0;
    final step = size - overlap;

    final row = SizedBox(
      width: size + step * (bubbles.length - 1),
      height: size,
      child: Stack(
        children: [
          for (var i = 0; i < bubbles.length; i++)
            Positioned(
              left: i * step,
              child: Container(
                width: size,
                height: size,
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(shape: BoxShape.circle, color: tokens.background),
                child: bubbles[i],
              ),
            ),
        ],
      ),
    );

    return Semantics(
      label: '$totalCount going',
      button: onTap != null,
      excludeSemantics: true,
      child: onTap == null
          ? row
          : InkWell(onTap: onTap, customBorder: const StadiumBorder(), child: row),
    );
  }
}

class _Bubble extends StatelessWidget {
  final double size;
  final Color color;
  final Widget child;

  const _Bubble({required this.size, required this.color, required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(shape: BoxShape.circle, color: color),
      child: child,
    );
  }
}
