import 'package:material_ui/material_ui.dart';

import '../../app/theme/app_colors_ext.dart';
import '../../app/theme/app_text_styles.dart';

/// Search box that floats as a raised card, usually the first thing tucked
/// into a [BrandScaffold]'s curve.
class TuckedSearchField extends StatelessWidget {
  final String hintText;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final TextEditingController? controller;

  /// Shown at the end of the field, e.g. a filter button.
  final Widget? trailing;
  final EdgeInsetsGeometry margin;

  const TuckedSearchField({
    super.key,
    required this.hintText,
    this.onChanged,
    this.onSubmitted,
    this.controller,
    this.trailing,
    this.margin = const EdgeInsets.symmetric(horizontal: 20),
  });

  @override
  Widget build(BuildContext context) {
    final tokens = context.appColors;
    return Padding(
      padding: margin,
      child: Container(
        height: 54,
        decoration: BoxDecoration(
          color: tokens.surface,
          borderRadius: BorderRadius.circular(18),
          boxShadow: const [
            BoxShadow(color: Color(0x1F16232B), blurRadius: 20, offset: Offset(0, 8), spreadRadius: -4),
          ],
        ),
        child: Row(
          children: [
            Padding(
              padding: const EdgeInsets.only(left: 16, right: 10),
              child: Icon(Icons.search_rounded, color: tokens.textMuted, size: 22),
            ),
            Expanded(
              child: TextField(
                controller: controller,
                onChanged: onChanged,
                onSubmitted: onSubmitted,
                textInputAction: TextInputAction.search,
                style: AppTextStyles.bodyLg.copyWith(color: tokens.textPrimary),
                decoration: InputDecoration(
                  hintText: hintText,
                  filled: false,
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(vertical: 14),
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                ),
              ),
            ),
            if (trailing != null) Padding(padding: const EdgeInsets.only(right: 6), child: trailing) else const SizedBox(width: 12),
          ],
        ),
      ),
    );
  }
}
