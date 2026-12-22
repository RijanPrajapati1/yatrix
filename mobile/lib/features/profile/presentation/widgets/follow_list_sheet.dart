import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/router/route_names.dart';
import '../../../../app/theme/app_colors_ext.dart';
import '../../../../app/theme/app_text_styles.dart';
import '../../../../core/errors/app_exception.dart';
import '../../../../shared/widgets/app_avatar.dart';
import '../../../../shared/widgets/app_error_widget.dart';
import '../../../../shared/widgets/empty_state.dart';
import '../../../../shared/widgets/loading_widget.dart';
import '../../../../shared/widgets/status_pill.dart';
import '../../domain/entities/follow_connection.dart';
import '../providers/profile_providers.dart';
import '../../../../shared/widgets/segmented_tabs.dart';

enum FollowListType { followers, following }

/// Shows a rider's followers and the riders they follow in a bottom sheet,
/// opened on [type]; a segmented control switches between the two.
Future<void> showFollowListSheet(BuildContext context, {required String userId, required FollowListType type}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => FollowListSheet(userId: userId, type: type),
  );
}

/// One paginated list (followers or following) and how far it has loaded.
class _FollowPage {
  final items = <FollowConnection>[];
  String? cursor;
  bool hasMore = true;
  bool isLoading = false;
  String? error;
}

class FollowListSheet extends ConsumerStatefulWidget {
  final String userId;
  final FollowListType type;

  const FollowListSheet({super.key, required this.userId, required this.type});

  @override
  ConsumerState<FollowListSheet> createState() => _FollowListSheetState();
}

class _FollowListSheetState extends ConsumerState<FollowListSheet> {
  late FollowListType _type = widget.type;
  final _pages = {for (final type in FollowListType.values) type: _FollowPage()};

  @override
  void initState() {
    super.initState();
    _loadMore(_type);
  }

  void _select(FollowListType type) {
    if (type == _type) return;
    setState(() => _type = type);
    final page = _pages[type]!;
    if (page.items.isEmpty && page.error == null) _loadMore(type);
  }

  Future<void> _loadMore(FollowListType type) async {
    final page = _pages[type]!;
    if (page.isLoading || !page.hasMore) return;
    setState(() {
      page.isLoading = true;
      page.error = null;
    });
    try {
      final repository = ref.read(userRepositoryProvider);
      final result = type == FollowListType.followers
          ? await repository.getFollowers(widget.userId, cursor: page.cursor)
          : await repository.getFollowing(widget.userId, cursor: page.cursor);
      if (!mounted) return;
      setState(() {
        page.items.addAll(result.items);
        page.cursor = result.nextCursor;
        page.hasMore = result.hasMore;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => page.error = e is AppException ? e.message : 'Something went wrong. Please try again.');
    } finally {
      if (mounted) setState(() => page.isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.62,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Semantics(
                header: true,
                label: _type == FollowListType.followers ? 'Followers' : 'Following',
                child: SegmentedTabs<FollowListType>(
                  tabs: const [
                    SegmentedTab(value: FollowListType.followers, label: 'Followers'),
                    SegmentedTab(value: FollowListType.following, label: 'Following'),
                  ],
                  selected: _type,
                  onChanged: _select,
                ),
              ),
            ),
            const SizedBox(height: 8),
            Expanded(child: _buildList(context, _pages[_type]!)),
          ],
        ),
      ),
    );
  }

  Widget _buildList(BuildContext context, _FollowPage page) {
    final type = _type;
    if (page.items.isEmpty) {
      if (page.error != null) return AppErrorWidget(message: page.error!, onRetry: () => _loadMore(type));
      if (page.isLoading || page.hasMore) return const LoadingWidget();
      return SingleChildScrollView(
        child: EmptyState(
          icon: Icons.people_outline_rounded,
          title: type == FollowListType.followers ? 'No followers yet.' : 'Not following anyone yet.',
          message: type == FollowListType.followers
              ? 'Riders who follow this profile show up here.'
              : 'Riders this profile follows show up here.',
        ),
      );
    }
    final tokens = context.appColors;
    return NotificationListener<ScrollNotification>(
      onNotification: (n) {
        if (n.metrics.extentAfter < 200) _loadMore(type);
        return false;
      },
      child: ListView.separated(
        key: PageStorageKey(type),
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
        itemCount: page.items.length + (page.hasMore || page.error != null ? 1 : 0),
        separatorBuilder: (_, _) => Divider(height: 1, indent: 56, color: tokens.divider),
        itemBuilder: (context, index) {
          if (index == page.items.length) {
            if (page.error != null) {
              return TextButton(onPressed: () => _loadMore(type), child: Text('${page.error} Tap to retry.'));
            }
            return const Padding(
              padding: EdgeInsets.all(12),
              child: Center(child: CircularProgressIndicator()),
            );
          }
          final rider = page.items[index];
          return _RiderRow(
            rider: rider,
            onTap: () {
              final router = GoRouter.of(context);
              Navigator.of(context).pop();
              router.push(RouteNames.userProfilePath(rider.id));
            },
          );
        },
      ),
    );
  }
}

class _RiderRow extends StatelessWidget {
  final FollowConnection rider;
  final VoidCallback onTap;

  const _RiderRow({required this.rider, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final tokens = context.appColors;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 64),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Row(
            children: [
              AppAvatar(imageUrl: rider.avatarUrl, name: rider.name, size: 44),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      rider.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.titleMd.copyWith(color: tokens.textPrimary, fontSize: 15, fontWeight: FontWeight.w700),
                    ),
                    if (rider.location.isNotEmpty)
                      Text(
                        rider.location,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.bodySm.copyWith(color: tokens.textMuted, fontSize: 12.5),
                      ),
                  ],
                ),
              ),
              if (rider.isFollowing) ...[
                const SizedBox(width: 10),
                const StatusPill(label: 'Following', tone: PillTone.teal, icon: Icons.check_rounded, height: 28),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
