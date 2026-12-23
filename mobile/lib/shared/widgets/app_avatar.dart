import 'package:material_ui/material_ui.dart';

import '../../app/theme/app_colors.dart';
import '../../app/theme/app_colors_ext.dart';
import '../../app/theme/app_text_styles.dart';
import 'app_network_image.dart';

class AppAvatar extends StatelessWidget {
  final String? imageUrl;
  final String name;
  final double size;
  final Widget? badge;

  const AppAvatar({
    super.key,
    required this.imageUrl,
    required this.name,
    this.size = 44,
    this.badge,
  });

  @override
  Widget build(BuildContext context) {
    final avatar = ClipOval(
      child: (imageUrl == null || imageUrl!.isEmpty)
          ? _Initials(name: name, size: size)
          : AppNetworkImage(
              url: imageUrl,
              width: size,
              height: size,
              fallbackIcon: Icons.person,
            ),
    );

    if (badge == null) return SizedBox(width: size, height: size, child: avatar);

    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          avatar,
          Positioned(right: -2, bottom: -2, child: badge!),
        ],
      ),
    );
  }
}

/// Warm gradients for initials avatars, so riders without a photo are still
/// easy to tell apart. White initials read on every one of them.
const _avatarGradients = <List<Color>>[
  [Color(0xFFFFA27A), Color(0xFFE2501A)],
  [Color(0xFFA994F3), Color(0xFF6D4FD8)],
  [Color(0xFF3CCABB), Color(0xFF0B6F66)],
  [Color(0xFF7CA8F6), Color(0xFF2C5FC9)],
  [Color(0xFFF69AAD), Color(0xFFD6405F)],
  [Color(0xFF63D498), Color(0xFF1F8A52)],
  [Color(0xFFF7C766), Color(0xFFB8740B)],
];

class _Initials extends StatelessWidget {
  final String name;
  final double size;

  const _Initials({required this.name, required this.size});

  @override
  Widget build(BuildContext context) {
    final trimmed = name.trim();
    final initials = trimmed.isEmpty
        ? '?'
        : trimmed.split(RegExp(r'\s+')).take(2).map((e) => e[0]).join().toUpperCase();
    // Stable per name: the same rider always gets the same color.
    final hash = trimmed.codeUnits.fold<int>(0, (h, c) => (h * 31 + c) & 0x7fffffff);
    final colors = _avatarGradients[hash % _avatarGradients.length];
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: trimmed.isEmpty
            ? null
            : LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: colors),
        color: trimmed.isEmpty ? context.appColors.primaryLight : null,
      ),
      child: Text(
        initials,
        style: AppTextStyles.titleMd.copyWith(
          color: trimmed.isEmpty ? AppColors.primary : Colors.white,
          fontSize: size * 0.36,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.2,
        ),
      ),
    );
  }
}
