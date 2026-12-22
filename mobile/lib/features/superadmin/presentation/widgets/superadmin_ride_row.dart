import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_text_styles.dart';
import '../../../../core/enums/ride_enums.dart';
import '../../../../core/extensions/date_time_extensions.dart';
import '../../../../shared/widgets/status_pill.dart';
import '../../../rides/domain/entities/ride.dart';
import 'superadmin_row.dart';

class SuperadminRideRow extends StatelessWidget {
  final Ride ride;
  final VoidCallback onTap;
  final VoidCallback onDelete;

  const SuperadminRideRow({super.key, required this.ride, required this.onTap, required this.onDelete});

  @override
  Widget build(BuildContext context) {
    return SuperadminRowCard(
      onTap: onTap,
      leading: _DateBadge(date: ride.date),
      title: ride.title,
      meta: 'By ${ride.organizerName} · ${ride.date.relativeDayLabel}',
      extra: Wrap(
        spacing: 6,
        runSpacing: 6,
        children: [
          StatusPill(label: ride.difficulty.label, dotColor: ride.difficulty.color, height: 24),
          StatusPill(
            label: '${ride.participantCount}/${ride.maxParticipants}',
            icon: Icons.groups_outlined,
            tone: PillTone.teal,
            height: 24,
          ),
        ],
      ),
      actions: [
        SuperadminActionButton(icon: Icons.delete_outline_rounded, tooltip: 'Delete ride', onPressed: onDelete),
      ],
    );
  }
}

/// The ride's day of the month on a teal tile, with the month under it.
class _DateBadge extends StatelessWidget {
  final DateTime date;

  const _DateBadge({required this.date});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 44,
      height: 44,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF3CCABB), AppColors.primaryDark],
        ),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            DateFormat('d').format(date),
            style: AppTextStyles.titleMd.copyWith(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w800, height: 1),
          ),
          const SizedBox(height: 2),
          Text(
            DateFormat('MMM').format(date).toUpperCase(),
            style: AppTextStyles.caption.copyWith(color: Colors.white, fontSize: 9.5, fontWeight: FontWeight.w800, height: 1),
          ),
        ],
      ),
    );
  }
}
