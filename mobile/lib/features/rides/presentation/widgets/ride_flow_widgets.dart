import 'package:material_ui/material_ui.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_colors_ext.dart';
import '../../../../app/theme/app_text_styles.dart';

/// Small pieces shared by the ride flow screens: ride details, participants,
/// join requests and the create/edit form.

bool _isDark(BuildContext context) => Theme.of(context).brightness == Brightness.dark;

/// [color] (a dark status shade such as a difficulty color) made readable on
/// the current surface: as is on light, lifted toward white on dark.
Color readableTone(BuildContext context, Color color) =>
    _isDark(context) ? Color.lerp(color, Colors.white, 0.45)! : color;

/// Red for destructive text and icons, readable in both themes.
Color dangerColor(BuildContext context) => _isDark(context) ? AppColors.error : AppColors.errorDark;

/// 17 px section heading on ride details ("About this ride").
class RideSectionTitle extends StatelessWidget {
  final String text;

  /// Sits at the end of the row, e.g. a "See everyone" link.
  final Widget? trailing;

  const RideSectionTitle(this.text, {super.key, this.trailing});

  @override
  Widget build(BuildContext context) {
    final title = Semantics(
      header: true,
      child: Text(
        text,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: AppTextStyles.titleMd.copyWith(
          color: context.appColors.textPrimary,
          fontSize: 17,
          fontWeight: FontWeight.w800,
          letterSpacing: -0.3,
        ),
      ),
    );
    if (trailing == null) return title;
    return Row(children: [Expanded(child: title), trailing!]);
  }
}

/// Teal text link with a 44 px hit area, for "See everyone" and the like.
class RideTextLink extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;

  const RideTextLink({super.key, required this.label, required this.onPressed});

  @override
  Widget build(BuildContext context) {
    return TextButton(
      onPressed: onPressed,
      style: TextButton.styleFrom(
        minimumSize: const Size(44, 44),
        padding: const EdgeInsets.symmetric(horizontal: 10),
        textStyle: AppTextStyles.labelLg.copyWith(fontWeight: FontWeight.w700),
      ),
      child: Text(label),
    );
  }
}

/// Uppercase caption above a group of rows, with an optional count at the
/// end ("APPROVED ... 3").
class RideGroupCaption extends StatelessWidget {
  final String label;
  final int? count;

  const RideGroupCaption({super.key, required this.label, this.count});

  @override
  Widget build(BuildContext context) {
    final style = AppTextStyles.labelSm.copyWith(
      color: context.appColors.textMuted,
      fontSize: 11.5,
      fontWeight: FontWeight.w800,
      letterSpacing: 0.8,
    );
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Row(
        children: [
          Expanded(child: Text(label.toUpperCase(), style: style)),
          if (count != null) Text('$count', style: style),
        ],
      ),
    );
  }
}

/// Orange pill that marks the organizer, the same shape as a status pill.
class OrganizerPill extends StatelessWidget {
  final String label;
  final double height;

  const OrganizerPill({super.key, this.label = 'Organizer', this.height = 26});

  @override
  Widget build(BuildContext context) {
    final fg = readableTone(context, AppColors.secondaryDark);
    return Container(
      height: height,
      padding: EdgeInsets.symmetric(horizontal: height * 0.42),
      decoration: BoxDecoration(
        color: _isDark(context) ? AppColors.secondaryDark.withValues(alpha: 0.28) : AppColors.secondaryLight,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            maxLines: 1,
            style: AppTextStyles.labelSm.copyWith(color: fg, fontWeight: FontWeight.w800, fontSize: 11.5, height: 1),
          ),
        ],
      ),
    );
  }
}

/// The redesign's dialog: an optional tinted icon tile, a title, a line of
/// text or any [content], and two equal buttons side by side.
class RideDialog extends StatelessWidget {
  final IconData? icon;
  final String title;
  final String? message;
  final Widget? content;
  final String cancelLabel;
  final String confirmLabel;
  final VoidCallback onCancel;
  final VoidCallback onConfirm;

  /// Paints the confirm button and the icon tile red.
  final bool destructive;

  const RideDialog({
    super.key,
    this.icon,
    required this.title,
    this.message,
    this.content,
    required this.cancelLabel,
    required this.confirmLabel,
    required this.onCancel,
    required this.onConfirm,
    this.destructive = false,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = context.appColors;
    final isDark = _isDark(context);
    final accent = destructive ? AppColors.errorDark : AppColors.primary;
    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(22, 22, 22, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (icon != null) ...[
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  color: destructive
                      ? (isDark ? AppColors.errorDark.withValues(alpha: 0.28) : AppColors.errorLight)
                      : tokens.primaryLight,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Icon(icon, size: 26, color: destructive ? dangerColor(context) : AppColors.primary),
              ),
              const SizedBox(height: 14),
            ],
            Semantics(
              header: true,
              child: Text(
                title,
                style: AppTextStyles.headlineMd.copyWith(color: tokens.textPrimary, fontSize: 20, letterSpacing: -0.4),
              ),
            ),
            if (message != null) ...[
              const SizedBox(height: 6),
              Text(message!, style: AppTextStyles.bodyMd.copyWith(color: tokens.textSecondary, fontSize: 14.5, height: 1.5)),
            ],
            if (content != null) ...[const SizedBox(height: 14), content!],
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: onCancel,
                    style: OutlinedButton.styleFrom(minimumSize: const Size(0, 48)),
                    child: Text(cancelLabel, maxLines: 1, overflow: TextOverflow.ellipsis),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton(
                    onPressed: onConfirm,
                    style: FilledButton.styleFrom(
                      backgroundColor: accent,
                      foregroundColor: Colors.white,
                      minimumSize: const Size(0, 48),
                    ),
                    child: Text(confirmLabel, maxLines: 1, overflow: TextOverflow.ellipsis),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Asks the organizer to confirm cancelling a ride. True when confirmed.
Future<bool> showCancelRideDialog(BuildContext context) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (context) => RideDialog(
      icon: Icons.error_outline_rounded,
      title: 'Cancel this ride?',
      message: 'Everyone who joined or asked to join will be notified.',
      cancelLabel: 'Keep ride',
      confirmLabel: 'Cancel ride',
      destructive: true,
      onCancel: () => Navigator.of(context).pop(false),
      onConfirm: () => Navigator.of(context).pop(true),
    ),
  );
  return confirmed ?? false;
}
