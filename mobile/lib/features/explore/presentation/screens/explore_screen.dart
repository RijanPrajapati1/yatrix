import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/providers/dashboard_category_provider.dart';
import '../../../../app/router/route_names.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_colors_ext.dart';
import '../../../../app/theme/app_text_styles.dart';
import '../../../../core/enums/dashboard_category.dart';
import '../../../../core/enums/place_category.dart';
import '../../../../core/location/location_service.dart';
import '../../../../core/utils/geo.dart';
import '../../../../shared/widgets/app_chip.dart';
import '../../../../shared/widgets/app_error_widget.dart';
import '../../../../shared/widgets/app_network_image.dart';
import '../../../../shared/widgets/brand_app_bar.dart';
import '../../../../shared/widgets/empty_state.dart';
import '../../../../shared/widgets/loading_widget.dart';
import '../../../../shared/widgets/search_field.dart';
import '../../domain/entities/place.dart';
import '../../domain/repositories/place_repository.dart';
import '../providers/explore_providers.dart';
import '../utils/error_message.dart';
import '../widgets/place_card.dart';
import '../widgets/place_map.dart';

const _radiusOptions = <double?>[5, 10, 25, 50, 100, null];

String _radiusLabel(double? km) => km == null ? 'Any distance' : 'Within ${km.round()} km';

/// Explore: hidden gems and local favourites shared by riders, nearest first.
class ExploreScreen extends ConsumerStatefulWidget {
  const ExploreScreen({super.key});

  @override
  ConsumerState<ExploreScreen> createState() => _ExploreScreenState();
}

class _ExploreScreenState extends ConsumerState<ExploreScreen> {
  final _searchController = TextEditingController();
  bool _showMap = false;
  Place? _selectedOnMap;

  @override
  void initState() {
    super.initState();
    _searchController.text = ref.read(exploreFiltersProvider).query;
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _update(ExploreFilters Function(ExploreFilters) change) {
    final notifier = ref.read(exploreFiltersProvider.notifier);
    notifier.state = change(notifier.state);
  }

  Future<void> _toggleSave(Place place) async {
    try {
      await ref.read(exploreActionsControllerProvider).toggleSave(place.id, isCurrentlySaved: place.isSaved);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(place.isSaved ? 'Removed from saved places' : 'Saved "${place.name}" for later')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(errorMessage(e))));
    }
  }

  @override
  Widget build(BuildContext context) {
    final filters = ref.watch(exploreFiltersProvider);
    final placesAsync = ref.watch(explorePlacesProvider);
    final locationAsync = ref.watch(currentLocationProvider);
    final category = ref.watch(selectedDashboardCategoryProvider);
    final location = locationAsync.value;

    final subtitle = location == null
        ? 'Finding your location…'
        : location.isApproximate
            ? 'Near ${location.label}'
            : 'Near you';

    // On the map the selected place's card takes the bottom edge, so the
    // share button steps aside while one is open.
    final showShareButton = !_showMap || _selectedOnMap == null;

    return BrandScaffold(
      title: 'Explore',
      subtitle: subtitle,
      actions: [
        BrandBarButton(
          tooltip: _showMap ? 'List view' : 'Map view',
          icon: _showMap ? Icons.view_list_rounded : Icons.map_outlined,
          onPressed: () => setState(() {
            _showMap = !_showMap;
            _selectedOnMap = null;
          }),
        ),
        BrandBarButton(
          tooltip: 'Saved places',
          icon: Icons.bookmarks_outlined,
          onPressed: () => context.push(RouteNames.savedPlaces),
        ),
      ],
      floatingActionButton: showShareButton
          ? FloatingActionButton.extended(
              onPressed: () => context.push(RouteNames.sharePlace),
              backgroundColor: AppColors.secondaryDark,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
              icon: const Icon(Icons.add_location_alt_outlined),
              label: const Text('Share a place'),
            )
          : null,
      body: Column(
        children: [
          TuckedSearchField(
            controller: _searchController,
            hintText: 'Search places or areas',
            onSubmitted: (value) => _update((f) => f.copyWith(query: value.trim())),
            trailing: filters.query.isEmpty
                ? null
                : IconButton(
                    tooltip: 'Clear search',
                    icon: const Icon(Icons.close_rounded),
                    onPressed: () {
                      _searchController.clear();
                      _update((f) => f.copyWith(query: ''));
                    },
                  ),
          ),
          const SizedBox(height: 10),
          ChipRow(
            children: [
              AppChip(
                icon: category.icon,
                label: 'Good for ${category.activityNoun.toLowerCase()}',
                selected: filters.matchDashboard,
                onTap: () => _update((f) => f.copyWith(matchDashboard: !filters.matchDashboard)),
              ),
              _MenuChip<PlaceSort>(
                icon: Icons.tune_rounded,
                label: _sortLabel(filters.sort),
                value: filters.sort,
                options: {for (final sort in PlaceSort.values) sort: _sortLabel(sort)},
                onChanged: (sort) => _update((f) => f.copyWith(sort: sort)),
              ),
              if (filters.sort == PlaceSort.nearest)
                _MenuChip<double>(
                  icon: Icons.radar_rounded,
                  label: _radiusLabel(filters.radiusKm),
                  // PopupMenuButton cannot report a null selection, so "Any" uses -1.
                  value: filters.radiusKm ?? -1,
                  options: {for (final km in _radiusOptions) km ?? -1: _radiusLabel(km)},
                  onChanged: (km) => _update((f) => km == -1 ? f.copyWith(clearRadius: true) : f.copyWith(radiusKm: km)),
                ),
            ],
          ),
          const SizedBox(height: 6),
          ChipRow(
            children: [
              AppChip(
                label: 'All',
                selected: filters.category == null,
                onTap: () => _update((f) => f.copyWith(clearCategory: true)),
              ),
              for (final c in PlaceCategory.values)
                AppChip(
                  label: c.label,
                  icon: c.icon,
                  selected: filters.category == c,
                  onTap: () => _update((f) => filters.category == c ? f.copyWith(clearCategory: true) : f.copyWith(category: c)),
                ),
            ],
          ),
          const SizedBox(height: 6),
          Expanded(
            child: placesAsync.when(
              loading: () => const LoadingWidget(),
              error: (e, st) => AppErrorWidget(message: errorMessage(e), onRetry: () => ref.invalidate(explorePlacesProvider)),
              data: (places) {
                final locationLine = _LocationLine(
                  location: location,
                  onRefresh: () => ref.invalidate(currentLocationProvider),
                );
                if (places.isEmpty) {
                  return Column(
                    children: [
                      Padding(padding: const EdgeInsets.fromLTRB(20, 4, 20, 0), child: locationLine),
                      Expanded(
                        child: EmptyState(
                          icon: Icons.travel_explore,
                          title: 'No places found',
                          message: filters.isActive || filters.radiusKm != null
                              ? 'Try a bigger radius, another category, or clear your search.'
                              : 'Know a hidden gem? Be the first to share it.',
                          actionLabel: 'Share a place',
                          onAction: () => context.push(RouteNames.sharePlace),
                        ),
                      ),
                    ],
                  );
                }
                if (_showMap) {
                  final center = location ?? LocationService.fallback;
                  final selected = _selectedOnMap;
                  return Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: ClipRRect(
                      borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
                      child: Stack(
                        children: [
                          PlaceMap(
                            places: places,
                            center: center.point,
                            zoom: 10,
                            userLocation: center.point,
                            onPlaceTap: (place) => setState(() => _selectedOnMap = place),
                            onMapTap: (_) => setState(() => _selectedOnMap = null),
                          ),
                          if (selected != null)
                            Positioned(
                              left: 16,
                              right: 16,
                              bottom: 16 + MediaQuery.paddingOf(context).bottom,
                              child: _MapPlaceCard(
                                place: selected,
                                onTap: () => context.push(RouteNames.placeDetailsPath(selected.id)),
                              ),
                            ),
                        ],
                      ),
                    ),
                  );
                }
                return RefreshIndicator(
                  onRefresh: () async {
                    ref.invalidate(currentLocationProvider);
                    ref.invalidate(explorePlacesProvider);
                  },
                  child: ListView.separated(
                    padding: EdgeInsets.fromLTRB(20, 4, 20, 104 + MediaQuery.paddingOf(context).bottom),
                    itemCount: places.length + 1,
                    separatorBuilder: (_, index) => SizedBox(height: index == 0 ? 6 : 14),
                    itemBuilder: (context, index) {
                      if (index == 0) return locationLine;
                      final place = places[index - 1];
                      return PlaceCard(
                        place: place,
                        onTap: () => context.push(RouteNames.placeDetailsPath(place.id)),
                        onToggleSave: () => _toggleSave(place),
                      );
                    },
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  static String _sortLabel(PlaceSort sort) => switch (sort) {
        PlaceSort.nearest => 'Nearest',
        PlaceSort.topRated => 'Top rated',
        PlaceSort.newest => 'Newest',
      };
}

/// Where the distances are measured from, with a way to look again.
class _LocationLine extends StatelessWidget {
  final UserLocation? location;
  final VoidCallback onRefresh;

  const _LocationLine({required this.location, required this.onRefresh});

  @override
  Widget build(BuildContext context) {
    final tokens = context.appColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final approximate = location?.isApproximate ?? true;
    final iconColor = approximate
        ? (isDark ? AppColors.secondary : AppColors.secondaryDark)
        : (isDark ? AppColors.primaryBright : AppColors.accent);
    return Row(
      children: [
        Icon(approximate ? Icons.location_searching_rounded : Icons.my_location_rounded, size: 16, color: iconColor),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            location == null
                ? 'Finding your location…'
                : approximate
                    ? 'Showing places around ${location!.label}. Turn on location for distances from you.'
                    : 'Showing places near you',
            style: AppTextStyles.labelSm.copyWith(color: tokens.textMuted, fontSize: 12.5, fontWeight: FontWeight.w700, height: 1.35),
          ),
        ),
        TextButton(
          onPressed: onRefresh,
          style: TextButton.styleFrom(
            minimumSize: const Size(44, 40),
            padding: const EdgeInsets.symmetric(horizontal: 10),
            foregroundColor: isDark ? AppColors.primaryBright : AppColors.primaryDark,
            textStyle: AppTextStyles.labelSm.copyWith(fontSize: 12.5, fontWeight: FontWeight.w800),
          ),
          child: const Text('Refresh'),
        ),
      ],
    );
  }
}

/// A filter chip that opens a menu of [options]; looks like [AppChip] with a
/// chevron.
class _MenuChip<T> extends StatefulWidget {
  final IconData icon;
  final String label;
  final T value;
  final Map<T, String> options;
  final ValueChanged<T> onChanged;

  const _MenuChip({
    required this.icon,
    required this.label,
    required this.value,
    required this.options,
    required this.onChanged,
  });

  @override
  State<_MenuChip<T>> createState() => _MenuChipState<T>();
}

class _MenuChipState<T> extends State<_MenuChip<T>> {
  final _menuKey = GlobalKey<PopupMenuButtonState<T>>();

  @override
  Widget build(BuildContext context) {
    final tokens = context.appColors;
    return PopupMenuButton<T>(
      key: _menuKey,
      initialValue: widget.value,
      onSelected: widget.onChanged,
      tooltip: '',
      position: PopupMenuPosition.under,
      itemBuilder: (context) => [
        for (final entry in widget.options.entries) PopupMenuItem(value: entry.key, child: Text(entry.value)),
      ],
      child: Semantics(
        button: true,
        label: widget.label,
        hint: 'Opens a menu',
        excludeSemantics: true,
        child: Material(
          color: tokens.surface,
          shape: StadiumBorder(side: BorderSide(color: tokens.border)),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => _menuKey.currentState?.showButtonMenu(),
            child: Container(
              height: 40,
              padding: const EdgeInsets.only(left: 13, right: 10),
              alignment: Alignment.center,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(widget.icon, size: 16, color: tokens.textSecondary),
                  const SizedBox(width: 6),
                  Text(
                    widget.label,
                    style: AppTextStyles.labelLg.copyWith(color: tokens.textPrimary, fontSize: 13.5, fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(width: 2),
                  Icon(Icons.keyboard_arrow_down_rounded, size: 18, color: tokens.textMuted),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The place picked on the map: thumbnail, name, category, distance and
/// rating, opening the details.
class _MapPlaceCard extends StatelessWidget {
  final Place place;
  final VoidCallback onTap;

  const _MapPlaceCard({required this.place, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final tokens = context.appColors;
    final meta = [
      place.category.label,
      if (place.distanceKm != null) formatDistance(place.distanceKm!),
      if (place.averageRating != null) '★ ${place.averageRating!.toStringAsFixed(1)}',
    ].join(' · ');
    return Material(
      color: tokens.surface,
      elevation: 8,
      shadowColor: AppColors.shadow,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Row(
            children: [
              AppNetworkImage(
                url: place.coverImageUrl,
                width: 64,
                height: 64,
                borderRadius: BorderRadius.circular(14),
                fallbackIcon: place.category.icon,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      place.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.titleMd.copyWith(color: tokens.textPrimary, fontSize: 15, fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      meta,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.bodySm.copyWith(color: tokens.textMuted, fontSize: 12.5),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right_rounded, color: tokens.textMuted),
            ],
          ),
        ),
      ),
    );
  }
}
