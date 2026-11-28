import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/router/route_names.dart';
import '../../../../shared/widgets/empty_state.dart';
import '../providers/explore_providers.dart';
import '../utils/error_message.dart';
import '../widgets/place_card.dart';
import '../../../../shared/widgets/async_list_view.dart';
import '../../domain/entities/place.dart';

/// The rider's "want to go" list.
class SavedPlacesScreen extends ConsumerWidget {
  const SavedPlacesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final savedAsync = ref.watch(savedPlacesProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Saved places')),
      body: AsyncListView<Place>(
        value: savedAsync,
        skeletonItem: (i) => Place.skeleton(id: 'skeleton-$i'),
        itemBuilder: (context, place) => PlaceCard(
          place: place,
          onTap: () => context.push(RouteNames.placeDetailsPath(place.id)),
          onToggleSave: () async {
            try {
              await ref.read(exploreActionsControllerProvider).toggleSave(place.id, isCurrentlySaved: true);
            } catch (e) {
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(errorMessage(e))));
              }
            }
          },
        ),
        empty: EmptyState(
          icon: Icons.bookmarks_outlined,
          title: 'Nothing saved yet',
          message: 'Tap the bookmark on any place to keep it on your "want to go" list.',
          actionLabel: 'Explore places',
          onAction: () => context.pop(),
        ),
        errorText: errorMessage,
        onRetry: () => ref.invalidate(savedPlacesProvider),
        onRefresh: () async => ref.invalidate(savedPlacesProvider),
      ),
    );
  }
}
