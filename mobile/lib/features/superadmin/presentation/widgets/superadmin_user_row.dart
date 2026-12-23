import 'package:material_ui/material_ui.dart';

import '../../../../core/enums/ride_enums.dart';
import '../../../../shared/widgets/app_avatar.dart';
import '../../../profile/domain/entities/user_profile.dart';
import 'superadmin_row.dart';

class SuperadminUserRow extends StatelessWidget {
  final UserProfile user;
  final VoidCallback onTap;
  final VoidCallback onRemove;

  const SuperadminUserRow({super.key, required this.user, required this.onTap, required this.onRemove});

  @override
  Widget build(BuildContext context) {
    final rides = '${user.totalRides} ${user.totalRides == 1 ? 'ride' : 'rides'}';
    return SuperadminRowCard(
      onTap: onTap,
      leading: AppAvatar(imageUrl: user.avatarUrl, name: user.name, size: 44),
      title: user.name,
      meta: [if (user.location.isNotEmpty) user.location, rides, user.experienceLevel.label].join(' · '),
      actions: [
        SuperadminActionButton(icon: Icons.person_remove_outlined, tooltip: 'Remove rider', onPressed: onRemove),
      ],
    );
  }
}
