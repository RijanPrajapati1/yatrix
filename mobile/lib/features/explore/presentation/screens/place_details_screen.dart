import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../app/router/route_names.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_colors_ext.dart';
import '../../../../app/theme/app_text_styles.dart';
import '../../../../core/enums/dashboard_category.dart';
import '../../../../core/enums/place_category.dart';
import '../../../../core/extensions/date_time_extensions.dart';
import '../../../../core/location/location_service.dart';
import '../../../../core/utils/geo.dart';
import '../../../../shared/widgets/app_avatar.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/app_error_widget.dart';
import '../../../../shared/widgets/app_network_image.dart';
import '../../../../shared/widgets/brand_app_bar.dart';
import '../../../../shared/widgets/loading_widget.dart';
import '../../../../shared/widgets/status_pill.dart';
import '../../domain/entities/place.dart';
import '../providers/explore_providers.dart';
import '../utils/error_message.dart';
import '../widgets/place_map.dart';
import '../widgets/rating_stars.dart';
import '../widgets/review_tile.dart';
import '../widgets/write_review_sheet.dart';

class PlaceDetailsScreen extends ConsumerWidget {
  final String placeId;

  const PlaceDetailsScreen({super.key, required this.placeId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final placeAsync = ref.watch(placeDetailsProvider(placeId));
    return placeAsync.when(
      loading: () => Scaffold(
        body: Stack(
          children: [
            const LoadingWidget(),
            Positioned(
              left: 12,
              top: MediaQuery.paddingOf(context).top + 8,
              child: GlassIconButton(
                icon: Icons.arrow_back_rounded,
                tooltip: 'Back',
                iconColor: context.appColors.textPrimary,
                onPressed: () => Navigator.of(context).maybePop(),
              ),
            ),
          ],
        ),
      ),
      error: (e, st) => BrandScaffold(
        title: 'Place',
        tuck: false,
        body: AppErrorWidget(message: errorMessage(e), onRetry: () => ref.invalidate(placeDetailsProvider(placeId))),
      ),
      data: (place) => Scaffold(body: _PlaceDetailsContent(place: place)),
    );
  }
}

class _PlaceDetailsContent extends ConsumerWidget {
  final Place place;

  const _PlaceDetailsContent({required this.place});

  Future<void> _openDirections(BuildContext context) async {
    final uri = Uri.parse('https://www.google.com/maps/dir/?api=1&destination=${place.latitude},${place.longitude}');
    final opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!opened && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Could not open maps on this device')));
    }
  }

  Future<void> _writeReview(BuildContext context, WidgetRef ref) async {
    final draft = await showWriteReviewSheet(
      context,
      placeName: place.name,
      initialRating: place.myReview?.rating ?? 0,
      initialWorthIt: place.myReview?.worthIt,
    );
    if (draft == null) return;
    try {
      await ref
          .read(exploreActionsControllerProvider)
          .submitReview(
            placeId: place.id,
            rating: draft.rating,
            worthIt: draft.worthIt,
            text: draft.text,
            visitedOn: DateTime.now(),
            photos: draft.photos,
          );
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Thanks! Your review is up.')));
      }
    } catch (e) {
      if (context.mounted) _showError(context, e);
    }
  }

  void _showError(BuildContext context, Object error) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(errorMessage(error))));
  }

  Future<void> _toggleSave(BuildContext context, WidgetRef ref) async {
    try {
      await ref.read(exploreActionsControllerProvider).toggleSave(place.id, isCurrentlySaved: place.isSaved);
    } catch (e) {
      if (context.mounted) _showError(context, e);
    }
  }

  Future<void> _deleteReview(BuildContext context, WidgetRef ref) async {
    try {
      await ref.read(exploreActionsControllerProvider).deleteReview(place.id);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Your review was removed')));
      }
    } catch (e) {
      if (context.mounted) _showError(context, e);
    }
  }

  Future<void> _deletePlace(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Delete "${place.name}"?'),
        content: const Text('The place and its reviews will be removed for everyone.'),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(false), child: const Text('Cancel')),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: TextButton.styleFrom(foregroundColor: AppColors.errorDark),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await ref.read(exploreActionsControllerProvider).deletePlace(place.id);
      if (context.mounted) context.pop();
    } catch (e) {
      if (context.mounted) _showError(context, e);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tokens = context.appColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final reviewsAsync = ref.watch(placeReviewsProvider(place.id));
    final location = ref.watch(currentLocationProvider).value;
    final top = MediaQuery.paddingOf(context).top;
    final link = isDark ? AppColors.primaryBright : AppColors.primaryDark;

    final actions = <Widget>[
      GlassIconButton(
        tooltip: place.isSaved ? 'Remove from saved' : 'Save',
        icon: place.isSaved ? Icons.bookmark_rounded : Icons.bookmark_border_rounded,
        onPressed: () => _toggleSave(context, ref),
      ),
      if (place.isMine)
        GlassIconButton(
          tooltip: 'Edit place',
          icon: Icons.edit_outlined,
          onPressed: () => context.push(RouteNames.editPlacePath(place.id)),
        ),
      if (place.isMine)
        GlassIconButton(
          tooltip: 'Delete place',
          icon: Icons.delete_outline_rounded,
          onPressed: () => _deletePlace(context, ref),
        ),
    ];

    return CustomScrollView(
      slivers: [
        SliverAppBar(
          pinned: true,
          expandedHeight: 320,
          toolbarHeight: 60,
          automaticallyImplyLeading: false,
          backgroundColor: isDark ? AppColors.brandGradientDark[1] : AppColors.primaryDark,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          scrolledUnderElevation: 0,
          systemOverlayStyle: SystemUiOverlayStyle.light,
          leadingWidth: 64,
          leading: Center(
            child: Padding(
              padding: const EdgeInsets.only(left: 8),
              child: GlassIconButton(
                icon: Icons.arrow_back_rounded,
                tooltip: 'Back',
                onPressed: () => Navigator.of(context).maybePop(),
              ),
            ),
          ),
          actions: [
            for (final action in actions) ...[action, const SizedBox(width: 8)],
            const SizedBox(width: 8),
          ],
          flexibleSpace: _PlaceHeader(place: place, statusBar: top, actionCount: actions.length),
        ),
        SliverPadding(
          padding: EdgeInsets.fromLTRB(20, 4, 20, 40 + MediaQuery.paddingOf(context).bottom),
          sliver: SliverList.list(
            children: [
              Row(
                children: [
                  Expanded(
                    // Half-width buttons: tighter side padding than the
                    // theme's so "Get directions" fits on small phones.
                    child: Theme(
                      data: Theme.of(context).copyWith(
                        elevatedButtonTheme: ElevatedButtonThemeData(
                          style: Theme.of(context).elevatedButtonTheme.style?.copyWith(
                            padding: const WidgetStatePropertyAll(EdgeInsets.symmetric(horizontal: 12)),
                          ),
                        ),
                      ),
                      child: AppButton(
                        label: 'Get directions',
                        icon: Icons.near_me_outlined,
                        onPressed: () => _openDirections(context),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _SaveButton(saved: place.isSaved, onPressed: () => _toggleSave(context, ref)),
                  ),
                ],
              ),
              if (place.activities.isNotEmpty) ...[
                const SizedBox(height: 16),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      'Good for',
                      style: AppTextStyles.labelSm.copyWith(color: tokens.textMuted, fontWeight: FontWeight.w700),
                    ),
                    for (final activity in place.activities)
                      StatusPill(label: activity.label, icon: activity.icon, tone: PillTone.teal, height: 30),
                  ],
                ),
              ],
              const SizedBox(height: 24),
              _Heading('About this place', size: 17),
              const SizedBox(height: 8),
              Text(
                place.description,
                style: AppTextStyles.bodyLg.copyWith(color: tokens.textSecondary, fontSize: 14.5, height: 1.55),
              ),
              if (place.bestTime != null || place.entryFee != null) ...[
                const SizedBox(height: 14),
                IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (place.bestTime != null)
                        Expanded(
                          child: _InfoCard(
                            icon: Icons.wb_sunny_outlined,
                            color: isDark ? AppColors.secondary : AppColors.secondaryDark,
                            title: 'Best time to go',
                            value: place.bestTime!,
                          ),
                        ),
                      if (place.bestTime != null && place.entryFee != null) const SizedBox(width: 10),
                      if (place.entryFee != null)
                        Expanded(
                          child: _InfoCard(
                            icon: Icons.confirmation_number_outlined,
                            color: isDark ? AppColors.primaryBright : AppColors.primary,
                            title: 'Entry',
                            value: place.entryFee!,
                          ),
                        ),
                    ],
                  ),
                ),
              ],
              if (place.tips != null) ...[const SizedBox(height: 10), _TipCard(tip: place.tips!)],
              const SizedBox(height: 16),
              _SharedBy(place: place),
              const SizedBox(height: 24),
              _Heading('Location', size: 17),
              const SizedBox(height: 10),
              PlaceMapPreview(place: place, userLocation: location?.point, onTap: () => _openDirections(context)),
              const SizedBox(height: 8),
              Row(
                children: [
                  Icon(Icons.place_outlined, size: 15, color: tokens.textMuted),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      '${place.latitude.toStringAsFixed(5)}, ${place.longitude.toStringAsFixed(5)}',
                      style: AppTextStyles.bodySm.copyWith(color: tokens.textMuted, fontSize: 12.5),
                    ),
                  ),
                  if (place.distanceKm != null)
                    Text(
                      '${formatDistance(place.distanceKm!)} away',
                      style: AppTextStyles.labelSm.copyWith(color: link, fontWeight: FontWeight.w800),
                    ),
                ],
              ),
              const SizedBox(height: 28),
              Row(
                children: [
                  Expanded(child: _Heading('Reviews', size: 20)),
                  if (!place.isMine)
                    TextButton.icon(
                      onPressed: () => _writeReview(context, ref),
                      style: TextButton.styleFrom(
                        minimumSize: const Size(0, 40),
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        backgroundColor: tokens.primaryLight,
                        foregroundColor: link,
                        shape: const StadiumBorder(),
                        textStyle: AppTextStyles.labelLg.copyWith(fontSize: 13.5, fontWeight: FontWeight.w800),
                      ),
                      icon: Icon(place.myReview == null ? Icons.rate_review_outlined : Icons.edit_outlined, size: 17),
                      label: Text(place.myReview == null ? 'Write a review' : 'Edit your review'),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              _RatingSummary(place: place),
              if (place.myReview != null)
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton.icon(
                    onPressed: () => _deleteReview(context, ref),
                    style: TextButton.styleFrom(
                      foregroundColor: isDark ? AppColors.error : AppColors.errorDark,
                      minimumSize: const Size(0, 44),
                    ),
                    icon: const Icon(Icons.delete_outline_rounded, size: 18),
                    label: const Text('Delete my review'),
                  ),
                )
              else
                const SizedBox(height: 10),
              reviewsAsync.when(
                loading: () => const SizedBox(height: 80, child: LoadingWidget()),
                error: (e, st) => AppErrorWidget(message: errorMessage(e)),
                data: (reviews) {
                  if (reviews.isEmpty) {
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Text(
                        place.isMine
                            ? 'No reviews yet. Riders who visit will tell others if it was worth it.'
                            : 'No reviews yet. Been here? Tell others if it was worth it.',
                        style: AppTextStyles.bodyMd.copyWith(color: tokens.textSecondary),
                      ),
                    );
                  }
                  return Column(
                    children: [
                      for (final review in reviews) ...[
                        ReviewTile(
                          review: review,
                          onAuthorTap: () => context.push(RouteNames.userProfilePath(review.userId)),
                        ),
                        const SizedBox(height: 10),
                      ],
                    ],
                  );
                },
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Heading extends StatelessWidget {
  final String text;
  final double size;

  const _Heading(this.text, {required this.size});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      header: true,
      child: Text(
        text,
        style: AppTextStyles.titleLg.copyWith(
          color: context.appColors.textPrimary,
          fontSize: size,
          fontWeight: FontWeight.w800,
          letterSpacing: -0.3,
        ),
      ),
    );
  }
}

/// The photo header: gallery, scrims, and the place's name over the photo.
/// As it collapses into the toolbar the name moves up next to the buttons.
class _PlaceHeader extends StatelessWidget {
  final Place place;
  final double statusBar;
  final int actionCount;

  const _PlaceHeader({required this.place, required this.statusBar, required this.actionCount});

  @override
  Widget build(BuildContext context) {
    final settings = context.dependOnInheritedWidgetOfExactType<FlexibleSpaceBarSettings>();
    final max = settings?.maxExtent ?? 320;
    final min = settings?.minExtent ?? 60;
    final current = settings?.currentExtent ?? max;
    // 1 when fully open, 0 when collapsed to the toolbar.
    final open = ((current - min) / (max - min)).clamp(0.0, 1.0);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final background = context.appColors.background;

    return Stack(
      fit: StackFit.expand,
      children: [
        // Collapsed: the brand curve's gradient behind the toolbar.
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: const Alignment(-0.9, -1),
              end: const Alignment(0.9, 1),
              colors: isDark ? AppColors.brandGradientDark : AppColors.brandGradient,
              stops: AppColors.brandGradientStops,
            ),
          ),
        ),
        Opacity(
          opacity: Curves.easeOut.transform(open),
          child: Stack(
            fit: StackFit.expand,
            children: [
              _PhotoGallery(place: place),
              const IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Color(0x66000000), Color(0x00000000), Color(0x00000000), Color(0xB3000000)],
                      stops: [0, 0.32, 0.45, 1],
                    ),
                  ),
                ),
              ),
              Positioned(
                left: 20,
                right: 20,
                bottom: 44,
                child: IgnorePointer(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      GlassPill(label: place.category.label, icon: place.category.icon),
                      const SizedBox(height: 10),
                      Text(
                        place.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.displayLg.copyWith(color: Colors.white, fontSize: 28, height: 1.15),
                      ),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          const Icon(Icons.location_on_outlined, size: 16, color: Colors.white),
                          const SizedBox(width: 4),
                          Flexible(
                            child: Text(
                              [
                                place.locationName,
                                if (place.distanceKm != null) formatDistance(place.distanceKm!),
                              ].join(' · '),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTextStyles.labelLg.copyWith(color: Colors.white.withValues(alpha: 0.94)),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        // The page's rounded top edge, so the content reads as a sheet
        // pulled up over the photo.
        Positioned(
          left: 0,
          right: 0,
          bottom: -1,
          height: 29 * open,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: background,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
            ),
          ),
        ),
        // The name in the collapsed toolbar.
        Positioned(
          left: 72,
          right: 16 + actionCount * 52.0,
          top: statusBar,
          height: 60,
          child: IgnorePointer(
            child: Opacity(
              opacity: (1 - open * 3).clamp(0.0, 1.0),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  place.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.titleLg.copyWith(color: Colors.white, fontWeight: FontWeight.w800),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _PhotoGallery extends StatefulWidget {
  final Place place;

  const _PhotoGallery({required this.place});

  @override
  State<_PhotoGallery> createState() => _PhotoGalleryState();
}

class _PhotoGalleryState extends State<_PhotoGallery> {
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    final photos = widget.place.photos;
    return Stack(
      fit: StackFit.expand,
      children: [
        if (photos.isEmpty)
          AppNetworkImage(url: null, fallbackIcon: widget.place.category.icon)
        else
          PageView.builder(
            itemCount: photos.length,
            onPageChanged: (index) => setState(() => _index = index),
            itemBuilder: (context, index) =>
                AppNetworkImage(url: photos[index], fallbackIcon: widget.place.category.icon),
          ),
        if (photos.length > 1)
          Positioned(
            right: 16,
            bottom: 46,
            child: Semantics(
              label: 'Photo ${_index + 1} of ${photos.length}',
              excludeSemantics: true,
              child: GlassPill(label: '${_index + 1} / ${photos.length}', dark: true),
            ),
          ),
      ],
    );
  }
}

/// "Want to go" beside the directions button; tinted once saved.
class _SaveButton extends StatelessWidget {
  final bool saved;
  final VoidCallback onPressed;

  const _SaveButton({required this.saved, required this.onPressed});

  @override
  Widget build(BuildContext context) {
    final tokens = context.appColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final color = isDark ? AppColors.primaryBright : AppColors.primaryDark;
    return Semantics(
      toggled: saved,
      child: OutlinedButton.icon(
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(0, 52),
          padding: const EdgeInsets.symmetric(horizontal: 12),
          foregroundColor: color,
          backgroundColor: saved ? tokens.primaryLight : tokens.surface,
          side: BorderSide(color: saved ? color.withValues(alpha: 0.5) : tokens.border, width: 1.4),
        ),
        icon: Icon(saved ? Icons.bookmark_rounded : Icons.bookmark_add_outlined, size: 19),
        label: Text(saved ? 'Saved' : 'Want to go', maxLines: 1),
      ),
    );
  }
}

class _InfoCard extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String title;
  final String value;

  const _InfoCard({required this.icon, required this.color, required this.title, required this.value});

  @override
  Widget build(BuildContext context) {
    final tokens = context.appColors;
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 20, color: color),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: AppTextStyles.bodySm.copyWith(color: tokens.textMuted)),
                  const SizedBox(height: 2),
                  Text(
                    value,
                    style: AppTextStyles.labelLg.copyWith(color: tokens.textPrimary, fontWeight: FontWeight.w800),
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

class _TipCard extends StatelessWidget {
  final String tip;

  const _TipCard({required this.tip});

  @override
  Widget build(BuildContext context) {
    final tokens = context.appColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final accent = isDark ? AppColors.warning : AppColors.warningDark;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(
        color: isDark ? AppColors.warningDark.withValues(alpha: 0.22) : AppColors.warningLight,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.tips_and_updates_outlined, size: 20, color: accent),
          const SizedBox(width: 10),
          Expanded(
            child: Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: 'Local tip: ',
                    style: TextStyle(fontWeight: FontWeight.w800, color: accent),
                  ),
                  TextSpan(text: tip),
                ],
              ),
              style: AppTextStyles.bodyMd.copyWith(color: tokens.textPrimary, fontSize: 13.5, height: 1.5),
            ),
          ),
        ],
      ),
    );
  }
}

class _SharedBy extends StatelessWidget {
  final Place place;

  const _SharedBy({required this.place});

  @override
  Widget build(BuildContext context) {
    final tokens = context.appColors;
    return InkWell(
      onTap: () => context.push(RouteNames.userProfilePath(place.authorId)),
      borderRadius: BorderRadius.circular(14),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          children: [
            AppAvatar(imageUrl: place.authorAvatarUrl, name: place.authorName, size: 32),
            const SizedBox(width: 10),
            Expanded(
              child: Text.rich(
                TextSpan(
                  children: [
                    const TextSpan(text: 'Shared by '),
                    TextSpan(
                      text: place.isMine ? 'you' : place.authorName,
                      style: TextStyle(color: tokens.textPrimary, fontWeight: FontWeight.w800),
                    ),
                    TextSpan(text: ' · ${place.createdAt.timeAgo} · ${place.saveCount} want to go'),
                  ],
                ),
                style: AppTextStyles.bodySm.copyWith(color: tokens.textMuted, fontSize: 12.5),
              ),
            ),
            Icon(Icons.chevron_right_rounded, size: 20, color: tokens.textMuted),
          ],
        ),
      ),
    );
  }
}

class _RatingSummary extends StatelessWidget {
  final Place place;

  const _RatingSummary({required this.place});

  @override
  Widget build(BuildContext context) {
    final tokens = context.appColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final rating = place.averageRating;
    if (rating == null) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              const Icon(Icons.star_outline_rounded, color: AppColors.warning, size: 26),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'No reviews yet',
                  style: AppTextStyles.titleMd.copyWith(color: tokens.textPrimary, fontWeight: FontWeight.w800),
                ),
              ),
            ],
          ),
        ),
      );
    }
    final worth = place.worthItPercent;
    final good = (worth ?? 0) >= 50;
    final ok = isDark ? AppColors.success : AppColors.successDark;
    final bad = isDark ? AppColors.error : AppColors.errorDark;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: IntrinsicHeight(
          child: Row(
            children: [
              Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    rating.toStringAsFixed(1),
                    style: AppTextStyles.displayLg.copyWith(
                      color: tokens.textPrimary,
                      fontSize: 38,
                      height: 1,
                      letterSpacing: -1.1,
                    ),
                  ),
                  const SizedBox(height: 6),
                  RatingStars(rating: rating, size: 15),
                  const SizedBox(height: 2),
                  Text(
                    '${place.reviewCount} review${place.reviewCount == 1 ? '' : 's'}',
                    style: AppTextStyles.bodySm.copyWith(color: tokens.textMuted),
                  ),
                ],
              ),
              if (worth != null) ...[
                const SizedBox(width: 18),
                VerticalDivider(width: 1, thickness: 1, color: tokens.divider),
                const SizedBox(width: 18),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        '$worth%',
                        style: AppTextStyles.headlineMd.copyWith(color: good ? ok : bad, fontSize: 26, height: 1.1),
                      ),
                      Text(
                        'say worth it',
                        style: AppTextStyles.bodySm.copyWith(color: tokens.textMuted, fontSize: 12.5),
                      ),
                      const SizedBox(height: 8),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(999),
                        child: LinearProgressIndicator(
                          value: worth / 100,
                          minHeight: 8,
                          color: ok,
                          backgroundColor: isDark ? AppColors.errorDark.withValues(alpha: 0.35) : AppColors.errorLight,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
