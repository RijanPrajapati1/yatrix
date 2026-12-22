import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:yatrix/features/explore/presentation/providers/explore_providers.dart';
import 'package:yatrix/features/explore/presentation/screens/explore_screen.dart';
import 'package:yatrix/features/explore/presentation/screens/place_details_screen.dart';
import 'package:yatrix/features/explore/presentation/screens/saved_places_screen.dart';
import 'package:yatrix/features/explore/presentation/screens/share_place_screen.dart';
import 'package:yatrix/features/explore/presentation/widgets/write_review_sheet.dart';
import 'package:yatrix/features/explore/data/dto/place_review_dto.dart';

import '../explore_fakes.dart';
import 'screens.dart';

/// Opens [child] on top of an empty route, so it shows its back button.
class _PlacePushed extends StatefulWidget {
  final Widget child;
  const _PlacePushed(this.child);

  // The map's tile cache asks for a cache folder.
  static final _ready = () {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (call) async => Directory.systemTemp.path,
    );
    return true;
  }();

  @override
  State<_PlacePushed> createState() => _PlacePushedState();
}

class _PlacePushedState extends State<_PlacePushed> {
  @override
  void initState() {
    super.initState();
    assert(_PlacePushed._ready);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Navigator.of(context).push(PageRouteBuilder<void>(
        pageBuilder: (_, _, _) => widget.child,
        transitionDuration: Duration.zero,
      ));
    });
  }

  @override
  Widget build(BuildContext context) => const Scaffold();
}

/// Place details with the review sheet opened over it.
class _ReviewOver extends StatefulWidget {
  const _ReviewOver();

  @override
  State<_ReviewOver> createState() => _ReviewOverState();
}

class _ReviewOverState extends State<_ReviewOver> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => showWriteReviewSheet(context, placeName: 'Nagarkot View Tower', initialWorthIt: true, initialRating: 4),
    );
  }

  @override
  Widget build(BuildContext context) => const PlaceDetailsScreen(placeId: 'n1');
}

Map<String, dynamic> _place(
  String id,
  String name,
  String category,
  double km, {
  String area = 'Kakani, Nuwakot',
  double? rating = 4.6,
  int? worth = 92,
  bool saved = false,
  bool mine = false,
  String? tips,
  Map<String, dynamic>? myReview,
}) =>
    {
      ...placeJson(
        id: id,
        name: name,
        category: category,
        distanceKm: km,
        averageRating: rating,
        worthItPercent: worth,
        isSaved: saved,
        isMine: mine,
        tips: tips,
        myReview: myReview,
      ),
      'locationName': area,
      'description':
          'A hilltop tower with a wide view of the Himalaya, from Annapurna to Everest on clear mornings. The last 2 km is a steep paved climb.',
      'reviewCount': rating == null ? 0 : 214,
      'saveCount': 412,
      'authorName': 'Pemba Sherpa',
    };

FakePlaceRepository _repo({bool empty = false}) => FakePlaceRepository(
      places: empty
          ? []
          : [
              placeFromJson(_place('n1', 'Nagarkot View Tower', 'viewpoint', 28,
                  area: 'Nagarkot, Bhaktapur',
                  rating: 4.9,
                  worth: 96,
                  saved: true,
                  tips: 'Park at the tea shops below the tower. Bring a warm layer, it is windy before 7 AM.',
                  myReview: {'id': 'mr1', 'rating': 5, 'worthIt': true})),
              placeFromJson(_place('n2', 'Taudaha Lake', 'lake', 9, area: 'Chobhar', rating: 4.6, worth: 89)),
              placeFromJson(_place('n3', 'Shivapuri Gate Trail', 'trail', 11, area: 'Budhanilkantha', rating: 4.7, worth: 93, saved: true)),
              placeFromJson(_place('n4', 'Dhulikhel Tea Stop', 'cafe', 31, area: 'Dhulikhel', rating: null, worth: null, mine: true)),
              placeFromJson(_place('n5', 'Champadevi Summit', 'viewpoint', 15, area: 'Pharping', rating: 4.8, worth: 95, saved: true)),
            ],
      reviews: {
        'n1': [
          PlaceReviewDto.fromJson({...reviewJson(id: 'r1', placeId: 'n1', rating: 5), 'userName': 'Pemba Sherpa', 'text': 'Saw Everest on a clear December morning. Leave Bhaktapur by 5.'}).toEntity(),
          PlaceReviewDto.fromJson({...reviewJson(id: 'r2', placeId: 'n1', rating: 2, worthIt: false), 'userName': 'Anjali Karki', 'text': 'Packed on Saturdays and fog hid everything. Try a weekday.'}).toEntity(),
        ],
      },
      saved: empty ? {} : {'n1', 'n3', 'n5'},
    );

List<Override> _over({bool empty = false}) => [placeRepositoryProvider.overrideWithValue(_repo(empty: empty))];

/// Explore, place details, saved places and share/edit place (`place_`).
final exploreShots = <String, ShotSpec>{
  'place_explore': ShotSpec(() => const _PlacePushed(ExploreScreen()), overrides: _over()),
  'place_explore_dark': ShotSpec(() => const _PlacePushed(ExploreScreen()), overrides: _over(), dark: true),
  'place_explore_empty': ShotSpec(() => const _PlacePushed(ExploreScreen()), overrides: _over(empty: true)),
  'place_details': ShotSpec(() => const _PlacePushed(PlaceDetailsScreen(placeId: 'n1')), overrides: _over()),
  'place_details_long': ShotSpec(() => const _PlacePushed(PlaceDetailsScreen(placeId: 'n1')), overrides: _over(), height: 2100),
  'place_details_dark': ShotSpec(() => const _PlacePushed(PlaceDetailsScreen(placeId: 'n1')), overrides: _over(), dark: true, height: 2100),
  'place_details_mine': ShotSpec(() => const _PlacePushed(PlaceDetailsScreen(placeId: 'n4')), overrides: _over(), height: 1500),
  'place_details_error': ShotSpec(() => const _PlacePushed(PlaceDetailsScreen(placeId: 'gone')), overrides: _over()),
  'place_review_sheet': ShotSpec(() => const _PlacePushed(_ReviewOver()), overrides: _over()),
  'place_review_sheet_dark': ShotSpec(() => const _PlacePushed(_ReviewOver()), overrides: _over(), dark: true),
  'place_saved': ShotSpec(() => const _PlacePushed(SavedPlacesScreen()), overrides: _over()),
  'place_saved_dark': ShotSpec(() => const _PlacePushed(SavedPlacesScreen()), overrides: _over(), dark: true),
  'place_saved_empty': ShotSpec(() => const _PlacePushed(SavedPlacesScreen()), overrides: _over(empty: true)),
  'place_share': ShotSpec(() => const _PlacePushed(SharePlaceScreen()), overrides: _over()),
  'place_share_long': ShotSpec(() => const _PlacePushed(SharePlaceScreen()), overrides: _over(), height: 1900),
  'place_share_dark': ShotSpec(() => const _PlacePushed(SharePlaceScreen()), overrides: _over(), dark: true, height: 1900),
  'place_edit': ShotSpec(() => const _PlacePushed(EditPlaceScreen(placeId: 'n4')), overrides: _over(), height: 1900),
};
