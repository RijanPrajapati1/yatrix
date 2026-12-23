import 'package:material_ui/material_ui.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_colors_ext.dart';
import '../../../../app/theme/app_text_styles.dart';

/// The ride's "what to bring" list as one field: the items as removable teal
/// pills, with a line under them to type the next one (Enter or + adds it).
class RequirementsField extends StatefulWidget {
  final String label;
  final String hint;
  final List<String> values;
  final ValueChanged<List<String>> onChanged;

  const RequirementsField({
    super.key,
    required this.label,
    required this.hint,
    required this.values,
    required this.onChanged,
  });

  @override
  State<RequirementsField> createState() => _RequirementsFieldState();
}

class _RequirementsFieldState extends State<RequirementsField> {
  final _controller = TextEditingController();
  final _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    _focus.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _controller.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _add() {
    final value = _controller.text.trim();
    if (value.isEmpty || widget.values.contains(value)) return;
    widget.onChanged([...widget.values, value]);
    _controller.clear();
    _focus.requestFocus();
  }

  void _remove(String value) {
    widget.onChanged(widget.values.where((r) => r != value).toList());
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.appColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final focused = _focus.hasFocus;
    final teal = isDark ? AppColors.primaryBright : AppColors.primary;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(widget.label, style: Theme.of(context).textTheme.labelLarge),
        const SizedBox(height: 8),
        AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          padding: const EdgeInsets.fromLTRB(10, 10, 6, 6),
          decoration: BoxDecoration(
            color: tokens.surface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: focused ? AppColors.primary : (isDark ? AppColors.inputBorderDark : AppColors.inputBorder),
              width: focused ? 1.5 : 1,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (widget.values.isNotEmpty) ...[
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [for (final item in widget.values) _ItemPill(label: item, onRemove: () => _remove(item))],
                ),
                const SizedBox(height: 4),
              ],
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _controller,
                      focusNode: _focus,
                      onSubmitted: (_) => _add(),
                      textInputAction: TextInputAction.done,
                      textCapitalization: TextCapitalization.sentences,
                      style: AppTextStyles.bodyLg.copyWith(color: tokens.textPrimary),
                      decoration: InputDecoration(
                        hintText: widget.hint,
                        filled: false,
                        isDense: true,
                        contentPadding: const EdgeInsets.symmetric(horizontal: 6, vertical: 12),
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: _add,
                    tooltip: 'Add requirement',
                    style: IconButton.styleFrom(
                      backgroundColor: tokens.primaryLight,
                      foregroundColor: teal,
                      minimumSize: const Size(40, 40),
                      fixedSize: const Size(40, 40),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    icon: const Icon(Icons.add_rounded, size: 22),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ItemPill extends StatelessWidget {
  final String label;
  final VoidCallback onRemove;

  const _ItemPill({required this.label, required this.onRemove});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final fg = isDark ? Color.lerp(AppColors.primaryBright, Colors.white, 0.35)! : AppColors.primaryDark;
    return Container(
      height: 40,
      padding: const EdgeInsets.only(left: 14),
      decoration: BoxDecoration(color: context.appColors.primaryLight, borderRadius: BorderRadius.circular(999)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTextStyles.labelLg.copyWith(color: fg, fontSize: 13.5, fontWeight: FontWeight.w700),
            ),
          ),
          IconButton(
            onPressed: onRemove,
            tooltip: 'Remove $label',
            style: IconButton.styleFrom(
              minimumSize: const Size(40, 40),
              fixedSize: const Size(40, 40),
              padding: EdgeInsets.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            icon: Icon(Icons.close_rounded, size: 16, color: fg),
          ),
        ],
      ),
    );
  }
}
