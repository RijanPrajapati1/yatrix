import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_colors_ext.dart';
import '../../../../core/errors/app_exception.dart';
import '../../../../core/network/upload_service.dart';
import '../../../../shared/widgets/app_avatar.dart';

/// Profile-photo selector: opens the gallery, uploads the chosen photo and
/// reports its public URL through [onChanged]. The profile itself is only
/// saved when the form is.
class AvatarPicker extends ConsumerStatefulWidget {
  final String name;
  final String avatarUrl;
  final ValueChanged<String> onChanged;
  final double size;

  const AvatarPicker({
    super.key,
    required this.name,
    required this.avatarUrl,
    required this.onChanged,
    this.size = 104,
  });

  @override
  ConsumerState<AvatarPicker> createState() => _AvatarPickerState();
}

class _AvatarPickerState extends ConsumerState<AvatarPicker> {
  bool _isUploading = false;

  Future<void> _pick() async {
    if (_isUploading) return;
    setState(() => _isUploading = true);
    try {
      final url = await ref.read(uploadServiceProvider).pickAndUpload(purpose: UploadPurpose.avatar);
      if (url != null) widget.onChanged(url);
    } catch (e) {
      if (!mounted) return;
      final message = e is AppException ? e.message : 'Could not upload the photo. Please try again.';
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
    } finally {
      if (mounted) setState(() => _isUploading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final size = widget.size;
    return Semantics(
      button: true,
      label: _isUploading ? 'Uploading photo' : 'Change photo',
      excludeSemantics: true,
      child: GestureDetector(
        onTap: _pick,
        child: SizedBox(
          width: size + 8,
          height: size + 4,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              AppAvatar(imageUrl: widget.avatarUrl, name: widget.name, size: size),
              if (_isUploading)
                Container(
                  width: size,
                  height: size,
                  decoration: const BoxDecoration(color: Colors.black45, shape: BoxShape.circle),
                  alignment: Alignment.center,
                  child: const SizedBox(
                    width: 28,
                    height: 28,
                    child: CircularProgressIndicator(strokeWidth: 3, color: Colors.white),
                  ),
                ),
              // The camera badge: a 40 px target on the avatar's corner.
              Positioned(
                right: 0,
                bottom: 0,
                child: Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: const LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: AppColors.buttonGradient,
                    ),
                    border: Border.all(color: context.appColors.surface, width: 3),
                    boxShadow: const [
                      BoxShadow(color: AppColors.shadowBrand, blurRadius: 12, offset: Offset(0, 4), spreadRadius: -4),
                    ],
                  ),
                  child: const Icon(Icons.photo_camera_outlined, color: Colors.white, size: 18),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
