import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/router/route_names.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_colors_ext.dart';
import '../../../../app/theme/app_text_styles.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/errors/app_exception.dart';
import '../../../../shared/widgets/app_avatar.dart';
import '../../../../shared/widgets/app_error_widget.dart';
import '../../../../shared/widgets/app_logo.dart';
import '../../../../shared/widgets/brand_app_bar.dart';
import '../../../../shared/widgets/loading_widget.dart';
import '../../../authentication/presentation/providers/auth_providers.dart';
import '../../../profile/domain/entities/user_profile.dart';
import '../../../profile/presentation/providers/profile_providers.dart';
import '../../../profile/presentation/widgets/segmented_tabs.dart';
import '../providers/settings_providers.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  Future<void> _confirmLogout(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Log out?'),
        content: const Text('You can always log back in with the same account.'),
        actionsPadding: const EdgeInsets.fromLTRB(24, 4, 24, 24),
        actions: [
          _DialogActions(
            onCancel: () => Navigator.of(context).pop(false),
            confirmLabel: 'Log Out',
            onConfirm: () => Navigator.of(context).pop(true),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await ref.read(authControllerProvider.notifier).logout();
      if (context.mounted) context.go(RouteNames.login);
    }
  }

  static String _message(Object error) =>
      error is AppException ? error.message : 'Something went wrong. Please try again.';

  /// Saves one or more toggles and shows the server's message if it fails.
  Future<void> _save(BuildContext context, Future<void> Function() change) async {
    try {
      await change();
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(_message(e))));
      }
    }
  }

  Future<void> _setThemeMode(WidgetRef ref, ThemeMode mode) async {
    await ref.read(themeModeProvider.notifier).setThemeMode(mode);
    // Keep the account's dark-mode preference in sync (best effort: the theme
    // is applied locally either way).
    try {
      await ref.read(profileControllerProvider).setPreferences(darkModeEnabled: mode == ThemeMode.dark);
    } on AppException {
      // Ignored: offline or server error; the local theme still changed.
    }
  }

  Future<void> _confirmDeleteAccount(BuildContext context, WidgetRef ref) async {
    final password = await showDialog<String>(
      context: context,
      builder: (context) => const _DeleteAccountDialog(),
    );
    if (password == null || !context.mounted) return;
    try {
      await ref.read(profileControllerProvider).deleteAccount(password);
      if (context.mounted) context.go(RouteNames.login);
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(_message(e))));
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final preferencesAsync = ref.watch(userPreferencesProvider);
    final profile = ref.watch(currentUserProfileProvider).valueOrNull;
    final themeMode = ref.watch(themeModeProvider);
    final controller = ref.read(profileControllerProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return BrandScaffold(
      title: 'Settings',
      body: preferencesAsync.when(
        loading: () => const LoadingWidget(),
        error: (e, st) => AppErrorWidget(message: _message(e), onRetry: () => ref.invalidate(userPreferencesProvider)),
        data: (prefs) => ListView(
          padding: EdgeInsets.fromLTRB(20, 0, 20, 32 + MediaQuery.paddingOf(context).bottom),
          children: [
            _AccountCard(profile: profile, onTap: () => context.push(RouteNames.editProfile)),
            const _SectionLabel('Account'),
            _Group(
              children: [
                _NavRow(
                  icon: Icons.person_outline_rounded,
                  tone: _Tone.teal,
                  title: 'Edit Profile',
                  onTap: () => context.push(RouteNames.editProfile),
                ),
              ],
            ),
            const _SectionLabel('Appearance'),
            SegmentedTabs<ThemeMode>(
              tabs: const [
                SegmentedTab(value: ThemeMode.system, label: 'System', icon: Icons.brightness_auto_outlined),
                SegmentedTab(value: ThemeMode.light, label: 'Light', icon: Icons.light_mode_outlined),
                SegmentedTab(value: ThemeMode.dark, label: 'Dark', icon: Icons.dark_mode_outlined),
              ],
              selected: themeMode,
              onChanged: (mode) => _setThemeMode(ref, mode),
            ),
            const _SectionLabel('Notifications'),
            _Group(
              children: [
                _SwitchRow(
                  title: 'Ride reminders',
                  value: prefs.pushRideReminders,
                  onChanged: (v) => _save(context, () => controller.setPreferences(pushRideReminders: v)),
                ),
                _SwitchRow(
                  title: 'Messages',
                  value: prefs.pushMessages,
                  onChanged: (v) => _save(context, () => controller.setPreferences(pushMessages: v)),
                ),
                _SwitchRow(
                  title: 'Community activity',
                  value: prefs.pushCommunityActivity,
                  onChanged: (v) => _save(context, () => controller.setPreferences(pushCommunityActivity: v)),
                ),
              ],
            ),
            const _SectionLabel('Privacy'),
            _Group(
              children: [
                _SwitchRow(
                  title: 'Make my profile visible to other riders',
                  value: prefs.publicProfile,
                  onChanged: (v) => _save(context, () => controller.setPreferences(publicProfile: v)),
                ),
                _SwitchRow(
                  title: 'Show riding stats',
                  value: prefs.showRidingStats,
                  onChanged: (v) => _save(context, () => controller.setPreferences(showRidingStats: v)),
                ),
              ],
            ),
            const _SectionLabel('Activities'),
            _Group(
              children: [
                _NavRow(
                  icon: Icons.monitor_heart_outlined,
                  tone: _Tone.orange,
                  title: 'Pulse',
                  subtitle: 'Track walks, runs and rides, even offline',
                  onTap: () => context.push(RouteNames.pulse),
                ),
                _NavRow(
                  icon: Icons.route_rounded,
                  tone: _Tone.violet,
                  title: 'Journeys',
                  subtitle: 'Map your trips with photos and places',
                  onTap: () => context.push(RouteNames.journeys),
                ),
              ],
            ),
            const _SectionLabel('Support'),
            _Group(
              children: [
                _NavRow(
                  icon: Icons.help_outline_rounded,
                  tone: _Tone.info,
                  title: 'Help & Support',
                  onTap: () => _showHelpSheet(context),
                ),
                _NavRow(
                  icon: Icons.chat_bubble_outline_rounded,
                  tone: _Tone.info,
                  title: 'Send feedback',
                  subtitle: 'Report a bug or share an idea',
                  onTap: () => context.push(RouteNames.feedback),
                ),
                _NavRow(
                  icon: Icons.info_outline_rounded,
                  tone: _Tone.info,
                  title: 'About ${AppConstants.appName}',
                  trailing: Text(
                    'v${_shortVersion()}',
                    style: AppTextStyles.bodySm.copyWith(color: context.appColors.textMuted, fontSize: 13),
                  ),
                  onTap: () => _showAbout(context),
                ),
              ],
            ),
            const SizedBox(height: 22),
            OutlinedButton.icon(
              onPressed: () => _confirmLogout(context, ref),
              icon: const Icon(Icons.logout_rounded, size: 20),
              label: const Text('Log Out'),
            ),
            const SizedBox(height: 8),
            TextButton.icon(
              onPressed: () => _confirmDeleteAccount(context, ref),
              style: TextButton.styleFrom(
                foregroundColor: isDark ? AppColors.error : AppColors.errorDark,
                minimumSize: const Size.fromHeight(48),
              ),
              icon: const Icon(Icons.delete_forever_outlined, size: 20),
              label: const Text('Delete Account'),
            ),
          ],
        ),
      ),
    );
  }
}

/// "1.0.0" from "1.0.0+1": riders do not need the build number.
String _shortVersion() => AppConstants.appVersion.split('+').first;

/// The signed-in rider at the top of Settings, tucked into the curve; opens
/// Edit Profile.
class _AccountCard extends StatelessWidget {
  final UserProfile? profile;
  final VoidCallback onTap;

  const _AccountCard({required this.profile, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final tokens = context.appColors;
    final p = profile;
    final details = p == null ? '' : [if (p.email.isNotEmpty) p.email, if (p.location.isNotEmpty) p.location].join(' · ');
    return Card(
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: BorderSide(color: tokens.border.withValues(alpha: 0.6)),
      ),
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
          child: Row(
            children: [
              AppAvatar(imageUrl: p?.avatarUrl, name: p?.name ?? '', size: 52),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      p?.name ?? 'Your account',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.titleMd.copyWith(color: tokens.textPrimary, fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      details.isEmpty ? 'Edit your profile' : details,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.bodySm.copyWith(color: tokens.textMuted, fontSize: 13),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right_rounded, color: tokens.textMuted),
            ],
          ),
        ),
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  final String label;

  const _SectionLabel(this.label);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(6, 24, 6, 8),
      child: Semantics(
        header: true,
        child: Text(
          label.toUpperCase(),
          style: AppTextStyles.caption.copyWith(
            color: context.appColors.textMuted,
            fontSize: 12,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.9,
          ),
        ),
      ),
    );
  }
}

/// A white card of rows with hairlines between them.
class _Group extends StatelessWidget {
  final List<Widget> children;

  const _Group({required this.children});

  @override
  Widget build(BuildContext context) {
    final divider = context.appColors.divider;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0) Divider(height: 1, thickness: 1, indent: 16, endIndent: 16, color: divider),
            children[i],
          ],
        ],
      ),
    );
  }
}

enum _Tone { teal, orange, violet, info }

class _NavRow extends StatelessWidget {
  final IconData icon;
  final _Tone tone;
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final VoidCallback onTap;

  const _NavRow({
    required this.icon,
    required this.tone,
    required this.title,
    this.subtitle,
    this.trailing,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = context.appColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final (Color fg, Color bg) = switch (tone) {
      _Tone.teal => (AppColors.primaryDark, AppColors.primaryLight),
      _Tone.orange => (AppColors.secondaryDark, AppColors.secondaryLight),
      _Tone.violet => (AppColors.violet, AppColors.violetLight),
      _Tone.info => (AppColors.infoDark, AppColors.infoLight),
    };
    return InkWell(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 60),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          child: Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: isDark ? fg.withValues(alpha: 0.28) : bg,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, size: 20, color: isDark ? Color.lerp(fg, Colors.white, 0.55) : fg),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      title,
                      style: AppTextStyles.labelLg.copyWith(color: tokens.textPrimary, fontSize: 15, fontWeight: FontWeight.w700),
                    ),
                    if (subtitle != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Text(
                          subtitle!,
                          style: AppTextStyles.bodySm.copyWith(color: tokens.textMuted, fontSize: 12.5),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              trailing ?? Icon(Icons.chevron_right_rounded, color: tokens.textMuted),
            ],
          ),
        ),
      ),
    );
  }
}

class _SwitchRow extends StatelessWidget {
  final String title;
  final bool value;
  final ValueChanged<bool> onChanged;

  const _SwitchRow({required this.title, required this.value, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return SwitchListTile(
      title: Text(
        title,
        style: AppTextStyles.labelLg.copyWith(
          color: context.appColors.textPrimary,
          fontSize: 15,
          fontWeight: FontWeight.w700,
        ),
      ),
      value: value,
      onChanged: onChanged,
      contentPadding: const EdgeInsets.only(left: 16, right: 10),
      minTileHeight: 60,
    );
  }
}

/// Cancel and a confirm button side by side, for the confirmation dialogs.
class _DialogActions extends StatelessWidget {
  final VoidCallback onCancel;
  final String confirmLabel;
  final VoidCallback? onConfirm;

  /// Red confirm button for a destructive action.
  final bool destructive;

  const _DialogActions({
    required this.onCancel,
    required this.confirmLabel,
    required this.onConfirm,
    this.destructive = false,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = context.appColors;
    final confirmBackground = destructive ? AppColors.errorDark : tokens.textPrimary;
    final confirmForeground = destructive ? Colors.white : tokens.surface;
    return Row(
      children: [
        Expanded(
          child: OutlinedButton(
            onPressed: onCancel,
            style: OutlinedButton.styleFrom(minimumSize: const Size(0, 48)),
            child: const Text('Cancel'),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: FilledButton(
            onPressed: onConfirm,
            style: FilledButton.styleFrom(
              minimumSize: const Size(0, 48),
              backgroundColor: confirmBackground,
              foregroundColor: confirmForeground,
              disabledBackgroundColor: tokens.surfaceAlt,
              disabledForegroundColor: tokens.textMuted,
            ),
            child: Text(confirmLabel),
          ),
        ),
      ],
    );
  }
}

/// Asks for the password before permanently deleting the account. Pops the
/// entered password, or null when cancelled.
class _DeleteAccountDialog extends StatefulWidget {
  const _DeleteAccountDialog();

  @override
  State<_DeleteAccountDialog> createState() => _DeleteAccountDialogState();
}

class _DeleteAccountDialogState extends State<_DeleteAccountDialog> {
  final _passwordController = TextEditingController();

  @override
  void dispose() {
    _passwordController.dispose();
    super.dispose();
  }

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
          const Text('Delete account?'),
        ],
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'This permanently removes your account and everything you own: rides, posts, groups and messages. '
            'Enter your password to confirm.',
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _passwordController,
            obscureText: true,
            autofocus: true,
            autofillHints: const [AutofillHints.password],
            decoration: InputDecoration(
              labelText: 'Password',
              hintText: 'Enter your password',
              prefixIcon: Icon(Icons.lock_outline_rounded, color: tokens.textMuted),
            ),
            onChanged: (_) => setState(() {}),
          ),
        ],
      ),
      actionsPadding: const EdgeInsets.fromLTRB(24, 4, 24, 24),
      actions: [
        _DialogActions(
          onCancel: () => Navigator.of(context).pop(),
          confirmLabel: 'Delete',
          destructive: true,
          onConfirm: _passwordController.text.isEmpty ? null : () => Navigator.of(context).pop(_passwordController.text),
        ),
      ],
    );
  }
}

/// The app's name, tagline and version, with the open-source licenses.
void _showAbout(BuildContext context) {
  showDialog<void>(
    context: context,
    builder: (dialogContext) {
      final tokens = dialogContext.appColors;
      return AlertDialog(
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ClipRRect(borderRadius: BorderRadius.circular(20), child: const AppLogo(size: 64)),
            const SizedBox(height: 14),
            Text(
              AppConstants.appName,
              style: AppTextStyles.headlineMd.copyWith(color: tokens.textPrimary, fontSize: 20),
            ),
            const SizedBox(height: 4),
            Text(
              '${AppConstants.appTagline}\nVersion ${_shortVersion()}',
              textAlign: TextAlign.center,
              style: AppTextStyles.bodyMd.copyWith(color: tokens.textSecondary, height: 1.5),
            ),
          ],
        ),
        actionsPadding: const EdgeInsets.fromLTRB(24, 0, 24, 20),
        actions: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              OutlinedButton(
                onPressed: () => Navigator.of(dialogContext).pop(),
                style: OutlinedButton.styleFrom(minimumSize: const Size(0, 46)),
                child: const Text('Close'),
              ),
              const SizedBox(height: 4),
              TextButton(
                onPressed: () => showLicensePage(
                  context: dialogContext,
                  applicationName: AppConstants.appName,
                  applicationVersion: AppConstants.appVersion,
                  applicationLegalese: AppConstants.appTagline,
                ),
                style: TextButton.styleFrom(minimumSize: const Size(0, 44)),
                child: const Text('View licenses'),
              ),
            ],
          ),
        ],
      );
    },
  );
}

const _faqs = [
  (
    q: 'How do I join a ride?',
    a: 'Open the ride and tap Request to Join. The organizer gets your request, '
        "and you'll get a notification as soon as they approve it.",
  ),
  (
    q: 'How do I create a ride?',
    a: 'Tap the + button in the middle of the bottom bar. Add a title, meeting point, '
        'date and time, and riders nearby can ask to join.',
  ),
  (
    q: 'Can I leave a ride after joining?',
    a: "Yes. Open the ride and tap You're Going · Leave Ride. The organizer is told you're out.",
  ),
  (
    q: 'How do I share a place?',
    a: 'Tap Share place on Home, or Share a place in Explore. Pin it on the map and add photos and tips.',
  ),
  (
    q: 'Who can see my profile?',
    a: 'Use the Privacy switch in Settings to choose whether other riders can see your profile, '
        'and Show riding stats to hide your numbers.',
  ),
];

/// Short FAQ with a way to reach the team through the feedback form.
void _showHelpSheet(BuildContext context) {
  showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (sheetContext) {
      final tokens = sheetContext.appColors;
      final isDark = Theme.of(sheetContext).brightness == Brightness.dark;
      return SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(sheetContext).height * 0.85),
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
            children: [
              Semantics(
                header: true,
                child: Text(
                  'Help & Support',
                  style: AppTextStyles.headlineMd.copyWith(color: tokens.textPrimary, fontSize: 20),
                ),
              ),
              const SizedBox(height: 8),
              for (var i = 0; i < _faqs.length; i++) ...[
                if (i > 0) Divider(height: 1, color: tokens.divider),
                ExpansionTile(
                  tilePadding: EdgeInsets.zero,
                  minTileHeight: 54,
                  childrenPadding: const EdgeInsets.only(bottom: 14),
                  expandedAlignment: Alignment.centerLeft,
                  shape: const Border(),
                  collapsedShape: const Border(),
                  iconColor: tokens.textPrimary,
                  collapsedIconColor: tokens.textSecondary,
                  title: Text(
                    _faqs[i].q,
                    style: AppTextStyles.labelLg.copyWith(color: tokens.textPrimary, fontSize: 15, fontWeight: FontWeight.w700),
                  ),
                  children: [
                    Text(
                      _faqs[i].a,
                      style: AppTextStyles.bodyMd.copyWith(color: tokens.textSecondary, height: 1.5),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 14),
              FilledButton.icon(
                onPressed: () {
                  Navigator.of(sheetContext).pop();
                  context.push(RouteNames.feedback);
                },
                style: FilledButton.styleFrom(
                  backgroundColor: tokens.primaryLight,
                  foregroundColor: isDark ? AppColors.primaryBright : AppColors.primaryDark,
                  minimumSize: const Size.fromHeight(52),
                ),
                icon: const Icon(Icons.chat_bubble_outline_rounded, size: 20),
                label: const Text('Still stuck? Message the team'),
              ),
            ],
          ),
        ),
      );
    },
  );
}
