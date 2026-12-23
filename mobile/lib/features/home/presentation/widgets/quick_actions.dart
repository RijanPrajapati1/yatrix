import 'package:material_ui/material_ui.dart';

import '../../../../app/theme/app_colors_ext.dart';
import '../../../../app/theme/app_dimensions.dart';
import '../../../../app/theme/app_text_styles.dart';

class QuickAction {
  final IconData icon;
  final String label;

  /// Icon color; dark enough to read on [background].
  final Color color;

  /// Tile tint; defaults to a pale wash of [color].
  final Color? background;
  final VoidCallback onTap;

  const QuickAction({required this.icon, required this.label, required this.color, this.background, required this.onTap});
}

class QuickActions extends StatelessWidget {
  final List<QuickAction> actions;

  const QuickActions({super.key, required this.actions});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppDimensions.spaceMd),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final action in actions) Expanded(child: _QuickActionTile(action: action)),
        ],
      ),
    );
  }
}

class _QuickActionTile extends StatelessWidget {
  final QuickAction action;

  const _QuickActionTile({required this.action});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(AppDimensions.radiusMd),
      onTap: action.onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppDimensions.spaceXs),
        child: Column(
          children: [
            Container(
              width: 58,
              height: 58,
              decoration: BoxDecoration(
                color: Theme.of(context).brightness == Brightness.dark
                    ? action.color.withValues(alpha: 0.2)
                    : (action.background ?? action.color.withValues(alpha: 0.12)),
                borderRadius: BorderRadius.circular(19),
              ),
              child: Icon(
                action.icon,
                color: Theme.of(context).brightness == Brightness.dark
                    ? Color.lerp(action.color, Colors.white, 0.45)
                    : action.color,
                size: 25,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              action.label,
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTextStyles.labelSm.copyWith(color: context.appColors.textPrimary, fontSize: 12.5, fontWeight: FontWeight.w700),
            ),
          ],
        ),
      ),
    );
  }
}
