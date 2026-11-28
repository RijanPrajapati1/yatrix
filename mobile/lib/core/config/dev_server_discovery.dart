import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:shared_preferences/shared_preferences.dart';

import 'app_config.dart';

/// Checks whether the dev API answers at [host]. Injected so tests need no network.
typedef ServerProbe = Future<bool> Function(String host);

/// Finds the local dev server on its own, so a debug build on a real phone works
/// no matter how it was launched (no `--dart-define` needed).
///
/// Debug builds only, and only when `API_BASE_URL` was not given. It tries, in order:
/// 1. the host that worked last time,
/// 2. `127.0.0.1` (works after `adb reverse tcp:4000 tcp:4000`),
/// 3. `10.0.2.2` (the Android emulator's alias for the computer),
/// 4. every address on the phone's own Wi-Fi network (`x.y.z.1`..`.254`).
///
/// Each is checked with `GET /health` on port 4000. The first to answer wins and
/// is remembered. If none answers, the normal default is kept.
class DevServerDiscovery {
  DevServerDiscovery._();

  static const port = 4000;
  static const _prefsKey = 'dev_server_host';

  /// Runs discovery and, on success, points [AppConfig] at the server it found.
  /// Never throws and never waits much longer than [timeout].
  static Future<void> apply(
    SharedPreferences prefs, {
    ServerProbe? probe,
    Future<List<String>> Function()? localAddresses,
    Duration timeout = const Duration(seconds: 3),
  }) async {
    try {
      final host = await discover(
        probe: probe ?? _httpProbe,
        localAddresses: localAddresses ?? _wifiAddresses,
        lastGood: prefs.getString(_prefsKey),
        timeout: timeout,
      );
      if (host == null) return;
      AppConfig.useDiscoveredServer('http://$host:$port/api/v1');
      await prefs.setString(_prefsKey, host);
    } catch (_) {
      // Discovery is a convenience; the app still starts with its default.
    }
  }

  /// Returns the first host whose server answers, or null. Quick candidates are
  /// tried before the subnet sweep, so the common cases cost one round trip.
  static Future<String?> discover({
    required ServerProbe probe,
    required Future<List<String>> Function() localAddresses,
    String? lastGood,
    Duration timeout = const Duration(seconds: 3),
  }) async {
    final quick = <String>{if (lastGood != null && lastGood.isNotEmpty) lastGood, '127.0.0.1', '10.0.2.2'};
    final found = await _firstOf(quick, probe, timeout);
    if (found != null) return found;

    final sweep = <String>{};
    for (final address in await localAddresses()) {
      final dot = address.lastIndexOf('.');
      if (dot < 0) continue;
      final prefix = address.substring(0, dot);
      for (var i = 1; i <= 254; i++) {
        final candidate = '$prefix.$i';
        if (candidate != address && !quick.contains(candidate)) sweep.add(candidate);
      }
    }
    return _firstOf(sweep, probe, timeout);
  }

  /// Probes every host at once; completes with the first that answers, or null
  /// once all have failed or [timeout] has passed.
  static Future<String?> _firstOf(Set<String> hosts, ServerProbe probe, Duration timeout) {
    if (hosts.isEmpty) return Future.value(null);
    final result = Completer<String?>();
    var pending = hosts.length;
    void settle(String? host) {
      if (host != null && !result.isCompleted) result.complete(host);
      if (--pending == 0 && !result.isCompleted) result.complete(null);
    }

    for (final host in hosts) {
      probe(host).then((ok) => settle(ok ? host : null), onError: (_) => settle(null));
    }
    return result.future.timeout(timeout, onTimeout: () => null);
  }

  static Future<bool> _httpProbe(String host) async {
    final client = HttpClient()..connectionTimeout = const Duration(milliseconds: 700);
    try {
      final request = await client.getUrl(Uri.parse('http://$host:$port/health')).timeout(const Duration(milliseconds: 1500));
      final response = await request.close().timeout(const Duration(milliseconds: 1500));
      if (response.statusCode != 200) return false;
      final body = await response.transform(utf8.decoder).join().timeout(const Duration(milliseconds: 1500));
      return body.contains('"status"') && body.contains('ok');
    } catch (_) {
      return false;
    } finally {
      client.close(force: true);
    }
  }

  static Future<List<String>> _wifiAddresses() async {
    final interfaces = await NetworkInterface.list(type: InternetAddressType.IPv4);
    return [
      for (final interface in interfaces)
        for (final address in interface.addresses)
          if (!address.isLoopback && !address.isLinkLocal) address.address,
    ];
  }
}
