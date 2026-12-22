import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/router/route_names.dart';
import '../../../../app/theme/app_colors_ext.dart';
import '../../../../app/theme/app_text_styles.dart';
import '../../../../core/enums/place_category.dart';
import '../../../../shared/widgets/app_error_widget.dart';
import '../../../../shared/widgets/app_network_image.dart';
import '../../../../shared/widgets/brand_app_bar.dart';
import '../../../../shared/widgets/empty_state.dart';
import '../../../../shared/widgets/loading_widget.dart';
import '../../domain/entities/place.dart';
import '../providers/explore_providers.dart';
import '../utils/error_message.dart';

/// The rider's "want to go" list, as a two-column grid of photo cards.
class SavedPlacesScreen extends ConsumerWidget {
  const SavedPlacesScreen({super.key});

  Future<void> _unsave(BuildContext context, WidgetRef ref, Place place) async {
    try {
      await ref.read(exploreActionsControllerProvider).toggleSave(place.id, isCurrentlySaved: true);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Removed from saved places')));
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(errorMessage(e))));
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final savedAsync = ref.watch(savedPlacesProvider);
    final count = savedAsync.valueOrNull?.length;
    // The card's text block grows with the rider's text size.
    final textGrowth = MediaQuery.textScalerOf(context).scale(10) / 10;

    return BrandScaffold(
      title: 'Saved places',
      subtitle: count == null || count == 0
          ? 'Your "want to go" list'
          : '$count ${count == 1 ? 'place' : 'places'} on your "want to go" list',
      body: savedAsync.when(
        loading: () => const LoadingWidget(),
        error: (e, _) => AppErrorWidget(message: errorMessage(e), onRetry: () => ref.invalidate(savedPlacesProvider)),
        data: (places) => RefreshIndicator(
          onRefresh: () async => ref.invalidate(savedPlacesProvider),
          child: places.isEmpty
              ? LayoutBuilder(
                  builder: (context, constraints) => ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    children: [
                      SizedBox(
                        height: constraints.maxHeight,
                        child: EmptyState(
                          icon: Icons.bookmarks_outlined,
                          title: 'Nothing saved yet',
                          message: 'Tap the bookmark on any place to keep it on your "want to go" list.',
                          actionLabel: 'Explore places',
                          onAction: () => context.pop(),
                        ),
                      ),
                    ],
                  ),
                )
              : GridView.builder(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: EdgeInsets.fromLTRB(20, 0, 20, 32 + MediaQuery.paddingOf(context).bottom),
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    mainAxisSpacing: 12,
                    crossAxisSpacing: 12,
                    mainAxisExtent: 140 + 80 * textGrowth,
                  ),
                  itemCount: places.length,
                  itemBuilder: (context, index) {
                    final place = places[index];
                    return _SavedPlaceCard(
                      place: place,
                      onTap: () => context.push(RouteNames.placeDetailsPath(place.id)),
                      onRemove: () => _unsave(context, ref, place),
                    );
                  },
                ),
        ),
      ),
    );
  }
}

class _SavedPlaceCard extends StatelessWidget {
  final Place place;
  final VoidCallback onTap;
  final VoidCallback onRemove;

  const _SavedPlaceCard({required this.place, required this.onTap, required this.onRemove});

  @override
  Widget build(BuildContext context) {
    final tokens = context.appColors;
    final meta = [
      place.category.label,
      if (place.averageRating != null) '★ ${place.averageRating!.toStringAsFixed(1)}',
    ].join(' · ');
    return Card(
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          InkWell(
            onTap: onTap,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                AppNetworkImage(url: place.coverImageUrl, height: 140, width: double.infinity, fallbackIcon: place.category.icon),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          place.name,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: AppTextStyles.labelLg.copyWith(color: tokens.textPrimary, fontWeight: FontWeight.w800, height: 1.3),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          meta,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTextStyles.bodySm.copyWith(color: tokens.textMuted),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          Positioned(
            top: 8,
            right: 8,
            child: GlassIconButton(
              size: 40,
              icon: Icons.bookmark_rounded,
              tooltip: 'Remove ${place.name} from saved',
              iconColor: Colors.white,
              onPressed: onRemove,
            ),
          ),
        ],
      ),
    );
  }
}
