import 'package:material_ui/material_ui.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_colors_ext.dart';
import '../../../../app/theme/app_text_styles.dart';

/// The card every superadmin list uses: a leading badge (avatar or date),
/// a title, meta lines and up to two tinted action buttons.
class SuperadminRowCard extends StatelessWidget {
  final Widget leading;
  final String title;
  final String? meta;

  /// Extra content under the meta line (post text, a status pill).
  final Widget? extra;
  final List<Widget> actions;
  final VoidCallback? onTap;

  /// Lines the badge and actions up with the title instead of the middle,
  /// for rows with several lines of text.
  final bool alignTop;

  const SuperadminRowCard({
    super.key,
    required this.leading,
    required this.title,
    this.meta,
    this.extra,
    this.actions = const [],
    this.onTap,
    this.alignTop = false,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = context.appColors;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 10, 12),
          child: Row(
            crossAxisAlignment: alignTop ? CrossAxisAlignment.start : CrossAxisAlignment.center,
            children: [
              leading,
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.titleMd.copyWith(color: tokens.textPrimary, fontSize: 14.5, fontWeight: FontWeight.w800),
                    ),
                    if (meta != null && meta!.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        meta!,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.bodySm.copyWith(color: tokens.textMuted, fontSize: 12.5),
                      ),
                    ],
                    if (extra != null) ...[const SizedBox(height: 6), extra!],
                  ],
                ),
              ),
              for (final action in actions) ...[const SizedBox(width: 8), action],
            ],
          ),
        ),
      ),
    );
  }
}

enum SuperadminActionTone { approve, danger }

/// 40 px tinted square button: green to approve, red to remove or decline.
class SuperadminActionButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final SuperadminActionTone tone;
  final VoidCallback? onPressed;

  const SuperadminActionButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.tone = SuperadminActionTone.danger,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final (Color fg, Color bg) = switch (tone) {
      SuperadminActionTone.approve => (AppColors.successDark, AppColors.successLight),
      SuperadminActionTone.danger => (AppColors.errorDark, AppColors.errorLight),
    };
    return Tooltip(
      message: tooltip,
      child: Semantics(
        button: true,
        label: tooltip,
        excludeSemantics: true,
        child: Material(
          color: isDark ? fg.withValues(alpha: 0.28) : bg,
          borderRadius: BorderRadius.circular(12),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onPressed,
            child: SizedBox(
              width: 40,
              height: 40,
              child: Icon(icon, size: 20, color: isDark ? Color.lerp(fg, Colors.white, 0.55) : fg),
            ),
          ),
        ),
      ),
    );
  }
}
