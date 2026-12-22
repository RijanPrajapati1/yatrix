import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/router/route_names.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_colors_ext.dart';
import '../../../../app/theme/app_text_styles.dart';
import '../../../../core/enums/notification_type.dart';
import '../../../../core/errors/app_exception.dart';
import '../../../../core/extensions/date_time_extensions.dart';
import '../../../../shared/widgets/brand_app_bar.dart';
import '../../../../shared/widgets/empty_state.dart';
import '../../../../shared/widgets/notification_tile.dart';
import '../../domain/entities/notification_item.dart';
import '../providers/notification_providers.dart';
import '../../../../shared/widgets/async_list_view.dart';

class NotificationsScreen extends ConsumerStatefulWidget {
  const NotificationsScreen({super.key});

  /// Where tapping a notification should go, or null if there is no screen
  /// for its target.
  static String? routeFor(NotificationItem notification) {
    final id = notification.entityId;
    if (id == null) {
      return notification.type == NotificationType.newMessage ? RouteNames.messages : null;
    }
    return switch (notification.entityType) {
      NotificationEntityType.ride => notification.type == NotificationType.newRideRequest
          ? RouteNames.rideRequestsPath(id)
          : RouteNames.rideDetailsPath(id),
      NotificationEntityType.post => RouteNames.communityPostPath(id),
      NotificationEntityType.user => RouteNames.userProfilePath(id),
      NotificationEntityType.conversation => RouteNames.conversationPath(id),
      NotificationEntityType.place => RouteNames.placeDetailsPath(id),
      NotificationEntityType.rideRequest ||
      NotificationEntityType.comment ||
      NotificationEntityType.group ||
      null =>
        notification.type == NotificationType.newMessage ? RouteNames.messages : null,
    };
  }

  @override
  ConsumerState<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends ConsumerState<NotificationsScreen> {
  /// Deleted here but maybe not yet refetched: hidden at once so a swiped
  /// tile never lingers (or trips Dismissible) while the list reloads.
  final _removed = <String>{};

  Future<void> _run(Future<void> Function() action) async {
    try {
      await action();
    } on AppException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
      }
    }
  }

  Future<void> _delete(String id) async {
    setState(() => _removed.add(id));
    try {
      await ref.read(notificationActionsControllerProvider).delete(id);
    } on AppException catch (e) {
      if (!mounted) return;
      // The refetch brings it back; stop hiding it.
      setState(() => _removed.remove(id));
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  void _open(NotificationItem notification) {
    if (!notification.isRead) _run(() => ref.read(notificationActionsControllerProvider).markAsRead(notification.id));
    final route = NotificationsScreen.routeFor(notification);
    if (route != null) context.push(route);
  }

  @override
  Widget build(BuildContext context) {
    final notificationsAsync = ref.watch(notificationsProvider);
    final actions = ref.read(notificationActionsControllerProvider);
    final feed = notificationsAsync.valueOrNull;
    final unread = feed?.unreadCount ?? 0;

    return BrandScaffold(
      title: 'Notifications',
      // The empty state already says "all caught up"; don't repeat it.
      subtitle: unread > 0 ? '$unread new' : (feed != null && feed.items.isNotEmpty ? 'All caught up' : null),
      actions: [
        // Only offered when it would do something.
        if (unread > 0) BrandBarLink(label: 'Mark all read', onPressed: () => _run(actions.markAllAsRead)),
      ],
      body: AsyncListView<_NotificationGroup>(
        value: notificationsAsync.whenData(
          (feed) => _NotificationGroup.split(feed.items.where((n) => !_removed.contains(n.id)).toList()),
        ),
        skeletonItem: (i) => _NotificationGroup(
          i == 0 ? 'Today' : 'Earlier',
          [for (var j = 0; j < 3; j++) NotificationItem.skeleton(id: 'skeleton-$i-$j')],
        ),
        skeletonCount: 2,
        padding: EdgeInsets.fromLTRB(16, 0, 16, MediaQuery.paddingOf(context).bottom + 24),
        separatorBuilder: (_, _) => const SizedBox(height: 14),
        itemBuilder: (context, group) => _GroupCard(
          group: group,
          onOpen: _open,
          onDelete: (n) => _delete(n.id),
        ),
        empty: const EmptyState(
          icon: Icons.notifications_none,
          title: 'You\'re all caught up',
          message: 'New activity about your rides will show up here.',
        ),
        onRetry: () => ref.invalidate(notificationsProvider),
        onRefresh: () async => ref.invalidate(notificationsProvider),
      ),
    );
  }
}

/// "Today" and "Earlier": each its own card.
class _NotificationGroup {
  final String title;
  final List<NotificationItem> items;

  const _NotificationGroup(this.title, this.items);

  static List<_NotificationGroup> split(List<NotificationItem> items) {
    final today = items.where((n) => n.time.isToday).toList();
    final earlier = items.where((n) => !n.time.isToday).toList();
    return [
      if (today.isNotEmpty) _NotificationGroup('Today', today),
      if (earlier.isNotEmpty) _NotificationGroup('Earlier', earlier),
    ];
  }
}

class _GroupCard extends StatelessWidget {
  final _NotificationGroup group;
  final ValueChanged<NotificationItem> onOpen;
  final ValueChanged<NotificationItem> onDelete;

  const _GroupCard({required this.group, required this.onOpen, required this.onDelete});

  @override
  Widget build(BuildContext context) {
    final tokens = context.appColors;
    return Card(
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: BorderSide(color: tokens.border.withValues(alpha: 0.6)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
            child: Semantics(
              header: true,
              child: Text(
                group.title.toUpperCase(),
                style: AppTextStyles.caption.copyWith(
                  color: tokens.textMuted,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.8,
                ),
              ),
            ),
          ),
          for (var i = 0; i < group.items.length; i++) ...[
            if (i > 0) Divider(height: 1, thickness: 1, color: tokens.divider),
            _SwipeToDelete(
              key: ValueKey(group.items[i].id),
              notification: group.items[i],
              onDismissed: () => onDelete(group.items[i]),
              child: NotificationTile(
                notification: group.items[i],
                onTap: () => onOpen(group.items[i]),
                onDelete: () => onDelete(group.items[i]),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Swipe left to delete, as before the redesign; the bin button on the tile
/// does the same for riders who do not know the gesture.
class _SwipeToDelete extends StatelessWidget {
  final NotificationItem notification;
  final VoidCallback onDismissed;
  final Widget child;

  const _SwipeToDelete({super.key, required this.notification, required this.onDismissed, required this.child});

  @override
  Widget build(BuildContext context) {
    return Dismissible(
      key: ValueKey(notification.id),
      direction: DismissDirection.endToStart,
      background: Container(
        color: AppColors.errorDark,
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.delete_outline_rounded, color: Colors.white),
            const SizedBox(width: 6),
            Text('Delete', style: AppTextStyles.labelLg.copyWith(color: Colors.white, fontWeight: FontWeight.w700)),
          ],
        ),
      ),
      onDismissed: (_) => onDismissed(),
      child: child,
    );
  }
}
