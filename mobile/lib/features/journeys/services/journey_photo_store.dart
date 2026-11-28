import 'dart:io';

import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';

/// Keeps picked photos in the app's own storage. The picker's temporary file
/// can be deleted by the OS at any time, but a photo must survive until it has
/// been uploaded (possibly days later, back online).
class JourneyPhotoStore {
  Future<String> save(XFile file) async {
    final base = await getApplicationDocumentsDirectory();
    final dir = Directory(p.join(base.path, 'journey_photos'));
    await dir.create(recursive: true);
    final ext = p.extension(file.name).isEmpty ? '.jpg' : p.extension(file.name);
    final dest = p.join(dir.path, '${const Uuid().v4()}$ext');
    await file.saveTo(dest);
    return dest;
  }
}
