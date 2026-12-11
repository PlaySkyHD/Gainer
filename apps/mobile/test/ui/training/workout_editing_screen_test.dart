import 'package:flutter/cupertino.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/repositories/training/training_log_repository.dart';
import 'package:gainer_mobile/domain/models/training/workout_input.dart'
    show WeightUnit;
import 'package:gainer_mobile/domain/models/training/workout_model.dart';
import 'package:gainer_mobile/ui/core/components/components.dart';
import 'package:gainer_mobile/ui/features/profile/personal_data_screen.dart';
import 'package:gainer_mobile/ui/features/training/active_workout_controller.dart';
import 'package:gainer_mobile/ui/features/training/set_row.dart';
import 'package:gainer_mobile/ui/features/training/workout_screen.dart';

import '../../support/personal_data_support.dart';
import '../core/kennung_finder.dart';
import 'training_test_support.dart';

WorkoutBlock _block(
  String id,
  String sourceId,
  String name,
  ExerciseKind kind,
  List<LoggedSet> sets, {
  String? supersetId,
}) => WorkoutBlock(
  workoutExerciseId: id,
  sourceExerciseId: sourceId,
  exerciseNameSnapshot: name,
  exerciseTypeSnapshot: kind,
  supersetId: supersetId,
  sets: sets,
);

/// Alle Zahlenfelder der Seite in Lesereihenfolge (Kg, Wdh., RIR).
Finder _fields() => find.byType(CupertinoTextField);

Finder _field(int index) => _fields().at(index);

/// Finder über das Semantics-Widget mit diesem Label; funktioniert ohne
/// aktivierten Semantikbaum.
Finder _labelled(String label) => find.byWidgetPredicate(
  (widget) => widget is Semantics && widget.properties.label == label,
);

EditableTextState _editable(WidgetTester tester, int index) =>
    tester.state<EditableTextState>(
      find.descendant(of: _field(index), matching: find.byType(EditableText)),
    );

String _text(WidgetTester tester, int index) =>
    _editable(tester, index).widget.controller.text;

bool _hasFocus(WidgetTester tester, int index) =>
    _editable(tester, index).widget.focusNode.hasFocus;

/// Semantikwerte aller Knoten unterhalb von [root], etwa „Vorwert 100“.
Iterable<String> _semanticsValues(SemanticsNode root) sync* {
  if (root.value.isNotEmpty) yield root.value;
  final children = <SemanticsNode>[];
  root.visitChildren((child) {
    children.add(child);
    return true;
  });
  for (final child in children) {
    yield* _semanticsValues(child);
  }
}

void main() {
  late TrainingHarness harness;
  late ActiveWorkoutController activeWorkout;

  setUp(() async {
    harness = await TrainingHarness.create(personalData: true);
    activeWorkout = ActiveWorkoutController(harness.repository);
  });

  tearDown(() async {
    activeWorkout.dispose();
    await harness.dispose();
  });

  Future<String> seedActive(
    WidgetTester tester, {
    String title = 'Push',
    List<WorkoutBlock> blocks = const [],
    DateTime? start,
    DateTime? end,
  }) async {
    final workout = await tester.runAsync(
      () => harness.seedWorkout(
        title: title,
        start: start ?? DateTime.utc(2026, 10, 16, 8),
        end: end,
        blocks: blocks,
      ),
    );
    await tester.runAsync(activeWorkout.load);
    return workout!.workoutId;
  }

  Future<void> pumpWorkout(
    WidgetTester tester,
    String workoutId, {
    Brightness brightness = Brightness.light,
    double textScale = 1,
  }) async {
    tester.view.physicalSize = const Size(390, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      trainingTestApp(
        brightness: brightness,
        textScale: textScale,
        home: WorkoutScreen(
          repository: harness.repository,
          activeWorkout: activeWorkout,
          workoutId: workoutId,
        ),
      ),
    );
    await settle(tester);
    // Diese Tests arbeiten mit den Satzzeilen auch erledigter Übungen.
    await expandCompletedBlocks(tester);
  }

  Future<Workout?> stored(WidgetTester tester, String workoutId) async {
    final workout = await tester.runAsync(
      () => harness.repository.readWorkout(workoutId),
    );
    return workout;
  }

  Future<void> enter(WidgetTester tester, int index, String text) async {
    await tester.enterText(_field(index), text);
    await settle(tester);
  }

  testWidgets('ungültige Wiederholungen werden markiert ohne zu speichern, '
      'eine gültige Eingabe übersteht einen abgebrochenen Prozess', (
    tester,
  ) async {
    final id = await seedActive(
      tester,
      blocks: [
        _block('b1', 'bench', 'Bankdrücken', ExerciseKind.strength, [
          const LoggedSet(setId: 's1', weightKg: 60, repetitions: 5),
        ]),
      ],
    );
    await pumpWorkout(tester, id);

    await enter(tester, 1, '1,5');
    expect(find.text('Nur ganze Zahlen'), findsOneWidget);
    var set = (await stored(tester, id))!.exercises.single.sets.single;
    expect(set.repetitions, 5);
    expect(set.weightKg, 60);

    await enter(tester, 1, '8');
    // Ein neues Repository auf derselben Datenbank entspricht einem Neustart.
    final restarted = TrainingLogRepository(
      store: harness.store,
      catalog: harness.repository.catalog,
    );
    final workout = await tester.runAsync(() => restarted.readWorkout(id));
    set = workout!.exercises.single.sets.single;
    expect(set.repetitions, 8);
    expect(set.weightKg, 60);
  });

  testWidgets(
    'Klimmzug ohne Zusatzgewicht gilt mit Wiederholungen als erfasst',
    (tester) async {
      final id = await seedActive(
        tester,
        blocks: [
          _block('b1', 'pull', 'Klimmzug', ExerciseKind.bodyweightLoaded, [
            const LoggedSet(setId: 's1'),
          ]),
        ],
      );
      await pumpWorkout(tester, id);
      expect(_labelled('Übung vollständig'), findsNothing);

      await enter(tester, 1, '10');
      await leaveSetField(tester);

      expect(_labelled('Übung vollständig'), findsOneWidget);
      final set = (await stored(tester, id))!.exercises.single.sets.single;
      expect(set.weightKg, isNull);
      expect(set.repetitions, 10);
    },
  );

  testWidgets(
    'Platzhalter zeigen Vorwerte, gelten nicht als erfasst, werden als Vorwert '
    'angesagt und nicht gespeichert',
    (tester) async {
      final handle = tester.ensureSemantics();
      await tester.runAsync(
        () => harness.seedWorkout(
          title: 'Push A',
          start: DateTime.utc(2026, 10, 10, 8),
          end: DateTime.utc(2026, 10, 10, 9),
          blocks: [
            _block('old', 'bench', 'Bankdrücken', ExerciseKind.strength, [
              const LoggedSet(setId: 'o1', weightKg: 100, repetitions: 8),
              const LoggedSet(setId: 'o2', weightKg: 100, repetitions: 7),
            ]),
          ],
        ),
      );
      final id = await seedActive(
        tester,
        blocks: [
          _block('b1', 'bench', 'Bankdrücken', ExerciseKind.strength, [
            const LoggedSet(setId: 's1'),
            const LoggedSet(setId: 's2'),
          ]),
        ],
      );
      await pumpWorkout(tester, id);

      expect(find.text('100'), findsNWidgets(2));
      expect(find.text('8'), findsOneWidget);
      expect(find.text('7'), findsOneWidget);
      // Jedes Feld mit Vorwert trägt „Vorschlag“ (#648).
      expect(find.byKey(suggestionLabelKey), findsWidgets);
      expect(_labelled('Übung vollständig'), findsNothing);
      final values = _semanticsValues(
        tester.getSemantics(find.byType(WorkoutScreen)),
      ).toList();
      expect(
        values,
        contains('Vorwert 100, Vorschlag, noch nicht eingetragen'),
      );
      // Die sichtbare Beschriftung steckt im Feld und wird nicht doppelt
      // gelesen.
      expect(find.bySemanticsLabel('Vorschlag'), findsNothing);
      final set = (await stored(tester, id))!.exercises.single.sets.first;
      expect(set.weightKg, isNull);
      expect(set.repetitions, isNull);
      handle.dispose();
    },
  );

  testWidgets('Satz duplizieren kopiert die Werte direkt dahinter', (
    tester,
  ) async {
    final id = await seedActive(
      tester,
      blocks: [
        _block('b1', 'bench', 'Bankdrücken', ExerciseKind.strength, [
          const LoggedSet(setId: 's1', weightKg: 50, repetitions: 10),
        ]),
      ],
    );
    await pumpWorkout(tester, id);

    await tester.tap(_labelled('Satzmenü'));
    await settle(tester);
    await tester.tap(find.text('Duplizieren'));
    await settle(tester);

    final sets = (await stored(tester, id))!.exercises.single.sets;
    expect(sets, hasLength(2));
    expect(sets[1].setId, isNot('s1'));
    expect(sets[1].weightKg, 50);
    expect(sets[1].repetitions, 10);
  });

  testWidgets('letzten Satz entfernen lässt den Block bestehen', (
    tester,
  ) async {
    final id = await seedActive(
      tester,
      blocks: [
        _block('b1', 'bench', 'Bankdrücken', ExerciseKind.strength, [
          const LoggedSet(setId: 's1'),
        ]),
      ],
    );
    await pumpWorkout(tester, id);

    await tester.tap(_labelled('Satzmenü'));
    await settle(tester);
    await tester.tap(find.text('Entfernen'));
    await settle(tester);
    // Ein leerer Satz geht ohne Rückfrage, das Entfernen wird bestätigt.
    expect(find.text('Satz 1 entfernen?'), findsNothing);
    expect(find.text('Satz 1 entfernt'), findsOneWidget);
    await finishConfirmation(tester);

    final block = (await stored(tester, id))!.exercises.single;
    expect(block.exerciseNameSnapshot, 'Bankdrücken');
    expect(block.sets, isEmpty);
    expect(find.text('Noch keine Sätze.'), findsOneWidget);
  });

  testWidgets('RIR ausgeblendet behält den gespeicherten Wert', (tester) async {
    final id = await seedActive(
      tester,
      blocks: [
        _block('b1', 'bench', 'Bankdrücken', ExerciseKind.strength, [
          const LoggedSet(setId: 's1', weightKg: 80, repetitions: 5, rir: 2),
        ]),
      ],
    );
    await pumpWorkout(tester, id);

    expect(find.text('RIR'), findsNothing);
    expect((await stored(tester, id))!.exercises.single.sets.single.rir, 2);

    // Der Schalter im Menü wirkt sofort; das Menü bleibt offen.
    final rirSwitch = find.descendant(
      of: find.byKey(const ValueKey('workout-menu-rir')),
      matching: find.byType(CupertinoSwitch),
    );
    await tester.tap(_labelled('Weitere Aktionen'));
    await settle(tester);
    await tester.tap(rirSwitch);
    await settle(tester);
    expect(tester.widget<CupertinoSwitch>(rirSwitch).value, isTrue);
    await tester.tap(find.bySemanticsLabel('Schließen').last);
    await settle(tester);
    expect(find.text('RIR'), findsOneWidget);
    expect(_text(tester, 2), '2');

    await tester.tap(_labelled('Weitere Aktionen'));
    await settle(tester);
    await tester.tap(rirSwitch);
    await settle(tester);
    await tester.tap(find.bySemanticsLabel('Schließen').last);
    await settle(tester);
    expect(find.text('RIR'), findsNothing);
    expect((await stored(tester, id))!.exercises.single.sets.single.rir, 2);
  });

  testWidgets('Eingabe in lbs speichert etwa 102,06 kg und zeigt 225', (
    tester,
  ) async {
    final id = await seedActive(
      tester,
      blocks: [
        _block('b1', 'bench', 'Bankdrücken', ExerciseKind.strength, [
          const LoggedSet(setId: 's1'),
        ]),
      ],
    );
    await pumpWorkout(tester, id);

    // Die Einheit ändert sich unter „Persönliche Daten“; das Menü führt hin.
    await tester.tap(_labelled('Weitere Aktionen'));
    await settle(tester);
    expect(find.text('Unter „Persönliche Daten“ ändern'), findsOneWidget);
    await tester.tap(find.text('Gewichtseinheit'));
    await settle(tester);
    expect(find.byType(PersonalDataScreen), findsOneWidget);
    await tester.tap(find.text('lbs'));
    await settle(tester);
    await tester.runAsync(
      () => untilPersonalData(
        harness.personalData!,
        (state) => state.weightUnit == WeightUnit.lbs,
      ),
    );
    // Zurück über den runden Knopf, damit PopScope greift.
    await tester.tap(find.bySemanticsLabel('Zurück').last);
    await settle(tester);
    expect(find.byType(PersonalDataScreen), findsNothing);
    await enter(tester, 0, '225');

    final set = (await stored(tester, id))!.exercises.single.sets.single;
    expect(set.weightKg, closeTo(102.06, 0.01));
    expect(_text(tester, 0), '225');
    expect(findKennung('Lbs'), findsOneWidget);
  });

  testWidgets('102,5 × 6 wird gespeichert, „Weiter“ springt von Kg über Wdh. '
      'zum Kg des nächsten Satzes', (tester) async {
    final id = await seedActive(
      tester,
      blocks: [
        _block('b1', 'bench', 'Bankdrücken', ExerciseKind.strength, [
          const LoggedSet(setId: 's1'),
          const LoggedSet(setId: 's2'),
        ]),
      ],
    );
    await pumpWorkout(tester, id);

    await tester.tap(_field(0));
    await settle(tester);
    await enter(tester, 0, '102,5');
    await tester.tap(_labelled('Weiter'));
    await settle(tester);

    expect(_hasFocus(tester, 1), isTrue);
    await enter(tester, 1, '6');
    await tester.tap(_labelled('Weiter'));
    await settle(tester);

    expect(_hasFocus(tester, 2), isTrue);
    final sets = (await stored(tester, id))!.exercises.single.sets;
    expect(sets.first.repetitions, 6);
    expect(sets.first.weightKg, 102.5);
  });

  testWidgets('Startzeit ohne Bewegen behält die Sekunden, mit Wähler die '
      'neue Zeit; ungültige Endzeit zeigt Feldfehler und lässt den Stand', (
    tester,
  ) async {
    final start = DateTime(2026, 10, 15, 18, 0, 35).toUtc();
    final id = await seedActive(
      tester,
      title: 'Legs 2',
      start: start,
      end: DateTime(2026, 10, 15, 19).toUtc(),
    );
    await pumpWorkout(tester, id);
    GainerDateRow clock() => tester.widget<GainerDateRow>(
      find.byKey(const ValueKey('workout-time-clock')),
    );

    await tester.tap(find.byKey(const ValueKey('workout-meta-start')));
    await settle(tester);
    await tester.tap(find.text('Fertig'));
    await settle(tester);
    expect((await stored(tester, id))!.startedAtUtc, start);

    await tester.tap(find.byKey(const ValueKey('workout-meta-start')));
    await settle(tester);
    clock().onChanged!(DateTime(2026, 10, 15, 17, 41));
    await tester.pump();
    await tester.tap(find.text('Fertig'));
    await settle(tester);
    expect(
      (await stored(tester, id))!.startedAtUtc,
      DateTime(2026, 10, 15, 17, 41).toUtc(),
    );

    await tester.tap(find.byKey(const ValueKey('workout-meta-end')));
    await settle(tester);
    clock().onChanged!(DateTime(2026, 10, 15, 17, 30));
    await tester.pump();
    expect(
      find.text('Die Endzeit muss nach der Startzeit liegen.'),
      findsOneWidget,
    );
    await tester.tap(find.text('Fertig'));
    await settle(tester);
    expect(
      (await stored(tester, id))!.endedAtUtc,
      DateTime(2026, 10, 15, 19).toUtc(),
    );
  });

  testWidgets('sehr kurzes Training: Endzeit unverändert und nach einer '
      'Minute weiter und zurück bleibt sie stehen', (tester) async {
    final start = DateTime(2026, 10, 15, 17, 41, 10).toUtc();
    final end = DateTime(2026, 10, 15, 17, 41, 50).toUtc();
    final id = await seedActive(tester, start: start, end: end);
    await pumpWorkout(tester, id);

    await tester.tap(find.byKey(const ValueKey('workout-meta-end')));
    await settle(tester);
    expect(
      find.text('Die Endzeit muss nach der Startzeit liegen.'),
      findsNothing,
    );
    await tester.tap(find.text('Fertig'));
    await settle(tester);
    expect(find.byKey(const ValueKey('workout-time-clock')), findsNothing);
    expect((await stored(tester, id))!.endedAtUtc, end);

    await tester.tap(find.byKey(const ValueKey('workout-meta-end')));
    await settle(tester);
    final picker = tester.widget<GainerDateRow>(
      find.byKey(const ValueKey('workout-time-clock')),
    );
    picker.onChanged!(DateTime(2026, 10, 15, 17, 42));
    await tester.pump();
    picker.onChanged!(DateTime(2026, 10, 15, 17, 41));
    await tester.pump();
    expect(
      find.text('Die Endzeit muss nach der Startzeit liegen.'),
      findsNothing,
    );
    await tester.tap(find.text('Fertig'));
    await settle(tester);

    expect(find.byKey(const ValueKey('workout-time-clock')), findsNothing);
    final workout = await stored(tester, id);
    expect(workout!.endedAtUtc, end);
  });
}
