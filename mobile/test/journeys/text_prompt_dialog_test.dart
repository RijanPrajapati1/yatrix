import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:yatrix/core/network/api_client.dart';
import 'package:yatrix/core/storage/app_database_schema.dart';
import 'package:yatrix/features/journeys/data/journey_local_datasource.dart';
import 'package:yatrix/features/journeys/data/journey_remote_datasource.dart';
import 'package:yatrix/features/journeys/data/journey_repository.dart';
import 'package:yatrix/features/journeys/presentation/providers/journey_providers.dart';
import 'package:yatrix/features/journeys/presentation/screens/journey_detail_screen.dart';
import 'package:yatrix/features/journeys/presentation/widgets/text_prompt_dialog.dart';
import 'package:yatrix/features/pulse/presentation/providers/pulse_providers.dart';
import 'package:yatrix/features/pulse/services/activity_sync_service.dart';

class _NoopSync extends SyncController {
  _NoopSync(super.ref);
  @override
  Future<SyncResult> sync() async => const SyncResult();
}

/// A button that opens the prompt and records what it returned.
class _Host extends StatefulWidget {
  final bool multiline;
  final bool required;
  const _Host({this.multiline = false, this.required = true});
  @override
  State<_Host> createState() => _HostState();
}

class _HostState extends State<_Host> {
  String? result = 'unset';

  @override
  Widget build(BuildContext context) => Scaffold(
        body: Column(children: [
          TextButton(
            onPressed: () async {
              final r = await showTextPrompt(
                context,
                title: 'Add a note',
                hint: 'What is happening?',
                multiline: widget.multiline,
                required: widget.required,
                requiredField: 'A note',
              );
              setState(() => result = r);
            },
            child: const Text('open'),
          ),
          Text('result=$result'),
        ]),
      );
}

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  group('showTextPrompt', () {
    Future<void> open(WidgetTester tester, {bool multiline = false, bool required = true}) async {
      await tester.pumpWidget(MaterialApp(home: _Host(multiline: multiline, required: required)));
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
    }

    testWidgets('an empty answer shows a message instead of closing or crashing', (tester) async {
      await open(tester, multiline: true);
      await tester.tap(find.text('Add'));
      await tester.pumpAndSettle();

      expect(find.text('A note is required'), findsOneWidget);
      expect(find.text('Add a note'), findsOneWidget); // still open
      expect(tester.takeException(), isNull);
    });

    testWidgets('spaces only count as empty', (tester) async {
      await open(tester, multiline: true);
      await tester.enterText(find.byType(TextField), '   ');
      await tester.tap(find.text('Add'));
      await tester.pumpAndSettle();
      expect(find.text('A note is required'), findsOneWidget);
    });

    testWidgets('Enter in a note adds a new line and does not submit or crash', (tester) async {
      await open(tester, multiline: true);
      await tester.enterText(find.byType(TextField), 'Left at dawn');
      await tester.testTextInput.receiveAction(TextInputAction.newline);
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();

      expect(find.text('Add a note'), findsOneWidget); // still open
      expect(tester.takeException(), isNull);
    });

    testWidgets('a valid answer is returned trimmed, and closing is clean', (tester) async {
      await open(tester, multiline: true);
      await tester.enterText(find.byType(TextField), '  Left at dawn  ');
      await tester.tap(find.text('Add'));
      await tester.pump();
      // Step through the closing animation: the field must not touch a disposed controller.
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 40));
      }
      await tester.pumpAndSettle();

      expect(find.text('result=Left at dawn'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Cancel returns null', (tester) async {
      await open(tester);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(find.text('result=null'), findsOneWidget);
    });

    testWidgets('on a single line, Enter confirms; when empty it validates', (tester) async {
      await open(tester);
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      expect(find.text('A note is required'), findsOneWidget);

      await tester.enterText(find.byType(TextField), 'Chame');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      expect(find.text('result=Chame'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('an optional prompt accepts an empty answer', (tester) async {
      await open(tester, required: false);
      await tester.tap(find.text('Add'));
      await tester.pumpAndSettle();
      expect(find.text('result='), findsOneWidget);
    });
  });

  group('adding a note on the journey screen', () {
    late JourneyRepository repo;
    late JourneyLocalDataSource local;
    late String journeyId;

    setUp(() async {
      // The map's tile cache asks the platform for a directory; point it at a temp one.
      final tmp = Directory.systemTemp.createTempSync('tiles').path;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('plugins.flutter.io/path_provider'),
        (call) async => tmp,
      );
      addTearDown(() => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(const MethodChannel('plugins.flutter.io/path_provider'), null));
      final db = await databaseFactoryFfi.openDatabase(
        inMemoryDatabasePath,
        options: OpenDatabaseOptions(
          version: AppDatabaseSchema.version,
          onConfigure: AppDatabaseSchema.onConfigure,
          onCreate: AppDatabaseSchema.onCreate,
        ),
      );
      addTearDown(db.close);
      local = JourneyLocalDataSource(db, 'u1');
      repo = JourneyRepository(local, JourneyRemoteDataSource(ApiClient(Dio())));
      journeyId = (await repo.create(title: 'Trek')).id;
    });

    Future<void> openJourney(WidgetTester tester) async {
      tester.view.physicalSize = const Size(900, 3200);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(ProviderScope(
        overrides: [
          syncControllerProvider.overrideWith((ref) => _NoopSync(ref)),
          journeyRepositoryProvider.overrideWith((ref) async => repo),
        ],
        child: MaterialApp(home: JourneyDetailScreen(journeyId: journeyId)),
      ));
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pumpAndSettle();
    }

    testWidgets('Enter, an empty Add, then a real note: no red screen, note saved', (tester) async {
      await openJourney(tester);
      await tester.tap(find.text('Note').first);
      await tester.pumpAndSettle();

      await tester.testTextInput.receiveAction(TextInputAction.newline);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Add'));
      await tester.pumpAndSettle();
      expect(find.text('A note is required'), findsOneWidget);

      await tester.enterText(find.byType(TextField), 'Left at dawn');
      await tester.tap(find.text('Add'));
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 150)));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      final stops = await local.stops(journeyId);
      expect(stops.map((s) => s.text), ['Left at dawn']);
    });
  });
}
