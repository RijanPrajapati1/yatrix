import 'package:material_ui/material_ui.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_colors_ext.dart';
import '../../../../app/theme/app_text_styles.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/app_text_field.dart';
import 'place_photo_picker.dart';
import 'rating_stars.dart';

/// What the rider entered in the review sheet.
class ReviewDraft {
  final int rating;
  final bool worthIt;
  final String text;

  /// Uploaded photo URLs (up to 5).
  final List<String> photos;

  const ReviewDraft({required this.rating, required this.worthIt, required this.text, this.photos = const []});
}

/// Bottom sheet for "Was it worth going?": worth it or not, stars, and a few
/// words. Returns null when dismissed.
Future<ReviewDraft?> showWriteReviewSheet(
  BuildContext context, {
  required String placeName,
  int initialRating = 0,
  bool? initialWorthIt,
}) {
  return showModalBottomSheet<ReviewDraft>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (context) => _WriteReviewSheet(
      placeName: placeName,
      initialRating: initialRating,
      initialWorthIt: initialWorthIt,
    ),
  );
}

class _WriteReviewSheet extends StatefulWidget {
  final String placeName;
  final int initialRating;
  final bool? initialWorthIt;

  const _WriteReviewSheet({required this.placeName, required this.initialRating, required this.initialWorthIt});

  @override
  State<_WriteReviewSheet> createState() => _WriteReviewSheetState();
}

class _WriteReviewSheetState extends State<_WriteReviewSheet> {
  late int _rating = widget.initialRating;
  late bool? _worthIt = widget.initialWorthIt;
  final _textController = TextEditingController();
  List<String> _photos = [];

  @override
  void dispose() {
    _textController.dispose();
    super.dispose();
  }

  bool get _canSubmit => _rating > 0 && _worthIt != null;

  @override
  Widget build(BuildContext context) {
    final tokens = context.appColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Was it worth going?',
                style: AppTextStyles.titleLg.copyWith(color: tokens.textPrimary, fontSize: 20, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 2),
              Text(widget.placeName, style: AppTextStyles.bodyMd.copyWith(color: tokens.textMuted)),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: _VerdictButton(
                      label: 'Worth it',
                      icon: Icons.thumb_up_alt_outlined,
                      color: isDark ? AppColors.success : AppColors.successDark,
                      tint: isDark ? AppColors.successDark.withValues(alpha: 0.3) : AppColors.successLight,
                      selected: _worthIt == true,
                      onTap: () => setState(() => _worthIt = true),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _VerdictButton(
                      label: 'Not worth it',
                      icon: Icons.thumb_down_alt_outlined,
                      color: isDark ? AppColors.error : AppColors.errorDark,
                      tint: isDark ? AppColors.errorDark.withValues(alpha: 0.3) : AppColors.errorLight,
                      selected: _worthIt == false,
                      onTap: () => setState(() => _worthIt = false),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              RatingPicker(value: _rating, onChanged: (value) => setState(() => _rating = value)),
              const SizedBox(height: 8),
              AppTextField(
                label: 'Your review (optional)',
                hint: 'Tips for the next visitor: road, crowds, best time…',
                controller: _textController,
                maxLines: 3,
              ),
              const SizedBox(height: 14),
              Text('Photos (optional)', style: Theme.of(context).textTheme.labelLarge),
              const SizedBox(height: 8),
              PlacePhotoPicker(photos: _photos, max: 5, onChanged: (photos) => setState(() => _photos = photos)),
              const SizedBox(height: 18),
              AppButton(
                label: 'Post review',
                onPressed: _canSubmit
                    ? () => Navigator.of(context).pop(
                          ReviewDraft(
                            rating: _rating,
                            worthIt: _worthIt!,
                            text: _textController.text.trim(),
                            photos: _photos,
                          ),
                        )
                    : null,
              ),
              if (!_canSubmit) ...[
                const SizedBox(height: 8),
                Text(
                  'Pick worth it or not, and a star rating, to post.',
                  textAlign: TextAlign.center,
                  style: AppTextStyles.bodySm.copyWith(color: tokens.textMuted),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// One of the two big "Worth it" / "Not worth it" answers.
class _VerdictButton extends StatelessWidget {
  final String label;
  final IconData icon;
  final Color color;
  final Color tint;
  final bool selected;
  final VoidCallback onTap;

  const _VerdictButton({
    required this.label,
    required this.icon,
    required this.color,
    required this.tint,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = context.appColors;
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: selected ? tint : tokens.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: selected ? color : tokens.border, width: 2),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: SizedBox(
            height: 56,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, size: 20, color: color),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.labelLg.copyWith(color: color, fontSize: 15, fontWeight: FontWeight.w800),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
