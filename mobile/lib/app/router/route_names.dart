class RouteNames {
  RouteNames._();

  static const splash = '/splash';
  static const onboarding = '/onboarding';
  static const login = '/login';
  static const register = '/register';
  static const forgotPassword = '/forgot-password';

  static const home = '/home';
  static const superadmin = '/superadmin';
  static const feedback = '/feedback';

  static const rides = '/rides';
  static const rideDetails = '/rides/:id';
  static const rideParticipants = '/rides/:id/participants';
  static const rideRequests = '/rides/:id/requests';
  static const createRide = '/create-ride';
  static const editRide = '/rides/:id/edit';
  static const myRides = '/my-rides';

  static const messages = '/messages';
  static const conversation = '/messages/:conversationId';

  static const notifications = '/notifications';

  static const community = '/community';
  static const communityPost = '/community/:postId';

  static const profile = '/profile';
  static const userProfile = '/profile/:userId';
  static const editProfile = '/profile/edit';

  static const settings = '/settings';

  static const pulse = '/pulse';
  static const journeys = '/journeys';
  static const journey = '/journeys/:id';
  static const pulseTrack = '/pulse/track';
  static const pulseActivity = '/pulse/activity/:id';

  static const explore = '/explore';
  static const savedPlaces = '/explore/saved';
  static const sharePlace = '/explore/share';
  static const editPlace = '/places/:id/edit';
  static const placeDetails = '/places/:id';

  static String rideDetailsPath(String id) => '/rides/$id';
  static String editRidePath(String id) => '/rides/$id/edit';
  static String editPlacePath(String id) => '/places/$id/edit';
  static String rideParticipantsPath(String id) => '/rides/$id/participants';
  static String rideRequestsPath(String id) => '/rides/$id/requests';
  static String conversationPath(String id) => '/messages/$id';
  static String communityPostPath(String id) => '/community/$id';
  static String userProfilePath(String id) => '/profile/$id';
  static String pulseActivityPath(String id) => '/pulse/activity/$id';
  static String journeyPath(String id) => '/journeys/$id';
  static String placeDetailsPath(String id) => '/places/$id';
}
