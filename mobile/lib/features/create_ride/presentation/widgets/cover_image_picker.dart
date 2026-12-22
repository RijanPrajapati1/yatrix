import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_colors_ext.dart';
import '../../../../app/theme/app_text_styles.dart';
import '../../../../core/errors/app_exception.dart';
import '../../../../core/network/upload_service.dart';
import '../../../../shared/widgets/app_network_image.dart';
import '../../../../shared/widgets/status_pill.dart';

/// Cover-photo selector: picks a photo from the gallery, uploads it
/// (`POST /uploads`, purpose `rideCover`) and reports the uploaded URL.
///
/// Empty, it is a dashed teal drop zone; with a photo, the photo fills it
/// and a glass "Change photo" pill sits in the corner.
class CoverImagePicker extends ConsumerStatefulWidget {
  final String? imageUrl;
  final ValueChanged<String> onChanged;

  const CoverImagePicker({super.key, required this.imageUrl, required this.onChanged});

  @override
  ConsumerState<CoverImagePicker> createState() => _CoverImagePickerState();
}

class _CoverImagePickerState extends ConsumerState<CoverImagePicker> {
  bool _uploading = false;

  static const _radius = 24.0;

  Future<void> _pick() async {
    if (_uploading) return;
    setState(() => _uploading = true);
    try {
      final url = await ref.read(uploadServiceProvider).pickAndUpload(purpose: UploadPurpose.rideCover);
      if (url != null) widget.onChanged(url);
    } catch (error) {
      if (!mounted) return;
      final message = error is AppException ? error.message : 'Could not upload the photo. Please try again.';
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.appColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final imageUrl = widget.imageUrl;
    final hasImage = imageUrl != null && imageUrl.isNotEmpty;

    return Semantics(
      button: true,
      label: hasImage ? 'Change cover photo' : 'Add cover photo',
      excludeSemantics: true,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(_radius),
          boxShadow: const [
            BoxShadow(color: Color(0x1F16232B), blurRadius: 20, offset: Offset(0, 8), spreadRadius: -4),
          ],
        ),
        child: Material(
          color: hasImage ? tokens.surfaceAlt : tokens.primaryLight,
          borderRadius: BorderRadius.circular(_radius),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: _uploading ? null : _pick,
            child: SizedBox(
              height: 170,
              width: double.infinity,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if (!hasImage) ...[
                    CustomPaint(
                      painter: _DashedBorderPainter(
                        color: isDark ? AppColors.primaryBright.withValues(alpha: 0.5) : const Color(0xFF9CC5BE),
                        radius: _radius,
                      ),
                    ),
                    Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Container(
                          width: 52,
                          height: 52,
                          decoration: BoxDecoration(
                            color: tokens.surface,
                            borderRadius: BorderRadius.circular(16),
                            boxShadow: const [BoxShadow(color: AppColors.shadow, blurRadius: 12, offset: Offset(0, 4))],
                          ),
                          child: Icon(
                            Icons.add_photo_alternate_outlined,
                            size: 26,
                            color: isDark ? AppColors.primaryBright : AppColors.primary,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          'Add cover photo',
                          style: AppTextStyles.labelLg.copyWith(
                            color: isDark ? Color.lerp(AppColors.primaryBright, Colors.white, 0.35) : AppColors.primaryDark,
                            fontSize: 14.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'A landscape photo looks best',
                          style: AppTextStyles.bodySm.copyWith(color: tokens.textMuted, fontSize: 12.5),
                        ),
                      ],
                    ),
                  ] else ...[
                    AppNetworkImage(url: imageUrl),
                    const Positioned(
                      right: 12,
                      bottom: 12,
                      child: GlassPill(label: 'Change photo', icon: Icons.photo_camera_outlined),
                    ),
                  ],
                  if (_uploading)
                    const ColoredBox(
                      color: Colors.black38,
                      child: Center(child: CircularProgressIndicator(color: Colors.white)),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A 2 px dashed rounded outline, inset by its own width.
class _DashedBorderPainter extends CustomPainter {
  final Color color;
  final double radius;

  const _DashedBorderPainter({required this.color, required this.radius});

  @override
  void paint(Canvas canvas, Size size) {
    const stroke = 2.0;
    const dash = 7.0;
    const gap = 5.0;
    final rect = (Offset.zero & size).deflate(stroke / 2);
    final path = Path()..addRRect(RRect.fromRectAndRadius(rect, Radius.circular(radius - stroke / 2)));
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke;
    for (final metric in path.computeMetrics()) {
      var distance = 0.0;
      while (distance < metric.length) {
        canvas.drawPath(metric.extractPath(distance, distance + dash), paint);
        distance += dash + gap;
      }
    }
  }

  @override
  bool shouldRepaint(_DashedBorderPainter old) => old.color != color || old.radius != radius;
}
