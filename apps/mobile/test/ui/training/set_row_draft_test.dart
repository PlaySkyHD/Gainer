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

  BuildContext pageContext(WidgetTester tester) =>
      tester.element(find.byType(SetRow).first);

  /// Erwartet je Feld (Lesereihenfolge) einen dezenten Vorschlag [value].
  void expectSuggestion(WidgetTester tester, int index, String value) {
    final colors = GainerDesign.colorsOf(pageContext(tester));
    final field = _field(tester, index);
    expect(field.placeholder, value);
    expect(field.controller!.text, isEmpty);
    expect(field.placeholderStyle?.fontWeight, FontWeight.w400);
    expect(field.placeholderStyle?.color, colors.placeholderText);
    expect(
      _fieldValue(tester, index),
      'Vorwert $value, Vorschlag, noch nicht eingetragen',
    );
  }

  testWidgets('Vorschläge in jedem offenen Satz dezent, gekennzeichnet', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await _seedPrevious(tester, harness);
    final id = await openWorkout(tester, const [
      LoggedSet(setId: 's1'),
      LoggedSet(setId: 's2'),
    ]);
    final colors = GainerDesign.colorsOf(pageContext(tester));

    // Aktueller und späterer Satz: beide Regular in Platzhalterfarbe.
    expectSuggestion(tester, 0, '95');
    expectSuggestion(tester, 1, '8');
    expectSuggestion(tester, 2, '95');
    expectSuggestion(tester, 3, '7');
    // Je Feld „Vorschlag“ in Caption und Sekundärtext.
    expect(_suggestionsIn('s1'), findsNWidgets(2));
    expect(_suggestionsIn('s2'), findsNWidgets(2));
    final label = tester.widget<Text>(find.byKey(suggestionLabelKey).first);
    expect(label.style?.color, colors.secondaryText);
    expect(label.style?.fontSize, GainerTypography.caption.fontSize);
    // Die Beschriftung wird nicht doppelt vorgelesen.
    expect(find.bySemanticsLabel('Vorschlag'), findsNothing);
    // Darunter „zuletzt 95 × 8“, nur am aktuellen Satz.
    expect(find.text('zuletzt 95 × 8'), findsOneWidget);
    expect(find.text('zuletzt 95 × 7'), findsNothing);
    final hint = tester.widget<Text>(find.text('zuletzt 95 × 8'));
    expect(hint.style?.color, colors.secondaryText);
    expect(hint.style?.fontSize, GainerTypography.footnote.fontSize);

    // Fokus ändert nichts und speichert nichts.
    await tester.tap(find.byType(CupertinoTextField).at(1));
    await tester.pump();
    expectSuggestion(tester, 1, '8');
    expect(_suggestionsIn('s1'), findsNWidgets(2));

    final sets = await storedSets(tester, id);
    expect(sets.first.weightKg, isNull);
    expect(sets.first.repetitions, isNull);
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

  testWidgets('eigene Eingabe nimmt nur die Kennzeichnung ihres Feldes', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await _seedPrevious(tester, harness);
    final id = await openWorkout(tester, const [
      LoggedSet(setId: 's1'),
      LoggedSet(setId: 's2'),
    ]);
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
    final sets = await storedSets(tester, id);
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
    // „zuletzt …“ wandert zum nächsten offenen Satz.
    expect(find.text('zuletzt 95 × 7'), findsOneWidget);
    expect(find.text('zuletzt 95 × 8'), findsNothing);
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
  });

  testWidgets('wieder geöffneter Satz zeigt erneut Vorschläge', (tester) async {
    await _seedPrevious(tester, harness);
    final id = await openWorkout(tester, const [LoggedSet(setId: 's1')]);

    await tester.tap(labelled('Satz 1, Vorwert übernehmen'));
    await settle(tester);
    expect(_suggestionsIn('s1'), findsNothing);
    expect((await storedSets(tester, id)).single.repetitions, 8);

    // Nach der Schutzzeit gegen versehentliches Wiederöffnen.
    harness.now = harness.now.add(const Duration(seconds: 1));
    await tester.tap(labelled('Satz 1, erfasst, wieder öffnen'));
    await settle(tester);
    final set = (await storedSets(tester, id)).single;
    expect(set.weightKg, isNull);
    expect(set.repetitions, isNull);
    expectSuggestion(tester, 0, '95');
    expectSuggestion(tester, 1, '8');
    expect(_suggestionsIn('s1'), findsNWidgets(2));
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
    expect(find.text('Vorschlag'), findsNothing);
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

  // #648 AK5: Vorschlagszahl und „Vorschlag“ bleiben in jeder Welt, hell
  // und dunkel, auch mit „Kontrast erhöhen“, auf ihrer Fläche lesbar.
  for (final world in GainerColorWorlds.all) {
    for (final brightness in Brightness.values) {
      for (final highContrast in [false, true]) {
        final name =
            '${world.id} ${brightness.name}${highContrast ? ' HC' : ''}';
        testWidgets('Vorschlag lesbar ($name)', (tester) async {
          final weight = FocusNode();
          final repetitions = FocusNode();
          final rir = FocusNode();
          addTearDown(weight.dispose);
          addTearDown(repetitions.dispose);
          addTearDown(rir.dispose);
          await tester.pumpWidget(
            inPalette(
              brightness: brightness,
              highContrast: highContrast,
              world: world,
              elevated: true,
              SizedBox(
                width: 360,
                child: SetRow(
                  loggedSet: const LoggedSet(setId: 's1'),
                  previous: const LoggedSet(
                    setId: 'p1',
                    weightKg: 95,
                    repetitions: 8,
                  ),
                  label: '1',
                  kind: ExerciseKind.strength,
                  unit: WeightUnit.kg,
                  showRir: false,
                  current: true,
                  weightFocus: weight,
                  repetitionsFocus: repetitions,
                  rirFocus: rir,
                  onWeightChanged: (_) {},
                  onRepetitionsChanged: (_) {},
                  onRirChanged: (_) {},
                  onLabelTap: () {},
                  onNotesTap: () {},
                  menuSections: const [],
                ),
              ),
            ),
          );
          final label = find.byKey(suggestionLabelKey).first;
          final colors = GainerDesign.colorsOf(tester.element(label));
          expect(
            contrastRatio(colors.secondaryText, backdropAround(tester, label)),
            greaterThanOrEqualTo(4.5),
          );
          final number = find.text('95');
          expect(
            contrastRatio(
              colors.placeholderText,
              backdropAround(tester, number),
            ),
            greaterThanOrEqualTo(4.5),
          );
        });
      }
    }
  }

  // #648 AK6: Auf 320 pt (Zeile 288 breit) mit RIR-Spalte, Fehlertext und
  // Notizaktion läuft bei Textgröße 1,0 / 1,3 / 2,0 nichts über.
  for (final scale in [1.0, 1.3, 2.0]) {
    testWidgets('Vorschlag auf 320 pt bei Textgröße $scale', (tester) async {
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
                  .copyWith(textScaler: TextScaler.linear(scale)),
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
                  onLabelTap: () {},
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
