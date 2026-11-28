import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:yatrix/features/pulse/data/activity_local_datasource.dart';

void main() {
  // The schema must create cleanly on a real SQLite engine.
  test('schema creates and an empty history loads', () async {
    sqfliteFfiInit();
    final db = await databaseFactoryFfi.openDatabase(
      inMemoryDatabasePath,
      options: OpenDatabaseOptions(
        version: ActivityLocalDataSource.version,
        onConfigure: ActivityLocalDataSource.onConfigure,
        onCreate: ActivityLocalDataSource.onCreate,
      ),
    );
    addTearDown(db.close);
    expect(await ActivityLocalDataSource(db, 'u').history(), isEmpty);
  });
}
