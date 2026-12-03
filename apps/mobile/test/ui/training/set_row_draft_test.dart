import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/domain/models/training/workout_input.dart';
import 'package:gainer_mobile/domain/models/training/workout_model.dart';
import 'package:gainer_mobile/ui/core/components/components.dart';
import 'package:gainer_mobile/ui/core/theme.dart';
import 'package:gainer_mobile/ui/features/training/active_workout_controller.dart';
import 'package:gainer_mobile/ui/features/training/contrast_tones.dart';
import 'package:gainer_mobile/ui/features/training/set_row.dart';
import 'package:gainer_mobile/ui/features/training/workout_screen.dart';
import 'package:gainer_mobile/ui/features/training/workout_summary_screen.dart';

import 'contrast_test_support.dart';
import 'training_plans_test_support.dart';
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

/// Fläche der Satzzeile [setId] (Tönung der erledigten Zeile, R5 D.6).
Color? _rowFill(WidgetTester tester, String setId) {
  final box = tester.widget<AnimatedContainer>(
    find
        .descendant(
          of: find.byKey(ValueKey(setId)),
          matching: find.byType(AnimatedContainer),
        )
        .first,
  );
  return (box.decoration as BoxDecoration?)?.color;
}

/// Feld der Satznummer (Ziffer und Menüpfeil) im Satzmenü von Satz [label].
BoxDecoration _setNumberFace(WidgetTester tester, String label) {
  final menu = find.byWidgetPredicate(
    (widget) =>
        widget is Semantics &&
        widget.properties.label == 'Satzmenü' &&
        (widget.properties.hint ?? '').startsWith('Satz $label:'),
  );
  final face = tester.widget<Container>(
    find.descendant(
      of: menu,
      matching: find.byKey(const ValueKey('set-number-face')),
    ),
  );
  return face.decoration! as BoxDecoration;
}

/// Satzzeile R5 (E #4, D.6): Der aktuelle Satz zeigt die Vorwerte voll als
/// Entwurf, gespeichert wird erst mit dem Haken; die Satznummer trägt kein
/// Signal mehr, erledigte Zeilen sind getönt.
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

  BuildContext pageContext(WidgetTester tester) =>
      tester.element(find.byType(SetRow).first);

  testWidgets('aktueller Satz zeigt die Vorwerte voll, ungespeichert', (
    tester,
  ) async {
    await _seedPrevious(tester, harness);
    final id = await openWorkout(tester, const [
      LoggedSet(setId: 's1'),
      LoggedSet(setId: 's2'),
    ]);
    final colors = GainerDesign.colorsOf(pageContext(tester));

    // Satz 1 ist der aktuelle: Entwurf in readoutM 600 und Textfarbe.
    final draft = _field(tester, 0);
    expect(draft.placeholder, '95');
    expect(draft.placeholderStyle?.fontWeight, FontWeight.w600);
    expect(draft.placeholderStyle?.color, colors.primaryText);
    expect(_field(tester, 1).placeholder, '8');
    expect(_field(tester, 1).placeholderStyle?.fontWeight, FontWeight.w600);
    // Satz 2 bleibt ein blasser Vorwert in Platzhalterfarbe.
    final later = _field(tester, 2);
    expect(later.placeholder, '95');
    expect(later.placeholderStyle?.fontWeight, FontWeight.w400);
    expect(later.placeholderStyle?.color, colors.placeholderText);
    // Darunter „zuletzt 95 × 8“, nur am aktuellen Satz.
    expect(find.text('zuletzt 95 × 8'), findsOneWidget);
    expect(find.text('zuletzt 95 × 7'), findsNothing);
    final hint = tester.widget<Text>(find.text('zuletzt 95 × 8'));
    expect(hint.style?.color, colors.secondaryText);
    expect(hint.style?.fontSize, GainerTypography.footnote.fontSize);

    // Nichts ist gespeichert, bis der Haken tippt.
    final sets = await storedSets(tester, id);
    expect(sets.first.weightKg, isNull);
    expect(sets.first.repetitions, isNull);
  });

  testWidgets('der Haken übernimmt den Entwurf', (tester) async {
    await _seedPrevious(tester, harness);
    final id = await openWorkout(tester, const [
      LoggedSet(setId: 's1'),
      LoggedSet(setId: 's2'),
    ]);

    await tester.tap(labelled('Satz 1, Vorwert übernehmen'));
    await settle(tester);

    final sets = await storedSets(tester, id);
    expect(sets.first.weightKg, 95);
    expect(sets.first.repetitions, 8);
    // Der Entwurf wandert zum nächsten offenen Satz.
    expect(find.text('zuletzt 95 × 7'), findsOneWidget);
    expect(find.text('zuletzt 95 × 8'), findsNothing);
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
  });

  testWidgets('„Beenden“ verwirft den Entwurf', (tester) async {
    await _seedPrevious(tester, harness);
    final id = await openWorkout(tester, const [LoggedSet(setId: 's1')]);
    expect(find.text('zuletzt 95 × 8'), findsOneWidget);

    await tester.tap(find.text('Beenden'));
    await settle(tester);
    // Der Entwurf zählt nicht als Wert.
    expect(find.text('1 Satz ist noch offen.'), findsOneWidget);
    await tester.tap(find.text('Ohne Werte beenden'));
    await settle(tester);

    final set = (await storedSets(tester, id)).single;
    expect(set.weightKg, isNull);
    expect(set.repetitions, isNull);
    expect(find.byType(WorkoutSummaryScreen), findsOneWidget);
  });

  testWidgets('ohne Vorwert bleibt das Feld leer, ohne „zuletzt“', (
    tester,
  ) async {
    await openWorkout(tester, const [LoggedSet(setId: 's1')]);

    expect(_field(tester, 0).placeholder, isNull);
    expect(find.textContaining('zuletzt'), findsNothing);
    expect(labelled('Satz 1'), findsOneWidget);
  });

  testWidgets('aktuelle Satznummer: Feld mit Rahmen, kein Signal', (
    tester,
  ) async {
    await _seedPrevious(tester, harness);
    await openWorkout(tester, const [
      LoggedSet(setId: 's1', weightKg: 95, repetitions: 8),
      LoggedSet(setId: 's2'),
    ]);
    final colors = GainerDesign.colorsOf(pageContext(tester));

    final current = _setNumberFace(tester, '2');
    expect(current.color, colors.elevatedSurface);
    expect(current.border, Border.all(color: colors.primaryText, width: 1.5));
    final digit = tester.widget<Text>(
      find.descendant(
        of: find.byWidgetPredicate(
          (widget) =>
              widget is Semantics &&
              widget.properties.label == 'Satzmenü' &&
              (widget.properties.hint ?? '').startsWith('Satz 2:'),
        ),
        matching: find.text('2'),
      ),
    );
    expect(digit.style?.color, colors.primaryText);
    expect(digit.style?.fontWeight, FontWeight.w600);
    // Erledigt: Feld ohne Rahmen.
    expect(_setNumberFace(tester, '1').border, isNull);
    // Signal tragen nur noch die erledigten Haken.
    final surfaces = tester.widgetList<GainerSignalSurface>(
      find.byType(GainerSignalSurface),
    );
    expect(surfaces.map((surface) => surface.group).toSet(), {'sets-b1'});
    await tester.pump(const Duration(seconds: 2));
  });

  // Graphit dunkel und Mitternacht dunkel tönen die erledigte Zeile (Council
  // R4 N1); Graphit hell bleibt flach.
  for (final (name, world, brightness) in [
    ('Graphit dunkel', GainerColorWorlds.standard, Brightness.dark),
    ('Mitternacht dunkel', GainerColorWorlds.mitternacht, Brightness.dark),
    ('Graphit hell', GainerColorWorlds.standard, Brightness.light),
  ]) {
    testWidgets('erledigte Zeile getönt, offene nicht ($name)', (tester) async {
      final id = await startActiveWorkout(
        tester,
        harness,
        active,
        blocks: [
          _squat('b1', const [
            LoggedSet(setId: 's1', weightKg: 95, repetitions: 8),
            LoggedSet(setId: 's2'),
          ]),
        ],
      );
      usePhoneSize(tester);
      await tester.pumpWidget(
        trainingTestApp(
          brightness: brightness,
          world: world,
          home: Builder(
            builder: (context) => CupertinoButton(
              onPressed: () => openWorkoutScreen(
                context,
                repository: harness.repository,
                activeWorkout: active,
                workoutId: id,
              ),
              child: const Text('Öffnen'),
            ),
          ),
        ),
      );
      await settle(tester);
      await tester.tap(find.text('Öffnen'));
      await settle(tester);
      final colors = GainerDesign.colorsOf(pageContext(tester));

      expect(_rowFill(tester, 's1'), colors.doneTint);
      expect(_rowFill(tester, 's2')?.a ?? 0, 0);
      if (brightness == Brightness.dark) {
        expect(colors.doneTint, isNot(colors.surface));
      } else {
        // Graphit hell: Die Tönung ist die Panelfläche, also unsichtbar.
        expect(colors.doneTint, colors.surface);
      }
    });
  }

  // Pflichttest D.6: Die Fehlerzeile unter einem Zahlenfeld steht in einer
  // erledigten Zeile auf der Tönung und bleibt lesbar (C.6 Regel 8).
  for (final (name, highContrast) in [('dunkel', false), ('dunkel HC', true)]) {
    testWidgets('Fehlerzeile auf der Tönung lesbar (Mitternacht $name)', (
      tester,
    ) async {
      final weight = FocusNode();
      final repetitions = FocusNode();
      final rir = FocusNode();
      addTearDown(weight.dispose);
      addTearDown(repetitions.dispose);
      addTearDown(rir.dispose);
      await tester.pumpWidget(
        inPalette(
          brightness: Brightness.dark,
          highContrast: highContrast,
          world: GainerColorWorlds.mitternacht,
          SizedBox(
            width: 360,
            child: SetRow(
              loggedSet: const LoggedSet(
                setId: 's1',
                weightKg: 95,
                repetitions: 8,
              ),
              label: '1',
              kind: ExerciseKind.strength,
              unit: WeightUnit.kg,
              showRir: false,
              recorded: true,
              weightFocus: weight,
              repetitionsFocus: repetitions,
              rirFocus: rir,
              onWeightChanged: (_) {},
              onRepetitionsChanged: (_) {},
              onRirChanged: (_) {},
              onLabelTap: null,
              onNotesTap: () {},
              menuSections: const [],
            ),
          ),
        ),
      );
      await tester.enterText(find.byType(CupertinoTextField).first, 'abc');
      await tester.pump();

      final error = find.text('Kein gültiges Gewicht');
      expect(error, findsOneWidget);
      final colors = GainerDesign.colorsOf(tester.element(error));
      final backdrop = backdropAround(tester, error);
      expect(backdrop, colors.doneTint);
      expect(
        contrastRatio(colors.destructive, backdrop),
        greaterThanOrEqualTo(4.5),
      );
      final text = tester.widget<Text>(error);
      expect(text.style?.color, colors.destructive);
    });
  }
}
