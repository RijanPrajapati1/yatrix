import '../../../core/network/api_client.dart';
import '../../../core/network/paginated.dart';
import '../../pulse/domain/track_point.dart';
import '../domain/journey.dart';

/// HTTP calls for journeys. Only knows paths and JSON.
class JourneyRemoteDataSource {
  final ApiClient _api;

  JourneyRemoteDataSource(this._api);

  static const journeys = '/journeys';
  static const maxPointsPerRequest = 1000;

  /// Idempotent create-or-update, keyed by the id the phone generated.
  Future<void> upsert(Journey journey) async {
    await _api.post<Object?>(journeys, data: journey.toApiJson());
  }

  Future<void> uploadPoints(String journeyId, int firstSeq, List<TrackPoint> points) async {
    await _api.post<Object?>(
      '$journeys/$journeyId/points',
      data: {
        'points': [
          for (var i = 0; i < points.length; i++)
            {
              'seq': firstSeq + i,
              'lat': points[i].latitude,
              'lng': points[i].longitude,
              'alt': points[i].altitude,
              'acc': points[i].accuracy,
              't': points[i].timestamp.toUtc().millisecondsSinceEpoch,
            },
        ],
      },
    );
  }

  /// Idempotent create-or-update of one stop.
  Future<void> upsertStop(String journeyId, JourneyStop stop) async {
    await _api.post<Object?>('$journeys/$journeyId/stops', data: stop.toApiJson());
  }

  Future<void> deleteStop(String journeyId, String stopId) async {
    await _api.delete<Object?>('$journeys/$journeyId/stops/$stopId');
  }

  Future<Paginated<Journey>> list({String? cursor, int limit = 30}) async {
    final json = await _api.get<Map<String, dynamic>>(
      journeys,
      query: {'limit': limit, 'cursor': ?cursor},
    );
    return Paginated.fromJson(json, Journey.fromApiJson);
  }

  /// A journey with its stops.
  Future<({Journey journey, List<JourneyStop> stops})> detail(String id) async {
    final json = await _api.get<Map<String, dynamic>>('$journeys/$id');
    final stops = ((json['stops'] as List?) ?? const []).cast<Map<String, dynamic>>().map(JourneyStop.fromApiJson).toList();
    return (journey: Journey.fromApiJson(json), stops: stops);
  }

  Future<List<TrackPoint>> points(String journeyId) async {
    final all = <TrackPoint>[];
    var afterSeq = -1;
    while (true) {
      final json = await _api.get<Map<String, dynamic>>(
        '$journeys/$journeyId/points',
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
    await _api.delete<Object?>('$journeys/$id');
  }
}
