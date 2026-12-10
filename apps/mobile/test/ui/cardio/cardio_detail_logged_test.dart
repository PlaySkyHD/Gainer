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

import '../strava/strava_test_support.dart';
import '../training/training_test_support.dart';
import 'cardio_test_support.dart';

/// Von einem Assistenten nachgetragene Einheit im Cardio-Detail (#834).
void main() {
  late CardioHarness harness;
  final start = DateTime(2026, 10, 18, 18).toUtc();
  final loggedRow = find.byKey(const ValueKey('cardio-logged-by-assistant'));

  setUp(() async {
    harness = await CardioHarness.create();
  });

  tearDown(() async => harness.dispose());

  Future<CardioSession> seed(
    WidgetTester tester, {
    int? averageBpm = 140,
    String? source = CardioSessionSource.manual,
  }) async {
    final end = start.add(const Duration(minutes: 30));
    harness.now = end;
    final saved = await tester.runAsync(
      () => harness.repository.saveFinished(
        CardioSession(
          sessionId: harness.repository.newSessionId(),
          activityType: CardioActivityType.running,
          startedAtUtc: start,
          endedAtUtc: end,
          heartRateBpm: const [],
          rrIntervalsMs: const [],
          distanceKm: 5,
          averageHeartRateBpm: averageBpm,
          source: source,
          sourceName: source == null ? null : 'Claude',
          createdAtUtc: end,
          updatedAtUtc: end,
        ),
      ),
    );
    return saved!;
  }

  Future<void> openDetail(
    WidgetTester tester,
    String sessionId, {
    double textScale = 1,
  }) async {
    phoneSize(tester, height: 1600);
    await tester.pumpWidget(
      trainingTestApp(
        textScale: textScale,
        home: CardioDetailScreen(
          feature: harness.feature,
          sessionId: sessionId,
        ),
      ),
    );
    await settle(tester);
  }

  Finder metric(String title, String value) => find.ancestor(
    of: find.text(value),
    matching: find.ancestor(
      of: find.text(title),
      matching: find.byType(GainerListRow),
    ),
  );

  testWidgets('zeigt „Nachgetragen“ mit App-Namen und den Ø-Puls', (
    tester,
  ) async {
    final session = await seed(tester);
    await openDetail(tester, session.sessionId);

    expect(loggedRow, findsOneWidget);
    expect(
      find.descendant(of: loggedRow, matching: find.text('Nachgetragen')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: loggedRow, matching: find.text('Claude')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('cardio-imported-from-health')),
      findsNothing,
    );
    // Sie lässt sich wie eine eigene in Apple Health sichern.
    await tester.ensureVisible(find.byKey(const ValueKey('cardio-export')));
    expect(find.text('In Apple Health sichern'), findsOneWidget);
    expect(metric('Ø-Puls', '140 bpm'), findsOneWidget);
  });

  /// Wie nach dem Sync: der Server kennt die Einheit in Version 1.
  Future<void> markSynced(WidgetTester tester, CardioSession session) async {
    await tester.runAsync(
      () => harness.store.commitMutation(
        MutationDraft(
          mutationId: '00000000-0000-4000-8000-000000000901',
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

  testWidgets('bietet bei verbundenem Strava das Senden an', (tester) async {
    final session = await seed(tester);
    await markSynced(tester, session);
    harness.strava = FakeStravaService(stravaStatus());
    await openDetail(tester, session.sessionId);

    final row = find.byKey(const ValueKey('cardio-strava-export'));
    await scrollIntoView(tester, row);
    expect(find.text('An Strava senden'), findsOneWidget);
  });

  testWidgets('ohne Antwort von Strava rät sie, erst dort nachzusehen', (
    tester,
  ) async {
    final session = await seed(tester);
    await markSynced(tester, session);
    harness.strava = FakeStravaService(stravaStatus())
      ..exports[session.sessionId] = const ApiStravaExport(
        status: StravaExportStatus.failed,
        activityId: null,
        errorCode: stravaUnconfirmedCode,
      );
    await openDetail(tester, session.sessionId, textScale: 2);

    final row = find.byKey(const ValueKey('cardio-strava-export'));
    await scrollIntoView(tester, row);
    expect(find.text('Erneut an Strava senden'), findsOneWidget);
    expect(
      find.text(
        'Strava hat das Anlegen nicht bestätigt. Prüfe in Strava, ob die '
        'Aktivität schon da ist, bevor du erneut sendest.',
      ),
      findsOneWidget,
    );
    expect(find.textContaining('nicht angenommen'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('ohne Ø-Puls steht keine Angabe', (tester) async {
    final session = await seed(tester, averageBpm: null);
    await openDetail(tester, session.sessionId);

    expect(loggedRow, findsOneWidget);
    expect(metric('Ø-Puls', '–'), findsOneWidget);
  });

  testWidgets('eine eigene Aufzeichnung zeigt keine Zeile „Nachgetragen“', (
    tester,
  ) async {
    final session = await seed(tester, averageBpm: null, source: null);
    await openDetail(tester, session.sessionId);

    expect(loggedRow, findsNothing);
    expect(find.text('Nachgetragen'), findsNothing);
  });

  for (final scale in [1.3, 2.0]) {
    testWidgets('Zeile „Nachgetragen“ bei Textgröße $scale ohne Überlauf', (
      tester,
    ) async {
      final session = await seed(tester);
      await openDetail(tester, session.sessionId, textScale: scale);
      await tester.ensureVisible(loggedRow);
      await settle(tester);

      expect(loggedRow, findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
