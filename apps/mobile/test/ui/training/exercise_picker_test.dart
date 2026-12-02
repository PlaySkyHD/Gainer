import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/domain/models/training/exercise_catalog_model.dart';
import 'package:gainer_mobile/domain/models/training/muscle_regions.dart';
import 'package:gainer_mobile/domain/models/training/muscles.dart';
import 'package:gainer_mobile/domain/models/training/workout_model.dart';
import 'package:gainer_mobile/ui/core/components/components.dart';
import 'package:gainer_mobile/ui/features/training/contrast_tones.dart';
import 'package:gainer_mobile/ui/features/training/exercise_picker_sheet.dart';

import '../core/kennung_finder.dart';
import 'contrast_test_support.dart';
import 'training_plans_test_support.dart';
import 'training_test_support.dart';

void main() {
  late TrainingHarness harness;

  setUp(() async {
    harness = await TrainingHarness.create();
  });

  tearDown(() async {
    await harness.dispose();
  });

  /// Öffnet die Übungsauswahl über einen Knopf und merkt sich das Ergebnis.
  Future<List<ExercisePickerResult?>> pumpPicker(
    WidgetTester tester, {
    bool allowSuperset = true,
    String? excludedExerciseId,
    String? replacingExerciseId,
    double textScale = 1,
    Brightness brightness = Brightness.light,
  }) async {
    usePhoneSize(tester);
    final results = <ExercisePickerResult?>[];
    await tester.pumpWidget(
      trainingTestApp(
        textScale: textScale,
        brightness: brightness,
        home: Builder(
          builder: (context) => Center(
            child: CupertinoButton(
              onPressed: () async {
                final result = await showExercisePicker(
                  context,
                  repository: harness.repository,
                  allowSuperset: allowSuperset,
                  excludedExerciseId: excludedExerciseId,
                  replacingExerciseId: replacingExerciseId,
                );
                results.add(result);
              },
              child: const Text('Öffnen'),
            ),
          ),
        ),
      ),
    );
    await settle(tester);
    await tester.tap(find.text('Öffnen'));
    await settle(tester);
    return results;
  }

  Future<void> search(WidgetTester tester, String query) async {
    await tester.enterText(find.byType(CupertinoSearchTextField), query);
    await settle(tester);
  }

  testWidgets('Suche findet Kniebeuge und Bulgarische Kniebeuge', (
    tester,
  ) async {
    await tester.runAsync(() async {
      await seedExercise(harness, name: 'Kniebeuge');
      await seedExercise(harness, name: 'Bulgarische Kniebeuge');
      await seedExercise(harness, name: 'Bankdrücken');
    });
    await pumpPicker(tester);

    await search(tester, 'kniebeu');

    expect(pickerRow('Kniebeuge'), findsOneWidget);
    expect(pickerRow('Bulgarische Kniebeuge'), findsOneWidget);
    expect(pickerRow('Bankdrücken'), findsNothing);
  });

  testWidgets('ausgeschlossene Übung ist nicht wählbar', (tester) async {
    final source = (await tester.runAsync(
      () => seedExercise(harness, name: 'Kniebeuge LH'),
    ))!;
    await tester.runAsync(() => seedExercise(harness, name: 'Kniebeuge'));
    await pumpPicker(tester, excludedExerciseId: source.id);

    await search(tester, 'kniebeu');

    expect(pickerRow('Kniebeuge'), findsOneWidget);
    expect(pickerRow('Kniebeuge LH'), findsNothing);
  });

  testWidgets('Umlaut-Schreibweise findet Rücken und Ruecken gleichermaßen', (
    tester,
  ) async {
    await tester.runAsync(() async {
      await seedExercise(
        harness,
        name: 'Rückenstrecker',
        primaryMuscles: const [Muscle.lats],
      );
      await seedExercise(harness, name: 'Kniebeuge');
    });
    await pumpPicker(tester);

    await search(tester, 'Ruecken');
    expect(pickerRow('Rückenstrecker'), findsOneWidget);

    await search(tester, 'RÜCKEN');
    expect(pickerRow('Rückenstrecker'), findsOneWidget);
    expect(pickerRow('Kniebeuge'), findsNothing);
  });

  testWidgets('Archivierte Übungen erscheinen nicht', (tester) async {
    await tester.runAsync(() async {
      await seedExercise(harness, name: 'Altübung', archived: true);
      await seedExercise(harness, name: 'Aktuelle Übung');
    });
    await pumpPicker(tester);

    await search(tester, 'übung');

    expect(pickerRow('Aktuelle Übung'), findsOneWidget);
    expect(pickerRow('Altübung'), findsNothing);
  });

  testWidgets('Normalmodus: Tipp wählt genau eine Übung und schließt', (
    tester,
  ) async {
    await tester.runAsync(() => seedExercise(harness, name: 'Kniebeuge'));
    final results = await pumpPicker(tester);

    await search(tester, 'Kniebeuge');
    await tester.tap(pickerRow('Kniebeuge'));
    await settle(tester);

    expect(results, hasLength(1));
    expect(results.single?.asSuperset, isFalse);
    expect(results.single?.exercises.map((e) => e.name), ['Kniebeuge']);
    expect(find.text('Übung auswählen'), findsNothing);
  });

  testWidgets('Supersatz-Mehrfachauswahl liefert asSuperset mit zwei Übungen', (
    tester,
  ) async {
    await tester.runAsync(() async {
      await seedExercise(
        harness,
        name: 'Bizeps Curl',
        primaryMuscles: const [Muscle.biceps],
      );
      await seedExercise(
        harness,
        name: 'Trizeps Drücken',
        primaryMuscles: const [Muscle.biceps],
      );
    });
    final results = await pumpPicker(tester);

    await tester.tap(find.text('Superset'));
    await settle(tester);
    await search(tester, 'curl');
    await tester.tap(pickerRow('Bizeps Curl'));
    await settle(tester);
    // Das gewählte Quadrat liest VoiceOver als „ausgewählt“ (Spec 12.1).
    expect(
      find.descendant(
        of: pickerRow('Bizeps Curl'),
        matching: find.byWidgetPredicate(
          (widget) =>
              widget is Semantics && widget.properties.label == 'ausgewählt',
        ),
      ),
      findsOneWidget,
    );
    await search(tester, 'trizeps');
    await tester.tap(pickerRow('Trizeps Drücken'));
    await settle(tester);
    await tester.tap(find.text('Als Superset hinzufügen'));
    await settle(tester);

    expect(results, hasLength(1));
    final result = results.single!;
    expect(result.asSuperset, isTrue);
    expect(result.exercises.map((exercise) => exercise.name), [
      'Bizeps Curl',
      'Trizeps Drücken',
    ]);
  });

  for (final brightness in Brightness.values) {
    testWidgets(
      'leeres Auswahlquadrat hebt sich ab (3:1, ${brightness.name})',
      (tester) async {
        await tester.runAsync(() => seedExercise(harness, name: 'Kniebeuge'));
        await pumpPicker(tester, brightness: brightness);
        await tester.tap(find.text('Superset'));
        await settle(tester);
        await search(tester, 'Kniebeuge');

        // Haken-Quadrat ohne Auswahl: nur der Rahmen (Spec 5.3).
        final ring = find.descendant(
          of: pickerRow('Kniebeuge'),
          matching: find.byWidgetPredicate(
            (widget) =>
                widget is Container &&
                widget.decoration is BoxDecoration &&
                (widget.decoration! as BoxDecoration).border != null &&
                (widget.decoration! as BoxDecoration).borderRadius != null,
          ),
        );
        final border =
            (tester.widget<Container>(ring).decoration! as BoxDecoration)
                    .border!
                as Border;
        expect(
          contrastRatio(border.top.color, backdropAround(tester, ring)),
          greaterThanOrEqualTo(3),
        );
      },
    );
  }

  testWidgets('„Normal | Superset“ steht unter dem Suchfeld, nicht unten', (
    tester,
  ) async {
    await tester.runAsync(() => seedExercise(harness, name: 'Kniebeuge'));
    await pumpPicker(tester);

    final search = tester.getRect(find.byType(CupertinoSearchTextField));
    final mode = tester.getRect(find.text('Superset'));
    final regions = tester.getRect(find.text('Regionen'));
    expect(mode.top, greaterThan(search.bottom));
    expect(mode.bottom, lessThan(regions.top));
  });

  testWidgets('Supersatz-Bestätigung ist erst ab zwei Übungen aktiv', (
    tester,
  ) async {
    await tester.runAsync(() => seedExercise(harness, name: 'Kniebeuge'));
    final results = await pumpPicker(tester);

    await tester.tap(find.text('Superset'));
    await settle(tester);
    await search(tester, 'Kniebeuge');
    await tester.tap(pickerRow('Kniebeuge'));
    await settle(tester);
    await tester.tap(find.text('Als Superset hinzufügen'));
    await settle(tester);

    expect(results, isEmpty);
    expect(find.text('Als Superset hinzufügen'), findsOneWidget);
  });

  testWidgets('Zuletzt verwendet kommt aus dem Tagebuch und steht oben', (
    tester,
  ) async {
    await tester.runAsync(() async {
      final kneeling = await seedExercise(harness, name: 'Kniebeuge');
      await seedExercise(harness, name: 'Bankdrücken');
      await harness.seedWorkout(
        title: 'Beine',
        start: DateTime.utc(2026, 10, 15, 18),
        end: DateTime.utc(2026, 10, 15, 19),
        blocks: [
          WorkoutBlock(
            workoutExerciseId: harness.repository.newId(),
            sourceExerciseId: kneeling.id,
            exerciseNameSnapshot: kneeling.name,
            exerciseTypeSnapshot: ExerciseKind.strength,
            sets: [
              LoggedSet(
                setId: harness.repository.newId(),
                weightKg: 60,
                repetitions: 8,
              ),
            ],
          ),
        ],
      );
    });
    await pumpPicker(tester);

    expect(find.text('Zuletzt verwendet'), findsOneWidget);
    expect(find.text('Regionen'), findsOneWidget);
    expect(pickerRow('Kniebeuge'), findsOneWidget);
    expect(pickerRow('Bankdrücken'), findsNothing);
  });

  testWidgets('Eigene Übung schnell anlegen wählt sie direkt aus', (
    tester,
  ) async {
    final results = await pumpPicker(tester, allowSuperset: false);

    await tester.tap(find.byIcon(CupertinoIcons.add));
    await settle(tester);
    await tester.enterText(
      find.byKey(const ValueKey('quick-create-name')),
      'Landmine Press',
    );
    await settle(tester);
    await tester.tap(find.text('Anlegen'));
    await settle(tester);

    expect(results, hasLength(1));
    expect(results.single?.exercises.single.name, 'Landmine Press');
    expect(
      results.single?.exercises.single.exerciseType,
      ExerciseKind.strength,
    );
  });

  testWidgets('Region öffnet ihre Übungen', (tester) async {
    await tester.runAsync(() async {
      await seedExercise(
        harness,
        name: 'Beinpresse',
        primaryMuscles: const [Muscle.quads],
      );
      await seedExercise(harness, name: 'Bankdrücken');
    });
    await pumpPicker(tester);

    await tester.tap(find.widgetWithText(GainerListRow, 'Beine'));
    await settle(tester);

    expect(pickerRow('Beinpresse'), findsOneWidget);
    expect(pickerRow('Bankdrücken'), findsNothing);
  });

  Finder regionRow(String key) =>
      find.byKey(ValueKey('exercise-picker-region-$key'));

  Future<void> openRegion(WidgetTester tester, String key) async {
    await tester.tap(regionRow(key));
    await settle(tester);
  }

  Future<void> backToRegions(WidgetTester tester) async {
    await tester.tap(find.widgetWithText(GainerListRow, 'Regionen'));
    await settle(tester);
  }

  testWidgets('Bankdrücken steht unter Arme, aber nicht unter Beine', (
    tester,
  ) async {
    await tester.runAsync(
      () => seedExercise(
        harness,
        name: 'Bankdrücken (Langhantel)',
        primaryMuscles: const [Muscle.chest, Muscle.triceps, Muscle.frontDelts],
      ),
    );
    await pumpPicker(tester);

    await openRegion(tester, 'arms');
    expect(pickerRow('Bankdrücken (Langhantel)'), findsOneWidget);

    await backToRegions(tester);
    await openRegion(tester, 'legs');
    expect(pickerRow('Bankdrücken (Langhantel)'), findsNothing);
    expect(find.text('Keine Übungen in dieser Region.'), findsOneWidget);
  });

  testWidgets('listet alle Regionen, „Ohne Muskelzuordnung“ nur bei Bedarf', (
    tester,
  ) async {
    await tester.runAsync(
      () => seedExercise(
        harness,
        name: 'Kniebeuge',
        primaryMuscles: const [Muscle.quads],
      ),
    );
    await pumpPicker(tester);

    for (final region in MuscleRegion.values) {
      expect(regionRow(region.wireValue), findsOneWidget);
      expect(find.text(region.label), findsOneWidget);
    }
    expect(regionRow('none'), findsNothing);
    expect(find.text(withoutMuscleRegionLabel), findsNothing);
  });

  testWidgets('Übung ohne Hauptmuskel wechselt mit Bizeps nach Arme', (
    tester,
  ) async {
    final own = (await tester.runAsync(
      () => seedExercise(harness, name: 'Hammercurl'),
    ))!;
    await pumpPicker(tester);

    await openRegion(tester, 'none');
    expect(pickerRow('Hammercurl'), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('Schließen').last);
    await settle(tester);

    await tester.runAsync(
      () => harness.repository.updateCustomExercise(
        own.copyWith(primaryMuscles: const [Muscle.biceps]),
      ),
    );
    await tester.tap(find.text('Öffnen'));
    await settle(tester);

    expect(regionRow('none'), findsNothing);
    await openRegion(tester, 'arms');
    expect(pickerRow('Hammercurl'), findsOneWidget);
  });

  testWidgets('Supersatz aus den Regionen Arme und Brust', (tester) async {
    await tester.runAsync(() async {
      await seedExercise(
        harness,
        name: 'Bizeps Curl',
        primaryMuscles: const [Muscle.biceps],
      );
      await seedExercise(
        harness,
        name: 'Butterfly',
        primaryMuscles: const [Muscle.chest],
      );
    });
    final results = await pumpPicker(tester);

    await tester.tap(find.text('Superset'));
    await settle(tester);
    await openRegion(tester, 'arms');
    await tester.tap(pickerRow('Bizeps Curl'));
    await settle(tester);
    await backToRegions(tester);
    await openRegion(tester, 'chest');
    await tester.tap(pickerRow('Butterfly'));
    await settle(tester);
    await tester.tap(find.text('Als Superset hinzufügen'));
    await settle(tester);

    expect(results.single?.asSuperset, isTrue);
    expect(results.single?.exercises.map((exercise) => exercise.name), [
      'Bizeps Curl',
      'Butterfly',
    ]);
  });

  for (final scale in const [1.3, 2.0]) {
    testWidgets('Regionsliste läuft bei Textgröße $scale nicht über', (
      tester,
    ) async {
      await tester.runAsync(() async {
        await seedExercise(harness, name: 'Facepulls');
        await seedExercise(
          harness,
          name: 'Kniebeuge',
          primaryMuscles: const [Muscle.quads],
        );
      });
      await pumpPicker(tester, textScale: scale);

      final list = find.descendant(
        of: find.byType(ListView),
        matching: find.byType(Scrollable),
      );
      for (final key in [
        for (final region in MuscleRegion.values) region.wireValue,
        'none',
      ]) {
        await tester.scrollUntilVisible(
          regionRow(key),
          100,
          scrollable: list.first,
        );
        expect(regionRow(key), findsOneWidget);
      }
      expect(tester.takeException(), isNull);
    });
  }

  group('Ersetzen schlägt Alternativen vor', () {
    Future<CatalogExercise> create(
      String name, {
      List<Muscle> primary = const [],
      List<Muscle> secondary = const [],
      String? equipment,
    }) => harness.repository.createCustomExercise(
      CatalogExercise(
        id: harness.repository.newId(),
        name: name,
        exerciseType: ExerciseKind.strength,
        primaryMuscles: primary,
        secondaryMuscles: secondary,
        equipment: equipment,
        isBase: false,
      ),
    );

    Future<void> logged(List<CatalogExercise> exercises) => harness.seedWorkout(
      title: 'Push',
      start: DateTime.utc(2026, 10, 15, 18),
      end: DateTime.utc(2026, 10, 15, 19),
      blocks: [
        for (final exercise in exercises)
          WorkoutBlock(
            workoutExerciseId: harness.repository.newId(),
            sourceExerciseId: exercise.id,
            exerciseNameSnapshot: exercise.name,
            exerciseTypeSnapshot: ExerciseKind.strength,
            sets: [
              LoggedSet(
                setId: harness.repository.newId(),
                weightKg: 60,
                repetitions: 8,
              ),
            ],
          ),
      ],
    );

    /// Bankdrücken mit Trainingshistorie: Kurzhantel-Bankdrücken und
    /// Schrägbankdrücken trainiert, Butterfly nie.
    Future<CatalogExercise> seedBench(
      WidgetTester tester, {
      bool withHistory = true,
    }) async {
      final bench = (await tester.runAsync(() async {
        final bench = await create(
          'Bankdrücken',
          primary: const [Muscle.chest],
          secondary: const [Muscle.triceps, Muscle.frontDelts],
          equipment: 'Langhantel',
        );
        final dumbbell = await create(
          'Kurzhantel-Bankdrücken',
          primary: const [Muscle.chest],
          secondary: const [Muscle.triceps, Muscle.frontDelts],
          equipment: 'Kurzhantel',
        );
        final incline = await create(
          'Schrägbankdrücken',
          primary: const [Muscle.chest, Muscle.frontDelts],
          secondary: const [Muscle.triceps],
          equipment: 'Langhantel',
        );
        await create(
          'Butterfly',
          primary: const [Muscle.chest],
          equipment: 'Maschine',
        );
        final squat = await create(
          'Kniebeuge',
          primary: const [Muscle.quads],
          equipment: 'Langhantel',
        );
        if (withHistory) await logged([bench, dumbbell, incline, squat]);
        return bench;
      }))!;
      return bench;
    }

    Finder section(String title) => find.text(title);

    testWidgets(
      'zeigt trainierte Alternativen mit Gerät, ohne die Übung selbst',
      (tester) async {
        final bench = await seedBench(tester);
        await pumpPicker(
          tester,
          allowSuperset: false,
          excludedExerciseId: bench.id,
          replacingExerciseId: bench.id,
        );

        expect(section('Alternativen'), findsOneWidget);
        expect(
          tester.getTopLeft(section('Alternativen')).dy,
          lessThan(tester.getTopLeft(section('Zuletzt verwendet')).dy),
        );
        expect(pickerRow('Kurzhantel-Bankdrücken'), findsOneWidget);
        // Der Untertitel sagt, warum sie passt: gemeinsamer Hauptmuskel und
        // Gerät.
        expect(
          find.descendant(
            of: pickerRow('Kurzhantel-Bankdrücken'),
            matching: find.text('Brust · Kurzhantel'),
          ),
          findsOneWidget,
        );
        expect(pickerRow('Schrägbankdrücken'), findsOneWidget);
        expect(
          find.descendant(
            of: pickerRow('Schrägbankdrücken'),
            matching: find.text('Brust · Langhantel'),
          ),
          findsOneWidget,
        );
        // Nie trainiert: keine Alternative, nur über die Regionen erreichbar.
        expect(pickerRow('Butterfly'), findsNothing);
        // Die ersetzte Übung steht nirgends, auch nicht unter „Zuletzt
        // verwendet“; Alternativen stehen dort nicht doppelt.
        expect(pickerRow('Bankdrücken'), findsNothing);
        expect(pickerRow('Kniebeuge'), findsOneWidget);
        // Auch die übrigen Zeilen zeigen beim Ersetzen Hauptmuskel und
        // Gerät statt der Übungsart: So fällt auf, was nicht passt.
        expect(
          find.descendant(
            of: pickerRow('Kniebeuge'),
            matching: find.text('Quadrizeps · Langhantel'),
          ),
          findsOneWidget,
        );
      },
    );

    testWidgets('fehlt beim Hinzufügen und beim Suchen', (tester) async {
      final bench = await seedBench(tester);
      await pumpPicker(tester);
      expect(section('Alternativen'), findsNothing);
      await tester.tapAt(const Offset(10, 10));
      await settle(tester);

      await pumpPicker(
        tester,
        excludedExerciseId: bench.id,
        replacingExerciseId: bench.id,
      );
      await search(tester, 'bank');

      expect(section('Alternativen'), findsNothing);
      expect(pickerRow('Kurzhantel-Bankdrücken'), findsOneWidget);
    });

    testWidgets('fehlt ohne Trainingshistorie', (tester) async {
      final bench = await seedBench(tester, withHistory: false);
      await pumpPicker(
        tester,
        excludedExerciseId: bench.id,
        replacingExerciseId: bench.id,
      );

      expect(section('Alternativen'), findsNothing);
    });

    testWidgets('nur leer angelegte Übung zählt nicht als trainiert', (
      tester,
    ) async {
      final bench = (await tester.runAsync(() async {
        final bench = await create(
          'Bankdrücken',
          primary: const [Muscle.chest],
          equipment: 'Langhantel',
        );
        final dumbbell = await create(
          'Kurzhantel-Bankdrücken',
          primary: const [Muscle.chest],
          equipment: 'Kurzhantel',
        );
        await harness.seedWorkout(
          title: 'Push',
          start: DateTime.utc(2026, 10, 15, 18),
          end: DateTime.utc(2026, 10, 15, 19),
          blocks: [
            WorkoutBlock(
              workoutExerciseId: harness.repository.newId(),
              sourceExerciseId: dumbbell.id,
              exerciseNameSnapshot: dumbbell.name,
              exerciseTypeSnapshot: ExerciseKind.strength,
              sets: [LoggedSet(setId: harness.repository.newId())],
            ),
          ],
        );
        return bench;
      }))!;
      await pumpPicker(
        tester,
        excludedExerciseId: bench.id,
        replacingExerciseId: bench.id,
      );

      expect(find.text('Alternativen'), findsNothing);
      // Auch kein Abschnittskopf (Kennung).
      expect(findKennung('Alternativen'), findsNothing);
    });

    testWidgets('fehlt, wenn die Übung keine Muskeln hat', (tester) async {
      final target = (await tester.runAsync(() async {
        final target = await create('Eigene Presse');
        final other = await create(
          'Kurzhantel-Bankdrücken',
          primary: const [Muscle.chest],
          equipment: 'Kurzhantel',
        );
        await logged([target, other]);
        return target;
      }))!;
      await pumpPicker(
        tester,
        excludedExerciseId: target.id,
        replacingExerciseId: target.id,
      );

      expect(section('Alternativen'), findsNothing);
      expect(section('Zuletzt verwendet'), findsOneWidget);
    });
  });
}
