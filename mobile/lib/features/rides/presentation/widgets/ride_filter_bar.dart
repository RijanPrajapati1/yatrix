import 'package:material_ui/material_ui.dart';

import '../../../../core/enums/dashboard_category.dart';
import '../../../../core/enums/ride_enums.dart';
import '../../../../shared/widgets/app_chip.dart';
import '../providers/ride_providers.dart';

class RideFilterBar extends StatelessWidget {
  final DashboardCategory category;
  final RideFilters filters;
  final ValueChanged<RideType?> onTypeChanged;
  final ValueChanged<RideDifficulty?> onDifficultyChanged;

  const RideFilterBar({
    super.key,
    required this.category,
    required this.filters,
    required this.onTypeChanged,
    required this.onDifficultyChanged,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 44,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 2),
        children: [
          for (final type in category.rideTypes) ...[
            AppChip(
              label: type.label,
              icon: type.icon,
              selected: filters.type == type,
              onTap: () => onTypeChanged(filters.type == type ? null : type),
            ),
            const SizedBox(width: 8),
          ],
          Container(margin: const EdgeInsets.symmetric(horizontal: 2, vertical: 8), width: 1, color: Theme.of(context).dividerColor),
          const SizedBox(width: 8),
          for (final difficulty in RideDifficulty.values) ...[
            AppChip(
              label: difficulty.label,
              dotColor: difficulty.color,
              selected: filters.difficulty == difficulty,
              onTap: () => onDifficultyChanged(filters.difficulty == difficulty ? null : difficulty),
            ),
            const SizedBox(width: 8),
          ],
        ],
      ),
    );
  }
}
