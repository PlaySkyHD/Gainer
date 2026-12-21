import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/domain/models/training/workout_input.dart';
import 'package:gainer_mobile/domain/models/training/workout_model.dart';
import 'package:gainer_mobile/ui/features/training/active_workout_controller.dart';
import 'package:gainer_mobile/ui/features/training/set_row.dart';

import 'contrast_test_support.dart';
import 'training_test_support.dart';
import 'workout_flow_test_support.dart';

/// Früheres Training mit Kniebeuge 95 × 8 und 95 × 7 als Vorwerte.
Future<void> _seedPrevious(WidgetTester tester, TrainingHarness harness) =>
    tester.runAsync(
      () => harness.seedWorkout(
        title: 'Beine A',
        start: DateTime.utc(2026, 10, 10, 8),
        end: DateTime.utc(2026, 10, 10, 9),
        blocks: [
          _squat('old', const [
            LoggedSet(setId: 'o1', weightKg: 95, repetitions: 8),
            LoggedSet(setId: 'o2', weightKg: 95, repetitions: 7),
          ]),
        ],
      ),
    );

WorkoutBlock _squat(String id, List<LoggedSet> sets) => WorkoutBlock(
  workoutExerciseId: id,
  sourceExerciseId: 'squat-source',
  exerciseNameSnapshot: 'Kniebeuge',
  exerciseTypeSnapshot: ExerciseKind.strength,
  sets: sets,
);

/// Zahlenfelder der Seite in Lesereihenfolge (Kg, Wdh. je Satz).
CupertinoTextField _field(WidgetTester tester, int index) => tester
    .widget<CupertinoTextField>(find.byType(CupertinoTextField).at(index));

/// VoiceOver-Wert des Zahlenfelds an [index] (Lesereihenfolge).
String? _fieldValue(WidgetTester tester, int index) => tester
    .widget<Semantics>(
      find
          .ancestor(
            of: find.byType(CupertinoTextField).at(index),
            matching: find.byWidgetPredicate(
              (widget) =>
                  widget is Semantics &&
                  {'Kg', 'Wdh.'}.contains(widget.properties.label),
            ),
          )
          .first,
    )
    .properties
    .value;

/// Sichtbare Beschriftungen „Vorschlag“ in der Satzzeile [setId].
Finder _suggestionsIn(String setId) => find.descendant(
  of: find.byKey(ValueKey(setId)),
  matching: find.byKey(suggestionLabelKey),
);

/// Satzzeile R5 (E #4, D.6) und #648: Vorwerte stehen in jedem offenen Satz
/// dezent als „Vorschlag“ und werden erst mit Eingabe oder Haken gespeichert;
/// die Satznummer trägt kein Signal mehr, erledigte Zeilen sind getönt.
void main() {
  late TrainingHarness harness;
  late ActiveWorkoutController active;

  setUp(() async {
    harness = await TrainingHarness.create();
    active = ActiveWorkoutController(harness.repository);
  });

  tearDown(() async {
    active.dispose();
    await harness.dispose();
  });

  Future<String> openWorkout(WidgetTester tester, List<LoggedSet> sets) async {
    final id = await startActiveWorkout(
      tester,
      harness,
      active,
      blocks: [_squat('b1', sets)],
    );
    await pumpWorkoutFromHost(tester, harness, active, id);
    return id;
  }

  Future<List<LoggedSet>> storedSets(WidgetTester tester, String id) async =>
      (await storedWorkout(tester, harness, id))!.exercises.single.sets;

  /// Erwartet je Feld (Lesereihenfolge) einen dezenten Vorschlag [value].
  void expectSuggestion(WidgetTester tester, int index, String value) {
    final field = _field(tester, index);
    expect(field.placeholder, value);
    expect(field.controller!.text, isEmpty);
    expect(
      _fieldValue(tester, index),
      'Vorwert $value, Vorschlag, noch nicht eingetragen',
    );
  }

  testWidgets('Vorschläge in jedem offenen Satz dezent, gekennzeichnet; '
      'eigene Eingabe nimmt nur die Kennzeichnung ihres Feldes', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await _seedPrevious(tester, harness);
    final id = await openWorkout(tester, const [
      LoggedSet(setId: 's1'),
      LoggedSet(setId: 's2'),
    ]);
    // Aktueller und späterer Satz: beide als Vorschlag.
    expectSuggestion(tester, 0, '95');
    expectSuggestion(tester, 1, '8');
    expectSuggestion(tester, 2, '95');
    expectSuggestion(tester, 3, '7');
    // Je Feld „Vorschlag“.
    expect(_suggestionsIn('s1'), findsNWidgets(2));
    expect(_suggestionsIn('s2'), findsNWidgets(2));
    // Die Beschriftung wird nicht doppelt vorgelesen.
    expect(find.bySemanticsLabel('Vorschlag'), findsNothing);
    // Darunter „zuletzt 95 × 8“, nur am aktuellen Satz.
    expect(find.text('zuletzt 95 × 8'), findsOneWidget);
    expect(find.text('zuletzt 95 × 7'), findsNothing);

    // Fokus ändert nichts und speichert nichts.
    await tester.tap(find.byType(CupertinoTextField).at(1));
    await tester.pump();
    expectSuggestion(tester, 1, '8');
    expect(_suggestionsIn('s1'), findsNWidgets(2));

    var sets = await storedSets(tester, id);
    expect(sets.first.weightKg, isNull);
    expect(sets.first.repetitions, isNull);

    final row = find.byKey(const ValueKey('s1'));
    final height = tester.getSize(row).height;
    final weight = find.byType(CupertinoTextField).at(0);

    // Unvollständiger Dezimaltext speichert nichts, nimmt aber den Vorschlag.
    await tester.enterText(weight, '102,');
    await tester.pump();
    expect(_suggestionsIn('s1'), findsOneWidget);
    expect(_fieldValue(tester, 0), isNull);
    expectSuggestion(tester, 1, '8');
    expect(tester.getSize(row).height, height);
    expect(_field(tester, 0).focusNode!.hasFocus, isTrue);
    expect((await storedSets(tester, id)).first.weightKg, isNull);

    // Gültige Eingabe: gespeichert, Zeile springt nicht.
    await tester.enterText(weight, '102,5');
    await tester.pump();
    expect(_suggestionsIn('s1'), findsOneWidget);
    expect(tester.getSize(row).height, height);
    expect((await storedSets(tester, id)).first.weightKg, 102.5);

    // Ungültige Eingabe: Fehler statt Vorschlag, kein Vorwert in der Ansage.
    await tester.enterText(weight, 'abc');
    await tester.pump();
    expect(find.text('Kein gültiges Gewicht'), findsOneWidget);
    expect(_suggestionsIn('s1'), findsOneWidget);
    expect(_fieldValue(tester, 0), isNull);

    // Vollständig löschen: Vorschlag kehrt zurück, nichts wird übernommen.
    await tester.enterText(weight, '');
    await tester.pump();
    expectSuggestion(tester, 0, '95');
    expect(_suggestionsIn('s1'), findsNWidgets(2));
    expect(tester.getSize(row).height, height);
    expect((await storedSets(tester, id)).first.weightKg, isNull);

    // Eigener Teilwert bleibt bei der Übernahme, nur das leere Feld füllt.
    await tester.enterText(weight, '100');
    await tester.pump();
    await tester.tap(labelled('Satz 1, Vorwert übernehmen'));
    await settle(tester);
    sets = await storedSets(tester, id);
    expect(sets.first.weightKg, 100);
    expect(sets.first.repetitions, 8);
    expect(_suggestionsIn('s1'), findsNothing);
    // Satz 2 ist nun der aktuelle und bleibt dezent gekennzeichnet.
    expectSuggestion(tester, 2, '95');
    expectSuggestion(tester, 3, '7');
    expect(_suggestionsIn('s2'), findsNWidgets(2));
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
    semantics.dispose();
  });

  testWidgets('Fokus im vorherigen Satz: Folgesatz bleibt Vorschlag', (
    tester,
  ) async {
    await _seedPrevious(tester, harness);
    final id = await openWorkout(tester, const [
      LoggedSet(setId: 's1', weightKg: 95, repetitions: 8),
      LoggedSet(setId: 's2'),
    ]);

    // Das Wiederholungsfeld des erledigten Satzes 1 hat den Fokus; Satz 2
    // ist der aktuelle.
    await tester.tap(find.byType(CupertinoTextField).at(1));
    await tester.pump();
    expect(_field(tester, 1).focusNode!.hasFocus, isTrue);
    expect(find.text('zuletzt 95 × 7'), findsOneWidget);

    expectSuggestion(tester, 2, '95');
    expectSuggestion(tester, 3, '7');
    expect(_suggestionsIn('s2'), findsNWidgets(2));
    // Der erfasste Satz trägt keine Kennzeichnung und keine Leerzeile.
    expect(_suggestionsIn('s1'), findsNothing);
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('s1')),
        matching: find.text('Vorschlag'),
      ),
      findsNothing,
    );
    final sets = await storedSets(tester, id);
    expect(sets.last.weightKg, isNull);
    expect(sets.last.repetitions, isNull);
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('ohne Vorwert bleibt das Feld leer, ohne „zuletzt“', (
    tester,
  ) async {
    await openWorkout(tester, const [LoggedSet(setId: 's1')]);

    expect(_field(tester, 0).placeholder, isNull);
    expect(find.textContaining('zuletzt'), findsNothing);
    expect(find.text('Vorschlag'), findsNothing);
    expect(labelled('Satz 1'), findsOneWidget);
  });

  // #648 AK6: Auf 320 pt (Zeile 288 breit) mit RIR-Spalte, Fehlertext und
  // Notizaktion läuft bei Textgröße 2,0 nichts über. Die Satzzeile hat keine
  // Stapel-Schwelle.
  testWidgets('Vorschlag auf 320 pt bei Textgröße 2.0', (tester) async {
    final weight = FocusNode();
    final repetitions = FocusNode();
    final rir = FocusNode();
    addTearDown(weight.dispose);
    addTearDown(repetitions.dispose);
    addTearDown(rir.dispose);
    await tester.pumpWidget(
      inPalette(
        brightness: Brightness.light,
        highContrast: false,
        Builder(
          builder: (context) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: const TextScaler.linear(2)),
            child: SizedBox(
              width: 288,
              child: SetRow(
                loggedSet: const LoggedSet(setId: 's1'),
                previous: const LoggedSet(
                  setId: 'p1',
                  weightKg: 102.5,
                  repetitions: 10,
                ),
                label: '1',
                kind: ExerciseKind.strength,
                unit: WeightUnit.kg,
                showRir: true,
                current: true,
                weightFocus: weight,
                repetitionsFocus: repetitions,
                rirFocus: rir,
                onWeightChanged: (_) {},
                onRepetitionsChanged: (_) {},
                onRirChanged: (_) {},
                status: SetStatusActions(applyPrevious: () {}),
                onNotesTap: () {},
                menuSections: const [],
              ),
            ),
          ),
        ),
      ),
    );
    expect(find.byKey(suggestionLabelKey), findsNWidgets(2));
    expect(find.text(setNoteTitle), findsOneWidget);
    for (final label in tester.widgetList<Text>(
      find.byKey(suggestionLabelKey),
    )) {
      expect(label.maxLines, isNull);
    }
    // Fehlertext ersetzt den Vorschlag des Feldes und bleibt lesbar.
    await tester.enterText(find.byType(CupertinoTextField).first, 'abc');
    await tester.pump();
    expect(find.text('Kein gültiges Gewicht'), findsOneWidget);
    expect(find.byKey(suggestionLabelKey), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
