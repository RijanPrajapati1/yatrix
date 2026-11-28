import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../../../core/network/upload_service.dart';
import '../../../authentication/presentation/providers/auth_providers.dart';
import '../../../pulse/presentation/providers/pulse_providers.dart';
import '../../data/journey_local_datasource.dart';
import '../../data/journey_remote_datasource.dart';
import '../../data/journey_repository.dart';
import '../../domain/journey.dart';
import '../../services/journey_sync_service.dart';

final journeyRemoteDataSourceProvider = Provider<JourneyRemoteDataSource>((ref) {
  return JourneyRemoteDataSource(ref.watch(sessionApiClientProvider));
});

/// Scoped to the signed-in user, like the Pulse repository.
final journeyRepositoryProvider = FutureProvider<JourneyRepository>((ref) async {
  final db = await ref.watch(activityDatabaseProvider.future);
  final userId = ref.watch(currentUserIdProvider);
  return JourneyRepository(JourneyLocalDataSource(db, userId), ref.watch(journeyRemoteDataSourceProvider));
});

final journeySyncServiceProvider = FutureProvider<JourneySyncService>((ref) async {
  final db = await ref.watch(activityDatabaseProvider.future);
  final userId = ref.watch(currentUserIdProvider);
  final uploads = ref.watch(uploadServiceProvider);
  return JourneySyncService(
    JourneyLocalDataSource(db, userId),
    ref.watch(journeyRemoteDataSourceProvider),
    (path) => uploads.uploadImage(XFile(path), purpose: UploadPurpose.post),
  );
});

/// All of the rider's journeys, newest first. Invalidate after any change.
final journeyListProvider = FutureProvider.autoDispose<List<Journey>>((ref) async {
  final repo = await ref.watch(journeyRepositoryProvider.future);
  return repo.list();
});

final journeyDetailProvider = FutureProvider.autoDispose.family<Journey?, String>((ref, id) async {
  final repo = await ref.watch(journeyRepositoryProvider.future);
  return repo.get(id);
});

final journeyStopsProvider = FutureProvider.autoDispose.family<List<JourneyStop>, String>((ref, id) async {
  final repo = await ref.watch(journeyRepositoryProvider.future);
  return repo.stops(id);
});
