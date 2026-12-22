import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:yatrix/core/enums/ride_enums.dart';
import 'package:yatrix/features/create_ride/presentation/screens/create_ride_screen.dart';
import 'package:yatrix/features/ride_requests/domain/entities/ride_request.dart';
import 'package:yatrix/features/ride_requests/presentation/providers/ride_request_providers.dart';
import 'package:yatrix/features/ride_requests/presentation/screens/ride_requests_screen.dart';
import 'package:yatrix/features/rides/domain/entities/ride.dart';
import 'package:yatrix/features/rides/domain/entities/ride_participant.dart';
import 'package:yatrix/features/rides/presentation/providers/ride_providers.dart';
import 'package:yatrix/features/rides/presentation/screens/my_rides_screen.dart';
import 'package:yatrix/features/rides/presentation/screens/ride_details_screen.dart';
import 'package:yatrix/features/rides/presentation/screens/ride_participants_screen.dart';
import 'package:yatrix/features/rides/presentation/widgets/ride_flow_widgets.dart';
import 'package:yatrix/features/rides/presentation/widgets/ride_join_action_bar.dart';
import 'package:yatrix/shared/widgets/brand_app_bar.dart';

import 'screens.dart';
import 'screenshots_test.dart' show ride;

/// Screenshots for the ride flows: details (rider and organizer), the action
/// bar states, my rides, participants, requests and the create/edit form.

const _id = 'r1';

final _avatars = ['a.jpg', 'b.jpg', 'c.jpg', 'd.jpg', 'e.jpg'];

Ride get _rider => ride(_id, 'Nagarkot Sunrise Ride', 'Bhaktapur Durbar Square gate', RideDifficulty.moderate, 12, 20)
    .copyWith(participantAvatars: _avatars);

Ride get _organizer => _rider.copyWith(joinStatus: RideJoinStatus.organizer);

Ride _trail({RideJoinStatus status = RideJoinStatus.declined, String imageUrl = ''}) => Ride(
      id: _id,
      title: 'Shivapuri Trail Loop',
      description: 'A muddy, rooty climb through the national park. Bring a spare tube.',
      date: DateTime.now().add(const Duration(days: 3, hours: 2)),
      meetingPoint: 'Budhanilkantha temple gate',
      rideType: RideType.mountain,
      difficulty: RideDifficulty.hard,
      distanceKm: 24,
      durationMinutes: 180,
      organizerId: 'o2',
      organizerName: 'Pemba Sherpa',
      organizerAvatarUrl: '',
      imageUrl: imageUrl,
      participantCount: 7,
      maxParticipants: 10,
      requirements: const ['Helmet', 'Gloves'],
      joinStatus: status,
      myRequest: status != RideJoinStatus.declined
          ? null
          : MyRideRequest(
              id: 'q1',
              status: RideRequestStatus.declined,
              declineReason: 'This one is for riders with trail experience',
              requestedAt: DateTime.now().subtract(const Duration(days: 1)),
            ),
    );

Ride get _declined => _trail();

RideParticipant _p(String id, String name, RideJoinStatus status, int hoursAgo) => RideParticipant(
      id: id,
      userId: 'u$id',
      name: name,
      avatarUrl: '',
      status: status,
      joinedAt: DateTime.now().subtract(Duration(hours: hoursAgo)),
    );

final _participants = [
  _p('2', 'Pemba Sherpa', RideJoinStatus.approved, 30),
  _p('1', 'Sita Rai', RideJoinStatus.organizer, 120),
  _p('3', 'Kiran Thapa', RideJoinStatus.approved, 20),
  _p('4', 'Anjali Karki', RideJoinStatus.approved, 6),
  _p('5', 'Bikash Gurung', RideJoinStatus.pending, 2),
  _p('6', 'Nima Lama', RideJoinStatus.pending, 1),
];

RideRequest _r(String id, String name, ExperienceLevel level, RideRequestStatus status, int minutesAgo,
        {String? message, String bio = '', String? reason}) =>
    RideRequest(
      id: id,
      rideId: _id,
      rideTitle: 'Nagarkot Sunrise Ride',
      userId: 'u$id',
      userName: name,
      userAvatarUrl: '',
      userBio: message ?? bio,
      message: message,
      experienceLevel: level,
      requestedAt: DateTime.now().subtract(Duration(minutes: minutesAgo)),
      status: status,
      declineReason: reason,
    );

final _requests = [
  _r('1', 'Bikash Gurung', ExperienceLevel.intermediate, RideRequestStatus.pending, 5,
      message: 'First time on this climb, but I ride 30 km most weekends.'),
  _r('2', 'Nima Lama', ExperienceLevel.beginner, RideRequestStatus.pending, 60,
      message: 'Can I bring my younger brother? He has his own bike.'),
  _r('3', 'Anjali Karki', ExperienceLevel.beginner, RideRequestStatus.pending, 180, bio: 'Weekend rider from Lalitpur.'),
  _r('4', 'Sita Rai', ExperienceLevel.advanced, RideRequestStatus.approved, 1500,
      message: 'I will bring a spare tube for the group.'),
  _r('5', 'Ramesh KC', ExperienceLevel.beginner, RideRequestStatus.declined, 3000,
      message: 'Is a hybrid bike okay?', reason: 'Sorry, this ride is full.'),
];

List<Override> _details(Ride r) => [
      rideDetailsProvider(_id).overrideWith((ref) async => r),
      rideParticipantsProvider(_id).overrideWith((ref) async => _participants),
      rideRequestsForRideProvider(_id).overrideWith((ref) async => _requests),
    ];

final _myRides = [
  ride('4', 'Champadevi Gravel Climb', 'Pharping bus park', RideDifficulty.hard, 15, 15, status: RideJoinStatus.approved, days: 8),
  ride('3', 'Shivapuri Trail Loop', 'Budhanilkantha', RideDifficulty.hard, 7, 10, status: RideJoinStatus.pending, days: 3),
  ride('2', 'Ring Road Easy Spin', 'Kalanki Chowk', RideDifficulty.easy, 21, 40, status: RideJoinStatus.organizer, days: 5),
];

List<Override> get _myRidesOverrides => [
      myUpcomingRidesProvider.overrideWith((ref) async => _myRides),
      pastRidesProvider.overrideWith((ref) async => const <Ride>[]),
      organizedRidesProvider.overrideWith((ref) async => [_myRides[2]]),
      joinedRidesProvider.overrideWith((ref) async => _myRides.take(2).toList()),
    ];

/// Runs [action] once the first frame is up (opens a dialog for a shot).
class _AfterFirstFrame extends StatefulWidget {
  final Widget child;
  final void Function(BuildContext context) action;

  const _AfterFirstFrame({required this.child, required this.action});

  @override
  State<_AfterFirstFrame> createState() => _AfterFirstFrameState();
}

class _AfterFirstFrameState extends State<_AfterFirstFrame> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.action(context);
    });
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// Scrolls the first scrollable under [child] by [offset] after it settles.
Widget _scrolled(Widget child, double offset) => _AfterFirstFrame(
      child: child,
      action: (context) async {
        await Future<void>.delayed(const Duration(milliseconds: 400));
        ScrollableState? found;
        void visit(Element e) {
          if (found != null) return;
          if (e is StatefulElement && e.state is ScrollableState) {
            final state = e.state as ScrollableState;
            if (state.position.axis == Axis.vertical) {
              found = state;
              return;
            }
          }
          e.visitChildren(visit);
        }

        if (context.mounted) (context as Element).visitChildren(visit);
        final position = found?.position;
        position?.jumpTo(offset > position.maxScrollExtent ? position.maxScrollExtent : offset);
      },
    );

/// Presses the glass button with [tooltip] once the screen has settled.
Widget _pressGlass(Widget child, String tooltip) => _AfterFirstFrame(
      child: child,
      action: (context) async {
        await Future<void>.delayed(const Duration(milliseconds: 400));
        GlassIconButton? found;
        void visit(Element e) {
          final widget = e.widget;
          if (widget is GlassIconButton && widget.tooltip == tooltip) found = widget;
          if (found == null) e.visitChildren(visit);
        }

        if (context.mounted) (context as Element).visitChildren(visit);
        found?.onPressed?.call();
      },
    );

/// Every state of the ride action bar, stacked.
class _ActionStates extends StatelessWidget {
  const _ActionStates();

  @override
  Widget build(BuildContext context) {
    final past = DateTime.now().subtract(const Duration(days: 2));
    final started = DateTime.now().subtract(const Duration(minutes: 20));
    Ride at(DateTime date, {RideJoinStatus status = RideJoinStatus.none, int going = 12}) => Ride(
          id: 'x',
          title: 't',
          description: '',
          date: date,
          meetingPoint: '',
          rideType: RideType.road,
          difficulty: RideDifficulty.easy,
          distanceKm: 1,
          durationMinutes: 120,
          organizerId: '',
          organizerName: '',
          organizerAvatarUrl: '',
          imageUrl: '',
          participantCount: going,
          maxParticipants: 20,
          joinStatus: status,
        );
    final soon = DateTime.now().add(const Duration(days: 2));
    final states = <(String, Ride, bool)>[
      ('Rider · can join', at(soon), false),
      ('Rider · request pending', at(soon, status: RideJoinStatus.pending), false),
      ('Rider · approved', at(soon, status: RideJoinStatus.approved), false),
      ('Rider · declined', at(soon, status: RideJoinStatus.declined), false),
      ('Ride full', at(soon, going: 20), false),
      ('Ride started', at(started), false),
      ('Ride over', at(past), false),
      ('Organizer', at(soon, status: RideJoinStatus.organizer), false),
      ('Rider · request loading', at(soon), true),
    ];
    return Scaffold(
      body: ListView(
        padding: const EdgeInsets.only(top: 50, bottom: 20),
        children: [
          for (final (label, r, loading) in states) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
              child: RideGroupCaption(label: label),
            ),
            MediaQuery.removePadding(
              context: context,
              removeBottom: true,
              child: RideJoinActionBar(
                ride: r,
                isLoading: loading,
                pendingRequests: 3,
                onRequestToJoin: () {},
                onCancelRequest: () {},
                onManageRequests: () {},
                onMessageOrganizer: () {},
              ),
            ),
          ],
        ],
      ),
    );
  }
}

final rideFlowScreens = <String, ShotSpec>{
  'ride_details': ShotSpec(() => const RideDetailsScreen(rideId: _id), overrides: _details(_rider)),
  'ride_details_long': ShotSpec(() => const RideDetailsScreen(rideId: _id), overrides: _details(_rider), height: 1400),
  'ride_details_dark': ShotSpec(() => const RideDetailsScreen(rideId: _id), overrides: _details(_rider), dark: true),
  'ride_details_scrolled': ShotSpec(
    () => _scrolled(const RideDetailsScreen(rideId: _id), 420),
    overrides: _details(_rider),
  ),
  'ride_details_declined': ShotSpec(() => const RideDetailsScreen(rideId: _id), overrides: _details(_declined)),
  'ride_organizer': ShotSpec(() => const RideDetailsScreen(rideId: _id), overrides: _details(_organizer)),
  'ride_organizer_menu': ShotSpec(
    () => _pressGlass(const RideDetailsScreen(rideId: _id), 'Ride options'),
    overrides: _details(_organizer),
  ),
  'ride_organizer_cancel': ShotSpec(
    () => _AfterFirstFrame(
      child: const RideDetailsScreen(rideId: _id),
      action: (context) => showCancelRideDialog(context),
    ),
    overrides: _details(_organizer),
  ),
  'ride_actions': ShotSpec(() => const _ActionStates(), height: 1000),
  'ride_actions_dark': ShotSpec(() => const _ActionStates(), height: 1000, dark: true),
  'ride_my_rides': ShotSpec(() => const MyRidesScreen(), overrides: _myRidesOverrides),
  'ride_my_rides_empty': ShotSpec(
    () => const MyRidesScreen(),
    overrides: [myUpcomingRidesProvider.overrideWith((ref) async => const <Ride>[])],
  ),
  'ride_my_rides_dark': ShotSpec(() => const MyRidesScreen(), overrides: _myRidesOverrides, dark: true),
  'ride_participants': ShotSpec(() => const RideParticipantsScreen(rideId: _id), overrides: _details(_rider)),
  'ride_participants_dark':
      ShotSpec(() => const RideParticipantsScreen(rideId: _id), overrides: _details(_rider), dark: true),
  'ride_requests': ShotSpec(() => const RideRequestsScreen(rideId: _id), overrides: _details(_organizer)),
  'ride_requests_dark':
      ShotSpec(() => const RideRequestsScreen(rideId: _id), overrides: _details(_organizer), dark: true),
  'ride_requests_decline': ShotSpec(
    () => _AfterFirstFrame(
      child: const RideRequestsScreen(rideId: _id),
      action: (context) => showDeclineRequestDialog(context),
    ),
    overrides: _details(_organizer),
  ),
  'ride_create': ShotSpec(() => const CreateRideScreen()),
  'ride_create_long': ShotSpec(() => const CreateRideScreen(), height: 1500),
  'ride_create_dark': ShotSpec(() => const CreateRideScreen(), dark: true),
  'ride_edit': ShotSpec(() => const EditRideScreen(rideId: _id), overrides: _details(_organizer)),
  'ride_edit_long': ShotSpec(() => const EditRideScreen(rideId: _id), overrides: _details(_organizer), height: 1500),
  'ride_edit_photo': ShotSpec(
    () => CreateRideScreen(ride: _trail(status: RideJoinStatus.organizer, imageUrl: 'cover.jpg')),
  ),
  'ride_create_bottom': ShotSpec(() => _scrolled(const CreateRideScreen(), double.infinity)),
  'ride_create_dark_long': ShotSpec(() => const CreateRideScreen(), dark: true, height: 1500),
};
