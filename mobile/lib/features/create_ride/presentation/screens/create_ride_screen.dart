import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/providers/dashboard_category_provider.dart';
import '../../../../app/router/route_names.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_colors_ext.dart';
import '../../../../app/theme/app_text_styles.dart';
import '../../../../core/enums/dashboard_category.dart';
import '../../../../core/enums/ride_enums.dart';
import '../../../../core/errors/app_exception.dart';
import '../../../../core/utils/validators.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/app_chip.dart';
import '../../../../shared/widgets/app_date_picker_field.dart';
import '../../../../shared/widgets/app_text_field.dart';
import '../../../../shared/widgets/app_time_picker_field.dart';
import '../../../../shared/widgets/app_error_widget.dart';
import '../../../../shared/widgets/brand_app_bar.dart';
import '../../../../shared/widgets/loading_widget.dart';
import '../../../rides/domain/entities/ride.dart';
import '../../../rides/presentation/providers/ride_providers.dart';
import '../providers/create_ride_providers.dart';
import '../widgets/cover_image_picker.dart';
import '../widgets/requirements_field.dart';

class CreateRideScreen extends ConsumerStatefulWidget {
  /// When set, the form edits this ride instead of creating a new one.
  final Ride? ride;

  const CreateRideScreen({super.key, this.ride});

  @override
  ConsumerState<CreateRideScreen> createState() => _CreateRideScreenState();
}

class _CreateRideScreenState extends ConsumerState<CreateRideScreen> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _locationController = TextEditingController();
  final _distanceController = TextEditingController();
  final _durationController = TextEditingController();
  final _maxParticipantsController = TextEditingController(text: '20');

  DateTime? _date;
  TimeOfDay? _time;
  late DashboardCategory _category;
  late RideType _rideType;
  RideDifficulty _difficulty = RideDifficulty.easy;
  List<String> _requirements = ['Helmet'];
  String? _imageUrl;
  bool _isSubmitting = false;

  bool get _isEditing => widget.ride != null;

  /// The server accepts 2 to 1000 riders.
  static const _minParticipants = 2;
  static const _maxParticipants = 1000;

  static String _number(num value) => value == value.truncate() ? value.toInt().toString() : value.toString();

  @override
  void initState() {
    super.initState();
    final ride = widget.ride;
    if (ride == null) {
      _category = ref.read(selectedDashboardCategoryProvider);
      _rideType = _category.rideTypes.first;
      return;
    }
    _category = DashboardCategory.values.firstWhere(
      (c) => c.rideTypes.contains(ride.rideType),
      orElse: () => ref.read(selectedDashboardCategoryProvider),
    );
    _rideType = ride.rideType;
    _difficulty = ride.difficulty;
    _titleController.text = ride.title;
    _descriptionController.text = ride.description;
    _locationController.text = ride.meetingPoint;
    _distanceController.text = _number(ride.distanceKm);
    _durationController.text = ride.durationMinutes.toString();
    _maxParticipantsController.text = ride.maxParticipants.toString();
    _date = DateTime(ride.date.year, ride.date.month, ride.date.day);
    _time = TimeOfDay.fromDateTime(ride.date);
    _requirements = List.of(ride.requirements);
    _imageUrl = ride.imageUrl.isEmpty ? null : ride.imageUrl;
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    _locationController.dispose();
    _distanceController.dispose();
    _durationController.dispose();
    _maxParticipantsController.dispose();
    super.dispose();
  }

  /// The participant stepper: nudges the typed number, kept in range.
  void _stepMaxParticipants(int delta) {
    final current = int.tryParse(_maxParticipantsController.text.trim()) ?? 20;
    final next = (current + delta).clamp(_minParticipants, _maxParticipants);
    _maxParticipantsController.text = '$next';
  }

  Future<void> _submit() async {
    final isValid = _formKey.currentState!.validate();
    if (_date == null || _time == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select a date and start time')),
      );
      return;
    }
    if (!isValid) return;

    setState(() => _isSubmitting = true);
    final date = DateTime(_date!.year, _date!.month, _date!.day, _time!.hour, _time!.minute);
    final Ride ride;
    try {
      final controller = ref.read(createRideControllerProvider);
      final title = _titleController.text.trim();
      final description = _descriptionController.text.trim();
      final meetingPoint = _locationController.text.trim();
      final distanceKm = double.parse(_distanceController.text.trim());
      final durationMinutes = int.parse(_durationController.text.trim());
      final maxParticipants = int.parse(_maxParticipantsController.text.trim());
      ride = _isEditing
          ? await controller.update(
              widget.ride!.id,
              title: title,
              description: description,
              date: date,
              meetingPoint: meetingPoint,
              rideType: _rideType,
              difficulty: _difficulty,
              distanceKm: distanceKm,
              durationMinutes: durationMinutes,
              maxParticipants: maxParticipants,
              requirements: _requirements,
              imageUrl: _imageUrl,
            )
          : await controller.submit(
              title: title,
              description: description,
              date: date,
              meetingPoint: meetingPoint,
              rideType: _rideType,
              difficulty: _difficulty,
              distanceKm: distanceKm,
              durationMinutes: durationMinutes,
              maxParticipants: maxParticipants,
              requirements: _requirements,
              imageUrl: _imageUrl,
            );
    } catch (error) {
      if (!mounted) return;
      setState(() => _isSubmitting = false);
      final message = error is AppException
          ? error.message
          : error is FormatException
              ? 'Please enter whole numbers for duration and participants.'
              : 'Something went wrong. Please try again.';
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
      return;
    }

    if (!mounted) return;
    setState(() => _isSubmitting = false);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('"${ride.title}" was ${_isEditing ? 'updated' : 'created'}!')),
    );
    if (_isEditing) {
      context.pop();
    } else {
      context.pushReplacement(RouteNames.rideDetailsPath(ride.id));
    }
  }

  @override
  Widget build(BuildContext context) {
    final one = _category.activitySingular;
    return BrandScaffold(
      title: '${_isEditing ? 'Edit' : 'Create'} $one',
      leading: BrandLeading.close,
      // The submit button stays in reach at the bottom of the long form.
      bottomNavigationBar: _SubmitBar(
        child: AppButton(
          label: _isEditing ? 'Save changes' : 'Create $one',
          onPressed: _submit,
          isLoading: _isSubmitting,
        ),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 28),
          children: [
            CoverImagePicker(imageUrl: _imageUrl, onChanged: (url) => setState(() => _imageUrl = url)),
            const SizedBox(height: 24),
            _Caption('$one details'),
            const SizedBox(height: 12),
            AppTextField(
              label: '$one title',
              hint: 'e.g. Kathmandu Sunrise Ride',
              controller: _titleController,
              validator: (v) => Validators.required(v, field: 'Title'),
            ),
            const SizedBox(height: 16),
            AppTextField(
              label: 'Description',
              hint: 'Tell riders what to expect',
              controller: _descriptionController,
              maxLines: 4,
              validator: (v) => Validators.required(v, field: 'Description'),
            ),
            const SizedBox(height: 16),
            AppTextField(
              label: 'Meeting location',
              hint: 'e.g. Ratna Park, Kathmandu',
              controller: _locationController,
              validator: (v) => Validators.required(v, field: 'Meeting location'),
              prefixIcon: const Icon(Icons.location_on_outlined, color: AppColors.mapPin),
            ),
            const SizedBox(height: 28),
            const _Caption('Schedule'),
            const SizedBox(height: 12),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: AppDatePickerField(
                    label: 'Date',
                    value: _date,
                    onChanged: (d) => setState(() => _date = d),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: AppTimePickerField(
                    label: 'Start time',
                    value: _time,
                    onChanged: (t) => setState(() => _time = t),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 28),
            const _Caption('Details'),
            const SizedBox(height: 12),
            const _FieldLabel('Type'),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                // IntrinsicWidth: AppChip fills the width it is offered, and a
                // Wrap offers the whole row.
                for (final type in _category.rideTypes)
                  IntrinsicWidth(
                    child: AppChip(
                      label: type.label,
                      selected: type == _rideType,
                      onTap: () => setState(() => _rideType = type),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            const _FieldLabel('Difficulty'),
            const SizedBox(height: 8),
            Row(
              children: [
                for (final difficulty in RideDifficulty.values) ...[
                  if (difficulty != RideDifficulty.values.first) const SizedBox(width: 8),
                  Expanded(
                    child: _DifficultyOption(
                      difficulty: difficulty,
                      selected: difficulty == _difficulty,
                      onTap: () => setState(() => _difficulty = difficulty),
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 16),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: AppTextField(
                    label: 'Distance (km)',
                    hint: '20',
                    controller: _distanceController,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    validator: (v) => Validators.number(v, field: 'Distance'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: AppTextField(
                    label: 'Duration (min)',
                    hint: '90',
                    controller: _durationController,
                    keyboardType: TextInputType.number,
                    validator: (v) => Validators.number(v, field: 'Duration'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            AppTextField(
              label: 'Maximum participants',
              controller: _maxParticipantsController,
              keyboardType: TextInputType.number,
              validator: (v) => Validators.number(v, field: 'Maximum participants'),
              prefixIcon: const Icon(Icons.groups_outlined),
              suffixIcon: Padding(
                padding: const EdgeInsets.only(right: 8),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _StepButton(icon: Icons.remove_rounded, tooltip: 'Fewer', onPressed: () => _stepMaxParticipants(-1)),
                    const SizedBox(width: 8),
                    _StepButton(
                      icon: Icons.add_rounded,
                      tooltip: 'More',
                      filled: true,
                      onPressed: () => _stepMaxParticipants(1),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            RequirementsField(
              label: 'Requirements',
              hint: 'e.g. Helmet, front & rear lights',
              values: _requirements,
              onChanged: (r) => setState(() => _requirements = r),
            ),
          ],
        ),
      ),
    );
  }
}

/// Uppercase section caption between groups of fields.
class _Caption extends StatelessWidget {
  final String text;

  const _Caption(this.text);

  @override
  Widget build(BuildContext context) {
    return Semantics(
      header: true,
      child: Text(
        text.toUpperCase(),
        style: AppTextStyles.labelSm.copyWith(
          color: context.appColors.textMuted,
          fontSize: 11.5,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.8,
        ),
      ),
    );
  }
}

/// A label above a non-text input, matching the text fields' labels.
class _FieldLabel extends StatelessWidget {
  final String text;

  const _FieldLabel(this.text);

  @override
  Widget build(BuildContext context) => Text(text, style: Theme.of(context).textTheme.labelLarge);
}

/// One of the three difficulty choices: a 52 px tile with the color dot,
/// outlined in teal when picked.
class _DifficultyOption extends StatelessWidget {
  final RideDifficulty difficulty;
  final bool selected;
  final VoidCallback onTap;

  const _DifficultyOption({required this.difficulty, required this.selected, required this.onTap});

  /// The bright difficulty hues, for the dot only (decoration, not text).
  Color get _dot => switch (difficulty) {
        RideDifficulty.easy => AppColors.success,
        RideDifficulty.moderate => AppColors.warning,
        RideDifficulty.hard => AppColors.error,
      };

  @override
  Widget build(BuildContext context) {
    final tokens = context.appColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final borderColor = selected ? AppColors.accent : (isDark ? AppColors.inputBorderDark : AppColors.inputBorder);
    return Semantics(
      button: true,
      selected: selected,
      label: difficulty.label,
      excludeSemantics: true,
      child: Material(
        color: selected ? tokens.primaryLight : tokens.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: borderColor, width: selected ? 2 : 1),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: SizedBox(
            height: 52,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(width: 9, height: 9, decoration: BoxDecoration(color: _dot, shape: BoxShape.circle)),
                const SizedBox(width: 7),
                Flexible(
                  child: Text(
                    difficulty.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.labelLg.copyWith(
                      color: tokens.textPrimary,
                      fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                    ),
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

/// 40 px square stepper button inside the participants field.
class _StepButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;
  final bool filled;

  const _StepButton({required this.icon, required this.tooltip, required this.onPressed, this.filled = false});

  @override
  Widget build(BuildContext context) {
    final tokens = context.appColors;
    return IconButton(
      onPressed: onPressed,
      tooltip: tooltip,
      style: IconButton.styleFrom(
        backgroundColor: filled ? AppColors.primary : tokens.surfaceAlt,
        foregroundColor: filled ? Colors.white : tokens.textPrimary,
        minimumSize: const Size(40, 40),
        fixedSize: const Size(40, 40),
        padding: EdgeInsets.zero,
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: filled ? BorderSide.none : BorderSide(color: tokens.border),
        ),
      ),
      icon: Icon(icon, size: 20),
    );
  }
}

/// The form's bottom bar with the submit button.
class _SubmitBar extends StatelessWidget {
  final Widget child;

  const _SubmitBar({required this.child});

  @override
  Widget build(BuildContext context) {
    final tokens = context.appColors;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: tokens.surface,
        border: Border(top: BorderSide(color: tokens.border.withValues(alpha: 0.7))),
        boxShadow: const [BoxShadow(color: AppColors.shadow, blurRadius: 24, offset: Offset(0, -6))],
      ),
      child: SafeArea(
        top: false,
        child: Padding(padding: const EdgeInsets.fromLTRB(20, 12, 20, 12), child: child),
      ),
    );
  }
}

/// Loads a ride and opens it in the form for its organizer to edit.
class EditRideScreen extends ConsumerWidget {
  final String rideId;

  const EditRideScreen({super.key, required this.rideId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final rideAsync = ref.watch(rideDetailsProvider(rideId));
    final title = 'Edit ${ref.watch(selectedDashboardCategoryProvider).activitySingular}';
    return rideAsync.when(
      loading: () => BrandScaffold(title: title, leading: BrandLeading.close, tuck: false, body: const LoadingWidget()),
      error: (e, st) => BrandScaffold(
        title: title,
        leading: BrandLeading.close,
        tuck: false,
        body: AppErrorWidget(message: e.toString(), onRetry: () => ref.invalidate(rideDetailsProvider(rideId))),
      ),
      data: (ride) => CreateRideScreen(ride: ride),
    );
  }
}
