import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_colors_ext.dart';
import '../../../../app/theme/app_dimensions.dart';
import '../../../../app/theme/app_text_styles.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/utils/platform_name.dart';
import '../../../../shared/utils/run_or_show_error.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/brand_app_bar.dart';
import '../../data/dto/feedback_dto.dart';
import '../../domain/entities/user_feedback.dart';
import '../providers/feedback_providers.dart';

/// Lets a rider send a bug report, idea or kind word to the team.
class FeedbackScreen extends ConsumerStatefulWidget {
  const FeedbackScreen({super.key});

  @override
  ConsumerState<FeedbackScreen> createState() => _FeedbackScreenState();
}

class _FeedbackScreenState extends ConsumerState<FeedbackScreen> {
  final _formKey = GlobalKey<FormState>();
  final _messageController = TextEditingController();
  FeedbackCategory _category = FeedbackCategory.idea;
  int? _rating;

  @override
  void dispose() {
    _messageController.dispose();
    super.dispose();
  }

  static String? validateMessage(String? value) {
    final text = value?.trim() ?? '';
    if (text.isEmpty) return 'Please write a message';
    if (text.length > SendFeedbackDto.maxMessageLength) {
      return 'Keep it under ${SendFeedbackDto.maxMessageLength} characters';
    }
    return null;
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return;
    await runOrShowError(
      context,
      () => ref.read(feedbackControllerProvider.notifier).send(
            message: _messageController.text,
            category: _category,
            rating: _rating,
          ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(feedbackControllerProvider);
    final sent = state.valueOrNull;

    return BrandScaffold(
      title: 'Send feedback',
      subtitle: sent == null ? 'Every message goes straight to the ${AppConstants.appName} team' : null,
      body: AnimatedSwitcher(
        duration: const Duration(milliseconds: 250),
        child: sent != null
            ? _SentView(key: const ValueKey('sent'), onDone: () => Navigator.of(context).maybePop())
            : _buildForm(context, isSending: state.isLoading),
      ),
    );
  }

  Widget _buildForm(BuildContext context, {required bool isSending}) {
    final tokens = context.appColors;
    final labelStyle = AppTextStyles.labelLg.copyWith(color: tokens.textPrimary, fontWeight: FontWeight.w700);

    return Form(
      key: _formKey,
      child: Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              children: [
                _RatingCard(
                  rating: _rating,
                  enabled: !isSending,
                  // Tapping the current rating again clears it.
                  onChanged: (value) => setState(() => _rating = value == _rating ? null : value),
                ),
                const SizedBox(height: 24),
                Semantics(
                  header: true,
                  child: Text(
                    'What is it about?',
                    style: AppTextStyles.headlineMd.copyWith(color: tokens.textPrimary, fontSize: 20),
                  ),
                ),
                const SizedBox(height: 12),
                IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final category in FeedbackCategory.values) ...[
                        if (category != FeedbackCategory.values.first) const SizedBox(width: 8),
                        Expanded(
                          child: _CategoryTile(
                            label: category.label,
                            icon: _categoryIcon(category),
                            selected: _category == category,
                            onTap: isSending ? null : () => setState(() => _category = category),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 24),
                Padding(
                  padding: const EdgeInsets.only(left: 2, bottom: 8),
                  child: Text('Message', style: labelStyle),
                ),
                TextFormField(
                  key: const ValueKey('feedback-message'),
                  controller: _messageController,
                  enabled: !isSending,
                  minLines: 5,
                  maxLines: 10,
                  maxLength: SendFeedbackDto.maxMessageLength,
                  // Let the counter turn red instead of silently cutting the text;
                  // the validator explains the limit.
                  maxLengthEnforcement: MaxLengthEnforcement.none,
                  textCapitalization: TextCapitalization.sentences,
                  validator: validateMessage,
                  decoration: InputDecoration(hintText: _hintFor(_category), alignLabelWithHint: true),
                ),
                const SizedBox(height: 6),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(top: 1),
                      child: Icon(Icons.info_outline_rounded, size: AppDimensions.iconSm, color: tokens.textMuted),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'Sent with your account, device type (${currentPlatformName()}) and app version ${AppConstants.appVersion}.',
                        style: AppTextStyles.bodySm.copyWith(color: tokens.textMuted),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          _ActionBar(
            child: AppButton(label: 'Send Feedback', icon: Icons.send_rounded, onPressed: _submit, isLoading: isSending),
          ),
        ],
      ),
    );
  }

  static IconData _categoryIcon(FeedbackCategory category) => switch (category) {
        FeedbackCategory.bug => Icons.bug_report_outlined,
        FeedbackCategory.idea => Icons.lightbulb_outline_rounded,
        FeedbackCategory.praise => Icons.favorite_border_rounded,
        FeedbackCategory.other => Icons.chat_bubble_outline_rounded,
      };

  static String _hintFor(FeedbackCategory category) => switch (category) {
        FeedbackCategory.bug => 'What happened, and what did you expect instead?',
        FeedbackCategory.idea => 'What would make your rides better?',
        FeedbackCategory.praise => 'What do you enjoy most?',
        FeedbackCategory.other => 'What is on your mind?',
      };
}

/// "How are we doing?" with five big stars, tucked into the curve.
class _RatingCard extends StatelessWidget {
  final int? rating;
  final bool enabled;
  final ValueChanged<int> onChanged;

  const _RatingCard({required this.rating, required this.enabled, required this.onChanged});

  static const _labels = ['Poor', 'Fair', 'Good', 'Great', 'Excellent'];

  @override
  Widget build(BuildContext context) {
    final tokens = context.appColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final current = rating ?? 0;
    return Card(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: BorderSide(color: tokens.border.withValues(alpha: 0.6)),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(10, 16, 10, 14),
        child: Column(
          children: [
            Text(
              'How are we doing?',
              textAlign: TextAlign.center,
              style: AppTextStyles.titleMd.copyWith(color: tokens.textPrimary, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 4),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                for (var star = 1; star <= 5; star++)
                  IconButton(
                    key: ValueKey('feedback-star-$star'),
                    tooltip: '$star star${star == 1 ? '' : 's'}',
                    isSelected: star <= current,
                    constraints: const BoxConstraints.tightFor(width: 52, height: 52),
                    padding: EdgeInsets.zero,
                    onPressed: enabled ? () => onChanged(star) : null,
                    icon: Icon(
                      star <= current ? Icons.star_rounded : Icons.star_outline_rounded,
                      size: 40,
                      color: star <= current ? AppColors.warning : tokens.textMuted,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 2),
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 150),
              child: Text(
                rating == null ? 'Optional' : _labels[current - 1],
                key: ValueKey(rating),
                style: rating == null
                    ? AppTextStyles.bodySm.copyWith(color: tokens.textMuted, fontSize: 13)
                    : AppTextStyles.labelLg.copyWith(
                        // The deep amber passes AA as text; the star amber does not.
                        color: isDark ? AppColors.warning : AppColors.warningDark,
                        fontWeight: FontWeight.w800,
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CategoryTile extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback? onTap;

  const _CategoryTile({required this.label, required this.icon, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final tokens = context.appColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final accent = isDark ? AppColors.primaryBright : AppColors.accent;
    final foreground = selected ? (isDark ? AppColors.primaryBright : AppColors.primaryDark) : tokens.textPrimary;
    return Semantics(
      button: true,
      selected: selected,
      inMutuallyExclusiveGroup: true,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        decoration: BoxDecoration(
          color: selected ? tokens.primaryLight : tokens.surface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: selected ? accent : tokens.border, width: 2),
          boxShadow: selected && !isDark
              ? const [BoxShadow(color: Color(0x660E9083), blurRadius: 20, offset: Offset(0, 10), spreadRadius: -14)]
              : null,
        ),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(16),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 80),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 10),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(icon, size: 24, color: selected ? accent : tokens.textSecondary),
                    const SizedBox(height: 7),
                    Text(
                      label,
                      textAlign: TextAlign.center,
                      style: AppTextStyles.labelLg.copyWith(
                        color: foreground,
                        fontSize: 13,
                        fontWeight: selected ? FontWeight.w800 : FontWeight.w700,
                      ),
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

/// The form's main action, pinned under the list so it is always in reach
/// (and rides above the keyboard).
class _ActionBar extends StatelessWidget {
  final Widget child;

  const _ActionBar({required this.child});

  @override
  Widget build(BuildContext context) {
    final tokens = context.appColors;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: tokens.surface,
        border: Border(top: BorderSide(color: tokens.divider)),
        boxShadow: const [BoxShadow(color: AppColors.shadow, blurRadius: 16, offset: Offset(0, -4))],
      ),
      child: Padding(
        padding: EdgeInsets.fromLTRB(20, 12, 20, 12 + MediaQuery.paddingOf(context).bottom),
        child: child,
      ),
    );
  }
}

class _SentView extends StatelessWidget {
  final VoidCallback onDone;

  const _SentView({super.key, required this.onDone});

  @override
  Widget build(BuildContext context) {
    final tokens = context.appColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Center(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(32, 40, 32, 32 + MediaQuery.paddingOf(context).bottom),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 116,
              height: 116,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  center: const Alignment(-0.4, -0.4),
                  radius: 1,
                  colors: isDark
                      ? [tokens.surfaceAlt, AppColors.successDark.withValues(alpha: 0.35)]
                      : [Colors.white, AppColors.successLight],
                ),
                boxShadow: const [BoxShadow(color: AppColors.shadow, blurRadius: 24, offset: Offset(0, 10))],
              ),
              child: Icon(Icons.check_rounded, color: isDark ? AppColors.success : AppColors.successDark, size: 56),
            ),
            const SizedBox(height: 26),
            Text(
              'Thanks for your feedback!',
              textAlign: TextAlign.center,
              style: AppTextStyles.displayLg.copyWith(color: tokens.textPrimary, fontSize: 26, letterSpacing: -0.6),
            ),
            const SizedBox(height: 8),
            Text(
              'The team reads every message. It helps us make ${AppConstants.appName} better for every rider.',
              style: AppTextStyles.bodyLg.copyWith(color: tokens.textSecondary, fontSize: 14.5, height: 1.5),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 30),
            AppButton(label: 'Done', onPressed: onDone),
          ],
        ),
      ),
    );
  }
}
