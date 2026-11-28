import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:skeletonizer/skeletonizer.dart';
import 'package:yatrix/features/notifications/domain/entities/notification_item.dart';
import 'package:yatrix/features/rides/domain/entities/ride.dart';
import 'package:yatrix/shared/widgets/app_error_widget.dart';
import 'package:yatrix/shared/widgets/async_list_view.dart';
import 'package:yatrix/shared/widgets/empty_state.dart';

Widget _host(Widget child) => MaterialApp(home: Scaffold(body: child));

AsyncListView<String> _list(
  AsyncValue<List<String>> value, {
  VoidCallback? onRetry,
  Future<void> Function()? onRefresh,
  Widget? header,
  List<String>? seen,
}) =>
    AsyncListView<String>(
      value: value,
      skeletonItem: (i) => 'skeleton-$i',
      itemBuilder: (context, item) {
        seen?.add(item);
        return ListTile(title: Text(item));
      },
      empty: const EmptyState(icon: Icons.inbox, title: 'Nothing here', message: 'Come back later.'),
      onRetry: onRetry ?? () {},
      onRefresh: onRefresh,
      header: header,
    );

void main() {
  testWidgets('loading shows skeleton rows built from skeleton data, not a spinner', (tester) async {
    final seen = <String>[];
    await tester.pumpWidget(_host(_list(const AsyncLoading(), seen: seen)));
    await tester.pump();

    expect(find.byType(Skeletonizer), findsOneWidget);
    expect(tester.widget<Skeletonizer>(find.byType(Skeletonizer)).enabled, isTrue);
    expect(find.byType(CircularProgressIndicator), findsNothing);
    // Five distinct placeholder ids, so rows that key on id never collide.
    expect(seen.toSet(), {'skeleton-0', 'skeleton-1', 'skeleton-2', 'skeleton-3', 'skeleton-4'});
  });

  testWidgets('data shows the rows, with the header first and no skeleton', (tester) async {
    await tester.pumpWidget(_host(_list(const AsyncData(['a', 'b']), header: const Text('HEADER'))));
    await tester.pump();

    expect(find.byType(Skeletonizer), findsNothing);
    expect(find.text('a'), findsOneWidget);
    expect(find.text('b'), findsOneWidget);
    final header = tester.getTopLeft(find.text('HEADER')).dy;
    expect(header, lessThan(tester.getTopLeft(find.text('a')).dy));
  });

  testWidgets('empty shows the empty widget, without the header', (tester) async {
    await tester.pumpWidget(_host(_list(const AsyncData(<String>[]), header: const Text('HEADER'))));
    await tester.pump();

    expect(find.text('Nothing here'), findsOneWidget);
    expect(find.text('HEADER'), findsNothing);
  });

  testWidgets('error shows the message and retry calls back', (tester) async {
    var retried = 0;
    await tester.pumpWidget(_host(_list(AsyncError('boom', StackTrace.empty), onRetry: () => retried++)));
    await tester.pump();

    expect(find.byType(AppErrorWidget), findsOneWidget);
    expect(find.text('boom'), findsOneWidget);
    await tester.tap(find.text('Try again'));
    expect(retried, 1);
  });

  testWidgets('errorText turns an error into a friendly message', (tester) async {
    await tester.pumpWidget(_host(AsyncListView<String>(
      value: AsyncError(Exception('raw'), StackTrace.empty),
      skeletonItem: (i) => '$i',
      itemBuilder: (context, item) => Text(item),
      empty: const SizedBox(),
      onRetry: () {},
      errorText: (_) => 'Could not load. Check your connection.',
    )));
    await tester.pump();
    expect(find.text('Could not load. Check your connection.'), findsOneWidget);
    expect(find.textContaining('raw'), findsNothing);
  });

  testWidgets('pull-to-refresh works from the empty state too', (tester) async {
    var refreshed = 0;
    await tester.pumpWidget(_host(_list(const AsyncData(<String>[]), onRefresh: () async => refreshed++)));
    await tester.pump();

    await tester.fling(find.text('Nothing here'), const Offset(0, 400), 1000);
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    expect(refreshed, 1);
  });

  testWidgets('pull-to-refresh works on a short list', (tester) async {
    var refreshed = 0;
    await tester.pumpWidget(_host(_list(const AsyncData(['only one']), onRefresh: () async => refreshed++)));
    await tester.pump();

    await tester.fling(find.text('only one'), const Offset(0, 400), 1000);
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    expect(refreshed, 1);
  });

  group('skeleton factories', () {
    test('give distinct ids and never point at a network image', () {
      final rides = [for (var i = 0; i < 3; i++) Ride.skeleton(id: 'skeleton-$i')];
      expect(rides.map((r) => r.id).toSet(), hasLength(3));
      expect(rides.first.imageUrl, isEmpty);
      expect(rides.first.organizerAvatarUrl, isEmpty);
      expect(rides.first.title, isNotEmpty); // BoneMock text gives the bones their width
    });

    test('notification skeleton carries text for the bones', () {
      final n = NotificationItem.skeleton(id: 'skeleton-1');
      expect(n.id, 'skeleton-1');
      expect(n.title, isNotEmpty);
      expect(n.description, isNotEmpty);
    });
  });
}
