import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/router/route_names.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_colors_ext.dart';
import '../../../../app/theme/app_text_styles.dart';
import '../../../../core/enums/ride_enums.dart';
import '../../../../core/errors/app_exception.dart';
import '../../../../core/extensions/date_time_extensions.dart';
import '../../../../shared/widgets/app_avatar.dart';
import '../../../../shared/widgets/app_bottom_navigation.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/app_error_widget.dart';
import '../../../../shared/widgets/app_network_image.dart';
import '../../../../shared/widgets/brand_app_bar.dart';
import '../../../../shared/widgets/loading_widget.dart';
import '../../../../shared/widgets/mountain_backdrop.dart';
import '../../../../shared/widgets/status_pill.dart';
import '../../../rides/domain/entities/ride.dart';
import '../widgets/follow_list_sheet.dart';
import '../../../messages/presentation/providers/message_providers.dart';
import '../../../rides/presentation/providers/ride_providers.dart';
import '../../domain/entities/user_profile.dart';
import '../providers/profile_providers.dart';
import '../../../authentication/presentation/providers/auth_providers.dart';

/// A rider's profile: the signed-in user's own (the Profile tab, with
/// settings and Edit Profile) or anyone else's (with Follow and Message).
class ProfileScreen extends ConsumerWidget {
  final String userId;

  const ProfileScreen({super.key, required this.userId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profileAsync = ref.watch(profileProvider(userId));
    final profile = profileAsync.valueOrNull;
    final isOwnProfile = userId == ref.watch(currentUserIdProvider) || (profile?.isMe ?? false);
    // The own profile is a tab of the shell: big title, no back button and
    // room for the floating tab bar under the list. Asks this screen's own
    // route, so a sheet opened on top does not turn the tab into a pushed
    // screen.
    final isTab = isOwnProfile && !(ModalRoute.of(context)?.canPop ?? false);

    return BrandScaffold(
      root: isTab,
      leading: isTab ? BrandLeading.none : BrandLeading.auto,
      title: isOwnProfile ? 'My Profile' : 'Rider profile',
      subtitle: profile == null || !isOwnProfile ? null : _subtitle(profile),
      actions: [
        if (isOwnProfile)
          BrandBarButton(
            icon: Icons.settings_outlined,
            tooltip: 'Settings',
            onPressed: () => context.push(RouteNames.settings),
          ),
      ],
      body: profileAsync.when(
        loading: () => const LoadingWidget(),
        error: (e, st) => AppErrorWidget(
          message: _errorMessage(e),
          onRetry: () => ref.invalidate(profileProvider(userId)),
        ),
        data: (profile) => _ProfileBody(profile: profile, isOwnProfile: isOwnProfile, isTab: isTab),
      ),
    );
  }

  static String _subtitle(UserProfile profile) =>
      [if (profile.location.isNotEmpty) profile.location, profile.experienceLevel.label].join(' · ');
}

/// The message to show for a failed request.
String _errorMessage(Object error) =>
    error is AppException ? error.message : 'Something went wrong. Please try again.';

final _counts = NumberFormat.decimalPattern();

class _ProfileBody extends ConsumerWidget {
  final UserProfile profile;
  final bool isOwnProfile;
  final bool isTab;

  const _ProfileBody({required this.profile, required this.isOwnProfile, required this.isTab});

  Future<void> _toggleFollow(BuildContext context, WidgetRef ref) async {
    try {
      await ref.read(profileControllerProvider).toggleFollow(profile.id, isCurrentlyFollowing: profile.isFollowing);
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(_errorMessage(e))));
      }
    }
  }

  Future<void> _message(BuildContext context, WidgetRef ref) async {
    try {
      final conversation = await ref.read(messageActionsControllerProvider).openConversationWith(
            userId: profile.id,
            userName: profile.name,
            userAvatarUrl: profile.avatarUrl,
          );
      if (context.mounted) context.push(RouteNames.conversationPath(conversation.id));
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(_errorMessage(e))));
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tokens = context.appColors;
    final organizedRidesAsync = ref.watch(userOrganizedRidesProvider(profile.id));
    final isPrivate = profile.isPrivate && !isOwnProfile;
    // Hidden stats come back as 0; a dash says "hidden", not "none".
    final statsHidden = profile.statsHidden && !isOwnProfile;
    final bottom = isTab ? bottomBarInset(context) : MediaQuery.paddingOf(context).bottom + 32;

    return RefreshIndicator(
      onRefresh: () async {
        ref.invalidate(profileProvider(profile.id));
        ref.invalidate(userOrganizedRidesProvider(profile.id));
      },
      child: ListView(
        padding: EdgeInsets.only(bottom: bottom),
        children: [
          _CoverAndAvatar(profile: profile),
          const SizedBox(height: 12),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Column(
              children: [
                Text(
                  profile.name,
                  textAlign: TextAlign.center,
                  style: AppTextStyles.displayLg.copyWith(color: tokens.textPrimary, fontSize: 26, letterSpacing: -0.6),
                ),
                const SizedBox(height: 6),
                _MetaLine(profile: profile, showLocation: !isPrivate),
                if (!isOwnProfile) ...[
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: profile.isFollowing
                            ? AppOutlinedButton(
                                label: 'Following',
                                icon: Icons.check_rounded,
                                onPressed: () => _toggleFollow(context, ref),
                              )
                            : AppButton(
                                label: 'Follow',
                                icon: Icons.person_add_alt_1_outlined,
                                onPressed: () => _toggleFollow(context, ref),
                              ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: AppOutlinedButton(
                          label: 'Message',
                          icon: Icons.chat_bubble_outline_rounded,
                          onPressed: () => _message(context, ref),
                        ),
                      ),
                    ],
                  ),
                ],
                if (profile.bio.isNotEmpty && !isPrivate) ...[
                  SizedBox(height: isOwnProfile ? 10 : 16),
                  Text(
                    profile.bio,
                    textAlign: TextAlign.center,
                    style: AppTextStyles.bodyLg.copyWith(color: tokens.textSecondary, fontSize: 14.5, height: 1.5),
                  ),
                ],
              ],
            ),
          ),
          if (isPrivate)
            _PrivateCard(name: profile.name)
          else ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
              child: _StatsCard(
                stats: [
                  _Stat(value: statsHidden ? '—' : _counts.format(profile.totalRides), label: 'Rides'),
                  _Stat(value: statsHidden ? '—' : _counts.format(profile.completedRides), label: 'Completed'),
                  _Stat(
                    value: _counts.format(profile.followersCount),
                    label: 'Followers',
                    semanticsLabel: 'View followers',
                    onTap: () => showFollowListSheet(context, userId: profile.id, type: FollowListType.followers),
                  ),
                  _Stat(
                    value: _counts.format(profile.followingCount),
                    label: 'Following',
                    semanticsLabel: 'View following',
                    onTap: () => showFollowListSheet(context, userId: profile.id, type: FollowListType.following),
                  ),
                ],
              ),
            ),
          ],
          if (isOwnProfile)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
              child: AppOutlinedButton(
                label: 'Edit Profile',
                icon: Icons.edit_outlined,
                onPressed: () => context.push(RouteNames.editProfile),
              ),
            ),
          if (profile.cyclingInterests.isNotEmpty && !isPrivate) ...[
            const _SectionTitle('Cycling interests'),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final interest in profile.cyclingInterests)
                    StatusPill(label: interest, tone: PillTone.teal, height: 34),
                ],
              ),
            ),
          ],
          const _SectionTitle('Rides Organized'),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: organizedRidesAsync.when(
              loading: () => const SizedBox(height: 100, child: LoadingWidget()),
              error: (e, st) => AppErrorWidget(
                message: _errorMessage(e),
                onRetry: () => ref.invalidate(userOrganizedRidesProvider(profile.id)),
              ),
              data: (rides) {
                if (rides.isEmpty) return const _NoRidesCard();
                return Column(
                  children: [
                    for (final ride in rides.take(3)) ...[
                      _OrganizedRideRow(ride: ride, onTap: () => context.push(RouteNames.rideDetailsPath(ride.id))),
                      const SizedBox(height: 12),
                    ],
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

/// The cover tucked into the brand curve, with the avatar overlapping its
/// bottom edge. Riders have no cover photo, so it is the brand's mountain
/// scene.
class _CoverAndAvatar extends StatelessWidget {
  final UserProfile profile;

  const _CoverAndAvatar({required this.profile});

  static const _coverHeight = 150.0;
  static const _avatar = 100.0;
  static const _ring = 4.0;
  static const _overlap = 56.0;

  @override
  Widget build(BuildContext context) {
    final tokens = context.appColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return SizedBox(
      height: _coverHeight - _overlap + _avatar + _ring * 2,
      child: Stack(
        alignment: Alignment.topCenter,
        children: [
          Positioned(
            left: 16,
            right: 16,
            top: 0,
            height: _coverHeight,
            child: Container(
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(24),
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: isDark ? AppColors.brandGradientDark : AppColors.imagePlaceholderGradient,
                ),
                boxShadow: const [
                  BoxShadow(color: Color(0x2916232B), blurRadius: 24, offset: Offset(0, 10), spreadRadius: -8),
                ],
              ),
              child: const Stack(
                fit: StackFit.expand,
                children: [
                  MountainBackdrop(height: 0.62, showSun: true),
                  Positioned(right: -40, top: -60, child: BrandGlow(size: 200)),
                ],
              ),
            ),
          ),
          Positioned(
            top: _coverHeight - _overlap,
            child: Container(
              padding: const EdgeInsets.all(_ring),
              decoration: BoxDecoration(
                color: tokens.background,
                shape: BoxShape.circle,
                boxShadow: const [BoxShadow(color: Color(0x2416232B), blurRadius: 18, offset: Offset(0, 6))],
              ),
              child: AppAvatar(imageUrl: profile.avatarUrl, name: profile.name, size: _avatar),
            ),
          ),
        ],
      ),
    );
  }
}

/// "Kathmandu · [Intermediate]" under the name.
class _MetaLine extends StatelessWidget {
  final UserProfile profile;
  final bool showLocation;

  const _MetaLine({required this.profile, required this.showLocation});

  @override
  Widget build(BuildContext context) {
    final tokens = context.appColors;
    final style = AppTextStyles.bodyMd.copyWith(color: tokens.textMuted, fontSize: 14, fontWeight: FontWeight.w500);
    final hasLocation = showLocation && profile.location.isNotEmpty;
    return Wrap(
      alignment: WrapAlignment.center,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 6,
      runSpacing: 6,
      children: [
        if (hasLocation) ...[
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.location_on_outlined, size: 16, color: tokens.textMuted),
              const SizedBox(width: 4),
              Flexible(child: Text(profile.location, style: style)),
            ],
          ),
          Text('·', style: style),
        ],
        _LevelPill(level: profile.experienceLevel),
      ],
    );
  }
}

/// The experience level, with a hue per level so it reads at a glance.
class _LevelPill extends StatelessWidget {
  final ExperienceLevel level;

  const _LevelPill({required this.level});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final (Color fg, Color bg) = switch (level) {
      ExperienceLevel.beginner => (AppColors.successDark, AppColors.successLight),
      ExperienceLevel.intermediate => (AppColors.primaryDark, AppColors.primaryLight),
      ExperienceLevel.advanced => (AppColors.violet, AppColors.violetLight),
      ExperienceLevel.pro => (AppColors.secondaryDark, AppColors.secondaryLight),
    };
    final text = isDark ? Color.lerp(fg, Colors.white, 0.55)! : fg;
    return Container(
      height: 24,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        color: isDark ? fg.withValues(alpha: 0.3) : bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Center(
        widthFactor: 1,
        child: Text(
          level.label,
          style: AppTextStyles.labelSm.copyWith(color: text, fontSize: 12, fontWeight: FontWeight.w800, height: 1),
        ),
      ),
    );
  }
}

class _Stat {
  final String value;
  final String label;
  final String? semanticsLabel;
  final VoidCallback? onTap;

  const _Stat({required this.value, required this.label, this.semanticsLabel, this.onTap});
}

/// Rides, completed, followers and following in one card; the follow
/// counts open the list of riders.
class _StatsCard extends StatelessWidget {
  final List<_Stat> stats;

  const _StatsCard({required this.stats});

  @override
  Widget build(BuildContext context) {
    final tokens = context.appColors;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var i = 0; i < stats.length; i++) ...[
              if (i > 0) VerticalDivider(width: 1, thickness: 1, indent: 14, endIndent: 14, color: tokens.divider),
              Expanded(child: _StatCell(stat: stats[i])),
            ],
          ],
        ),
      ),
    );
  }
}

class _StatCell extends StatelessWidget {
  final _Stat stat;

  const _StatCell({required this.stat});

  @override
  Widget build(BuildContext context) {
    final tokens = context.appColors;
    final content = Padding(
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 2),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              stat.value,
              maxLines: 1,
              style: AppTextStyles.titleLg.copyWith(color: tokens.textPrimary, fontSize: 20, fontWeight: FontWeight.w800),
            ),
          ),
          const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              stat.label,
              maxLines: 1,
              style: AppTextStyles.labelSm.copyWith(
                color: stat.onTap != null ? tokens.textSecondary : tokens.textMuted,
                fontSize: 12,
              ),
            ),
          ),
        ],
      ),
    );
    if (stat.onTap == null) return content;
    return Semantics(
      button: true,
      label: '${stat.semanticsLabel ?? stat.label}, ${stat.value}',
      excludeSemantics: true,
      child: InkWell(onTap: stat.onTap, child: content),
    );
  }
}

/// Replaces the stats and interests of a rider who keeps their profile
/// private.
class _PrivateCard extends StatelessWidget {
  final String name;

  const _PrivateCard({required this.name});

  @override
  Widget build(BuildContext context) {
    final tokens = context.appColors;
    final first = name.trim().split(RegExp(r'\s+')).first;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 0),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 28),
          child: Column(
            children: [
              Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(color: tokens.surfaceAlt, borderRadius: BorderRadius.circular(22)),
                child: Icon(Icons.lock_outline_rounded, size: 28, color: tokens.textMuted),
              ),
              const SizedBox(height: 14),
              Text(
                'This profile is private',
                textAlign: TextAlign.center,
                style: AppTextStyles.titleMd.copyWith(color: tokens.textPrimary, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 6),
              Text(
                '${first.isEmpty ? 'This rider' : first} keeps their stats and interests to themselves.',
                textAlign: TextAlign.center,
                style: AppTextStyles.bodyMd.copyWith(color: tokens.textSecondary, height: 1.5),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  final String title;

  const _SectionTitle(this.title);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 12),
      child: Semantics(
        header: true,
        child: Text(
          title,
          style: AppTextStyles.titleLg.copyWith(
            color: context.appColors.textPrimary,
            fontSize: 17,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.3,
          ),
        ),
      ),
    );
  }
}

/// A ride this rider organizes: thumbnail, title, day and how many are going.
class _OrganizedRideRow extends StatelessWidget {
  final Ride ride;
  final VoidCallback onTap;

  const _OrganizedRideRow({required this.ride, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final tokens = context.appColors;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(10, 10, 12, 10),
          child: Row(
            children: [
              AppNetworkImage(
                url: ride.imageUrl,
                width: 64,
                height: 64,
                fallbackIcon: ride.rideType.icon,
                borderRadius: BorderRadius.circular(14),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      ride.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.titleMd.copyWith(color: tokens.textPrimary, fontSize: 15, fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${ride.date.relativeDayLabel} · ${ride.participantCount} of ${ride.maxParticipants} going',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.bodySm.copyWith(color: tokens.textMuted, fontSize: 12.5),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Icon(Icons.chevron_right_rounded, color: tokens.textMuted),
            ],
          ),
        ),
      ),
    );
  }
}

class _NoRidesCard extends StatelessWidget {
  const _NoRidesCard();

  @override
  Widget build(BuildContext context) {
    final tokens = context.appColors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
      decoration: BoxDecoration(
        color: tokens.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: tokens.border),
      ),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(color: tokens.primaryLight, borderRadius: BorderRadius.circular(14)),
            child: Icon(Icons.event_note_rounded, size: 22, color: Theme.of(context).colorScheme.primary),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Text(
              'No rides organized yet.',
              style: AppTextStyles.bodyMd.copyWith(color: tokens.textSecondary, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}
