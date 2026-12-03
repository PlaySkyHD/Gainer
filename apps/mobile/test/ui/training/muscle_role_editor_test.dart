import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/domain/models/training/exercise_catalog_model.dart';
import 'package:gainer_mobile/domain/models/training/muscles.dart';
import 'package:gainer_mobile/domain/models/training/workout_model.dart';
import 'package:gainer_mobile/ui/core/theme.dart';
import 'package:gainer_mobile/ui/features/training/body_map.dart';
import 'package:gainer_mobile/ui/features/training/exercise_editor_screen.dart';

import 'contrast_test_support.dart';
import 'muscle_map_test_support.dart';
import 'training_test_support.dart';

const _hintKey = ValueKey('muscle-limit-hint');

Finder _chip(Muscle muscle) =>
    find.byKey(ValueKey('muscle-option-${muscle.name}'));

String _chipText(WidgetTester tester, Muscle muscle) => tester
    .widget<Text>(
      find.descendant(of: _chip(muscle), matching: find.byType(Text)),
    )
    .textSpan!
    .toPlainText();

Future<void> _tap(WidgetTester tester, Muscle muscle) async {
  await scrollIntoView(tester, _chip(muscle));
  await tester.tap(_chip(muscle));
  await tester.pump();
}

Map<Muscle, Color> _mapFills(WidgetTester tester) => tester
    .widget<BodyMap>(find.byKey(const ValueKey('exercise-muscle-map')))
    .fills;

void main() {
  late TrainingHarness harness;

  setUp(() async {
    harness = await TrainingHarness.create(now: DateTime.utc(2026, 11, 28, 9));
  });

  tearDown(() => harness.dispose());

  Future<CatalogExercise> custom(
    WidgetTester tester, {
    List<Muscle> primary = const [],
    List<Muscle> secondary = const [],
    List<String> unknownPrimary = const [],
  }) async {
    final exercise = await tester.runAsync(
      () => harness.repository.createCustomExercise(
        CatalogExercise(
          id: harness.repository.newId(),
          name: 'Eigene Übung',
          exerciseType: ExerciseKind.strength,
          primaryMuscles: primary,
          secondaryMuscles: secondary,
          unknownPrimaryMuscles: unknownPrimary,
          isBase: false,
        ),
      ),
    );
    return exercise!;
  }

  Future<CatalogExercise> stored(WidgetTester tester, String id) async {
    final all = await tester.runAsync(harness.repository.readExercises);
    return all!.singleWhere((item) => item.id == id);
  }

  testWidgets('ein Tipp schaltet keiner, Primär, Sekundär, keiner', (
    tester,
  ) async {
    await openEditorFor(tester, harness, await custom(tester));

    expect(_chipText(tester, Muscle.chest), 'Brust');
    await _tap(tester, Muscle.chest);
    expect(_chipText(tester, Muscle.chest), 'Brust · Primär');
    expect(_mapFills(tester).keys, [Muscle.chest]);
    expect(tester.getSemantics(_chip(Muscle.chest)).label, 'Brust, Primär');

    await _tap(tester, Muscle.chest);
    expect(_chipText(tester, Muscle.chest), 'Brust · Sekundär');
    expect(_mapFills(tester).keys, [Muscle.chest]);

    await _tap(tester, Muscle.chest);
    expect(_chipText(tester, Muscle.chest), 'Brust');
    expect(_mapFills(tester), isEmpty);
    expect(find.byKey(_hintKey), findsNothing);
  });

  testWidgets('Sekundär-Chip bleibt auf der Seite lesbar (4,5:1)', (
    tester,
  ) async {
    await openEditorFor(
      tester,
      harness,
      await custom(tester, secondary: const [Muscle.chest]),
    );
    await scrollIntoView(tester, _chip(Muscle.chest));
    final text = find.descendant(
      of: _chip(Muscle.chest),
      matching: find.byType(Text),
    );
    final element = tester.element(text);
    expectReadableOnTint(
      DefaultTextStyle.of(element).style.color!,
      fillAround(tester, text),
      GainerDesign.colorsOf(element),
      reason: 'Brust · Sekundär',
    );
  });

  testWidgets('Tipp auf die Karte schaltet auch den Chip', (tester) async {
    await openEditorFor(tester, harness, await custom(tester));
    final map = find.byKey(const ValueKey('exercise-muscle-map'));
    await scrollIntoView(tester, map);

    tester.widget<BodyMap>(map).onMuscleTap!(Muscle.chest);
    await tester.pump();

    expect(_chipText(tester, Muscle.chest), 'Brust · Primär');
  });

  testWidgets('volles Primär setzt Sekundär und zeigt einen Hinweis', (
    tester,
  ) async {
    await openEditorFor(
      tester,
      harness,
      await custom(
        tester,
        primary: const [Muscle.chest, Muscle.triceps, Muscle.frontDelts],
      ),
    );

    await _tap(tester, Muscle.biceps);

    expect(_chipText(tester, Muscle.biceps), 'Bizeps · Sekundär');
    await scrollIntoView(tester, find.byKey(_hintKey));
    expect(
      find.text('Primär voll (höchstens 3): Bizeps ist jetzt sekundär.'),
      findsOneWidget,
    );

    // Der nächste Tipp ohne Grenze blendet den Hinweis aus.
    await _tap(tester, Muscle.biceps);
    expect(find.byKey(_hintKey), findsNothing);
  });

  testWidgets('Hinweis steht nach einem Kartentipp direkt unter der Karte', (
    tester,
  ) async {
    await openEditorFor(
      tester,
      harness,
      await custom(
        tester,
        primary: const [Muscle.chest, Muscle.triceps, Muscle.frontDelts],
      ),
    );
    final map = find.byKey(const ValueKey('exercise-muscle-map'));
    await scrollIntoView(tester, map);

    tester.widget<BodyMap>(map).onMuscleTap!(Muscle.quads);
    await tester.pump();

    final hint = find.byKey(_hintKey);
    expect(hint, findsOneWidget);
    final hintRect = tester.getRect(hint);
    expect(hintRect.top, greaterThanOrEqualTo(tester.getRect(map).bottom));
    expect(hintRect.bottom, lessThanOrEqualTo(844));
    expect(
      hintRect.bottom,
      lessThanOrEqualTo(tester.getRect(_chip(Muscle.chest)).top),
    );
    expect(
      find.text('Primär voll (höchstens 3): Quadrizeps ist jetzt sekundär.'),
      findsOneWidget,
    );
    // VoiceOver sagt den Hinweis als Live-Region an.
    expect(
      find.ancestor(
        of: hint,
        matching: find.byWidgetPredicate(
          (widget) =>
              widget is Semantics && widget.properties.liveRegion == true,
        ),
      ),
      findsOneWidget,
    );
  });

  testWidgets('beide voll: der Muskel bleibt aus, Hinweis erklärt es', (
    tester,
  ) async {
    await openEditorFor(
      tester,
      harness,
      await custom(
        tester,
        primary: const [Muscle.chest, Muscle.triceps, Muscle.frontDelts],
        secondary: const [
          Muscle.biceps,
          Muscle.forearms,
          Muscle.abs,
          Muscle.obliques,
          Muscle.lats,
          Muscle.traps,
        ],
      ),
    );

    await _tap(tester, Muscle.calves);
    expect(_chipText(tester, Muscle.calves), 'Waden');
    await scrollIntoView(tester, find.byKey(_hintKey));
    expect(
      find.text(
        'Primär (höchstens 3) und Sekundär (höchstens 6) sind voll. '
        'Erst einen Muskel entfernen.',
      ),
      findsOneWidget,
    );

    // Primär → Sekundär scheitert ebenfalls und entfernt den Muskel.
    await _tap(tester, Muscle.chest);
    expect(_chipText(tester, Muscle.chest), 'Brust');
    expect(
      find.text(
        'Sekundär voll (höchstens 6): Brust ist entfernt. '
        'Erst einen sekundären Muskel entfernen.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('unbekannte Schlüssel belegen Plätze und bleiben gespeichert', (
    tester,
  ) async {
    final exercise = await custom(
      tester,
      primary: const [Muscle.chest, Muscle.triceps],
      unknownPrimary: const ['futureMuscle'],
    );
    await openEditorFor(tester, harness, exercise);

    await _tap(tester, Muscle.frontDelts);
    expect(_chipText(tester, Muscle.frontDelts), 'Vordere Schulter · Sekundär');
    await scrollIntoView(tester, find.byKey(_hintKey));
    expect(
      find.text(
        'Primär voll (höchstens 3, davon 1 belegt durch unbekannte Muskeln '
        'aus neuerer App-Version): Vordere Schulter ist jetzt sekundär.',
      ),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const ValueKey('exercise-save')));
    await settle(tester);

    final saved = await stored(tester, exercise.id);
    expect(saved.toJson()['primaryMuscles'], [
      'chest',
      'triceps',
      'futureMuscle',
    ]);
    expect(saved.toJson()['secondaryMuscles'], ['frontDelts']);
  });

  testWidgets('Speichern übernimmt die getippten Rollen', (tester) async {
    final exercise = await custom(tester, secondary: const [Muscle.frontDelts]);
    await openEditorFor(tester, harness, exercise);

    await _tap(tester, Muscle.chest);
    await _tap(tester, Muscle.frontDelts);
    await _tap(tester, Muscle.triceps);
    await _tap(tester, Muscle.triceps);
    await tester.tap(find.byKey(const ValueKey('exercise-save')));
    await settle(tester);

    final saved = await stored(tester, exercise.id);
    expect(saved.primaryMuscles, [Muscle.chest]);
    expect(saved.secondaryMuscles, [Muscle.triceps]);
  });

  // Auf 320 pt (iPhone SE), auch mit Haken vor dem primären Muskel (R5 D.7).
  for (final scale in const [1.4, 1.5, 2.0]) {
    testWidgets('Chips laufen bei Textgröße $scale nicht über', (tester) async {
      final exercise = await custom(
        tester,
        primary: const [Muscle.rotatorCuff],
        secondary: const [Muscle.obliques],
      );
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        trainingTestApp(
          textScale: scale,
          home: ExerciseEditorScreen(
            repository: harness.repository,
            exercise: exercise,
          ),
        ),
      );
      await settle(tester);

      for (final muscle in Muscle.values) {
        await scrollIntoView(tester, _chip(muscle));
        expect(_chip(muscle), findsOneWidget);
      }
      expect(tester.takeException(), isNull);
    });
  }
}
