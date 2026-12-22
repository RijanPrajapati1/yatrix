import 'package:material_ui/material_ui.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/router/route_names.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_colors_ext.dart';
import '../../../../app/theme/app_text_styles.dart';
import '../../../../core/enums/dashboard_category.dart';
import '../../../../core/enums/place_category.dart';
import '../../../../core/location/location_service.dart';
import '../../../../core/location/reverse_geocoder.dart';
import '../../../../core/utils/geo.dart';
import '../../../../core/utils/validators.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/app_chip.dart';
import '../../../../shared/widgets/app_error_widget.dart';
import '../../../../shared/widgets/brand_app_bar.dart';
import '../../../../shared/widgets/loading_widget.dart';
import '../../../../shared/widgets/app_text_field.dart';
import '../../../../shared/widgets/status_pill.dart';
import '../providers/explore_providers.dart';
import '../../domain/entities/place.dart';
import '../utils/error_message.dart';
import '../widgets/place_map.dart';
import '../widgets/place_photo_picker.dart';

/// "Share a place": a rider who knows a spot pins it on the map and tells
/// others what makes it worth the trip.
class SharePlaceScreen extends ConsumerStatefulWidget {
  /// When set, the form edits this place instead of sharing a new one.
  final Place? place;

  const SharePlaceScreen({super.key, this.place});

  @override
  ConsumerState<SharePlaceScreen> createState() => _SharePlaceScreenState();
}

class _SharePlaceScreenState extends ConsumerState<SharePlaceScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _locationController = TextEditingController();
  final _bestTimeController = TextEditingController();
  final _entryFeeController = TextEditingController();
  final _tipsController = TextEditingController();
  final _mapController = MapController();

  PlaceCategory _category = PlaceCategory.viewpoint;
  final Set<DashboardCategory> _activities = {};
  List<String> _photos = [];
  GeoPoint? _pin;

  /// The rider's exact position from the "I'm here" button, if it worked;
  /// shown as the blue dot even when the app-wide location was approximate.
  GeoPoint? _me;
  bool _locating = false;
  bool _isSubmitting = false;

  bool get _isEditing => widget.place != null;

  @override
  void initState() {
    super.initState();
    final place = widget.place;
    if (place == null) return;
    _nameController.text = place.name;
    _descriptionController.text = place.description;
    _locationController.text = place.locationName;
    _bestTimeController.text = place.bestTime ?? '';
    _entryFeeController.text = place.entryFee ?? '';
    _tipsController.text = place.tips ?? '';
    _category = place.category;
    _activities.addAll(place.activities);
    _photos = List.of(place.photos);
    _pin = place.point;
    // The saved area is the rider's own wording; don't overwrite it.
    _areaEditedByUser = true;
  }

  /// Once the rider types their own area, a new pin no longer overwrites it.
  bool _areaEditedByUser = false;
  int _geocodeRequest = 0;

  @override
  void dispose() {
    _nameController.dispose();
    _descriptionController.dispose();
    _locationController.dispose();
    _bestTimeController.dispose();
    _entryFeeController.dispose();
    _tipsController.dispose();
    _mapController.dispose();
    super.dispose();
  }

  void _setPin(GeoPoint point) {
    setState(() => _pin = point);
    _fillArea(point);
  }

  Future<void> _fillArea(GeoPoint point) async {
    if (_areaEditedByUser) return;
    final request = ++_geocodeRequest;
    final name = await ref.read(reverseGeocoderProvider).areaName(point);
    // Ignore stale answers from an earlier pin, or if the rider took over.
    if (!mounted || request != _geocodeRequest || _areaEditedByUser || name == null) return;
    // Keep a valid cursor: assigning bare text leaves the selection invalid,
    // which can make the field feel stuck until it is re-tapped.
    _locationController.value = TextEditingValue(
      text: name,
      selection: TextSelection.collapsed(offset: name.length),
    );
  }

  Future<void> _useMyLocation() async {
    setState(() => _locating = true);
    final location = await ref.read(locationServiceProvider).current();
    if (!mounted) return;
    setState(() {
      _locating = false;
      _pin = location.point;
      if (!location.isApproximate) _me = location.point;
    });
    try {
      _mapController.move(toLatLng(location.point), 15);
    } catch (_) {
      // The map is not on screen yet; it will open at the pin.
    }
    if (!location.isApproximate) _fillArea(location.point);
    if (location.isApproximate) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not get your exact location — tap the map to place the pin.')),
      );
    }
  }

  Future<void> _submit() async {
    final valid = _formKey.currentState!.validate();
    if (_pin == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Tap the map (or use your location) to pin the place')),
      );
      return;
    }
    if (!valid) return;

    setState(() => _isSubmitting = true);
    try {
      if (_isEditing) {
        await ref.read(exploreActionsControllerProvider).updatePlace(
              widget.place!.id,
              name: _nameController.text,
              description: _descriptionController.text,
              category: _category,
              latitude: _pin!.latitude,
              longitude: _pin!.longitude,
              locationName: _locationController.text,
              photos: _photos,
              activities: _activities.toList(),
              bestTime: _bestTimeController.text,
              tips: _tipsController.text,
              entryFee: _entryFeeController.text,
            );
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Place updated.')));
        context.pop();
        return;
      }
      final place = await ref.read(exploreActionsControllerProvider).sharePlace(
            name: _nameController.text,
            description: _descriptionController.text,
            category: _category,
            latitude: _pin!.latitude,
            longitude: _pin!.longitude,
            locationName: _locationController.text,
            photos: _photos,
            activities: _activities.toList(),
            bestTime: _bestTimeController.text,
            tips: _tipsController.text,
            entryFee: _entryFeeController.text,
          );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('"${place.name}" is now on Explore. Thanks for sharing!')));
      context.pushReplacement(RouteNames.placeDetailsPath(place.id));
    } catch (e) {
      if (!mounted) return;
      setState(() => _isSubmitting = false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(errorMessage(e))));
    }
  }

  @override
  Widget build(BuildContext context) {
    final location = ref.watch(currentLocationProvider).value ?? LocationService.fallback;
    // The map opens before the location resolves (centered on the fallback),
    // so move to the rider once their real position arrives, unless they
    // have already started pinning somewhere.
    ref.listen(currentLocationProvider, (previous, next) {
      final resolved = next.value;
      if (resolved == null || resolved.isApproximate || _pin != null) return;
      try {
        _mapController.move(toLatLng(resolved.point), 14);
      } catch (_) {
        // The map is not on screen yet; it will open at the location.
      }
    });
    return BrandScaffold(
      title: _isEditing ? 'Edit place' : 'Share a place',
      leading: BrandLeading.close,
      bottomNavigationBar: _ActionBar(
        child: AppButton(
          label: _isEditing ? 'Save changes' : 'Share place',
          icon: _isEditing ? Icons.check_rounded : Icons.send_outlined,
          isLoading: _isSubmitting,
          onPressed: _submit,
        ),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 28),
          children: [
            _IntroCard(editing: _isEditing),
            const SizedBox(height: 20),
            const _FieldLabel('Location'),
            ClipRRect(
              borderRadius: BorderRadius.circular(22),
              child: SizedBox(
                height: 200,
                child: Stack(
                  children: [
                    PlaceMap(
                      controller: _mapController,
                      center: _pin ?? location.point,
                      zoom: 12,
                      userLocation: _me ?? (location.isApproximate ? null : location.point),
                      pickedPoint: _pin,
                      onMapTap: _setPin,
                    ),
                    Positioned(
                      left: 10,
                      right: 60,
                      bottom: 10,
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: IgnorePointer(
                          child: GlassPill(
                            icon: _pin == null ? Icons.touch_app_outlined : Icons.location_on_rounded,
                            textColor: _pin == null ? AppColors.secondaryDark : AppColors.primaryDark,
                            label: _pin == null
                                ? 'Tap the map to drop a pin'
                                : 'Pinned at ${_pin!.latitude.toStringAsFixed(5)}, ${_pin!.longitude.toStringAsFixed(5)}',
                          ),
                        ),
                      ),
                    ),
                    Positioned(
                      right: 10,
                      top: 10,
                      child: _LocateButton(locating: _locating, onPressed: _locating ? null : _useMyLocation),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 18),
            const _FieldLabel('Photos (optional)'),
            PlacePhotoPicker(photos: _photos, onChanged: (photos) => setState(() => _photos = photos)),
            const SizedBox(height: 24),
            const _Caption('The place'),
            AppTextField(
              label: 'Name',
              hint: 'e.g. Taudaha Lake',
              controller: _nameController,
              validator: (v) => Validators.required(v, field: 'Name'),
            ),
            const SizedBox(height: 16),
            const _FieldLabel('Category'),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final c in PlaceCategory.values)
                  AppChip(
                    label: c.label,
                    icon: c.icon,
                    selected: _category == c,
                    onTap: () => setState(() => _category = c),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            AppTextField(
              label: 'Area',
              hint: 'e.g. Near Kirtipur, Kathmandu',
              controller: _locationController,
              onChanged: (value) {
                _areaEditedByUser = value.trim().isNotEmpty;
                _geocodeRequest++; // drop any lookup still in flight
              },
              prefixIcon: const Icon(Icons.location_on_outlined),
              validator: (v) => Validators.required(v, field: 'Area'),
            ),
            const SizedBox(height: 16),
            AppTextField(
              label: 'What makes it special?',
              hint: 'The view, the story, how to get there…',
              controller: _descriptionController,
              maxLines: 4,
              validator: (v) => Validators.required(v, field: 'Description'),
            ),
            const SizedBox(height: 24),
            const _Caption('Tips for visitors'),
            // Stacked, not side by side: real answers ("October to
            // December, sunrise") do not fit in half the width.
            AppTextField(
              label: 'Best time to go',
              hint: 'e.g. Sunrise, October to December',
              controller: _bestTimeController,
              prefixIcon: const Icon(Icons.wb_sunny_outlined),
            ),
            const SizedBox(height: 16),
            AppTextField(
              label: 'Entry fee',
              hint: 'e.g. Free, or Rs 100',
              controller: _entryFeeController,
              prefixIcon: const Icon(Icons.confirmation_number_outlined),
            ),
            const SizedBox(height: 16),
            AppTextField(
              label: 'Local tips',
              hint: 'Road condition, parking, food nearby…',
              controller: _tipsController,
              maxLines: 3,
            ),
            const SizedBox(height: 16),
            const _FieldLabel('Good for'),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final activity in DashboardCategory.values)
                  AppChip(
                    label: activity.label,
                    icon: _activities.contains(activity) ? Icons.check_rounded : activity.icon,
                    selected: _activities.contains(activity),
                    onTap: () => setState(() {
                      _activities.contains(activity) ? _activities.remove(activity) : _activities.add(activity);
                    }),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// The tucked card at the top: what this form is for.
class _IntroCard extends StatelessWidget {
  final bool editing;

  const _IntroCard({required this.editing});

  @override
  Widget build(BuildContext context) {
    final tokens = context.appColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Card(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 14, 16, 14),
        child: Row(
          children: [
            Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(
                color: isDark ? AppColors.violet.withValues(alpha: 0.28) : AppColors.violetLight,
                borderRadius: BorderRadius.circular(15),
              ),
              child: Icon(
                editing ? Icons.edit_location_alt_outlined : Icons.add_location_alt_outlined,
                color: isDark ? const Color(0xFFC3B4F5) : AppColors.violet,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    editing ? 'Keep it accurate' : 'Know a hidden gem?',
                    style: AppTextStyles.titleMd.copyWith(color: tokens.textPrimary, fontSize: 15, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    editing
                        ? 'Your changes show for everyone on Explore.'
                        : 'Pin it so other riders can find it.',
                    style: AppTextStyles.bodyMd.copyWith(color: tokens.textMuted, fontSize: 13),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FieldLabel extends StatelessWidget {
  final String text;

  const _FieldLabel(this.text);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(text, style: Theme.of(context).textTheme.labelLarge),
    );
  }
}

/// Small uppercase heading over a group of fields.
class _Caption extends StatelessWidget {
  final String text;

  const _Caption(this.text);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Semantics(
        header: true,
        child: Text(
          text.toUpperCase(),
          style: AppTextStyles.caption.copyWith(
            color: context.appColors.textMuted,
            fontSize: 12,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.9,
          ),
        ),
      ),
    );
  }
}

/// "I'm here": drops the pin at the rider's position.
class _LocateButton extends StatelessWidget {
  final bool locating;
  final VoidCallback? onPressed;

  const _LocateButton({required this.locating, required this.onPressed});

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: "I'm here: use my location",
      child: Material(
        color: Colors.white,
        shape: const CircleBorder(),
        elevation: 4,
        shadowColor: Colors.black38,
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onPressed,
          child: SizedBox.square(
            dimension: 44,
            child: Center(
              child: locating
                  ? const SizedBox.square(
                      dimension: 18,
                      child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.primary),
                    )
                  : const Icon(Icons.my_location_rounded, size: 21, color: AppColors.primary),
            ),
          ),
        ),
      ),
    );
  }
}

/// The submit button pinned above the keyboard / home indicator.
class _ActionBar extends StatelessWidget {
  final Widget child;

  const _ActionBar({required this.child});

  @override
  Widget build(BuildContext context) {
    final tokens = context.appColors;
    return Container(
      decoration: BoxDecoration(
        color: tokens.surface,
        border: Border(top: BorderSide(color: tokens.divider)),
        boxShadow: const [BoxShadow(color: AppColors.shadow, blurRadius: 16, offset: Offset(0, -4))],
      ),
      padding: EdgeInsets.fromLTRB(20, 12, 20, 12 + MediaQuery.paddingOf(context).bottom),
      child: child,
    );
  }
}

/// Loads a place and opens it in the form for the rider who shared it.
class EditPlaceScreen extends ConsumerWidget {
  final String placeId;

  const EditPlaceScreen({super.key, required this.placeId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final placeAsync = ref.watch(placeDetailsProvider(placeId));
    return placeAsync.when(
      loading: () => const BrandScaffold(title: 'Edit place', leading: BrandLeading.close, tuck: false, body: LoadingWidget()),
      error: (e, st) => BrandScaffold(
        title: 'Edit place',
        leading: BrandLeading.close,
        tuck: false,
        body: AppErrorWidget(message: errorMessage(e), onRetry: () => ref.invalidate(placeDetailsProvider(placeId))),
      ),
      data: (place) => SharePlaceScreen(place: place),
    );
  }
}
