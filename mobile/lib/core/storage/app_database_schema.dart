import 'package:sqflite/sqflite.dart';

import '../../features/journeys/data/journey_local_datasource.dart';
import '../../features/pulse/data/activity_local_datasource.dart';

/// The on-device database shared by Pulse (v1) and Journeys (v2).
///
/// Bumping the version with an `onUpgrade` step keeps everything already
/// recorded: upgrading from v1 only adds the journey tables.
class AppDatabaseSchema {
  AppDatabaseSchema._();

  static const version = 2;

  static Future<void> onConfigure(Database db) => ActivityLocalDataSource.onConfigure(db);

  static Future<void> onCreate(Database db, int version) async {
    await ActivityLocalDataSource.onCreate(db, version);
    await JourneyLocalDataSource.createTables(db);
  }

  static Future<void> onUpgrade(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 2) await JourneyLocalDataSource.createTables(db);
  }
}
