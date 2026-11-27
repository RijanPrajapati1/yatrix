import '../../../core/network/api_client.dart';
import '../../../core/network/paginated.dart';
import '../domain/activity_record.dart';
import '../domain/track_point.dart';

/// HTTP calls for activities. Only knows paths and JSON.
class ActivityRemoteDataSource {
  final ApiClient _api;

  ActivityRemoteDataSource(this._api);

  static const activities = '/activities';

  /// Largest batch the server accepts per request.
  static const maxPointsPerRequest = 1000;

  /// Idempotent: the activity id is generated on the phone, so retrying after
  /// a timeout updates the same row instead of creating a duplicate.
  Future<void> upsert(ActivityRecord activity) async {
    await _api.post<Object?>(activities, data: activity.toApiJson());
  }

  /// Uploads route points in one request. [firstSeq] is the sequence number of
  /// the first point; re-sending a batch is safe (the server skips duplicates).
  Future<void> uploadPoints(String activityId, int firstSeq, List<TrackPoint> points) async {
    await _api.post<Object?>(
      '$activities/$activityId/points',
      data: {
        'points': [
          for (var i = 0; i < points.length; i++) {'seq': firstSeq + i, ...points[i].toJson()},
        ],
      },
    );
  }

  Future<Paginated<ActivityRecord>> list({String? cursor, int limit = 30}) async {
    final json = await _api.get<Map<String, dynamic>>(
      activities,
      query: {'limit': limit, 'cursor': ?cursor},
    );
    return Paginated.fromJson(json, ActivityRecord.fromApiJson);
  }

  Future<List<TrackPoint>> points(String activityId) async {
    final all = <TrackPoint>[];
    var afterSeq = -1;
    while (true) {
      final json = await _api.get<Map<String, dynamic>>(
        '$activities/$activityId/points',
        query: {'afterSeq': afterSeq, 'limit': 2000},
      );
      final items = (json['items'] as List).cast<Map<String, dynamic>>();
      all.addAll(items.map(TrackPoint.fromJson));
      final next = json['nextAfterSeq'] as num?;
      if (next == null || items.isEmpty) break;
      afterSeq = next.toInt();
    }
    return all;
  }

  Future<void> delete(String id) async {
    await _api.delete<Object?>('$activities/$id');
  }
}
