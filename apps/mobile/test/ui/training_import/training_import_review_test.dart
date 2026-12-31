import 'dart:async';

import 'package:clock/clock.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/domain/models/training/workout_model.dart';
import 'package:gainer_mobile/ui/core/components/components.dart';
import 'package:gainer_mobile/ui/features/training_import/training_import_review_screen.dart';

import '../training/training_plans_test_support.dart' show usePhoneSize;
import '../training/training_test_support.dart';
import 'training_import_test_support.dart';

void main() {
  Future<ImportHarness> open(
    WidgetTester tester, {
    Map<String, Object?>? answer,
  }) async {
    usePhoneSize(tester);
    final app = await ImportHarness.create(tester);
    if (answer != null) app.service.answer = answer;
    await app.openReview(tester);
    return app;
  }

  Future<bool> canAdopt(WidgetTester tester) async {
    await reveal(tester, byKey('training-import-adopt'));
    return tester
            .widget<GainerPillButton>(byKey('training-import-adopt'))
            .onPressed !=
        null;
  }

  Future<List<Object>> saved(WidgetTester tester, ImportHarness app) async =>
      (await tester.runAsync(app.training.store.readOutbox))!;

  /// Wählt das Datum mit dem vorgeschlagenen heutigen Tag.
  Future<void> setDate(WidgetTester tester, int plan) async {
    await tapKey(tester, 'imported-workout-$plan');
    await tester.tap(byKey('imported-workout-day'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Heute'));
    await tester.pumpAndSettle();
    await tapKey(tester, 'imported-workout-done');
  }

  /// Tippt in der offenen Auswahl des Sheets auf [option].
  Future<void> pickInSheet(
    WidgetTester tester,
    String row,
    List<Finder> options,
  ) async {
    await tapKey(tester, row);
    for (final option in options) {
      await tester.ensureVisible(option);
      await tester.pumpAndSettle();
      await tester.tap(option);
      await tester.pumpAndSettle();
    }
  }

  /// Zwei übernehmbare Pläne; die Taste und der zweite Plan stehen im Bild.
  Future<ImportHarness> openTwoReady(WidgetTester tester) async {
    final app = await open(tester);
    await tapKey(tester, 'imported-exercise-1-0');
    await tapKey(tester, 'unknown-exercise-omit');
    expect(await canAdopt(tester), isTrue);
    return app;
  }

  /// Zieht den zweiten Plan langsam um [distance] nach links und lässt los.
  Future<void> swipeSecondPlan(WidgetTester tester, double distance) =>
      tester.timedDrag(
        byKey('imported-exercise-1-0'),
        Offset(-distance, 0),
        const Duration(seconds: 1),
      );

  /// Hält einen Finger auf [row] und zieht die Zeile ein Stück nach links.
  Future<TestGesture> holdMoved(WidgetTester tester, Finder row) async {
    final finger = await tester.startGesture(tester.getCenter(row));
    for (var i = 0; i < 5; i++) {
      await finger.moveBy(const Offset(-15, 0));
      await tester.pump(const Duration(milliseconds: 100));
    }
    return finger;
  }

  testWidgets('zeigt Pläne, Werte, Lücken, Namen im Bild und nicht '
      'zugeordnete Bilder', (tester) async {
    final semantics = tester.ensureSemantics();
    final app = await open(tester, answer: importAnswer(unassigned: [3]));
    expect(find.text('Es wurde noch nichts gespeichert.'), findsOneWidget);
    expect(find.text('Bild 3 ließ sich keinem Plan zuordnen.'), findsOneWidget);
    expect(find.text('Mo, 21. Dezember 2026'), findsOneWidget);
    expect(
      find.text(
        '3 Sätze · 80 × 8, 80 × 8, 77,5 × 7 kg\n'
        'Im Bild: Bench Press (Barbell)',
      ),
      findsOneWidget,
    );
    expect(find.text('3 Sätze · 10 kg × 12, 11, –'), findsOneWidget);
    expect(find.text('1 Wert fehlt'), findsOneWidget);
    await reveal(tester, byKey('imported-exercise-0-2'));
    expect(find.text('3 Sätze · 25 kg × 12, 11, 10'), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('Superset B')), findsOneWidget);
    await reveal(tester, byKey('imported-exercise-1-0'));
    expect(find.text('Datum fehlt · Wählen'), findsOneWidget);
    expect(find.text('Nicht im Katalog · Zuordnen'), findsOneWidget);
    expect(await canAdopt(tester), isFalse);
    expect(find.text('Noch offen: 1 Übung, 1 Datum'), findsOneWidget);
    expect(await saved(tester, app), isEmpty);
    semantics.dispose();
  });

  testWidgets(
    'zuordnen, Datum wählen, übernehmen; ein Doppeltipp speichert '
    'einmal',
    (tester) => withClock(Clock.fixed(importNow), () async {
      final app = await open(tester);
      await tapKey(tester, 'imported-exercise-1-0');
      expect(find.text('Diese Übung steht nicht im Katalog.'), findsOneWidget);
      expect(find.text('Ähnliche Übungen'), findsOneWidget);
      await tapKey(tester, 'similar-exercise-row');
      expect(await canAdopt(tester), isFalse);
      expect(find.text('Noch offen: 1 Datum'), findsOneWidget);

      await setDate(tester, 1);
      expect(await canAdopt(tester), isTrue);
      expect(find.text('2 Pläne übernehmen'), findsOneWidget);
      expect(await saved(tester, app), isEmpty);

      await tester.tap(byKey('training-import-adopt'));
      await tester.tap(byKey('training-import-adopt'), warnIfMissed: false);
      await settle(tester);
      expect(app.adopted, 2);
      final training = app.training.repository;
      final plans = (await tester.runAsync(training.readPlans))!;
      expect(plans.map((plan) => plan.name), ['Push', 'Pull']);
      final diary = (await tester.runAsync(training.readDiary))!;
      expect(diary, hasLength(2));
      final push = diary.firstWhere((workout) => workout.title == 'Push');
      // Der unvollständige dritte Satz fehlt nur im Training.
      expect(push.exercises[1].sets, hasLength(2));
      expect(plans.first.entries[1].workingSets, 3);
      final pull = diary.firstWhere((workout) => workout.title == 'Pull');
      expect(pull.startedAtUtc, DateTime(2026, 12, 31, 11).toUtc());
      expect(pull.exercises.single.sourceExerciseId, 'row');
    }),
  );

  testWidgets('eine eigene Übung entsteht erst mit der Übernahme', (
    tester,
  ) async {
    final app = await open(tester);
    await tapKey(tester, 'imported-exercise-1-0');
    await tapKey(tester, 'unknown-exercise-create');
    await tester.enterText(byKey('own-exercise-name'), 'Zercher-Rudern');
    await tester.pumpAndSettle();
    await tapKey(tester, 'own-exercise-done');
    expect(await saved(tester, app), isEmpty);
    await reveal(tester, find.text('Zercher-Rudern'));

    await tapKey(tester, 'imported-workout-1');
    await tapKey(tester, 'imported-workout-skip');
    expect(find.text('Wird nicht übernommen'), findsOneWidget);
    await tapKey(tester, 'training-import-adopt');
    final exercises = (await tester.runAsync(
      app.training.repository.readExercises,
    ))!;
    final own = exercises.singleWhere((exercise) => !exercise.isBase);
    expect(own.name, 'Zercher-Rudern');
    expect(own.exerciseType, ExerciseKind.strength);
    final diary = await tester.runAsync(app.training.repository.readDiary);
    expect(diary!.single.title, 'Push');
  });

  testWidgets('„Übung weglassen“ und „Plan entfernen“ räumen offene Punkte '
      'weg', (tester) async {
    await open(tester);
    await tapKey(tester, 'imported-exercise-1-0');
    await tapKey(tester, 'unknown-exercise-omit');
    expect(find.text('Zercher Rudern'), findsNothing);
    expect(await canAdopt(tester), isTrue);

    await reveal(tester, byKey('imported-exercise-1-0'));
    await tester.longPress(byKey('imported-exercise-1-0'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Plan entfernen'));
    await tester.pumpAndSettle();
    await reveal(tester, byKey('training-import-adopt'));
    expect(find.text('1 Plan übernehmen'), findsOneWidget);
  });

  testWidgets('ein leerer Planname sperrt die Übernahme', (tester) async {
    await open(tester);
    await reveal(tester, byKey('imported-plan-name-0'));
    await tester.enterText(byKey('imported-plan-name-0'), ' ');
    await tester.pumpAndSettle();
    expect(find.text('Der Plan braucht einen Namen.'), findsOneWidget);
    await reveal(tester, byKey('training-import-open-points'));
    expect(
      find.text('Noch offen: 1 Übung, 1 Datum, 1 Planname'),
      findsOneWidget,
    );
  });

  testWidgets('fehlende Werte ergänzen; VoiceOver nennt Satz und Feld', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await open(tester);
    await tapKey(tester, 'imported-exercise-0-1');
    expect(
      find.text(
        'Bleibt ein Wert leer, fehlt nur dieser Satz im letzten Training. '
        'Der Plan behält 3 Sätze.',
      ),
      findsOneWidget,
    );
    expect(
      find.bySemanticsLabel(RegExp('^Satz 3, Wiederholungen, fehlt')),
      findsOneWidget,
    );
    final field = find.descendant(
      of: byKey('imported-set-2-repetitions'),
      matching: find.byType(CupertinoTextField),
    );
    await tester.enterText(field, 'x');
    await tester.pumpAndSettle();
    expect(find.text('Prüfe die markierten Werte.'), findsOneWidget);
    await tester.enterText(field, '9');
    await tester.pumpAndSettle();
    expect(find.text('Prüfe die markierten Werte.'), findsNothing);
    await tapKey(tester, 'imported-exercise-done');
    expect(find.text('3 Sätze · 10 kg × 12, 11, 9'), findsOneWidget);
    expect(find.text('1 Wert fehlt'), findsNothing);
    semantics.dispose();
  });

  testWidgets('„Übung ändern“ ersetzt eine falsche Zuordnung', (tester) async {
    await open(tester);
    await tapKey(tester, 'imported-exercise-0-1');
    await tapKey(tester, 'imported-exercise-change');
    await tester.enterText(find.byType(CupertinoTextField).last, 'Unterarm');
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(GainerListRow, 'Unterarmstütz').last);
    await settle(tester);
    expect(find.text('Sek.'), findsOneWidget);
    await tapKey(tester, 'imported-exercise-done');
    expect(find.text('3 Werte fehlen'), findsOneWidget);
  });

  testWidgets('dieselbe Übung erneut gewählt: eine ungültige Eingabe sperrt '
      'weiter', (tester) async {
    await open(tester);
    await tapKey(tester, 'imported-exercise-0-1');
    await tester.enterText(
      find.descendant(
        of: byKey('imported-set-2-repetitions'),
        matching: find.byType(CupertinoTextField),
      ),
      'x',
    );
    await tester.pumpAndSettle();
    await tapKey(tester, 'imported-exercise-change');
    await tester.enterText(find.byType(CupertinoTextField).last, 'Seitheben');
    await tester.pumpAndSettle();
    await tester.tap(
      find.widgetWithText(GainerListRow, 'Seitheben (Kurzhantel)').last,
    );
    await settle(tester);
    expect(find.text('Prüfe die markierten Werte.'), findsOneWidget);
    await reveal(tester, byKey('imported-exercise-done'));
    expect(
      tester
          .widget<GainerPillButton>(byKey('imported-exercise-done'))
          .onPressed,
      isNull,
    );
  });

  testWidgets('ein weggewischter Plan wird nie übernommen', (tester) async {
    final app = await open(tester);
    await tapKey(tester, 'imported-exercise-1-0');
    await tapKey(tester, 'unknown-exercise-omit');
    await reveal(tester, byKey('training-import-adopt'));
    await tester.fling(
      byKey('imported-exercise-1-0'),
      const Offset(-600, 0),
      2000,
    );
    // Schritt für Schritt, bis der Plan nur noch zusammenklappt.
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 25));
      await tester.tap(byKey('training-import-adopt'), warnIfMissed: false);
    }
    await settle(tester);
    if (app.adopted == null) await tapKey(tester, 'training-import-adopt');
    expect(app.adopted, 1);
    final plans = await tester.runAsync(app.training.repository.readPlans);
    expect(plans!.map((plan) => plan.name), ['Push']);
  });

  testWidgets('beim Hinausgleiten übernimmt ein Tippen nichts', (tester) async {
    final app = await openTwoReady(tester);
    await swipeSecondPlan(tester, 200);
    await tester.pump(const Duration(milliseconds: 40));
    // Der Plan gleitet noch hinaus.
    expect(byKey('imported-exercise-1-0'), findsOneWidget);
    await tester.tap(byKey('training-import-adopt'));
    await settle(tester);
    expect(app.adopted, isNull);
    expect(byKey('imported-exercise-1-0'), findsNothing);

    await tapKey(tester, 'training-import-adopt');
    expect(app.adopted, 1);
    final plans = await tester.runAsync(app.training.repository.readPlans);
    expect(plans!.map((plan) => plan.name), ['Push']);
  });

  testWidgets('ein abgebrochenes Wischen gibt die Übernahme wieder frei', (
    tester,
  ) async {
    final app = await openTwoReady(tester);
    final adopt = byKey('training-import-adopt');
    bool enabled() => tester.widget<GainerPillButton>(adopt).onPressed != null;
    final finger = await holdMoved(tester, byKey('imported-exercise-1-0'));
    expect(enabled(), isFalse);
    await finger.up();
    await tester.pumpAndSettle();
    expect(enabled(), isTrue);

    await tapKey(tester, 'training-import-adopt');
    expect(app.adopted, 2);
  });

  testWidgets('ein verschobener Plan außerhalb des Bildes gibt die Übernahme '
      'nach dem Loslassen frei', (tester) async {
    await open(
      tester,
      answer: {
        'plans': [
          for (var plan = 0; plan < 5; plan++)
            {
              'name': 'Plan $plan',
              'lastWorkoutDate': null,
              'exercises': [
                for (var i = 0; i < 5; i++)
                  importedExercise('Plank', id: 'plank', planned: 3),
              ],
            },
        ],
        'unassignedImages': const <int>[],
        'remainingToday': 2,
      },
    );
    final finger = await holdMoved(tester, byKey('imported-exercise-0-0'));
    final list = tester.state<ScrollableState>(
      find
          .ancestor(
            of: byKey('imported-exercise-0-0'),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    // Wie ein zweiter Finger oder ein Tippen auf die Statusleiste.
    list.position.jumpTo(1500);
    await tester.pump();
    await tester.pump();
    expect(byKey('imported-exercise-0-0').hitTestable(), findsNothing);
    await finger.up();
    await tester.pumpAndSettle();
    expect(await canAdopt(tester), isTrue);
    expect(find.text('5 Pläne übernehmen'), findsOneWidget);
  });

  testWidgets('ein über das Menü entfernter Plan sperrt nichts, auch wenn er '
      'noch verschoben ist', (tester) async {
    await openTwoReady(tester);
    await tester.longPress(byKey('imported-exercise-1-0'));
    await tester.pumpAndSettle();
    final row = tester.element(byKey('imported-exercise-1-0'));
    const GainerSwipeNotification(atRest: false).dispatch(row);
    await tester.tap(find.text('Plan entfernen'));
    await tester.pumpAndSettle();
    expect(await canAdopt(tester), isTrue);
    expect(find.text('1 Plan übernehmen'), findsOneWidget);
  });

  testWidgets('während der Übernahme ist der Entwurf gesperrt', (tester) async {
    final app = await open(tester);
    await tapKey(tester, 'imported-exercise-1-0');
    await tapKey(tester, 'unknown-exercise-omit');
    final gate = Completer<void>();
    app.saveGate = gate;
    await reveal(tester, byKey('training-import-adopt'));
    final row = byKey('imported-exercise-1-0');
    // Ein Finger liegt schon auf der Zeile und lässt erst danach los.
    final held = await tester.startGesture(tester.getCenter(row));
    await tester.tap(byKey('training-import-adopt'), pointer: 7);
    await tester.pump();
    await held.up();
    await tester.pump(const Duration(milliseconds: 500));
    expect(byKey('imported-exercise-done'), findsNothing);

    expect(row.hitTestable(), findsNothing);
    await tester.tap(row, warnIfMissed: false);
    await tester.longPress(row, warnIfMissed: false);
    await tester.pump(const Duration(milliseconds: 500));
    expect(byKey('imported-exercise-done'), findsNothing);
    expect(find.text('Plan entfernen'), findsNothing);

    gate.complete();
    await settle(tester);
    expect(app.adopted, 2);
  });

  testWidgets('scheitert das Speichern, bleibt der Entwurf mit Meldung', (
    tester,
  ) async {
    final app = await open(tester);
    await tapKey(tester, 'imported-exercise-1-0');
    await tapKey(tester, 'unknown-exercise-omit');
    await tester.runAsync(
      () => app.training.database.customStatement(
        'CREATE TRIGGER block BEFORE INSERT ON local_outbox '
        "BEGIN SELECT RAISE(ABORT, 'kaputt'); END",
      ),
    );
    await tapKey(tester, 'training-import-adopt');
    expect(byKey('training-import-save-error'), findsOneWidget);
    expect(find.byType(TrainingImportReviewScreen), findsOneWidget);
    expect(await saved(tester, app), isEmpty);

    await tester.runAsync(
      () => app.training.database.customStatement('DROP TRIGGER block'),
    );
    await tapKey(tester, 'training-import-adopt');
    expect(app.adopted, 2);
  });

  testWidgets('ein Ende in der Zukunft sperrt „Fertig“', (tester) async {
    await open(tester);
    await tapKey(tester, 'imported-workout-0');
    await tester.enterText(byKey('imported-workout-duration'), '0');
    await tester.pumpAndSettle();
    expect(find.text('1 bis 1440 Minuten.'), findsOneWidget);
    expect(
      tester.widget<GainerPillButton>(byKey('imported-workout-done')).onPressed,
      isNull,
    );
  });

  testWidgets(
    'ein gewählter Beginn übersteht das erneute Öffnen',
    (tester) => withClock(Clock.fixed(importNow), () async {
      await open(tester);
      await tapKey(tester, 'imported-workout-0');
      await pickInSheet(tester, 'imported-workout-start', [
        byKey('gainer-time-hour-18'),
        byKey('gainer-time-minute-30'),
      ]);
      await tapKey(tester, 'imported-workout-done');

      await tapKey(tester, 'imported-workout-0');
      expect(find.text('18:30'), findsOneWidget);
      await pickInSheet(tester, 'imported-workout-day', [find.text('Gestern')]);
      expect(find.text('18:30'), findsOneWidget);
    }),
  );

  testWidgets(
    'ohne eigene Wahl folgt der Beginn auch nach erneutem Öffnen dem Datum',
    (tester) => withClock(Clock.fixed(importNow), () async {
      await open(tester);
      await tapKey(tester, 'imported-workout-0');
      await tapKey(tester, 'imported-workout-done');

      await tapKey(tester, 'imported-workout-0');
      expect(find.text('12:00'), findsOneWidget);
      await pickInSheet(tester, 'imported-workout-day', [find.text('Heute')]);
      expect(find.text('11:00'), findsOneWidget);
    }),
  );
}
