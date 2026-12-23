import 'package:material_ui/material_ui.dart';

import '../../app/theme/app_colors.dart';
import '../../app/theme/app_colors_ext.dart';
import '../../app/theme/app_text_styles.dart';

/// The bar pinned to the bottom of a chat or a post: a pill text field and a
/// round gradient send button. The button stays dim until there is text.
///
/// Used by the chat and the post screen's comment box.
class ComposerBar extends StatelessWidget {
  final TextEditingController controller;
  final String hintText;
  final VoidCallback onSend;
  final bool sending;
  final int? maxLength;
  final int maxLines;
  final FocusNode? focusNode;

  const ComposerBar({
    super.key,
    required this.controller,
    required this.hintText,
    required this.onSend,
    this.sending = false,
    this.maxLength,
    this.maxLines = 1,
    this.focusNode,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = context.appColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final pill = BorderRadius.circular(24);
    final border = OutlineInputBorder(borderRadius: pill, borderSide: BorderSide.none);

    return DecoratedBox(
      decoration: BoxDecoration(
        color: tokens.background.withValues(alpha: 0.96),
        border: Border(top: BorderSide(color: tokens.border)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: pill,
                    boxShadow: isDark
                        ? null
                        : const [
                            BoxShadow(color: Color(0x0F10232B), blurRadius: 2, offset: Offset(0, 1)),
                            BoxShadow(color: Color(0x1F10232B), blurRadius: 12, offset: Offset(0, 4), spreadRadius: -6),
                          ],
                  ),
                  child: TextField(
                    controller: controller,
                    focusNode: focusNode,
                    minLines: 1,
                    maxLines: maxLines,
                    maxLength: maxLength,
                    textCapitalization: TextCapitalization.sentences,
                    textInputAction: TextInputAction.send,
                    onSubmitted: (_) => onSend(),
                    style: AppTextStyles.bodyLg.copyWith(color: tokens.textPrimary),
                    decoration: InputDecoration(
                      hintText: hintText,
                      hintStyle: AppTextStyles.bodyLg.copyWith(color: tokens.textMuted),
                      counterText: '',
                      isDense: true,
                      filled: true,
                      fillColor: tokens.surface,
                      contentPadding: const EdgeInsets.fromLTRB(18, 13, 18, 13),
                      border: border,
                      enabledBorder: isDark
                          ? OutlineInputBorder(borderRadius: pill, borderSide: BorderSide(color: tokens.border))
                          : border,
                      focusedBorder: OutlineInputBorder(
                        borderRadius: pill,
                        borderSide: BorderSide(
                          color: isDark ? AppColors.primaryBright : AppColors.primary,
                          width: 1.5,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              ValueListenableBuilder<TextEditingValue>(
                valueListenable: controller,
                builder: (context, value, _) => _SendButton(
                  enabled: value.text.trim().isNotEmpty && !sending,
                  sending: sending,
                  onPressed: onSend,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SendButton extends StatelessWidget {
  final bool enabled;
  final bool sending;
  final VoidCallback onPressed;

  const _SendButton({required this.enabled, required this.sending, required this.onPressed});

  @override
  Widget build(BuildContext context) {
    final tokens = context.appColors;
    final active = enabled || sending;
    return Tooltip(
      message: 'Send',
      excludeFromSemantics: true,
      child: Semantics(
        button: true,
        enabled: enabled,
        label: 'Send',
        onTap: enabled ? onPressed : null,
        excludeSemantics: true,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          width: 48,
          height: 48,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: active
                ? const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: AppColors.buttonGradient,
                  )
                : null,
            color: active ? null : tokens.surfaceAlt,
            boxShadow: active
                ? const [BoxShadow(color: AppColors.shadowBrand, blurRadius: 18, offset: Offset(0, 8), spreadRadius: -8)]
                : null,
          ),
          child: Material(
            type: MaterialType.transparency,
            shape: const CircleBorder(),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: enabled ? onPressed : null,
              child: Center(
                child: sending
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2.2, color: Colors.white),
                      )
                    : Icon(Icons.send_rounded, size: 20, color: active ? Colors.white : tokens.textMuted),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
