import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:yatrix/core/config/app_config.dart';
import 'package:yatrix/core/config/dev_server_discovery.dart';

void main() {
  tearDown(() {
    AppConfig.resetDiscoveredServer();
    debugDefaultTargetPlatformOverride = null;
  });

  /// A probe that only "answers" at [alive], and records every host asked.
  ({ServerProbe probe, List<String> asked}) fakeProbe(Set<String> alive) {
    final asked = <String>[];
    return (
      probe: (host) async {
        asked.add(host);
        return alive.contains(host);
      },
      asked: asked,
    );
  }

  Future<List<String>> wifi() async => ['192.168.16.117'];

  group('discover', () {
    test('finds the computer through adb reverse (loopback)', () async {
      final p = fakeProbe({'127.0.0.1'});
      expect(await DevServerDiscovery.discover(probe: p.probe, localAddresses: wifi), '127.0.0.1');
      expect(p.asked.any((h) => h.startsWith('192.168.')), isFalse, reason: 'no subnet sweep needed');
    });

    test('finds the emulator host', () async {
      final p = fakeProbe({'10.0.2.2'});
      expect(await DevServerDiscovery.discover(probe: p.probe, localAddresses: wifi), '10.0.2.2');
    });

    test('finds the laptop on the phone\'s own Wi-Fi network', () async {
      final p = fakeProbe({'192.168.16.211'});
      expect(await DevServerDiscovery.discover(probe: p.probe, localAddresses: wifi), '192.168.16.211');
    });

    test('tries the host that worked last time first', () async {
      final p = fakeProbe({'192.168.16.211'});
      final found = await DevServerDiscovery.discover(probe: p.probe, localAddresses: wifi, lastGood: '192.168.16.211');
      expect(found, '192.168.16.211');
      expect(p.asked.length, lessThanOrEqualTo(3), reason: 'only the quick candidates were asked');
    });

    test('does not probe the phone itself, and sweeps only its own /24', () async {
      final p = fakeProbe({});
      await DevServerDiscovery.discover(probe: p.probe, localAddresses: wifi);
      expect(p.asked, isNot(contains('192.168.16.117')));
      expect(p.asked.where((h) => h.startsWith('192.168.16.')).length, 253);
      expect(p.asked.where((h) => h.startsWith('192.168.1.')), isEmpty);
    });

    test('returns null when nothing answers', () async {
      final p = fakeProbe({});
      expect(await DevServerDiscovery.discover(probe: p.probe, localAddresses: wifi), isNull);
    });

    test('a probe that throws counts as no answer', () async {
      final found = await DevServerDiscovery.discover(
        probe: (host) async => host == '10.0.2.2' ? true : throw StateError('socket'),
        localAddresses: wifi,
      );
      expect(found, '10.0.2.2');
    });

    test('gives up after the timeout instead of hanging startup', () async {
      final found = await DevServerDiscovery.discover(
        probe: (_) => Future<bool>.delayed(const Duration(seconds: 30), () => true),
        localAddresses: () async => const [],
        timeout: const Duration(milliseconds: 50),
      );
      expect(found, isNull);
    });
  });

  group('apply', () {
    setUp(() => SharedPreferences.setMockInitialValues({}));

    test('points the app at the server it found, and remembers it', () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      final prefs = await SharedPreferences.getInstance();
      await DevServerDiscovery.apply(prefs, probe: fakeProbe({'192.168.16.211'}).probe, localAddresses: wifi);

      expect(AppConfig.apiBaseUrl, 'http://192.168.16.211:4000/api/v1');
      expect(prefs.getString('dev_server_host'), '192.168.16.211');
    });

    test('image URLs follow the discovered host', () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      final prefs = await SharedPreferences.getInstance();
      await DevServerDiscovery.apply(prefs, probe: fakeProbe({'192.168.16.211'}).probe, localAddresses: wifi);
      expect(
        AppConfig.mediaUrl('http://localhost:4000/uploads/a.jpg'),
        'http://192.168.16.211:4000/uploads/a.jpg',
      );
    });

    test('keeps the normal default when nothing is found', () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      final prefs = await SharedPreferences.getInstance();
      await DevServerDiscovery.apply(prefs, probe: fakeProbe({}).probe, localAddresses: wifi);

      expect(AppConfig.apiBaseUrl, 'http://10.0.2.2:4000/api/v1');
      expect(prefs.getString('dev_server_host'), isNull);
    });

    test('never throws, even if the network lookup fails', () async {
      final prefs = await SharedPreferences.getInstance();
      await DevServerDiscovery.apply(
        prefs,
        probe: fakeProbe({}).probe,
        localAddresses: () async => throw const FormatException('no interfaces'),
      );
      expect(AppConfig.hasExplicitBaseUrl, isFalse);
    });
  });
}
