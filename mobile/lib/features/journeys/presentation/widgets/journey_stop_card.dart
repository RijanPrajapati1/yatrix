import 'dart:io';

import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/theme/app_dimensions.dart';
import '../../domain/journey.dart';

IconData stopIcon(StopKind kind) => switch (kind) {
      StopKind.note => Icons.sticky_note_2_outlined,
      StopKind.photo => Icons.photo_camera_outlined,
      StopKind.place => Icons.place_outlined,
    };

/// One stop in the timeline: a note, a photo or a named place.
class JourneyStopCard extends StatelessWidget {
  final JourneyStop stop;
  final VoidCallback? onDelete;

  const JourneyStopCard({super.key, required this.stop, this.onDelete});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final time = DateFormat('h:mm a').format(stop.recordedAt.toLocal());
    final (IconData syncIcon, String syncLabel) = switch (stop.syncStatus) {
      SyncStatus.synced => (Icons.cloud_done_outlined, 'Synced'),
      SyncStatus.failed => (Icons.error_outline, stop.lastError ?? 'Upload failed, will retry'),
      _ => (Icons.cloud_upload_outlined, 'Waiting to upload'),
    };

    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (stop.kind == StopKind.photo) _Photo(stop: stop),
        Padding(
          padding: const EdgeInsets.all(AppDimensions.spaceSm),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Icon(stopIcon(stop.kind), size: 16, color: theme.colorScheme.primary),
              const SizedBox(width: 6),
              Text(stop.kind.label, style: theme.textTheme.labelMedium),
              const SizedBox(width: 8),
              Text(time, style: theme.textTheme.bodySmall?.copyWith(color: theme.hintColor)),
              const Spacer(),
              Tooltip(
                message: syncLabel,
                child: Icon(syncIcon, size: 16, color: stop.syncStatus == SyncStatus.failed ? theme.colorScheme.error : theme.hintColor),
              ),
              if (onDelete != null)
                IconButton(
                  visualDensity: VisualDensity.compact,
                  tooltip: 'Delete stop',
                  icon: const Icon(Icons.delete_outline, size: 18),
                  onPressed: onDelete,
                ),
            ]),
            if (stop.placeName != null) ...[
              const SizedBox(height: 4),
              Text(stop.placeName!, style: theme.textTheme.titleSmall),
            ],
            if (stop.title != null) Text(stop.title!, style: theme.textTheme.titleSmall),
            if (stop.text != null) ...[
              const SizedBox(height: 4),
              Text(stop.text!),
            ],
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
    } else if (stop.photoUrl != null) {
      image = Image.network(stop.photoUrl!, fit: BoxFit.cover, errorBuilder: (_, _, _) => const _PhotoPlaceholder());
    } else {
      image = const _PhotoPlaceholder();
    }
    return AspectRatio(aspectRatio: 4 / 3, child: image);
  }
}

class _PhotoPlaceholder extends StatelessWidget {
  const _PhotoPlaceholder();

  @override
  Widget build(BuildContext context) => Container(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        alignment: Alignment.center,
        child: const Icon(Icons.image_not_supported_outlined),
      );
}
