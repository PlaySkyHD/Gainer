import 'dart:async';
import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/models/api/api_models.dart';
import 'package:gainer_mobile/data/repositories/connectors/assistant_connections.dart';
import 'package:gainer_mobile/data/repositories/onboarding/first_steps.dart';
import 'package:gainer_mobile/data/repositories/release_notes/release_notes_repository.dart';
import 'package:gainer_mobile/data/services/api/api_client.dart';
import 'package:gainer_mobile/data/services/auth/mobile_auth_controller.dart';
import 'package:gainer_mobile/data/services/local/local_database.dart';
import 'package:gainer_mobile/data/services/platform/pigeon_native_features_platform.dart';
import 'package:gainer_mobile/data/services/platform/platform_ports.dart';
import 'package:gainer_mobile/domain/models/cardio/cardio_draft.dart';
import 'package:gainer_mobile/domain/models/release_notes/release_notes.dart';
import 'package:gainer_mobile/ui/core/app.dart';
import 'package:gainer_mobile/ui/core/navigation/close_root_routes.dart';
import 'package:gainer_mobile/ui/core/shell/mobile_shell.dart';
import 'package:gainer_mobile/ui/core/theme.dart';
import 'package:gainer_mobile/ui/core/view_models/mobile_shell_view_model.dart';
import 'package:gainer_mobile/ui/features/access/assistant_prompt.dart';
import 'package:gainer_mobile/ui/features/access/auth_screen.dart';
import 'package:gainer_mobile/ui/features/access/connector_guide_screen.dart';
import 'package:gainer_mobile/ui/features/access/invitation_link_prompt.dart';
import 'package:gainer_mobile/ui/features/profile/personal_data_screen.dart';
import 'package:gainer_mobile/ui/features/release_notes/release_notes_prompt.dart';
import 'package:gainer_mobile/ui/features/training_import/training_import_screen.dart';

import '../core/kennung_finder.dart';

const _hint = 'Gainer mit deinem KI-Assistenten nutzen';
const _choice = 'Bisherige Trainings mitbringen';
const _invitation = 'Einladung annehmen?';

void main() {
  group('existing account', () {
    final ways = <String, Future<void> Function(WidgetTester)>{
      '„Später“': (tester) => tester.tap(find.text('Später')),
      'X': (tester) => tester.tap(find.bySemanticsLabel('Schließen')),
      'the background': (tester) => tester.tapAt(const Offset(200, 20)),
      'a swipe': (tester) =>
          tester.fling(find.text(_hint), const Offset(0, 500), 2000),
    };
    for (final MapEntry(key: name, value: close) in ways.entries) {
      testWidgets('sees the hint once; $name counts as seen', (tester) async {
        final app = await _start(tester);
        expect(find.text(_hint), findsOneWidget);
        // Offen ist nicht gesehen: Ein Abbruch jetzt zeigt es wieder.
        expect(await app.seen(), isNull);

        await close(tester);
        await tester.pumpAndSettle();
        expect(find.text(_hint), findsNothing);
        expect(await app.seen(), 'done');

        await app.restart();
        expect(find.text(_hint), findsNothing);
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('„Einrichten“ opens the guide and counts as seen', (
      tester,
    ) async {
      final app = await _start(tester);
      await tester.tap(find.text('Einrichten'));
      await tester.pumpAndSettle();

      expect(find.text(_hint), findsNothing);
      expect(find.byType(ConnectorGuideScreen), findsOneWidget);
      expect(find.text('https://api.example.test/api/v1/mcp'), findsOneWidget);
      expect(await app.seen(), 'done');

      // Zurück aus der Anleitung kennt „Mehr“ den neuen Stand.
      app.server.connected = true;
      Navigator.of(tester.element(find.byType(ConnectorGuideScreen))).pop();
      await tester.pumpAndSettle();
      expect(app.account.assistants.connected.value, isTrue);
    });

    testWidgets('a marker that cannot be saved does not disturb', (
      tester,
    ) async {
      final app = await _start(tester);
      await app.account.database.customStatement(
        'CREATE TRIGGER block BEFORE INSERT ON local_sync_metadata '
        "BEGIN SELECT RAISE(ABORT, 'blocked'); END",
      );
      await tester.tap(find.text('Später'));
      await tester.pumpAndSettle();

      expect(find.text(_hint), findsNothing);
      expect(tester.takeException(), isNull);
    });
  });

  group('new account', () {
    testWidgets('waits for the first full pull, then sees the choice once', (
      tester,
    ) async {
      final app = await _start(tester, phase: null);
      expect(find.text(_choice), findsNothing);
      expect(app.server.listCalls, 0);

      await app.account.firstSteps.onSyncFinished(pulled: true);
      await tester.pumpAndSettle();
      expect(app.account.firstSteps.phase.value, FirstStepsPhase.active);
      expect(find.text(_choice), findsOneWidget);
      expect(findKennung('Empfohlen'), findsOneWidget);
      expect(findKennung('Weitere Möglichkeit'), findsOneWidget);
      expect(find.text(_hint), findsNothing);

      await tester.tap(find.text('Ohne Übernahme starten'));
      await tester.pumpAndSettle();
      expect(await app.seen(), 'done');

      // Auch als bestehendes Konto kommt kein zweites Sheet.
      await app.account.firstSteps.finish();
      await app.restart();
      expect(find.text(_choice), findsNothing);
      expect(find.text(_hint), findsNothing);
    });

    testWidgets('„KI-Assistent verbinden“ opens the guide', (tester) async {
      await _start(tester, phase: 'active');
      await tester.tap(find.text('KI-Assistent verbinden'));
      await tester.pumpAndSettle();

      expect(find.text(_choice), findsNothing);
      expect(find.byType(ConnectorGuideScreen), findsOneWidget);
    });

    testWidgets('„Aus Screenshots übernehmen“ counts as seen; adopted plans '
        'lead to the training tab', (tester) async {
      final app = await _start(tester, phase: 'active');
      await tester.tap(find.text('Aus Screenshots übernehmen'));
      await tester.pumpAndSettle();
      expect(find.text(_choice), findsNothing);
      expect(find.byType(TrainingImportScreen), findsOneWidget);
      expect(await app.seen(), 'done');

      Navigator.of(tester.element(find.byType(TrainingImportScreen))).pop(2);
      await tester.pumpAndSettle();
      expect(app.controller.shell.selectedIndex, MobileArea.training.index);
      expect(find.text('2 Pläne übernommen'), findsOneWidget);
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();
    });
  });

  testWidgets('a connected assistant marks it silently, also for later', (
    tester,
  ) async {
    final app = await _start(tester, connected: true);
    expect(find.text(_hint), findsNothing);
    expect(await app.seen(), 'done');

    app.server.connected = false;
    await app.restart();
    expect(find.text(_hint), findsNothing);
  });

  testWidgets('disconnecting in a start that skipped the check keeps it away', (
    tester,
  ) async {
    final app = await _start(tester, connected: true, notes: _notes);
    await tester.tap(find.text('Weiter'));
    await tester.pumpAndSettle();
    expect(app.server.listCalls, 0);

    // „KI-Assistent“ lädt die Liste, danach trennt der Nutzer.
    await app.controller.listConnectors();
    app.server.connected = false;
    await app.restart();
    expect(find.text(_hint), findsNothing);
  });

  group('this start does not fit', () {
    /// Nichts erscheint, nichts gilt als gesehen; nach [fix] kommt das Sheet
    /// beim nächsten Start.
    Future<void> expectNextStart(
      WidgetTester tester,
      _App app, {
      FutureOr<void> Function()? fix,
    }) async {
      expect(find.text(_hint), findsNothing);
      expect(await app.seen(), isNull);
      await fix?.call();
      // Im selben Start bleibt es dabei.
      app.controller.receiveInvitation('token');
      app.controller.discardPendingInvitation();
      await tester.pumpAndSettle();
      if (find.text(_invitation).evaluate().isNotEmpty) {
        await tester.tap(find.text('Abbrechen'));
        await tester.pumpAndSettle();
      }
      expect(find.text(_hint), findsNothing);

      await app.restart();
      expect(find.text(_hint), findsOneWidget);
      expect(tester.takeException(), isNull);
    }

    testWidgets('connections cannot be loaded', (tester) async {
      final app = await _start(tester, failList: true);
      await expectNextStart(
        tester,
        app,
        fix: () => app.server.failList = false,
      );
    });

    testWidgets('a workout is running', (tester) async {
      final app = await _start(
        tester,
        before: (account) async => account.training.startEmpty(),
      );
      expect(app.server.listCalls, 0);
      await expectNextStart(
        tester,
        app,
        fix: () async {
          final active = (await app.account.training.readDiary()).single;
          await app.account.training.deleteWorkout(active.workoutId);
        },
      );
    });

    testWidgets('a cardio session is running', (tester) async {
      final app = await _start(
        tester,
        before: (account) => account.cardio.writeDraft(
          CardioDraft(
            sessionId: '30000000-0000-4000-8000-000000000001',
            startedAtUtc: DateTime.utc(2026, 12, 28, 12),
            warmupSeconds: 0,
          ),
        ),
      );
      expect(app.server.listCalls, 0);
      await expectNextStart(
        tester,
        app,
        fix: () => app.account.cardio.clearDraft(),
      );
    });

    testWidgets('a workout starts while the connections load', (tester) async {
      final app = await _start(tester, holdList: true);
      await app.account.training.startEmpty();
      app.server.hold!.complete();
      await tester.pumpAndSettle();

      expect(app.server.listCalls, 1);
      expect(find.text(_hint), findsNothing);
      expect(await app.seen(), isNull);
      // Verzögerter Sync nach dem Anlegen.
      await tester.pump(const Duration(seconds: 10));
    });

    testWidgets('a newer request already found an assistant', (tester) async {
      final app = await _start(tester, holdList: true);
      final hold = app.server.hold!;
      app.server
        ..hold = null
        ..connected = true;
      // „Mehr“ lädt neu, während die erste Abfrage noch läuft.
      await app.controller.listConnectors();
      await tester.pumpAndSettle();
      app.server.connected = false;
      hold.complete();
      await tester.pumpAndSettle();

      expect(app.server.listCalls, 2);
      expect(find.text(_hint), findsNothing);
      expect(await app.seen(), 'done');
    });

    testWidgets('a newer answer arrives at any point of the last check', (
      tester,
    ) async {
      final outcomes = <bool>{};
      for (var delay = 0; delay < 40; delay++) {
        await tester.pumpWidget(const SizedBox());
        final app = await _start(tester, holdList: true);
        final older = app.server.hold!;
        final newer = app.server.hold = Completer<void>();
        final answer = app.account.assistants.list();
        older.complete();
        for (var i = 0; i < delay; i++) {
          await Future<void>.microtask(() {});
        }
        app.server.connected = true;
        newer.complete();
        await answer;
        // Nur ein Sheet, das vor der Antwort offen war, darf stehen bleiben.
        final openBefore = tester
            .state<NavigatorState>(find.byType(Navigator).first)
            .canPop();
        await tester.pumpAndSettle();
        expect(
          find.text(_hint),
          openBefore ? findsOneWidget : findsNothing,
          reason: 'delay $delay',
        );
        outcomes.add(openBefore);
      }
      // Die Verzögerungen decken die ganze Prüfung bis zum Anzeigen ab.
      expect(outcomes, {true, false});
    });

    testWidgets('„Neu in Gainer“ was shown', (tester) async {
      final app = await _start(tester, notes: _notes);
      expect(find.text('Neu in Gainer 0.3.0'), findsOneWidget);
      await tester.tap(find.text('Weiter'));
      await tester.pumpAndSettle();
      expect(app.server.listCalls, 0);
      await expectNextStart(tester, app);
    });

    testWidgets('another page is open', (tester) async {
      final app = await _start(tester, phase: null);
      unawaited(
        Navigator.of(tester.element(find.text('Home'))).push(
          CupertinoPageRoute<void>(builder: (_) => const Text('Other page')),
        ),
      );
      await tester.pumpAndSettle();
      await app.setPhase('done');
      await app.account.firstSteps.onSyncFinished(pulled: true);
      await tester.pumpAndSettle();
      expect(find.text(_hint), findsNothing);
      expect(find.text(_choice), findsNothing);
      expect(await app.seen(), isNull);
      expect(app.start.decidedAccounts, hasLength(1));
    });

    testWidgets('someone is typing', (tester) async {
      final app = await _start(tester, phase: null);
      await tester.tap(find.byType(CupertinoTextField));
      await tester.pump();
      await app.account.firstSteps.onSyncFinished(pulled: true);
      await tester.pumpAndSettle();

      expect(find.text(_choice), findsNothing);
      expect(tester.testTextInput.isVisible, isTrue);
      expect(await app.seen(), isNull);
    });
  });

  group('offline', () {
    testWidgets('shows nothing; online again it asks', (tester) async {
      final app = await _start(tester, offline: true);
      expect(app.account.online, isFalse);
      expect(find.text(_hint), findsNothing);
      expect(app.server.listCalls, 0);
      expect(app.start.decidedAccounts, isEmpty);

      app.server.offline = false;
      await _untilDone(
        tester,
        app.controller.login('member@example.test', 'password'),
      );
      expect(app.account.online, isTrue);
      // Das Konto öffnet hier mit einer leeren Datenbank, gilt also als neu.
      await app.account.firstSteps.onSyncFinished(pulled: true);
      await tester.pumpAndSettle();
      expect(find.text(_choice), findsOneWidget);
    });
  });

  group('sheets the app closes itself', () {
    testWidgets('an open invitation goes first', (tester) async {
      final app = await _start(tester, invitation: true);
      expect(find.text(_invitation), findsOneWidget);
      expect(find.text(_hint), findsNothing);

      await tester.tap(find.text('Abbrechen'));
      await tester.pumpAndSettle();
      expect(find.text(_hint), findsOneWidget);
      expect(await app.seen(), isNull);
    });

    testWidgets('an invitation replaces the open sheet; it comes back', (
      tester,
    ) async {
      final app = await _start(tester);
      expect(find.text(_hint), findsOneWidget);

      app.controller.receiveInvitation('token');
      await tester.pumpAndSettle();
      expect(find.text(_invitation), findsOneWidget);
      expect(find.text(_hint), findsNothing);
      expect(await app.seen(), isNull);

      await tester.tap(find.text('Abbrechen'));
      await tester.pumpAndSettle();
      expect(find.text(_hint), findsOneWidget);
      await tester.tap(find.text('Später'));
      await tester.pumpAndSettle();
      expect(await app.seen(), 'done');
      expect(tester.takeException(), isNull);
    });

    testWidgets('an invitation arrives at any point while it opens', (
      tester,
    ) async {
      var betweenPushAndBuild = 0;
      for (var delay = 0; delay < 40; delay++) {
        await tester.pumpWidget(const SizedBox());
        final app = await _start(tester, holdList: true);
        app.server.hold!.complete();
        for (var i = 0; i < delay; i++) {
          await Future<void>.microtask(() {});
        }
        final pushed = tester
            .state<NavigatorState>(find.byType(Navigator).first)
            .canPop();
        // Ohne Frame seit dem Öffnen ist das Sheet noch nicht gebaut.
        if (pushed && find.text(_hint).evaluate().isEmpty) {
          betweenPushAndBuild++;
        }
        app.controller.receiveInvitation('token');
        await tester.pumpAndSettle();
        expect(find.text(_invitation), findsOneWidget, reason: 'delay $delay');
        expect(find.text(_hint), findsNothing, reason: 'delay $delay');
        expect(await app.seen(), isNull, reason: 'delay $delay');

        await tester.tap(find.text('Abbrechen'));
        await tester.pumpAndSettle();
        expect(find.text(_hint), findsOneWidget, reason: 'delay $delay');
      }
      expect(betweenPushAndBuild, inExclusiveRange(0, 40));
    });

    testWidgets('closing all routes leaves it unseen', (tester) async {
      final app = await _start(tester);
      expect(find.text(_hint), findsOneWidget);

      // Weg der Gesundheits-Einwilligung und des Abmeldens.
      unawaited(app.routes.closeAll());
      await tester.pumpAndSettle();
      expect(find.text(_hint), findsNothing);
      expect(await app.seen(), isNull);
      expect(app.start.decidedAccounts, isEmpty);
    });
  });

  testWidgets('a second account on the device has its own marker', (
    tester,
  ) async {
    final app = await _start(tester);
    await tester.tap(find.text('Später'));
    await tester.pumpAndSettle();

    await _untilDone(tester, app.controller.logout());
    await _untilDone(
      tester,
      app.controller.login('other@example.test', 'password'),
    );
    await app.account.firstSteps.onSyncFinished(pulled: true);
    await tester.pumpAndSettle();

    expect(app.account.session.email, 'other@example.test');
    expect(find.text(_choice), findsOneWidget);
    expect(await app.seen(), isNull);
  });

  testWidgets('the app itself wires release notes, hint and shell', (
    tester,
  ) async {
    await _startRealApp(tester, _Server());
    await _pumpUntil(tester, find.text(_hint));
    await tester.pumpAndSettle();
    expect(find.text(_hint), findsOneWidget);

    await tester.tap(find.text('Später'));
    await tester.pumpAndSettle();
    expect(find.text(_hint), findsNothing);
    await tester.pumpWidget(const SizedBox());
    await _settle(tester);
  });

  testWidgets('a new account gets the choice after „Persönliche Daten“', (
    tester,
  ) async {
    final server = _Server()..hold = Completer<void>();
    final controller = await _startRealApp(tester, server, existing: false);
    final account = controller.account!;
    // Reihenfolge wie nach dem ersten vollständigen Pull.
    unawaited(
      account.firstSteps
          .onSyncFinished(pulled: true)
          .then((_) => account.personalData.onSyncFinished(pulled: true)),
    );
    await _pumpUntil(tester, find.byType(PersonalDataScreen));
    server.hold!.complete();
    await _settle(tester);
    expect(find.text(_choice), findsNothing);

    await tester.tap(find.byKey(const ValueKey('personal-data-later')));
    await _pumpUntil(tester, find.text(_choice));
    await tester.pumpAndSettle();
    expect(find.byType(PersonalDataScreen), findsNothing);
    expect(find.text(_choice), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await _settle(tester);
  });

  testWidgets('an open subpage of the tab is not covered', (tester) async {
    final server = _Server()..hold = Completer<void>();
    final controller = await _startRealApp(tester, server);
    controller.shell.selectTab(MobileArea.more.index);
    await _settle(tester);
    await tester.tap(find.byKey(const ValueKey('more-personal-data')));
    await _pumpUntil(tester, find.byType(PersonalDataScreen));
    expect(server.listCalls, greaterThan(0));
    server.hold!.complete();
    await _settle(tester);

    expect(find.byType(PersonalDataScreen), findsOneWidget);
    expect(find.text(_hint), findsNothing);
    await tester.pumpWidget(const SizedBox());
    await _settle(tester);
  });

  group('presentation', () {
    testWidgets('the title is a heading', (tester) async {
      final semantics = tester.ensureSemantics();
      await _start(tester, phase: 'active');
      expect(
        tester.getSemantics(find.text(_choice)),
        isSemantics(label: _choice, isHeader: true),
      );
      semantics.dispose();
    });

    for (final scale in [1.4, 2.0]) {
      for (final (phase, button) in [
        ('done', 'Später'),
        ('active', 'Ohne Übernahme starten'),
      ]) {
        testWidgets('no overflow at 320 pt and scale $scale: $button', (
          tester,
        ) async {
          await _start(
            tester,
            phase: phase,
            textScale: scale,
            size: const Size(320, 568),
          );
          expect(tester.takeException(), isNull);
          expect(find.text(button).hitTestable(), findsOneWidget);
          await tester.drag(
            find.byKey(const ValueKey('assistant-sheet-scroll')),
            const Offset(0, -400),
          );
          await tester.pumpAndSettle();
          expect(find.text(button).hitTestable(), findsOneWidget);
          expect(tester.takeException(), isNull);
        });
      }
    }
  });

  for (final (phase, name) in [
    ('done', 'assistant_hint_sheet'),
    ('active', 'bring_trainings_sheet'),
  ]) {
    testWidgets('$name matches golden', (tester) async {
      await _start(tester, phase: phase, size: const Size(390, 844));
      await expectLater(
        find.byType(CupertinoApp),
        matchesGoldenFile('goldens/${name}_light.png'),
      );
      expect(tester.takeException(), isNull);
    }, tags: ['golden']);
  }
}

const _notes = ReleaseNotes(
  version: '0.3.0',
  sections: [
    ReleaseNotesSection(title: 'Neu und verbessert', items: ['Heatmap.']),
  ],
);

/// Eine laufende App; [restart] startet sie mit denselben Daten neu.
class _App {
  _App(this.tester, this.server, this.controller, this.pump);

  final WidgetTester tester;
  final _Server server;
  final MobileAuthController controller;
  final Future<void> Function(_App app) pump;
  var start = StartPromptState();
  var routes = RootRouteCloser();

  AccountScope get account => controller.account!;

  Future<Object?> seen() =>
      account.store.readSyncMetadata(assistantPromptStateKey);

  Future<void> setPhase(String phase) =>
      account.store.writeSyncMetadata(firstStepsStateKey, phase);

  Future<void> restart() async {
    await tester.pumpWidget(const SizedBox());
    start = StartPromptState();
    routes = RootRouteCloser();
    await pump(this);
  }
}

/// Startet die ganze App mit wiederhergestelltem Konto. „Neu in Gainer“ ist
/// schon gesehen, bleibt also aus und gibt den Hinweis frei.
Future<MobileAuthController> _startRealApp(
  WidgetTester tester,
  _Server server, {
  bool existing = true,
}) async {
  final controller = _controller(
    server,
    checkpoint: Uint8List.fromList(_userIdOf('member').codeUnits),
    seedAccount: (database) async {
      if (!existing) return;
      await database
          .into(database.localSyncMetadata)
          .insert(
            LocalSyncMetadataCompanion.insert(
              key: firstStepsStateKey,
              valueJson: jsonEncode('done'),
            ),
          );
    },
    seedInstallation: (database) =>
        InstallationReleaseNotesSeenStore(database).markSeen('999.0.0'),
  );
  tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
  await tester.pumpWidget(
    GainerMobileApp(
      configuration: controller.configuration,
      authControllerFactory: (_) => controller,
    ),
  );
  await _pumpUntil(tester, find.byType(MobileShell));
  expect(controller.account, isNotNull);
  return controller;
}

/// Startet mit angemeldetem Konto. [phase] ist der gespeicherte Stand von
/// „Erste Schritte“; ohne ihn steht der erste vollständige Pull noch aus.
Future<_App> _start(
  WidgetTester tester, {
  String? phase = 'done',
  bool connected = false,
  bool failList = false,
  bool holdList = false,
  bool offline = false,
  bool invitation = false,
  ReleaseNotes? notes,
  Future<void> Function(AccountScope account)? before,
  double textScale = 1,
  Size size = const Size(400, 800),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final server = _Server()
    ..connected = connected
    ..failList = failList
    ..offline = offline;
  if (holdList) server.hold = Completer<void>();
  final controller = _controller(
    server,
    checkpoint: offline
        ? Uint8List.fromList(_userIdOf('member').codeUnits)
        : null,
  );
  addTearDown(controller.dispose);
  // Hält den Vordergrund-Sync an.
  tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
  await controller.initialize();
  if (!offline) await controller.login('member@example.test', 'password');
  if (invitation) controller.receiveInvitation('token');
  final app = _App(tester, server, controller, (app) async {
    await tester.pumpWidget(_widget(app, notes, textScale));
    await tester.pumpAndSettle();
  });
  if (phase != null) await app.setPhase(phase);
  await before?.call(app.account);
  await app.pump(app);
  return app;
}

/// Verschachtelt wie die App.
Widget _widget(_App app, ReleaseNotes? notes, double textScale) => CupertinoApp(
  debugShowCheckedModeBanner: false,
  theme: GainerTheme.light,
  navigatorObservers: [app.routes],
  builder: (context, child) => MediaQuery(
    data: MediaQuery.of(context)
        .copyWith(textScaler: TextScaler.linear(textScale)),
    child: child!,
  ),
  home: AnimatedBuilder(
    animation: app.controller,
    builder: (context, _) {
      final account = app.controller.account;
      if (account == null) return AuthScreen(controller: app.controller);
      return InvitationLinkPrompt(
        controller: app.controller,
        child: ReleaseNotesPrompt(
          key: ValueKey('notes:${account.generation}'),
          controller: app.controller,
          loadNotes: () async => notes,
          onDecided: app.start.reportReleaseNotes,
          child: AssistantPrompt(
            key: ValueKey('assistant:${account.generation}'),
            controller: app.controller,
            account: account,
            start: app.start,
            child: const CupertinoPageScaffold(
              child: SafeArea(
                child: Column(children: [Text('Home'), CupertinoTextField()]),
              ),
            ),
          ),
        ),
      );
    },
  ),
);

/// Das Schließen eines Kontos endet außerhalb der Fake-Uhr.
Future<void> _untilDone(WidgetTester tester, Future<void> work) async {
  var done = false;
  unawaited(work.whenComplete(() => done = true));
  for (var i = 0; i < 50 && !done; i++) {
    await _tick(tester);
  }
  expect(done, isTrue);
  await work;
  await tester.pumpAndSettle();
}

Future<void> _pumpUntil(WidgetTester tester, Finder finder) async {
  for (var i = 0; i < 50 && finder.evaluate().isEmpty; i++) {
    await _tick(tester);
  }
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 5; i++) {
    await _tick(tester);
  }
}

Future<void> _tick(WidgetTester tester) async {
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 20)),
  );
  await tester.pump(const Duration(milliseconds: 50));
}

String _userIdOf(String name) => name == 'member'
    ? '20000000-0000-4000-8000-000000000002'
    : '20000000-0000-4000-8000-000000000003';

MobileAuthController _controller(
  _Server server, {
  Uint8List? checkpoint,
  Future<void> Function(LocalDatabase database)? seedAccount,
  Future<void> Function(LocalDatabase database)? seedInstallation,
}) => _RestoredController(
  configuration: MobileAppConfiguration(
    api: Uri.parse('https://api.example.test'),
  ),
  apiFactory: (configuration) => _Api(configuration, server),
  secureSessions: _MemorySecureSession()..value = checkpoint,
  nativeFeatures: _QuietNativeFeatures(),
  accountDatabaseFactory: (_) => _database(seedAccount),
  installationDatabaseFactory: () => _database(seedInstallation),
);

Future<LocalDatabase> _database(
  Future<void> Function(LocalDatabase database)? seed,
) async {
  final database = LocalDatabase(NativeDatabase.memory());
  await seed?.call(database);
  return database;
}

/// Wie nach einem Update: „Neu in Gainer“ darf ohne Merker erscheinen.
class _RestoredController extends MobileAuthController {
  _RestoredController({
    required super.configuration,
    super.apiFactory,
    super.secureSessions,
    super.nativeFeatures,
    super.accountDatabaseFactory,
    super.installationDatabaseFactory,
  });

  @override
  bool get restoredAccountAtStartup => true;
}

class _Server {
  bool connected = false;
  bool failList = false;
  bool offline = false;
  int listCalls = 0;
  Completer<void>? hold;
}

class _Api extends ApiClient {
  _Api(ApiConfiguration configuration, this.server)
    : super(configuration: configuration);

  final _Server server;
  String _name = 'member';

  @override
  void clearTokens() {}

  @override
  Future<ApiTokenResponse> login(ApiLoginRequest request) async {
    _name = request.email.split('@').first;
    return const ApiTokenResponse(
      accessToken: 'access',
      expiresIn: 900,
      refreshToken: 'refresh',
    );
  }

  @override
  Future<ApiSession?> getSession() async {
    if (server.offline) {
      throw const ApiException(
        statusCode: 503,
        code: 'http_503',
        message: 'unavailable',
      );
    }
    return ApiSession(
      userId: _userIdOf(_name),
      email: '$_name@example.test',
      isAccountOperator: false,
    );
  }

  @override
  Uint8List createSecureCheckpoint(ApiSession session) =>
      Uint8List.fromList(session.userId.codeUnits);

  @override
  ApiSessionCheckpoint restoreSecureCheckpoint(Uint8List bytes) =>
      ApiSessionCheckpoint(
        userId: String.fromCharCodes(bytes),
        email: 'member@example.test',
      );

  @override
  Future<void> logout() async {}

  @override
  Future<List<ApiPasskey>> listPasskeys() async => [
    ApiPasskey(id: 'key', name: 'iPhone', createdAt: DateTime.utc(2026)),
  ];

  @override
  Future<List<ApiConnectorSession>> listConnectors() async {
    server.listCalls++;
    await server.hold?.future;
    if (server.failList) {
      throw const ApiException(
        statusCode: null,
        code: 'network_error',
        message: 'offline',
      );
    }
    return [
      if (server.connected)
        ApiConnectorSession(
          id: '40000000-0000-4000-8000-000000000001',
          name: 'ChatGPT',
          createdAt: DateTime.utc(2026, 11, 20),
          lastUsedAt: DateTime.utc(2026, 11, 26),
        ),
    ];
  }
}

class _MemorySecureSession implements SecureSessionPlatform {
  Uint8List? value;

  @override
  Future<void> clearCheckpoint(String apiOrigin) async => value = null;

  @override
  Future<Uint8List?> readCheckpoint(String apiOrigin) async => value;

  @override
  Future<void> writeCheckpoint(String apiOrigin, Uint8List checkpoint) async =>
      value = Uint8List.fromList(checkpoint);
}

class _QuietNativeFeatures extends PigeonNativeFeaturesPlatform {
  @override
  Future<void> publish(NeutralExtensionSnapshot snapshot) async {}

  @override
  Future<void> clear({required int minimumGeneration}) async {}

  @override
  Future<void> endAll() async {}
}
