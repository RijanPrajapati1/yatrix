import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/router/route_names.dart';
import '../../../../shared/widgets/async_list_view.dart';
import '../../../../shared/widgets/empty_state.dart';
import '../../../../shared/widgets/ride_card.dart';
import '../../domain/entities/ride.dart';
import '../providers/ride_providers.dart';

class MyRidesScreen extends StatelessWidget {
  const MyRidesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 4,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('My Rides'),
          bottom: const TabBar(
            isScrollable: true,
            tabs: [
              Tab(text: 'Upcoming'),
              Tab(text: 'Past'),
              Tab(text: 'Organized'),
              Tab(text: 'Joined'),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            _RideListTab(provider: myUpcomingRidesProvider, emptyMessage: 'You have no upcoming rides yet.'),
            _RideListTab(provider: pastRidesProvider, emptyMessage: 'Rides you complete will show up here.'),
            _RideListTab(provider: organizedRidesProvider, emptyMessage: 'Rides you organize will show up here.'),
            _RideListTab(provider: joinedRidesProvider, emptyMessage: 'Rides you join will show up here.'),
          ],
        ),
      ),
    );
  }
}

class _RideListTab extends ConsumerWidget {
  final FutureProvider<List<Ride>> provider;
  final String emptyMessage;

  const _RideListTab({required this.provider, required this.emptyMessage});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return AsyncListView<Ride>(
      value: ref.watch(provider),
      skeletonItem: (i) => Ride.skeleton(id: 'skeleton-$i'),
      itemBuilder: (context, ride) => RideCard(ride: ride, onTap: () => context.push(RouteNames.rideDetailsPath(ride.id))),
      empty: EmptyState(icon: Icons.route_outlined, title: 'Nothing here yet', message: emptyMessage),
      onRetry: () => ref.invalidate(provider),
      onRefresh: () async {
        ref.invalidate(provider);
        await ref.read(provider.future);
      },
    );
  }
}
