import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_colors_ext.dart';
import '../../../../app/theme/app_text_styles.dart';
import '../../../../core/enums/dashboard_category.dart';
import '../../../../core/enums/ride_enums.dart';
import '../../../../core/errors/app_exception.dart';
import '../../../../core/utils/validators.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/app_chip.dart';
import '../../../../shared/widgets/app_error_widget.dart';
import '../../../../shared/widgets/brand_app_bar.dart';
import '../../../../shared/widgets/loading_widget.dart';
import '../../domain/entities/user_profile.dart';
import '../providers/profile_providers.dart';
import '../widgets/avatar_picker.dart';
import '../widgets/segmented_tabs.dart';

class EditProfileScreen extends ConsumerWidget {
  const EditProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profileAsync = ref.watch(currentUserProfileProvider);

    return BrandScaffold(
      title: 'Edit Profile',
      body: profileAsync.when(
        loading: () => const LoadingWidget(),
        error: (e, st) => AppErrorWidget(
          message: e is AppException ? e.message : e.toString(),
          onRetry: () => ref.invalidate(currentUserProfileProvider),
        ),
        data: (profile) => _EditProfileForm(profile: profile),
      ),
    );
  }
}

class _EditProfileForm extends ConsumerStatefulWidget {
  final UserProfile profile;

  const _EditProfileForm({required this.profile});

  @override
  ConsumerState<_EditProfileForm> createState() => _EditProfileFormState();
}

class _EditProfileFormState extends ConsumerState<_EditProfileForm> {
  static const _bioLimit = 500;

  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _bioController;
  late final TextEditingController _locationController;
  late String _avatarUrl;
  late ExperienceLevel _experienceLevel;
  late RideType _preferredRideType;
  late List<String> _interests;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.profile.name);
    _bioController = TextEditingController(text: widget.profile.bio);
    _locationController = TextEditingController(text: widget.profile.location);
    _avatarUrl = widget.profile.avatarUrl;
    _experienceLevel = widget.profile.experienceLevel;
    _preferredRideType = widget.profile.preferredRideType;
    _interests = List.of(widget.profile.cyclingInterests);
  }

  @override
  void dispose() {
    _nameController.dispose();
    _bioController.dispose();
    _locationController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _isSaving = true);
    final updated = widget.profile.copyWith(
      name: _nameController.text.trim(),
      avatarUrl: _avatarUrl,
      bio: _bioController.text.trim(),
      location: _locationController.text.trim(),
      experienceLevel: _experienceLevel,
      preferredRideType: _preferredRideType,
      cyclingInterests: _interests,
    );
    try {
      await ref.read(profileControllerProvider).updateProfile(updated);
    } catch (e) {
      if (!mounted) return;
      setState(() => _isSaving = false);
      final message = e is AppException ? e.message : 'Could not save your profile. Please try again.';
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
      return;
    }
    if (!mounted) return;
    setState(() => _isSaving = false);
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Profile updated')));
    context.pop();
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.appColors;
    return Form(
      key: _formKey,
      child: Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 28),
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              children: [
                Card(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(24),
                    side: BorderSide(color: tokens.border.withValues(alpha: 0.6)),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 20, 16, 16),
                    child: Column(
                      children: [
                        AvatarPicker(
                          name: widget.profile.name,
                          avatarUrl: _avatarUrl,
                          onChanged: (url) => setState(() => _avatarUrl = url),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          'Tap the camera to change your photo',
                          textAlign: TextAlign.center,
                          style: AppTextStyles.bodySm.copyWith(color: tokens.textMuted, fontSize: 13),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                _Labeled(
                  label: 'Name',
                  child: TextFormField(
                    controller: _nameController,
                    textCapitalization: TextCapitalization.words,
                    textInputAction: TextInputAction.next,
                    validator: (v) => Validators.required(v, field: 'Name'),
                  ),
                ),
                const SizedBox(height: 18),
                _Labeled(
                  label: 'Location',
                  child: TextFormField(
                    controller: _locationController,
                    textCapitalization: TextCapitalization.words,
                    textInputAction: TextInputAction.next,
                    decoration: InputDecoration(
                      hintText: 'Your town or city',
                      prefixIcon: Icon(Icons.location_on_outlined, color: tokens.textMuted),
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                _Labeled(
                  label: 'Bio',
                  child: TextFormField(
                    controller: _bioController,
                    minLines: 3,
                    maxLines: 6,
                    maxLength: _bioLimit,
                    // Let the counter turn red instead of silently cutting the
                    // text; the validator explains the limit.
                    maxLengthEnforcement: MaxLengthEnforcement.none,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: const InputDecoration(hintText: 'A line or two about how you like to ride'),
                    validator: (v) => (v?.length ?? 0) > _bioLimit ? 'Bio must be 500 characters or less' : null,
                  ),
                ),
                const SizedBox(height: 10),
                _Labeled(
                  label: 'Experience',
                  child: SegmentedTabs<ExperienceLevel>(
                    tabs: [
                      for (final level in ExperienceLevel.values) SegmentedTab(value: level, label: level.label),
                    ],
                    selected: _experienceLevel,
                    onChanged: (v) => setState(() => _experienceLevel = v),
                  ),
                ),
                const SizedBox(height: 22),
                _Labeled(
                  label: 'Preferred ride type',
                  child: _RideTypePicker(
                    selected: _preferredRideType,
                    onChanged: (t) => setState(() => _preferredRideType = t),
                  ),
                ),
                const SizedBox(height: 22),
                _Labeled(
                  label: 'Cycling interests',
                  child: _InterestsField(
                    values: _interests,
                    onChanged: (v) => setState(() => _interests = v),
                  ),
                ),
              ],
            ),
          ),
          _ActionBar(
            child: AppButton(label: 'Save Changes', onPressed: _save, isLoading: _isSaving),
          ),
        ],
      ),
    );
  }
}

/// A form label above its field.
class _Labeled extends StatelessWidget {
  final String label;
  final Widget child;

  const _Labeled({required this.label, required this.child});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 2, bottom: 8),
          child: Text(
            label,
            style: AppTextStyles.labelLg.copyWith(color: context.appColors.textPrimary, fontWeight: FontWeight.w700),
          ),
        ),
        child,
      ],
    );
  }
}

/// Every ride type as a chip, grouped by activity so the two "Touring"
/// options (cycling and motorbike) can be told apart.
class _RideTypePicker extends StatelessWidget {
  final RideType selected;
  final ValueChanged<RideType> onChanged;

  const _RideTypePicker({required this.selected, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final tokens = context.appColors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final category in DashboardCategory.values) ...[
          if (category != DashboardCategory.values.first) const SizedBox(height: 12),
          Padding(
            padding: const EdgeInsets.only(left: 2, bottom: 6),
            child: Text(
              category.label.toUpperCase(),
              style: AppTextStyles.caption.copyWith(
                color: tokens.textMuted,
                fontWeight: FontWeight.w800,
                fontSize: 11.5,
                letterSpacing: 0.8,
              ),
            ),
          ),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final type in category.rideTypes)
                // AppChip fills any bounded width; keep it to its label.
                IntrinsicWidth(
                  child: AppChip(
                    label: type.label,
                    icon: type == selected ? Icons.check_rounded : null,
                    selected: type == selected,
                    onTap: () => onChanged(type),
                  ),
                ),
            ],
          ),
        ],
      ],
    );
  }
}

/// Free-form interests: type one and add it; tap a chip to remove it.
class _InterestsField extends StatefulWidget {
  final List<String> values;
  final ValueChanged<List<String>> onChanged;

  const _InterestsField({required this.values, required this.onChanged});

  @override
  State<_InterestsField> createState() => _InterestsFieldState();
}

class _InterestsFieldState extends State<_InterestsField> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _add() {
    final value = _controller.text.trim();
    if (value.isEmpty || widget.values.contains(value)) return;
    widget.onChanged([...widget.values, value]);
    _controller.clear();
  }

  void _remove(String value) => widget.onChanged(widget.values.where((r) => r != value).toList());

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.values.isNotEmpty) ...[
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [for (final item in widget.values) _RemovableChip(label: item, onRemove: () => _remove(item))],
          ),
          const SizedBox(height: 12),
        ],
        TextField(
          controller: _controller,
          onSubmitted: (_) => _add(),
          textInputAction: TextInputAction.done,
          textCapitalization: TextCapitalization.sentences,
          decoration: InputDecoration(
            hintText: 'Add an interest, e.g. Hill Climbs',
            suffixIcon: Padding(
              padding: const EdgeInsets.only(right: 4),
              child: IconButton(
                tooltip: 'Add interest',
                onPressed: _add,
                icon: const Icon(Icons.add_circle_rounded),
                color: Theme.of(context).colorScheme.primary,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// A selected interest; tapping it removes it.
class _RemovableChip extends StatelessWidget {
  final String label;
  final VoidCallback onRemove;

  const _RemovableChip({required this.label, required this.onRemove});

  @override
  Widget build(BuildContext context) {
    final tokens = context.appColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    const accent = AppColors.primaryDark;
    final foreground = isDark ? Color.lerp(accent, Colors.white, 0.6)! : accent;
    return Semantics(
      button: true,
      label: 'Remove $label',
      excludeSemantics: true,
      child: Material(
        color: isDark ? accent.withValues(alpha: 0.28) : Color.alphaBlend(accent.withValues(alpha: 0.12), tokens.surface),
        shape: StadiumBorder(side: BorderSide(color: accent.withValues(alpha: isDark ? 0.7 : 0.55), width: 1.4)),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onRemove,
          child: Container(
            height: 40,
            padding: const EdgeInsets.only(left: 14, right: 10),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  label,
                  style: AppTextStyles.labelLg.copyWith(color: foreground, fontSize: 13.5, fontWeight: FontWeight.w800),
                ),
                const SizedBox(width: 6),
                Icon(Icons.close_rounded, size: 16, color: foreground),
              ],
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
