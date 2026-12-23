import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/router/route_names.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_text_styles.dart';
import '../../../../core/enums/ride_enums.dart';
import '../../../../core/errors/app_exception.dart';
import '../../../../shared/widgets/brand_app_bar.dart';
import '../../../../shared/widgets/empty_state.dart';
import '../../../rides/presentation/providers/ride_providers.dart';
import '../../../rides/presentation/widgets/ride_flow_widgets.dart';
import '../../domain/entities/ride_request.dart';
import '../providers/ride_request_providers.dart';
import '../widgets/ride_request_tile.dart';
import '../../../../shared/widgets/async_list_view.dart';

class RideRequestsScreen extends ConsumerWidget {
  final String rideId;

  const RideRequestsScreen({super.key, required this.rideId});

  static const _statuses = [RideRequestStatus.pending, RideRequestStatus.approved, RideRequestStatus.declined];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final requests = ref.watch(rideRequestsForRideProvider(rideId)).valueOrNull;
    final rideTitle = ref.watch(rideDetailsProvider(rideId)).valueOrNull?.title;

    String tabLabel(RideRequestStatus status) {
      final count = requests?.where((r) => r.status == status).length;
      return count == null ? status.label : '${status.label} · $count';
    }

    return DefaultTabController(
      length: _statuses.length,
      child: BrandScaffold(
        title: 'Ride Requests',
        subtitle: rideTitle,
        headerBottom: _BrandTabs(labels: [for (final s in _statuses) tabLabel(s)]),
        body: TabBarView(
          children: [for (final status in _statuses) _RequestsList(status: status, rideId: rideId)],
        ),
      ),
    );
  }
}

/// Tabs inside the brand curve: a frosted track with the selected tab as a
/// white pill.
class _BrandTabs extends StatelessWidget {
  final List<String> labels;

  const _BrandTabs({required this.labels});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 10, right: 8),
      child: Container(
        height: 46,
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.white.withValues(alpha: 0.18)),
        ),
        child: TabBar(
          tabs: [for (final label in labels) Tab(height: 40, child: Text(label, maxLines: 1))],
          indicator: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(13)),
          indicatorSize: TabBarIndicatorSize.tab,
          dividerColor: Colors.transparent,
          labelPadding: const EdgeInsets.symmetric(horizontal: 2),
          splashBorderRadius: BorderRadius.circular(13),
          labelColor: AppColors.primaryDark,
          unselectedLabelColor: Colors.white,
          labelStyle: AppTextStyles.labelLg.copyWith(fontSize: 13.5, fontWeight: FontWeight.w800),
          unselectedLabelStyle: AppTextStyles.labelLg.copyWith(fontSize: 13.5, fontWeight: FontWeight.w600),
        ),
      ),
    );
  }
}

class _RequestsList extends ConsumerWidget {
  final RideRequestStatus status;
  final String rideId;

  const _RequestsList({required this.status, required this.rideId});

  Future<void> _run(BuildContext context, Future<void> Function() action) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      await action();
    } catch (error) {
      final message = error is AppException ? error.message : 'Something went wrong. Please try again.';
      messenger.showSnackBar(SnackBar(content: Text(message)));
    }
  }

  Future<void> _decline(BuildContext context, WidgetRef ref, RideRequest request) async {
    final reason = await showDeclineRequestDialog(context);
    if (reason == null || !context.mounted) return;
    await _run(
      context,
      () => ref.read(rideRequestActionsControllerProvider).decline(request.id, rideId: rideId, reason: reason),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final requestsAsync = ref.watch(rideRequestsForRideProvider(rideId));

    return AsyncListView<RideRequest>(
      value: requestsAsync.whenData((all) => all.where((r) => r.status == status).toList()),
      skeletonItem: (i) => RideRequest.skeleton(id: 'skeleton-$i'),
      skeletonCount: 3,
      // The first card tucks into the curve; later ones slide under it.
      padding: EdgeInsets.fromLTRB(20, 0, 20, MediaQuery.paddingOf(context).bottom + 24),
      separatorBuilder: (_, _) => const SizedBox(height: 14),
      itemBuilder: (context, request) => RideRequestTile(
        request: request,
        onViewProfile: () => context.push(RouteNames.userProfilePath(request.userId)),
        onApprove: () => _run(
          context,
          () => ref.read(rideRequestActionsControllerProvider).approve(request.id, rideId: rideId),
        ),
        onDecline: () => _decline(context, ref, request),
      ),
      empty: EmptyState(
        icon: Icons.inbox_outlined,
        title: 'No ${status.label.toLowerCase()} requests',
        message: 'Requests to join your rides will show up here.',
      ),
      onRetry: () => ref.invalidate(rideRequestsForRideProvider(rideId)),
      onRefresh: () async {
        ref.invalidate(rideRequestsForRideProvider(rideId));
        await ref.read(rideRequestsForRideProvider(rideId).future);
      },
    );
  }
}

/// Asks for an optional reason (shared with the rider). Returns the reason
/// ('' for none) or null when cancelled.
Future<String?> showDeclineRequestDialog(BuildContext context) =>
    showDialog<String>(context: context, builder: (_) => const _DeclineDialog());

class _DeclineDialog extends StatefulWidget {
  const _DeclineDialog();

  @override
  State<_DeclineDialog> createState() => _DeclineDialogState();
}

class _DeclineDialogState extends State<_DeclineDialog> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RideDialog(
      title: 'Decline request?',
      content: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Reason (optional, shared with the rider)', style: Theme.of(context).textTheme.labelLarge),
          const SizedBox(height: 8),
          TextField(
            controller: _controller,
            maxLength: 500,
            maxLines: 3,
            minLines: 3,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(hintText: 'e.g. Sorry, this ride is full.'),
          ),
        ],
      ),
      cancelLabel: 'Cancel',
      confirmLabel: 'Decline',
      destructive: true,
      onCancel: () => Navigator.of(context).pop(),
      onConfirm: () => Navigator.of(context).pop(_controller.text.trim()),
    );
  }
}
