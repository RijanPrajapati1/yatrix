import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart' show databaseFactoryFfi, sqfliteFfiInit;

import '../../../../core/errors/app_exception.dart';
import '../../../authentication/presentation/providers/auth_providers.dart';
import '../../../../core/storage/app_database_schema.dart';
import '../../data/activity_local_datasource.dart';
import '../../data/activity_remote_datasource.dart';
import '../../data/activity_repository.dart';
import '../../domain/activity_record.dart';
import '../../services/activity_recorder.dart';
import '../../services/activity_sync_service.dart';
import '../../../journeys/presentation/providers/journey_providers.dart';

/// The on-device activity database, opened once on first use.
final activityDatabaseProvider = FutureProvider<Database>((ref) async {
  if (kIsWeb) {
    throw UnsupportedError('Activity tracking needs the Android or iOS app. It is not available in the browser.');
  }
  final String path;
  final DatabaseFactory factory;
  if (defaultTargetPlatform == TargetPlatform.android || defaultTargetPlatform == TargetPlatform.iOS) {
    factory = databaseFactory;
    path = p.join(await getDatabasesPath(), 'yatrix_activities.db');
  } else {
    // Linux / Windows / macOS: sqflite has no native plugin there, so use the
    // FFI implementation (handy for developing the app on a desktop).
    sqfliteFfiInit();
    factory = databaseFactoryFfi;
    path = p.join((await getApplicationSupportDirectory()).path, 'yatrix_activities.db');
  }
  final db = await factory.openDatabase(
    path,
    options: OpenDatabaseOptions(
      version: AppDatabaseSchema.version,
      onConfigure: AppDatabaseSchema.onConfigure,
      onCreate: AppDatabaseSchema.onCreate,
      onUpgrade: AppDatabaseSchema.onUpgrade,
    ),
  );
  ref.onDispose(db.close);
  return db;
});

final activityRemoteDataSourceProvider = Provider<ActivityRemoteDataSource>((ref) {
  return ActivityRemoteDataSource(ref.watch(sessionApiClientProvider));
});

/// Scoped to the signed-in user: switching accounts yields a repository that
/// only sees that account's activities.
final activityRepositoryProvider = FutureProvider<ActivityRepository>((ref) async {
  final db = await ref.watch(activityDatabaseProvider.future);
  final userId = ref.watch(currentUserIdProvider);
  return ActivityRepository(ActivityLocalDataSource(db, userId), ref.watch(activityRemoteDataSourceProvider));
});

final activityRecorderProvider = Provider<ActivityRecorder>((ref) {
  return ActivityRecorder(() => ref.read(activityRepositoryProvider.future));
});

final activitySyncServiceProvider = FutureProvider<ActivitySyncService>((ref) async {
  final db = await ref.watch(activityDatabaseProvider.future);
  final userId = ref.watch(currentUserIdProvider);
  return ActivitySyncService(ActivityLocalDataSource(db, userId), ref.watch(activityRemoteDataSourceProvider));
});

/// Saved activities on this phone, newest first. Invalidate after any change.
final activityHistoryProvider = FutureProvider.autoDispose<List<ActivityRecord>>((ref) async {
  final repo = await ref.watch(activityRepositoryProvider.future);
  return repo.history();
});

/// A recording that was interrupted (app killed, phone restarted) or a
/// finished one the rider never saved.
final unfinishedActivityProvider = FutureProvider.autoDispose<ActivityRecord?>((ref) async {
  final repo = await ref.watch(activityRepositoryProvider.future);
  return repo.unfinished();
});

final activityDetailProvider = FutureProvider.autoDispose.family<ActivityRecord?, String>((ref, id) async {
  final repo = await ref.watch(activityRepositoryProvider.future);
  return repo.get(id);
});

/// Latest sync outcome, for a small status line in the UI.
class SyncState {
  final bool running;
  final SyncResult? last;
  const SyncState({this.running = false, this.last});
}

/// Runs sync passes. Triggered on app start, when connectivity returns, after
/// saving, and manually. Overlapping triggers share one pass.
class SyncController extends StateNotifier<SyncState> {
  final Ref _ref;
  StreamSubscription<List<ConnectivityResult>>? _connectivity;

  SyncController(this._ref) : super(const SyncState()) {
    _connectivity = Connectivity().onConnectivityChanged.listen((results) {
      if (results.any((r) => r != ConnectivityResult.none)) unawaited(sync());
    });
    unawaited(sync());
  }

  Future<SyncResult> sync() async {
    state = SyncState(running: true, last: state.last);
    SyncResult result;
    try {
      final service = await _ref.read(activitySyncServiceProvider.future);
      result = await service.syncAll();
      // Journeys ride along: one trigger (app start, reconnect, "Sync now")
      // uploads both. A journey failure must not hide the activity result.
      try {
        final journeys = await _ref.read(journeySyncServiceProvider.future);
        final journeyResult = await journeys.syncAll();
        result = SyncResult(
          synced: result.synced + journeyResult.synced,
          failed: result.failed + journeyResult.failed,
          offline: result.offline || journeyResult.offline,
        );
        _ref.invalidate(journeyListProvider);
      } catch (_) {}
    } on NetworkException {
      result = const SyncResult(offline: true);
    } catch (_) {
      result = const SyncResult(failed: 1);
    }
    if (!mounted) return result;
    state = SyncState(last: result);
    _ref.invalidate(activityHistoryProvider);
    return result;
  }

  @override
  void dispose() {
    _connectivity?.cancel();
    super.dispose();
  }
}

final syncControllerProvider = StateNotifierProvider<SyncController, SyncState>((ref) => SyncController(ref));
