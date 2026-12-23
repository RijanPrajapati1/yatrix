import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/providers/dashboard_category_provider.dart';
import '../../../../app/router/route_names.dart';
import '../../../../core/enums/dashboard_category.dart';
import '../../../../shared/widgets/app_bottom_navigation.dart';
import '../../../../shared/widgets/brand_app_bar.dart';
import '../../../../shared/widgets/search_field.dart';
import '../../../../shared/widgets/empty_state.dart';
import '../../../../shared/widgets/ride_card.dart';
import '../providers/ride_providers.dart';
import '../widgets/ride_filter_bar.dart';
import '../../../../shared/widgets/async_list_view.dart';
import '../../domain/entities/ride.dart';

class RidesScreen extends ConsumerWidget {
  const RidesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final category = ref.watch(selectedDashboardCategoryProvider);
    final filters = ref.watch(rideFiltersProvider);
    final ridesAsync = ref.watch(filteredRidesProvider);
    final filtersController = ref.read(rideFiltersProvider.notifier);

    // A type filter from a previous category no longer applies once the
    // dashboard switches — drop it so the list isn't silently empty.
    ref.listen(selectedDashboardCategoryProvider, (previous, next) {
      if (previous != null && previous != next) filtersController.setType(null);
    });

    final count = ridesAsync.valueOrNull?.length;
    final noun = category.activityNoun.toLowerCase();

    return BrandScaffold(
      root: true,
      title: category.activityNoun,
      subtitle: count == null ? 'Finding $noun near you' : '$count ${count == 1 ? category.activitySingular.toLowerCase() : noun} coming up',
      actions: [
        BrandBarButton(
          icon: Icons.event_note_rounded,
          tooltip: 'My ${category.activityNoun}',
          onPressed: () => context.push(RouteNames.myRides),
        ),
        BrandBarButton(
          icon: Icons.add_rounded,
          primary: true,
          tooltip: 'Create ${category.activitySingular.toLowerCase()}',
          onPressed: () => context.push(RouteNames.createRide),
        ),
      ],
      body: Column(
        children: [
          TuckedSearchField(
            hintText: 'Search $noun or locations',
            onChanged: filtersController.setQuery,
          ),
          const SizedBox(height: 12),
          RideFilterBar(
            category: category,
            filters: filters,
            onTypeChanged: filtersController.setType,
            onDifficultyChanged: filtersController.setDifficulty,
          ),
          Expanded(
            child: AsyncListView<Ride>(
              value: ridesAsync,
              skeletonItem: (i) => Ride.skeleton(id: 'skeleton-$i'),
              padding: EdgeInsets.fromLTRB(20, 10, 20, bottomBarInset(context)),
              separatorBuilder: (_, _) => const SizedBox(height: 16),
              itemBuilder: (context, ride) => RideCard(
                ride: ride,
                onTap: () => context.push(RouteNames.rideDetailsPath(ride.id)),
              ),
              empty: EmptyState(
                icon: Icons.search_off_rounded,
                title: 'No $noun found',
                message: 'Try adjusting your search or filters.',
                actionLabel: filters.isActive ? 'Clear filters' : null,
                onAction: filters.isActive ? filtersController.clear : null,
              ),
              onRetry: () {
                ref.invalidate(upcomingRidesProvider);
                ref.invalidate(filteredRidesProvider);
              },
              onRefresh: () async {
                ref.invalidate(upcomingRidesProvider);
                await ref.read(filteredRidesProvider.future);
              },
            ),
          ),
        ],
      ),
    );
  }
}
