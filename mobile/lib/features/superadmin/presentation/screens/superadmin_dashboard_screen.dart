import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/router/route_names.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_colors_ext.dart';
import '../../../../app/theme/app_text_styles.dart';
import '../../../../core/enums/ride_enums.dart';
import '../../../../core/errors/app_exception.dart';
import '../../../../shared/widgets/app_avatar.dart';
import '../../../../shared/widgets/app_error_widget.dart';
import '../../../../shared/widgets/brand_app_bar.dart';
import '../../../../shared/widgets/empty_state.dart';
import '../../../../shared/widgets/loading_widget.dart';
import '../../../../shared/utils/run_or_show_error.dart';
import '../../../../shared/widgets/status_pill.dart';
import '../../../authentication/presentation/providers/auth_providers.dart';
import '../../../ride_requests/domain/entities/ride_request.dart';
import '../providers/superadmin_providers.dart';
import '../widgets/superadmin_post_row.dart';
import '../widgets/superadmin_ride_row.dart';
import '../widgets/superadmin_row.dart';
import '../widgets/superadmin_user_row.dart';

class SuperadminDashboardScreen extends ConsumerWidget {
  const SuperadminDashboardScreen({super.key});

  Future<bool> _confirm(
    BuildContext context, {
    required String title,
    required String message,
    required String action,
  }) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => _ConfirmDialog(title: title, message: message, action: action),
    );
    return confirmed ?? false;
  }

  Future<void> _logout(BuildContext context, WidgetRef ref) async {
    await ref.read(authControllerProvider.notifier).logout();
    if (context.mounted) context.go(RouteNames.login);
  }

  static String _message(Object error) =>
      error is AppException ? error.message : 'Something went wrong. Please try again.';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final usersAsync = ref.watch(superadminAllUsersProvider);
    final ridesAsync = ref.watch(superadminAllRidesProvider);
    final requestsAsync = ref.watch(superadminAllRequestsProvider);
    final postsAsync = ref.watch(superadminAllPostsProvider);
    final actions = ref.read(superadminActionsControllerProvider);
    final admin = ref.watch(authControllerProvider.select((auth) => auth.user));
    final listPadding = EdgeInsets.fromLTRB(16, 16, 16, 30 + MediaQuery.paddingOf(context).bottom);

    String count<T>(AsyncValue<List<T>> value, [bool Function(T)? where]) {
      final items = value.valueOrNull;
      if (items == null) return '—';
      return '${where == null ? items.length : items.where(where).length}';
    }

    return DefaultTabController(
      length: 4,
      child: Scaffold(
        backgroundColor: context.appColors.background,
        body: Column(
          children: [
            _AdminHeader(
              subtitle: admin == null ? 'Superadmin' : 'Signed in as ${admin.email.isNotEmpty ? admin.email : admin.name}',
              onLogout: () => _logout(context, ref),
              stats: [
                (value: count(usersAsync), label: 'Riders'),
                (value: count(ridesAsync), label: 'Rides'),
                (value: count(requestsAsync, (RideRequest r) => r.status == RideRequestStatus.pending), label: 'Pending'),
                (value: count(postsAsync), label: 'Posts'),
              ],
            ),
            Expanded(
              child: MediaQuery.removePadding(
                context: context,
                removeTop: true,
                child: TabBarView(
                  children: [
                    usersAsync.when(
                      loading: () => const LoadingWidget(),
                      error: (e, st) => AppErrorWidget(message: _message(e), onRetry: () => ref.invalidate(superadminAllUsersProvider)),
                      data: (users) {
                        if (users.isEmpty) {
                          return const EmptyState(icon: Icons.people_outline, title: 'No riders', message: 'Riders will show up here.');
                        }
                        return ListView.separated(
                          padding: listPadding,
                          itemCount: users.length,
                          separatorBuilder: (_, _) => const SizedBox(height: 10),
                          itemBuilder: (context, index) {
                            final user = users[index];
                            return SuperadminUserRow(
                              user: user,
                              onTap: () => context.push(RouteNames.userProfilePath(user.id)),
                              onRemove: () async {
                                final confirmed = await _confirm(
                                  context,
                                  title: 'Remove ${user.name}?',
                                  message: 'This rider will be removed from Yatrix.',
                                  action: 'Remove',
                                );
                                if (confirmed && context.mounted) await runOrShowError(context, () => actions.removeUser(user.id));
                              },
                            );
                          },
                        );
                      },
                    ),
                    ridesAsync.when(
                      loading: () => const LoadingWidget(),
                      error: (e, st) => AppErrorWidget(message: _message(e), onRetry: () => ref.invalidate(superadminAllRidesProvider)),
                      data: (rides) {
                        if (rides.isEmpty) {
                          return const EmptyState(icon: Icons.pedal_bike_outlined, title: 'No rides', message: 'Rides will show up here.');
                        }
                        return ListView.separated(
                          padding: listPadding,
                          itemCount: rides.length,
                          separatorBuilder: (_, _) => const SizedBox(height: 10),
                          itemBuilder: (context, index) {
                            final ride = rides[index];
                            return SuperadminRideRow(
                              ride: ride,
                              onTap: () => context.push(RouteNames.rideDetailsPath(ride.id)),
                              onDelete: () async {
                                final confirmed = await _confirm(
                                  context,
                                  title: 'Delete "${ride.title}"?',
                                  message: 'This ride will be removed for everyone.',
                                  action: 'Delete',
                                );
                                if (confirmed && context.mounted) await runOrShowError(context, () => actions.deleteRide(ride.id));
                              },
                            );
                          },
                        );
                      },
                    ),
                    requestsAsync.when(
                      loading: () => const LoadingWidget(),
                      error: (e, st) => AppErrorWidget(message: _message(e), onRetry: () => ref.invalidate(superadminAllRequestsProvider)),
                      data: (requests) {
                        if (requests.isEmpty) {
                          return const EmptyState(icon: Icons.inbox_outlined, title: 'No requests', message: 'Join requests will show up here.');
                        }
                        return ListView.separated(
                          padding: listPadding,
                          itemCount: requests.length,
                          separatorBuilder: (_, _) => const SizedBox(height: 10),
                          itemBuilder: (context, index) {
                            final request = requests[index];
                            return _RequestRow(
                              request: request,
                              onTap: () => context.push(RouteNames.rideDetailsPath(request.rideId)),
                              onApprove: () => runOrShowError(context, () => actions.approveRequest(request.id)),
                              onDecline: () async {
                                final confirmed = await _confirm(
                                  context,
                                  title: 'Decline request?',
                                  message: '${request.userName} will be told their request to join "${request.rideTitle}" was declined.',
                                  action: 'Decline',
                                );
                                if (confirmed && context.mounted) await runOrShowError(context, () => actions.declineRequest(request.id));
                              },
                            );
                          },
                        );
                      },
                    ),
                    postsAsync.when(
                      loading: () => const LoadingWidget(),
                      error: (e, st) => AppErrorWidget(message: _message(e), onRetry: () => ref.invalidate(superadminAllPostsProvider)),
                      data: (posts) {
                        if (posts.isEmpty) {
                          return const EmptyState(icon: Icons.groups_outlined, title: 'No posts', message: 'Community posts will show up here.');
                        }
                        return ListView.separated(
                          padding: listPadding,
                          itemCount: posts.length,
                          separatorBuilder: (_, _) => const SizedBox(height: 10),
                          itemBuilder: (context, index) {
                            final post = posts[index];
                            return SuperadminPostRow(
                              post: post,
                              onDelete: () async {
                                final confirmed = await _confirm(
                                  context,
                                  title: 'Delete this post?',
                                  message: 'This post and its comments will be removed.',
                                  action: 'Delete',
                                );
                                if (confirmed && context.mounted) await runOrShowError(context, () => actions.deletePost(post.id));
                              },
                            );
                          },
                        );
                      },
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The admin console's header: the brand curve in a dark slate, so it is
/// never mistaken for the rider app, with the totals and the tabs inside.
class _AdminHeader extends StatelessWidget {
  final String subtitle;
  final VoidCallback onLogout;
  final List<({String value, String label})> stats;

  const _AdminHeader({required this.subtitle, required this.onLogout, required this.stats});

  static const _slate = [Color(0xFF1D3A40), Color(0xFF13272D), Color(0xFF0F1E24)];

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(begin: Alignment(-0.9, -1), end: Alignment(0.9, 1), colors: _slate),
          borderRadius: BorderRadius.vertical(bottom: Radius.circular(BrandBarMetrics.radius)),
          boxShadow: [BoxShadow(color: Color(0x5516232B), blurRadius: 30, offset: Offset(0, 16), spreadRadius: -18)],
        ),
        child: ClipRRect(
          borderRadius: const BorderRadius.vertical(bottom: Radius.circular(BrandBarMetrics.radius)),
          child: Stack(
            children: [
              const Positioned(left: 0, right: 0, bottom: 0, height: 80, child: BrandRidge(opacity: 0.06)),
              const Positioned(right: -60, top: -80, child: BrandGlow(size: 240, opacity: 0.12)),
              Padding(
                padding: EdgeInsets.fromLTRB(22, top + 8, 12, 18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Semantics(
                            header: true,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const SizedBox(height: 4),
                                FittedBox(
                                  fit: BoxFit.scaleDown,
                                  alignment: Alignment.centerLeft,
                                  child: Text(
                                    'Superadmin Dashboard',
                                    maxLines: 1,
                                    style: AppTextStyles.headlineMd.copyWith(
                                      color: Colors.white,
                                      fontSize: 26,
                                      letterSpacing: -0.8,
                                      height: 1.15,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  subtitle,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTextStyles.labelSm.copyWith(
                                    color: Colors.white.withValues(alpha: 0.78),
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        BrandBarButton(icon: Icons.logout_rounded, tooltip: 'Log out', onPressed: onLogout),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Padding(
                      padding: const EdgeInsets.only(right: 10),
                      child: Row(
                        children: [
                          for (var i = 0; i < stats.length; i++) ...[
                            if (i > 0) const SizedBox(width: 8),
                            Expanded(child: _KpiTile(value: stats[i].value, label: stats[i].label)),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    const Padding(padding: EdgeInsets.only(right: 10), child: _GlassTabs()),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _KpiTile extends StatelessWidget {
  final String value;
  final String label;

  const _KpiTile({required this.value, required this.label});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: '$label: $value',
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
        ),
        child: Column(
          children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                value,
                maxLines: 1,
                style: AppTextStyles.titleLg.copyWith(color: Colors.white, fontSize: 19, fontWeight: FontWeight.w800, height: 1.2),
              ),
            ),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                label,
                maxLines: 1,
                style: AppTextStyles.labelSm.copyWith(color: Colors.white.withValues(alpha: 0.72), fontSize: 11.5),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The four lists as a frosted segmented control; the selected tab is a
/// white pill.
class _GlassTabs extends StatelessWidget {
  const _GlassTabs();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(14),
      ),
      child: TabBar(
        indicator: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(11)),
        indicatorSize: TabBarIndicatorSize.tab,
        dividerHeight: 0,
        labelPadding: EdgeInsets.zero,
        labelColor: AppColors.textPrimary,
        unselectedLabelColor: Colors.white.withValues(alpha: 0.8),
        labelStyle: AppTextStyles.labelLg.copyWith(fontSize: 13, fontWeight: FontWeight.w800),
        unselectedLabelStyle: AppTextStyles.labelLg.copyWith(fontSize: 13, fontWeight: FontWeight.w700),
        overlayColor: WidgetStatePropertyAll(Colors.white.withValues(alpha: 0.08)),
        splashBorderRadius: BorderRadius.circular(11),
        tabs: const [
          Tab(height: 40, text: 'Riders'),
          Tab(height: 40, text: 'Rides'),
          Tab(height: 40, text: 'Requests'),
          Tab(height: 40, text: 'Posts'),
        ],
      ),
    );
  }
}

class _RequestRow extends StatelessWidget {
  final RideRequest request;
  final VoidCallback onTap;
  final VoidCallback onApprove;
  final VoidCallback onDecline;

  const _RequestRow({required this.request, required this.onTap, required this.onApprove, required this.onDecline});

  @override
  Widget build(BuildContext context) {
    final pending = request.status == RideRequestStatus.pending;
    final tone = switch (request.status) {
      RideRequestStatus.pending => PillTone.warning,
      RideRequestStatus.approved => PillTone.success,
      RideRequestStatus.declined => PillTone.error,
    };
    return SuperadminRowCard(
      onTap: onTap,
      leading: AppAvatar(imageUrl: request.userAvatarUrl, name: request.userName, size: 44),
      title: request.userName,
      meta: 'Wants to join "${request.rideTitle}"',
      extra: Align(
        alignment: Alignment.centerLeft,
        child: StatusPill(label: request.status.label, tone: tone, height: 24),
      ),
      actions: [
        if (pending) ...[
          SuperadminActionButton(
            icon: Icons.check_rounded,
            tooltip: 'Approve',
            tone: SuperadminActionTone.approve,
            onPressed: onApprove,
          ),
          SuperadminActionButton(icon: Icons.close_rounded, tooltip: 'Decline', onPressed: onDecline),
        ],
      ],
    );
  }
}

/// Confirms a removal: a red warning tile, what will happen, and a red
/// action button named after the action.
class _ConfirmDialog extends StatelessWidget {
  final String title;
  final String message;
  final String action;

  const _ConfirmDialog({required this.title, required this.message, required this.action});

  @override
  Widget build(BuildContext context) {
    final tokens = context.appColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return AlertDialog(
      title: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color: isDark ? AppColors.errorDark.withValues(alpha: 0.28) : AppColors.errorLight,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Icon(Icons.error_outline_rounded, size: 26, color: isDark ? AppColors.error : AppColors.errorDark),
          ),
          const SizedBox(height: 14),
          Text(title),
        ],
      ),
      content: Text(message),
      actionsPadding: const EdgeInsets.fromLTRB(24, 4, 24, 24),
      actions: [
        Row(
          children: [
            Expanded(
              child: OutlinedButton(
                onPressed: () => Navigator.of(context).pop(false),
                style: OutlinedButton.styleFrom(minimumSize: const Size(0, 48)),
                child: const Text('Cancel'),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: FilledButton(
                onPressed: () => Navigator.of(context).pop(true),
                style: FilledButton.styleFrom(
                  minimumSize: const Size(0, 48),
                  backgroundColor: AppColors.errorDark,
                  foregroundColor: Colors.white,
                  disabledBackgroundColor: tokens.surfaceAlt,
                ),
                child: Text(action),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
