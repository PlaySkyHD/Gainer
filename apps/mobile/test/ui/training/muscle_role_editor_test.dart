import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/domain/models/training/exercise_catalog_model.dart';
import 'package:gainer_mobile/domain/models/training/muscles.dart';
import 'package:gainer_mobile/domain/models/training/workout_model.dart';
import 'package:gainer_mobile/ui/features/training/body_map.dart';
import 'package:gainer_mobile/ui/features/training/exercise_editor_screen.dart';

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
    await scrollIntoView(tester, _chip(Muscle.chest));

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

  // Auf 320 pt (iPhone SE), auch mit Haken vor dem primären Muskel (R5 D.7).
  // Die Chips stapeln nicht; die größte Schrift ist der schwerste Fall.
  testWidgets('Chips laufen bei Textgröße 2.0 nicht über', (tester) async {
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
        textScale: 2,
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
