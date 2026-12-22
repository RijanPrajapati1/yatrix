import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_colors_ext.dart';
import '../../../../app/theme/app_text_styles.dart';
import '../../../../core/errors/app_exception.dart';
import '../../../../core/network/upload_service.dart';
import '../../../../shared/widgets/app_avatar.dart';
import '../../../../shared/widgets/app_network_image.dart';
import '../../../profile/presentation/providers/profile_providers.dart';
import '../../domain/entities/community_post.dart';
import '../providers/community_providers.dart';

/// Opens the composer to share a new post, or to edit [post] when given.
/// Resolves to true when something was saved.
Future<bool?> showPostComposerSheet(BuildContext context, {CommunityPost? post}) {
  return showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => PostComposerSheet(post: post),
  );
}

class PostComposerSheet extends ConsumerStatefulWidget {
  final CommunityPost? post;

  const PostComposerSheet({super.key, this.post});

  @override
  ConsumerState<PostComposerSheet> createState() => _PostComposerSheetState();
}

class _PostComposerSheetState extends ConsumerState<PostComposerSheet> {
  static const _maxLength = 2000;

  late final _textController = TextEditingController(text: widget.post?.text ?? '');
  late String? _imageUrl = widget.post?.imageUrl;
  bool _uploading = false;
  bool _saving = false;

  bool get _isEditing => widget.post != null;

  @override
  void initState() {
    super.initState();
    _textController.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _textController.dispose();
    super.dispose();
  }

  void _showError(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _pickImage() async {
    setState(() => _uploading = true);
    try {
      final url = await ref.read(uploadServiceProvider).pickAndUpload(purpose: UploadPurpose.post);
      if (url != null && mounted) setState(() => _imageUrl = url);
    } on AppException catch (e) {
      _showError(e.message);
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  Future<void> _submit() async {
    final text = _textController.text.trim();
    if (text.isEmpty || _saving || _uploading) return;
    setState(() => _saving = true);
    final actions = ref.read(communityActionsControllerProvider);
    try {
      final original = widget.post;
      if (original == null) {
        await actions.createPost(text: text, imageUrl: _imageUrl);
      } else {
        await actions.updatePost(
          original.id,
          text: text == original.text ? null : text,
          imageUrl: _imageUrl == original.imageUrl ? null : _imageUrl,
          removeImage: _imageUrl == null && original.imageUrl != null,
        );
      }
      if (mounted) Navigator.of(context).pop(true);
    } on AppException catch (e) {
      _showError(e.message);
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.appColors;
    final me = ref.watch(currentUserProfileProvider).valueOrNull;
    final canSubmit = _textController.text.trim().isNotEmpty && !_uploading;
    final busy = _uploading || _saving;

    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        // Above the keyboard, or clear of the home indicator without one.
        bottom: math.max(MediaQuery.viewInsetsOf(context).bottom, MediaQuery.paddingOf(context).bottom) + 16,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Cancel · title · Post, like a mail composer.
            SizedBox(
              height: 44,
              child: Row(
                children: [
                  TextButton(
                    onPressed: _saving ? null : () => Navigator.of(context).maybePop(),
                    style: TextButton.styleFrom(
                      foregroundColor: tokens.textSecondary,
                      minimumSize: const Size(44, 44),
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      textStyle: AppTextStyles.labelLg.copyWith(fontSize: 15, fontWeight: FontWeight.w600),
                    ),
                    child: const Text('Cancel'),
                  ),
                  Expanded(
                    child: Text(
                      _isEditing ? 'Edit post' : 'New post',
                      textAlign: TextAlign.center,
                      style: AppTextStyles.titleMd.copyWith(
                        color: tokens.textPrimary,
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  _SubmitButton(
                    label: _isEditing ? 'Save' : 'Post',
                    loading: _saving,
                    onPressed: canSubmit ? _submit : null,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AppAvatar(imageUrl: me?.avatarUrl, name: me?.name ?? '', size: 40),
                const SizedBox(width: 12),
                Expanded(
                  child: TextField(
                    controller: _textController,
                    autofocus: true,
                    minLines: 4,
                    maxLines: 10,
                    maxLength: _maxLength,
                    textCapitalization: TextCapitalization.sentences,
                    style: AppTextStyles.bodyLg.copyWith(color: tokens.textPrimary, fontSize: 16, height: 1.5),
                    // Counts down only near the limit; until then it is noise.
                    buildCounter: (context, {required currentLength, required isFocused, maxLength}) {
                      final left = (maxLength ?? _maxLength) - currentLength;
                      if (left > 200) return null;
                      return Text(
                        '$left characters left',
                        style: AppTextStyles.bodySm.copyWith(
                          color: left <= 0 ? AppColors.errorDark : tokens.textMuted,
                          fontWeight: FontWeight.w600,
                        ),
                      );
                    },
                    decoration: InputDecoration(
                      hintText: 'Share a ride recap or update…',
                      hintStyle: AppTextStyles.bodyLg.copyWith(color: tokens.textMuted, fontSize: 16),
                      filled: false,
                      isDense: true,
                      contentPadding: const EdgeInsets.only(top: 9, bottom: 8),
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      disabledBorder: InputBorder.none,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            if (_uploading)
              const _PhotoPlaceholder(height: 170)
            else if (_imageUrl != null)
              _PhotoPreview(
                url: _imageUrl!,
                onChange: busy ? null : _pickImage,
                onRemove: busy ? null : () => setState(() => _imageUrl = null),
              )
            else
              Align(
                alignment: Alignment.centerLeft,
                child: OutlinedButton.icon(
                  onPressed: busy ? null : _pickImage,
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 44),
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    shape: const StadiumBorder(),
                  ),
                  icon: const Icon(Icons.add_photo_alternate_outlined, size: 20),
                  label: const Text('Add photo'),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// The sheet's main action: a compact gradient pill.
class _SubmitButton extends StatelessWidget {
  final String label;
  final bool loading;
  final VoidCallback? onPressed;

  const _SubmitButton({required this.label, required this.loading, required this.onPressed});

  @override
  Widget build(BuildContext context) {
    final tokens = context.appColors;
    final enabled = onPressed != null && !loading;
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(999),
        gradient: enabled || loading
            ? const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: AppColors.buttonGradient,
              )
            : null,
        color: enabled || loading ? null : tokens.surfaceAlt,
        boxShadow: enabled
            ? const [BoxShadow(color: AppColors.shadowBrand, blurRadius: 14, offset: Offset(0, 6), spreadRadius: -6)]
            : null,
      ),
      child: TextButton(
        onPressed: enabled ? onPressed : null,
        style: TextButton.styleFrom(
          foregroundColor: Colors.white,
          disabledForegroundColor: tokens.textMuted,
          minimumSize: const Size(72, 40),
          padding: const EdgeInsets.symmetric(horizontal: 18),
          shape: const StadiumBorder(),
          textStyle: AppTextStyles.button.copyWith(fontSize: 14.5),
        ),
        child: loading
            ? const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 2.2, color: Colors.white),
              )
            : Text(label),
      ),
    );
  }
}

/// The attached photo with frosted "Change" / "Remove" pills over it.
class _PhotoPreview extends StatelessWidget {
  final String url;
  final VoidCallback? onChange;
  final VoidCallback? onRemove;

  const _PhotoPreview({required this.url, this.onChange, this.onRemove});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 170,
      child: Stack(
        fit: StackFit.expand,
        children: [
          AppNetworkImage(url: url, fallbackIcon: Icons.landscape_rounded, borderRadius: BorderRadius.circular(18)),
          Positioned(
            top: 10,
            right: 10,
            child: Row(
              children: [
                _GlassAction(icon: Icons.photo_camera_outlined, label: 'Change photo', onTap: onChange),
                const SizedBox(width: 6),
                _GlassAction(
                  icon: Icons.delete_outline_rounded,
                  label: 'Remove photo',
                  color: AppColors.errorDark,
                  onTap: onRemove,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _GlassAction extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color? color;
  final VoidCallback? onTap;

  const _GlassAction({required this.icon, required this.label, this.color, this.onTap});

  @override
  Widget build(BuildContext context) {
    // Always a light frosted pill over the photo, in both themes, so the
    // dark text on it keeps its contrast.
    final fg = color ?? AppColors.textPrimary;
    return ClipRRect(
      borderRadius: BorderRadius.circular(999),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
        child: Material(
          color: Colors.white.withValues(alpha: 0.86),
          child: InkWell(
            onTap: onTap,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 40),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(icon, size: 16, color: fg),
                    const SizedBox(width: 6),
                    Text(
                      label,
                      style: AppTextStyles.labelSm.copyWith(color: fg, fontSize: 12.5, fontWeight: FontWeight.w700),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Shown where the photo will go while it uploads.
class _PhotoPlaceholder extends StatelessWidget {
  final double height;

  const _PhotoPlaceholder({required this.height});

  @override
  Widget build(BuildContext context) {
    final tokens = context.appColors;
    return Container(
      height: height,
      decoration: BoxDecoration(color: tokens.surfaceAlt, borderRadius: BorderRadius.circular(18)),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2.4)),
          const SizedBox(height: 10),
          Text('Uploading photo…', style: AppTextStyles.labelSm.copyWith(color: tokens.textSecondary)),
        ],
      ),
    );
  }
}
