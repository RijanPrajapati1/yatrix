import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_colors_ext.dart';
import '../../../../core/network/upload_service.dart';
import '../../../../shared/widgets/app_network_image.dart';
import '../utils/error_message.dart';

/// Picks photos from the gallery (up to [max] in total), uploads them
/// (`POST /uploads`, purpose `place`) and reports the full list of URLs.
class PlacePhotoPicker extends ConsumerStatefulWidget {
  final List<String> photos;
  final ValueChanged<List<String>> onChanged;
  final int max;

  const PlacePhotoPicker({super.key, required this.photos, required this.onChanged, this.max = 5});

  @override
  ConsumerState<PlacePhotoPicker> createState() => _PlacePhotoPickerState();
}

class _PlacePhotoPickerState extends ConsumerState<PlacePhotoPicker> {
  bool _uploading = false;

  Future<void> _add() async {
    final remainingSlots = widget.max - widget.photos.length;
    if (remainingSlots < 1 || _uploading) return;
    setState(() => _uploading = true);
    try {
      final urls = await ref
          .read(uploadServiceProvider)
          .pickAndUploadMany(purpose: UploadPurpose.place, limit: remainingSlots);
      if (urls.isNotEmpty) widget.onChanged([...widget.photos, ...urls.take(remainingSlots)]);
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(errorMessage(e))));
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.appColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final link = isDark ? AppColors.primaryBright : AppColors.primaryDark;
    final photos = widget.photos;
    return SizedBox(
      height: 96,
      child: ListView(
        scrollDirection: Axis.horizontal,
        clipBehavior: Clip.none,
        children: [
          for (final url in photos)
            Padding(
              padding: const EdgeInsets.only(right: 10),
              child: Stack(
                children: [
                  AppNetworkImage(url: url, width: 96, height: 96, borderRadius: BorderRadius.circular(16)),
                  Positioned(
                    right: 0,
                    top: 0,
                    child: Semantics(
                      button: true,
                      label: 'Remove photo',
                      excludeSemantics: true,
                      child: InkWell(
                        onTap: _uploading ? null : () => widget.onChanged([...photos]..remove(url)),
                        customBorder: const CircleBorder(),
                        child: const Padding(
                          padding: EdgeInsets.all(6),
                          child: CircleAvatar(
                            radius: 13,
                            backgroundColor: Color(0x99000000),
                            child: Icon(Icons.close_rounded, size: 16, color: Colors.white),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          if (photos.length < widget.max || _uploading)
            Material(
              color: tokens.surfaceAlt,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: BorderSide(color: isDark ? AppColors.inputBorderDark : AppColors.inputBorder, width: 1.5),
              ),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: _uploading ? null : _add,
                child: SizedBox(
                  width: photos.isEmpty ? 140 : 96,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      if (_uploading)
                        const SizedBox.square(dimension: 22, child: CircularProgressIndicator(strokeWidth: 2.5))
                      else
                        Icon(photos.isEmpty ? Icons.add_photo_alternate_outlined : Icons.add_rounded, color: link, size: 24),
                      const SizedBox(height: 4),
                      Text(
                        _uploading ? 'Uploading…' : (photos.isEmpty ? 'Add photos' : 'Add more'),
                        style: Theme.of(context).textTheme.labelMedium?.copyWith(color: link, fontWeight: FontWeight.w700),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
