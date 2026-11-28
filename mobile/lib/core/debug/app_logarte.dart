import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:logarte/logarte.dart';

/// Whether the in-app debug console is active in this build: every debug and
/// profile build, and release builds only when started with
/// `--dart-define=LOGARTE=true` (for tester APKs). Plain release builds, and
/// anything for the stores, get no console, no trigger and no traffic capture.
const bool logarteEnabled = !kReleaseMode || bool.fromEnvironment('LOGARTE');

/// App-wide in-app debug console: every API call (via the Dio interceptor in
/// `dio_factory.dart`), every route change (GoRouter observer) and any
/// [appLog] message. Only wired up when [logarteEnabled].
final Logarte logarte = Logarte(
  ignorePassword: true,
  // Dio's own LogInterceptor already prints requests to the IDE console in
  // debug builds, so don't print everything a second time.
  disableDebugConsoleLogs: true,
);

/// Logs [message] to the in-app console; a no-op when [logarteEnabled] is off.
void appLog(String message, {String? source}) {
  if (!logarteEnabled) return;
  logarte.log(message, source: source);
}

OverlayState? _attachedOverlay;

/// Shows logarte's floating console button when [logarteEnabled]. Safe to
/// call from `build`: logarte only reports itself attached after a delay, and
/// a second attach inside that window would insert the same overlay entry
/// twice, so this guards it per overlay.
///
/// Keyed on the root overlay so the button comes back if that overlay is ever
/// rebuilt. Call it from the first screen of each session (login, home and
/// the superadmin dashboard).
void attachLogarteButton(BuildContext context) {
  if (!logarteEnabled) return;
  final overlay = Overlay.maybeOf(context, rootOverlay: true);
  if (overlay == null) return;
  if (identical(overlay, _attachedOverlay) && overlay.mounted) return;
  _attachedOverlay = overlay;
  logarte.attach(context: context, visible: true);
}
