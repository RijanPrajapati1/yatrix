import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:yatrix/app/splash_screen.dart';
import 'package:yatrix/core/network/network_providers.dart';
import 'package:yatrix/features/authentication/domain/entities/auth_user.dart';
import 'package:yatrix/features/authentication/domain/repositories/auth_repository.dart';
import 'package:yatrix/features/authentication/presentation/providers/auth_providers.dart';
import 'package:yatrix/features/authentication/presentation/screens/forgot_password_screen.dart';
import 'package:yatrix/features/authentication/presentation/screens/login_screen.dart';
import 'package:yatrix/features/authentication/presentation/screens/register_screen.dart';
import 'package:yatrix/features/onboarding/presentation/screens/onboarding_screen.dart';

import 'screens.dart';

/// Signed out; the session lookup never finishes, so whatever state a shot
/// sets on the controller stays put.
class _SignedOutAuthRepository implements AuthRepository {
  @override
  Future<AuthUser?> getCurrentSession() => Completer<AuthUser?>().future;

  @override
  Future<AuthUser> login({required String email, required String password}) => Completer<AuthUser>().future;

  @override
  Future<AuthUser> register({required String name, required String email, required String password}) =>
      Completer<AuthUser>().future;

  @override
  Future<void> sendPasswordReset(String email) async {}

  @override
  Future<void> logout() async {}
}

/// Signed out, optionally with an error waiting to be shown (the session
/// ended elsewhere).
class _FakeAuthController extends AuthController {
  _FakeAuthController(SessionEvents events, {String? error}) : super(_SignedOutAuthRepository(), events) {
    state = AuthState(status: AuthStatus.unauthenticated, error: error);
  }
}

List<Override> _auth({String? error}) => [
      authControllerProvider.overrideWith(
        (ref) => _FakeAuthController(ref.watch(sessionEventsProvider), error: error),
      ),
    ];

/// Renders [screen] with the system text size turned up, to catch overflow.
Widget _largeText(Widget screen) => Builder(
      builder: (context) => MediaQuery(
        data: MediaQuery.of(context).copyWith(textScaler: const TextScaler.linear(1.5)),
        child: screen,
      ),
    );

/// Screenshots for this feature group; see screenshots_test.dart.
final authScreens = <String, ShotSpec>{
  'auth_onboarding': ShotSpec(() => const OnboardingScreen()),
  'auth_onboarding_dark': ShotSpec(() => const OnboardingScreen(), dark: true),
  'auth_onboarding_2': ShotSpec(() => const OnboardingScreen(initialPage: 1)),
  'auth_onboarding_3': ShotSpec(() => const OnboardingScreen(initialPage: 2)),
  'auth_onboarding_3_dark': ShotSpec(() => const OnboardingScreen(initialPage: 2), dark: true),
  'auth_onboarding_short': ShotSpec(() => const OnboardingScreen(), height: 667),
  'auth_onboarding_large_text': ShotSpec(() => _largeText(const OnboardingScreen(initialPage: 1)), height: 667),
  // After a screen that shows the logo, so the image is already decoded.
  'auth_splash': ShotSpec(() => const SplashScreen()),
  'auth_splash_dark': ShotSpec(() => const SplashScreen(), dark: true),
  'auth_login': ShotSpec(() => const LoginScreen(), overrides: _auth()),
  'auth_login_dark': ShotSpec(() => const LoginScreen(), overrides: _auth(), dark: true),
  'auth_login_error': ShotSpec(
    () => const LoginScreen(),
    overrides: _auth(error: 'Your session has ended. Please sign in again.'),
  ),
  'auth_login_short': ShotSpec(() => const LoginScreen(), overrides: _auth(), height: 667),
  'auth_login_large_text': ShotSpec(() => _largeText(const LoginScreen()), overrides: _auth(), height: 667),
  'auth_register': ShotSpec(() => const RegisterScreen(), overrides: _auth()),
  'auth_register_dark': ShotSpec(() => const RegisterScreen(), overrides: _auth(), dark: true),
  'auth_forgot': ShotSpec(() => const ForgotPasswordScreen(), overrides: _auth()),
  'auth_forgot_dark': ShotSpec(() => const ForgotPasswordScreen(), overrides: _auth(), dark: true),
  'auth_forgot_sent': ShotSpec(() => const ForgotPasswordScreen(sentTo: 'aarav@example.com'), overrides: _auth()),
  'auth_forgot_sent_dark': ShotSpec(
    () => const ForgotPasswordScreen(sentTo: 'aarav@example.com'),
    overrides: _auth(),
    dark: true,
  ),
};
