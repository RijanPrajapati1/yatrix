import 'dart:io';

import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_colors_ext.dart';
import '../../../../app/theme/app_text_styles.dart';
import '../../../../shared/widgets/app_network_image.dart';
import '../../domain/journey.dart';

IconData stopIcon(StopKind kind) => switch (kind) {
      StopKind.note => Icons.sticky_note_2_outlined,
      StopKind.photo => Icons.photo_camera_outlined,
      StopKind.place => Icons.place_outlined,
    };

/// Accent of a stop kind: violet notes, blue photos, orange places. Dark
/// shades, so they read as icon colors on the pale tints.
Color stopColor(StopKind kind) => switch (kind) {
      StopKind.note => AppColors.violet,
      StopKind.photo => AppColors.infoDark,
      StopKind.place => AppColors.secondaryDark,
    };

/// The pale tile behind a stop's icon, in either theme.
Color stopTint(BuildContext context, StopKind kind) {
  final isDark = Theme.of(context).brightness == Brightness.dark;
  if (isDark) return stopColor(kind).withValues(alpha: 0.24);
  return switch (kind) {
    StopKind.note => AppColors.violetLight,
    StopKind.photo => AppColors.infoLight,
    StopKind.place => AppColors.secondaryLight,
  };
}

/// Icon color on [stopTint]: the dark shade in light mode, a lighter one in dark.
Color stopIconColor(BuildContext context, StopKind kind) {
  final isDark = Theme.of(context).brightness == Brightness.dark;
  return isDark ? Color.lerp(stopColor(kind), Colors.white, 0.5)! : stopColor(kind);
}

/// One stop in the timeline: a note, a photo or a named place.
class JourneyStopCard extends StatelessWidget {
  final JourneyStop stop;
  final VoidCallback? onDelete;

  const JourneyStopCard({super.key, required this.stop, this.onDelete});

  @override
  Widget build(BuildContext context) {
    final tokens = context.appColors;
    final time = DateFormat('h:mm a').format(stop.recordedAt.toLocal());
    final (IconData syncIcon, String syncLabel) = switch (stop.syncStatus) {
      SyncStatus.synced => (Icons.cloud_done_outlined, 'Synced'),
      SyncStatus.failed => (Icons.error_outline_rounded, stop.lastError ?? 'Upload failed, will retry'),
      _ => (Icons.cloud_upload_outlined, 'Waiting to upload'),
    };
    final headline = [stop.placeName, stop.title].whereType<String>().where((s) => s.trim().isNotEmpty).toList();
    final body = stop.text?.trim().isNotEmpty == true ? stop.text! : null;
    final metaStyle = AppTextStyles.bodySm.copyWith(color: tokens.textMuted, fontSize: 12, fontWeight: FontWeight.w600);

    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (stop.kind == StopKind.photo) _Photo(stop: stop),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 4, 12),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(color: stopTint(context, stop.kind), borderRadius: BorderRadius.circular(13)),
              child: Icon(stopIcon(stop.kind), size: 20, color: stopIconColor(context, stop.kind)),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  for (final line in headline)
                    Text(
                      line,
                      style: AppTextStyles.labelLg.copyWith(color: tokens.textPrimary, fontSize: 14.5, fontWeight: FontWeight.w700),
                    ),
                  if (body != null) ...[
                    if (headline.isNotEmpty) const SizedBox(height: 2),
                    Text(
                      body,
                      style: AppTextStyles.bodyMd.copyWith(
                        color: headline.isEmpty ? tokens.textPrimary : tokens.textSecondary,
                        fontWeight: headline.isEmpty ? FontWeight.w600 : FontWeight.w400,
                        fontSize: 14,
                        height: 1.45,
                      ),
                    ),
                  ],
                  const SizedBox(height: 3),
                  Row(children: [
                    Flexible(child: Text('${stop.kind.label} · $time', style: metaStyle)),
                    const SizedBox(width: 6),
                    Tooltip(
                      message: syncLabel,
                      child: Icon(
                        syncIcon,
                        size: 15,
                        color: stop.syncStatus == SyncStatus.failed ? AppColors.errorDark : tokens.textMuted,
                      ),
                    ),
                  ]),
                ]),
              ),
            ),
            if (onDelete != null)
              IconButton(
                tooltip: 'Delete stop',
                color: tokens.textMuted,
                icon: const Icon(Icons.delete_outline_rounded, size: 20),
                onPressed: onDelete,
              )
            else
              const SizedBox(width: 8),
          ]),
        ),
      ]),
    );
  }
}

/// Shows the file on this phone while it exists (works offline and before the
/// upload finishes), otherwise the uploaded copy.
class _Photo extends StatelessWidget {
  final JourneyStop stop;
  const _Photo({required this.stop});

  @override
  Widget build(BuildContext context) {
    final path = stop.photoPath;
    final Widget image;
    if (path != null && File(path).existsSync()) {
      image = Image.file(File(path), fit: BoxFit.cover);
    } else {
      // The uploaded copy, or the app's photo fallback when there is none.
      image = AppNetworkImage(url: stop.photoUrl, fallbackIcon: Icons.photo_camera_outlined);
    }
    return AspectRatio(aspectRatio: 4 / 3, child: image);
  }
}
