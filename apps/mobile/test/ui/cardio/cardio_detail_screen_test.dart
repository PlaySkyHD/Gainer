import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/models/api/strava_api_models.dart';
import 'package:gainer_mobile/data/models/local/local_aggregate.dart';
import 'package:gainer_mobile/data/models/local/local_mutation.dart';
import 'package:gainer_mobile/data/repositories/cardio/cardio_repository.dart';
import 'package:gainer_mobile/data/repositories/sync/local_sync_store.dart';
import 'package:gainer_mobile/domain/models/cardio/cardio_session.dart';
import 'package:gainer_mobile/ui/core/components/components.dart';
import 'package:gainer_mobile/ui/features/cardio/cardio_detail_screen.dart';

import '../core/kennung_finder.dart';
import '../feedback_test_support.dart';
import '../strava/strava_test_support.dart';
import '../training/training_test_support.dart';
import 'cardio_test_support.dart';

void main() {
  late CardioHarness harness;

  setUp(() async {
    harness = await CardioHarness.create();
  });

  tearDown(() async => harness.dispose());

  /// Fünf Werte mit Lücke: Ø 128,5 bpm, Max 141 bpm, 10 s im Zielbereich.
  Future<CardioSession> seedSmall(WidgetTester tester) async {
    final session = await tester.runAsync(
      () => harness.seedSession(
        start: DateTime(2026, 10, 18, 10, 15).toUtc(),
        length: const Duration(seconds: 20),
        heartRate: const [118, 125, 0, 141, 130],
      ),
    );
    return session!;
  }

  Future<void> openDetail(
    WidgetTester tester,
    String sessionId, {
    Brightness brightness = Brightness.light,
    double textScale = 1,
  }) async {
    phoneSize(tester, height: 1400);
    await tester.pumpWidget(
      trainingTestApp(
        brightness: brightness,
        textScale: textScale,
        home: CardioDetailScreen(
          feature: harness.feature,
          sessionId: sessionId,
        ),
      ),
    );
    await settle(tester);
  }

  testWidgets('Ergometerwerte lassen sich nachtragen, ungültige zeigen einen '
      'Fehler', (tester) async {
    final session = await seedSmall(tester);
    await openDetail(tester, session.sessionId);
    expect(find.text('–'), findsNWidgets(3));

    await tester.tap(find.byKey(const ValueKey('cardio-edit-ergometer')));
    await settle(tester);
    await tester.enterText(
      find.byKey(const ValueKey('cardio-field-distance')),
      '14,2',
    );
    await tester.enterText(
      find.byKey(const ValueKey('cardio-field-power')),
      '5000',
    );
    await tester.tap(find.byKey(const ValueKey('cardio-ergometer-save')));
    await settle(tester);
    expect(find.text('Erlaubt sind 0 bis 3.000 W.'), findsOneWidget);
    expect(find.byKey(const ValueKey('cardio-ergometer-save')), findsOneWidget);

    await tester.enterText(
      find.byKey(const ValueKey('cardio-field-power')),
      '165',
    );
    await tester.tap(find.byKey(const ValueKey('cardio-ergometer-save')));
    await settle(tester);

    expect(find.text('14,2 km'), findsOneWidget);
    expect(find.text('165 W'), findsOneWidget);
    final stored = await tester.runAsync(
      () => harness.repository.readSession(session.sessionId),
    );
    expect(stored!.distanceKm, 14.2);
    expect(stored.averagePowerWatts, 165);
    expect(stored.energyKcal, isNull);
  });

  testWidgets('Laufen bietet keine Ø-Leistung an', (tester) async {
    final session = await tester.runAsync(
      () => harness.seedSession(
        start: DateTime(2026, 10, 18, 10).toUtc(),
        activityType: CardioActivityType.running,
      ),
    );
    await openDetail(tester, session!.sessionId);

    expect(find.text('Ø-Leistung'), findsNothing);

    await tester.tap(find.byKey(const ValueKey('cardio-edit-ergometer')));
    await settle(tester);
    expect(find.byKey(const ValueKey('cardio-field-power')), findsNothing);
    expect(find.byKey(const ValueKey('cardio-field-incline')), findsNothing);
    await tester.enterText(
      find.byKey(const ValueKey('cardio-field-distance')),
      '5,2',
    );
    await tester.tap(find.byKey(const ValueKey('cardio-ergometer-save')));
    await settle(tester);

    expect(find.text('5,2 km'), findsOneWidget);
    final stored = await tester.runAsync(
      () => harness.repository.readSession(session.sessionId),
    );
    expect(stored!.distanceKm, 5.2);
    expect(stored.averagePowerWatts, isNull);
  });

  Future<CardioSession> seedTreadmill(WidgetTester tester) async {
    final session = await tester.runAsync(
      () => harness.seedSession(
        start: DateTime(2026, 10, 18, 10).toUtc(),
        activityType: CardioActivityType.treadmill,
      ),
    );
    return session!;
  }

  testWidgets('Laufband: Ø-Steigung nachtragen, mehr als eine '
      'Nachkommastelle zeigt einen Fehler, leer löscht', (tester) async {
    final session = await seedTreadmill(tester);
    await openDetail(tester, session.sessionId);
    expect(find.text('Ø-Leistung'), findsNothing);
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('cardio-detail-incline')),
        matching: find.text('–'),
      ),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const ValueKey('cardio-detail-incline')));
    await settle(tester);
    final incline = find.byKey(const ValueKey('cardio-field-incline'));
    await tester.enterText(incline, '2,25');
    await tester.tap(find.byKey(const ValueKey('cardio-ergometer-save')));
    await settle(tester);
    const error =
        'Erlaubt sind 0 bis 30 % mit höchstens einer Nachkommastelle.';
    expect(find.text(error), findsOneWidget);

    await tester.enterText(incline, '31');
    await tester.tap(find.byKey(const ValueKey('cardio-ergometer-save')));
    await settle(tester);
    expect(find.text(error), findsOneWidget);

    await tester.enterText(incline, '2');
    await tester.tap(find.byKey(const ValueKey('cardio-ergometer-save')));
    await settle(tester);

    expect(find.text('2,0 %'), findsOneWidget);
    var stored = await tester.runAsync(
      () => harness.repository.readSession(session.sessionId),
    );
    expect(stored!.inclinePercent, 2.0);
    expect(stored.toJson()['inclinePercent'], 2.0);

    await tester.tap(find.byKey(const ValueKey('cardio-detail-incline')));
    await settle(tester);
    await tester.enterText(incline, '');
    await tester.tap(find.byKey(const ValueKey('cardio-ergometer-save')));
    await settle(tester);
    stored = await tester.runAsync(
      () => harness.repository.readSession(session.sessionId),
    );
    expect(stored!.inclinePercent, isNull);
  });

  for (final scale in const [1.5, 2.0]) {
    testWidgets('Sheet „Werte“ des Laufbands bei Textgröße $scale ohne '
        'Überlauf', (tester) async {
      final session = await seedTreadmill(tester);
      await openDetail(tester, session.sessionId, textScale: scale);
      final row = find.byKey(const ValueKey('cardio-detail-incline'));
      await tester.scrollUntilVisible(
        row,
        120,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(row);
      await settle(tester);

      final field = find.byKey(const ValueKey('cardio-field-incline'));
      expect(field, findsOneWidget);
      await tester.enterText(field, '40');
      await tester.tap(find.byKey(const ValueKey('cardio-ergometer-save')));
      await settle(tester);
      expect(
        find.text(
          'Erlaubt sind 0 bis 30 % mit höchstens einer Nachkommastelle.',
        ),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('ein gleicher Ergometer-Fehler meldet sich bei jedem Versuch', (
    tester,
  ) async {
    final session = await seedSmall(tester);
    await openDetail(tester, session.sessionId);
    final haptics = recordHaptics(tester);
    harness.repository.updateDetailsFailures = 2;

    Future<void> saveDistance() async {
      await tester.tap(find.byKey(const ValueKey('cardio-edit-ergometer')));
      await settle(tester);
      await tester.enterText(
        find.byKey(const ValueKey('cardio-field-distance')),
        '14,2',
      );
      await tester.tap(find.byKey(const ValueKey('cardio-ergometer-save')));
      await settle(tester);
    }

    await saveDistance();
    expect(
      find.byKey(const ValueKey('cardio-ergometer-error')),
      findsOneWidget,
    );
    expect(haptics.where((h) => h == hapticError), hasLength(1));

    // Derselbe Text erneut: Haptik und Ansage kommen trotzdem wieder.
    await saveDistance();
    expect(haptics.where((h) => h == hapticError), hasLength(2));

    // Erfolg räumt den Fehler weg.
    await saveDistance();
    expect(find.byKey(const ValueKey('cardio-ergometer-error')), findsNothing);
    expect(find.text('14,2 km'), findsOneWidget);
  });

  testWidgets('Notiz lässt sich bearbeiten', (tester) async {
    final session = await seedSmall(tester);
    await openDetail(tester, session.sessionId);
    expect(find.text('Notiz hinzufügen'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('cardio-edit-notes')));
    await settle(tester);
    await tester.enterText(find.byType(CupertinoTextField), 'Locker gefahren');
    await tester.tap(find.text('Fertig'));
    await settle(tester);

    expect(find.text('Locker gefahren'), findsOneWidget);
    final stored = await tester.runAsync(
      () => harness.repository.readSession(session.sessionId),
    );
    expect(stored!.notes, 'Locker gefahren');
  });

  testWidgets('Apple Health sichern zeigt den Stand; nach einer Änderung ist '
      'die Einheit erst nach neuem Sichern wieder gesichert', (tester) async {
    final session = await seedSmall(tester);
    await openDetail(tester, session.sessionId);
    expect(find.text('In Apple Health gesichert'), findsNothing);
    await tester.tap(find.text('In Apple Health sichern'));
    await settle(tester);
    expect(harness.health.exports, 1);
    expect(find.text('In Apple Health gesichert'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('cardio-edit-ergometer')));
    await settle(tester);
    await tester.enterText(
      find.byKey(const ValueKey('cardio-field-distance')),
      '14,2',
    );
    await tester.tap(find.byKey(const ValueKey('cardio-ergometer-save')));
    await settle(tester);

    expect(find.text('In Apple Health gesichert'), findsNothing);
    expect(find.text('In Apple Health sichern'), findsOneWidget);
  });

  testWidgets('fehlende Health-Berechtigung zeigt einen Hinweis', (
    tester,
  ) async {
    harness.health.failure = StateError('not authorized');
    final session = await seedSmall(tester);
    await openDetail(tester, session.sessionId);

    await tester.tap(find.text('In Apple Health sichern'));
    await settle(tester);

    expect(find.textContaining('Datenzugriff'), findsOneWidget);
    expect(find.text('In Apple Health sichern'), findsOneWidget);
  });

  testWidgets('ein gescheiterter automatischer Export erscheint sofort', (
    tester,
  ) async {
    final session = await seedSmall(tester);
    await openDetail(tester, session.sessionId);
    harness.health.exportFailure = StateError('Apple Health antwortet nicht');

    await tester.runAsync(() async {
      try {
        await harness.feature.health.export(
          session.sessionId,
          requestAuthorization: false,
        );
      } on StateError {
        // Erwartet; das Ledger hält den Fehler fest.
      }
    });
    await settle(tester);

    expect(
      find.textContaining('Das letzte Sichern hat nicht geklappt'),
      findsOneWidget,
    );
  });

  testWidgets('während des automatischen Exports ist Sichern gesperrt, '
      'danach erscheint der Stand ohne Neuöffnen', (tester) async {
    final session = await seedSmall(tester);
    await openDetail(tester, session.sessionId);
    final gate = Completer<void>();
    harness.health.exportGate = gate.future;

    late Future<void> automatic;
    await tester.runAsync(() async {
      automatic = harness.feature.health.export(
        session.sessionId,
        requestAuthorization: false,
      );
      await Future<void>.delayed(const Duration(milliseconds: 10));
    });
    await tester.pump();

    final row = tester.widget<GainerListRow>(
      find.byKey(const ValueKey('cardio-export')),
    );
    expect(row.onTap, isNull);
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('cardio-export')),
        matching: find.byType(CupertinoActivityIndicator),
      ),
      findsOneWidget,
    );

    gate.complete();
    await tester.runAsync(() => automatic);
    await settle(tester);
    expect(harness.health.exports, 1);
    expect(find.text('In Apple Health gesichert'), findsOneWidget);
  });

  testWidgets('Löschen fragt nach und entfernt die Einheit', (tester) async {
    final session = await seedSmall(tester);
    phoneSize(tester);
    await tester.pumpWidget(
      trainingTestApp(
        home: Builder(
          builder: (context) => CupertinoPageScaffold(
            child: CupertinoButton(
              onPressed: () =>
                  openCardioDetail(context, harness.feature, session.sessionId),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await settle(tester);

    await tester.tap(find.byIcon(CupertinoIcons.trash));
    await settle(tester);
    expect(find.text('Einheit löschen?'), findsOneWidget);
    await tester.tap(inDialog('Abbrechen'));
    await settle(tester);
    expect(find.byType(CardioDetailScreen), findsOneWidget);

    await tester.tap(find.byIcon(CupertinoIcons.trash));
    await settle(tester);
    await tester.tap(inDialog('Löschen'));
    await settle(tester);

    expect(find.byType(CardioDetailScreen), findsNothing);
    expect(await tester.runAsync(harness.repository.readSessions), isEmpty);
  });

  testWidgets('Einheit ohne Pulssignal zeigt statt Kurve einen Hinweis', (
    tester,
  ) async {
    final session = await tester.runAsync(
      () => harness.seedSession(
        start: DateTime(2026, 10, 18, 10).toUtc(),
        length: const Duration(minutes: 10),
        heartRate: List.filled(121, 0),
      ),
    );
    await openDetail(tester, session!.sessionId);

    expect(find.text('Kein Puls erfasst'), findsOneWidget);
    expect(find.text('Ø-Puls'), findsOneWidget);
    expect(find.text('–'), findsWidgets);
  });

  /// Wie nach dem Sync: der Server kennt die Einheit in Version 1.
  Future<void> markSynced(WidgetTester tester, CardioSession session) async {
    await tester.runAsync(
      () => harness.store.commitMutation(
        MutationDraft(
          mutationId: '00000000-0000-4000-8000-000000000900',
          aggregateType: cardioSessionAggregateType,
          aggregateId: session.sessionId,
          operation: LocalMutationOperation.update,
          baseVersion: 1,
          body: session.toJson(),
          envelope: LocalAggregateEnvelope<Object?>(
            aggregateId: session.sessionId,
            serverSnapshot: session.toJson(),
            workingCopy: session.toJson(),
            serverVersion: 1,
            optimisticVersion: 2,
            syncState: LocalSyncState.pending,
          ),
          createdAtUtc: harness.now,
        ),
      ),
    );
  }

  testWidgets('sendet eine synchronisierte Einheit an Strava', (tester) async {
    final session = await seedSmall(tester);
    await markSynced(tester, session);
    final strava = FakeStravaService(stravaStatus())
      ..requestedStatus = StravaExportStatus.processing;
    harness.strava = strava;
    await openDetail(tester, session.sessionId);

    final row = find.byKey(const ValueKey('cardio-strava-export'));
    await scrollIntoView(tester, row);
    expect(find.text('An Strava senden'), findsOneWidget);
    await tester.tap(row);
    await tester.pump();
    await tester.pump();

    expect(strava.requested, [session.sessionId]);
    expect(find.text('Wird an Strava gesendet'), findsOneWidget);

    strava.exports[session.sessionId] = const ApiStravaExport(
      status: StravaExportStatus.completed,
      activityId: 9001,
      errorCode: null,
    );
    await tester.pump(const Duration(seconds: 6));
    await tester.pump();
    expect(find.text('An Strava gesendet'), findsOneWidget);
  });

  testWidgets('ohne Sync oder ohne Strava-Verbindung keine Strava-Zeile', (
    tester,
  ) async {
    final session = await seedSmall(tester);
    harness.strava = FakeStravaService(stravaStatus());
    await openDetail(tester, session.sessionId);
    expect(find.text('Strava'), findsNothing);
    // Auch kein Abschnittskopf (Kennung).
    expect(findKennung('Strava'), findsNothing);

    await markSynced(tester, session);
    harness.strava = FakeStravaService(stravaStatus(connected: false));
    await openDetail(tester, session.sessionId);
    await pumpUi(tester);
    expect(find.text('Strava'), findsNothing);
    // Auch kein Abschnittskopf (Kennung).
    expect(findKennung('Strava'), findsNothing);
  });

  testWidgets('fehlgeschlagener Export bietet erneutes Senden an', (
    tester,
  ) async {
    final session = await seedSmall(tester);
    await markSynced(tester, session);
    harness.strava = FakeStravaService(stravaStatus())
      ..exports[session.sessionId] = const ApiStravaExport(
        status: StravaExportStatus.failed,
        activityId: null,
        errorCode: 'strava_upload_error',
      );
    await openDetail(tester, session.sessionId, textScale: 2);

    final row = find.byKey(const ValueKey('cardio-strava-export'));
    await scrollIntoView(tester, row);
    expect(find.text('Erneut an Strava senden'), findsOneWidget);
    expect(find.textContaining('nicht angenommen'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
