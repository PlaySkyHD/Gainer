import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/domain/models/training/exercise_catalog_model.dart';
import 'package:gainer_mobile/domain/models/training/muscle_regions.dart';
import 'package:gainer_mobile/domain/models/training/muscles.dart';
import 'package:gainer_mobile/domain/models/training/workout_model.dart';
import 'package:gainer_mobile/ui/core/components/components.dart';
import 'package:gainer_mobile/ui/features/training/active_workout_controller.dart';
import 'package:gainer_mobile/ui/features/training/exercise_catalog_format.dart';
import 'package:gainer_mobile/ui/features/training/exercise_library_screen.dart';
import 'package:gainer_mobile/ui/features/training/exercise_library_view_model.dart';
import 'package:gainer_mobile/ui/features/training/training_plans_section.dart';

import '../core/kennung_finder.dart';
import 'exercise_catalog_test_support.dart';
import 'training_plans_test_support.dart';
import 'training_test_support.dart';

void main() {
  group('Suche und Filter', () {
    late CatalogHarness harness;
    late ExerciseLibraryViewModel viewModel;

    setUp(() async {
      harness = await CatalogHarness.create();
      viewModel = ExerciseLibraryViewModel(repository: harness.repository);
    });

    tearDown(() async {
      viewModel.dispose();
      await harness.dispose();
    });

    List<String> visibleNames() => [
      for (final exercise in viewModel.visibleExercises) exercise.name,
    ];

    test('findet Namen unabhängig von Groß-/Kleinschreibung', () async {
      await viewModel.load();

      viewModel.setQuery('BANKDRÜCK');
      expect(visibleNames(), ['Bankdrücken']);

      viewModel.setQuery('bankdrück');
      expect(visibleNames(), ['Bankdrücken']);
    });

    test('findet Umlaute mit und ohne Umlautzeichen', () async {
      await seedOwnExercise(harness, name: 'Übungsvariante');
      await viewModel.load();

      viewModel.setQuery('uebung');
      expect(visibleNames(), ['Übungsvariante']);

      viewModel.setQuery('ÜBUNG');
      expect(visibleNames(), ['Übungsvariante']);
    });

    test('Teiltreffer finden beide Kniebeugen', () async {
      await viewModel.load();

      viewModel.setQuery('kniebeu');

      expect(visibleNames(), ['Bulgarische Kniebeuge', 'Kniebeuge']);
    });

    test('Regionsfilter und Archiv-Schalter blenden Übungen aus', () async {
      final archived = await seedOwnExercise(
        harness,
        name: 'Reha Band',
        primaryMuscles: const [Muscle.chest],
      );
      await harness.repository.archiveCustomExercise(archived.id);
      await viewModel.load();

      viewModel.setRegion(const ExerciseRegionGroup(MuscleRegion.chest));
      expect(visibleNames(), ['Bankdrücken', 'Liegestütz']);

      viewModel.setShowArchived(true);
      expect(visibleNames(), ['Bankdrücken', 'Liegestütz', 'Reha Band']);

      viewModel.setRegion(null);
      viewModel.setShowArchived(false);
      expect(visibleNames(), contains('Kniebeuge'));
      expect(visibleNames(), isNot(contains('Reha Band')));
    });

    test('Bankdrücken steht unter Arme, aber nicht unter Beine', () async {
      await viewModel.load();

      viewModel.setRegion(const ExerciseRegionGroup(MuscleRegion.arms));
      expect(visibleNames(), ['Bankdrücken']);

      viewModel.setRegion(const ExerciseRegionGroup(MuscleRegion.legs));
      expect(visibleNames(), ['Bulgarische Kniebeuge', 'Kniebeuge']);
    });

    test(
      'Kreuzheben steht unter Rücken und Beine, nicht unter Rumpf',
      () async {
        await seedOwnExercise(
          harness,
          name: 'Kreuzheben',
          primaryMuscles: const [
            Muscle.hamstrings,
            Muscle.lowerBack,
            Muscle.glutes,
          ],
        );
        await viewModel.load();

        final groups = {
          for (final (group, items) in viewModel.visibleGroups)
            group.region: [for (final item in items) item.name],
        };

        expect(groups[MuscleRegion.back], ['Kreuzheben']);
        expect(groups[MuscleRegion.legs], contains('Kreuzheben'));
        expect(groups.containsKey(MuscleRegion.core), isFalse);
        // Die Suche zeigt jede Übung nur einmal.
        viewModel.setQuery('kreuz');
        expect(visibleNames(), ['Kreuzheben']);
      },
    );

    test('„Ohne Muskelzuordnung“ gibt es nur mit solchen Übungen', () async {
      await viewModel.load();
      expect(viewModel.regionGroups.map((group) => group.label), [
        for (final region in MuscleRegion.values) region.label,
      ]);

      final own = await seedOwnExercise(harness, name: 'Facepulls');
      await viewModel.load();
      expect(viewModel.regionGroups.last.label, withoutMuscleRegionLabel);
      expect(viewModel.visibleGroups.last.$1.region, isNull);
      expect(viewModel.visibleGroups.last.$2.single.name, 'Facepulls');

      // Mit Bizeps als Hauptmuskel wechselt sie nach „Arme“.
      await harness.repository.updateCustomExercise(
        own.copyWith(primaryMuscles: const [Muscle.biceps]),
      );
      await viewModel.load();
      expect(
        viewModel.regionGroups.map((group) => group.label),
        isNot(contains(withoutMuscleRegionLabel)),
      );
      viewModel.setRegion(const ExerciseRegionGroup(MuscleRegion.arms));
      expect(visibleNames(), ['Bankdrücken', 'Facepulls']);
    });

    test(
      'eine Region, die der Archiv-Schalter wegnimmt, wird abgewählt',
      () async {
        final archived = await seedOwnExercise(harness, name: 'Facepulls');
        await harness.repository.archiveCustomExercise(archived.id);
        await viewModel.load();
        viewModel.setShowArchived(true);
        const without = ExerciseRegionGroup(null);
        expect(viewModel.regionGroups, contains(without));
        viewModel.setRegion(without);
        expect(visibleNames(), ['Facepulls']);

        // Ohne archivierte Übungen gibt es keine ohne Muskelzuordnung mehr.
        viewModel.setShowArchived(false);

        expect(viewModel.regionGroups, isNot(contains(without)));
        expect(viewModel.region, isNull);
        expect(visibleNames(), contains('Bankdrücken'));
      },
    );

    test('eine verfügbare Region bleibt beim Umschalten gewählt', () async {
      await seedOwnExercise(harness, name: 'Facepulls');
      await viewModel.load();
      const chest = ExerciseRegionGroup(MuscleRegion.chest);
      viewModel.setRegion(chest);

      viewModel.setOnlyWithoutMuscles(true);
      viewModel.setShowArchived(true);

      expect(viewModel.region, chest);
    });

    test('„Nur ohne Muskeln“ zeigt nur Übungen ohne Muskeln', () async {
      await seedOwnExercise(harness, name: 'Facepulls');
      await harness.repository.createCustomExercise(
        CatalogExercise(
          id: harness.repository.newId(),
          name: 'Schulterdrücken',
          exerciseType: ExerciseKind.strength,
          primaryMuscles: const [Muscle.chest],
          isBase: false,
        ),
      );
      await viewModel.load();
      expect(visibleNames(), contains('Schulterdrücken'));

      viewModel.setOnlyWithoutMuscles(true);

      expect(visibleNames(), contains('Facepulls'));
      expect(visibleNames(), isNot(contains('Schulterdrücken')));
      expect(
        viewModel.visibleExercises.every((exercise) => exercise.hasNoMuscles),
        isTrue,
      );
    });
  });

  testWidgets('Basisübung ist als Katalog gekennzeichnet', (tester) async {
    usePhoneSize(tester);
    final harness = await tester.runAsync(CatalogHarness.create);
    if (harness == null) throw StateError('Harness nicht erstellt.');
    addTearDown(() => tester.runAsync(harness.dispose));
    await tester.pumpWidget(
      trainingTestApp(
        home: ExerciseLibraryScreen(repository: harness.repository),
      ),
    );
    await settle(tester);

    expect(find.text('Bankdrücken'), findsWidgets);
    expect(find.text('Katalog · Kraft'), findsWidgets);
  });

  testWidgets('gruppiert nach Region, Suche zeigt Treffer aus allen', (
    tester,
  ) async {
    usePhoneSize(tester);
    final harness = await tester.runAsync(CatalogHarness.create);
    if (harness == null) throw StateError('Harness nicht erstellt.');
    addTearDown(() => tester.runAsync(harness.dispose));
    await tester.pumpWidget(
      trainingTestApp(
        home: ExerciseLibraryScreen(repository: harness.repository),
      ),
    );
    await settle(tester);

    expect(findKennung('Brust'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('exercise-row-chest-base-bench')),
      findsOneWidget,
    );
    await scrollIntoView(
      tester,
      find.byKey(const ValueKey('exercise-row-arms-base-bench')),
    );
    expect(findKennung('Arme'), findsOneWidget);
    expect(find.text(withoutMuscleRegionLabel), findsNothing);

    await tester.enterText(find.byType(CupertinoSearchTextField), 'kniebeu');
    await settle(tester);

    expect(findKennung('Treffer'), findsOneWidget);
    expect(findKennung('Beine'), findsNothing);
    expect(find.text('Kniebeuge'), findsOneWidget);
    expect(find.text('Bulgarische Kniebeuge'), findsOneWidget);

    await tester.enterText(
      find.byType(CupertinoSearchTextField),
      'barbell back squats',
    );
    await settle(tester);
    expect(find.text('Kniebeuge'), findsOneWidget);
    expect(find.text('Bulgarische Kniebeuge'), findsNothing);
  });

  testWidgets('Regionsfilter wählt eine Region über das Sheet', (tester) async {
    usePhoneSize(tester);
    final harness = await tester.runAsync(CatalogHarness.create);
    if (harness == null) throw StateError('Harness nicht erstellt.');
    addTearDown(() => tester.runAsync(harness.dispose));
    await tester.runAsync(() => seedOwnExercise(harness, name: 'Facepulls'));
    await tester.pumpWidget(
      trainingTestApp(
        home: ExerciseLibraryScreen(repository: harness.repository),
      ),
    );
    await settle(tester);

    await tester.tap(find.byKey(const ValueKey('exercise-library-region')));
    await settle(tester);
    await tester.tap(find.text(withoutMuscleRegionLabel).last);
    await settle(tester);

    expect(find.text('Facepulls'), findsOneWidget);
    expect(find.text('Bankdrücken'), findsNothing);
  });

  for (final scale in const [1.3, 2.0]) {
    testWidgets('Regionsgruppen laufen bei Textgröße $scale nicht über', (
      tester,
    ) async {
      usePhoneSize(tester);
      final harness = await tester.runAsync(CatalogHarness.create);
      if (harness == null) throw StateError('Harness nicht erstellt.');
      addTearDown(() => tester.runAsync(harness.dispose));
      await tester.runAsync(() => seedOwnExercise(harness, name: 'Facepulls'));
      await tester.pumpWidget(
        trainingTestApp(
          textScale: scale,
          home: ExerciseLibraryScreen(repository: harness.repository),
        ),
      );
      await settle(tester);

      for (final key in const [
        'exercise-library-region',
        'exercise-row-chest-base-bench',
        'exercise-row-arms-base-bench',
        'exercise-row-legs-base-bulgarian',
        'exercise-row-none-${'00000000-0000-4000-8000-000000000500'}',
      ]) {
        final row = find.byKey(ValueKey(key));
        await scrollIntoView(tester, row);
        expect(row, findsOneWidget);
      }
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('Archivierte eigene Übung erscheint erst mit Schalter', (
    tester,
  ) async {
    usePhoneSize(tester);
    final harness = await tester.runAsync(CatalogHarness.create);
    if (harness == null) throw StateError('Harness nicht erstellt.');
    addTearDown(() => tester.runAsync(harness.dispose));
    await tester.runAsync(() async {
      final exercise = await seedOwnExercise(harness, name: 'Alte Übung');
      await harness.repository.archiveCustomExercise(exercise.id);
    });
    await tester.pumpWidget(
      trainingTestApp(
        home: ExerciseLibraryScreen(repository: harness.repository),
      ),
    );
    await settle(tester);
    expect(find.text('Alte Übung'), findsNothing);

    await tester.tap(find.byKey(const ValueKey('exercise-library-archived')));
    await settle(tester);
    await scrollIntoView(tester, find.text('Alte Übung'));

    expect(find.text('Alte Übung'), findsOneWidget);
    expect(find.text('Eigene · Kraft · Archiviert'), findsOneWidget);
  });

  testWidgets('Pläne-Segment bietet Einstieg in den Katalog', (tester) async {
    usePhoneSize(tester);
    final harness = await tester.runAsync(CatalogHarness.create);
    if (harness == null) throw StateError('Harness nicht erstellt.');
    addTearDown(() => tester.runAsync(harness.dispose));
    final active = ActiveWorkoutController(harness.repository);
    addTearDown(active.dispose);
    await tester.pumpWidget(
      trainingTestApp(
        home: GainerScaffold(
          title: 'Training',
          children: [
            TrainingPlansSection(
              repository: harness.repository,
              activeWorkout: active,
            ),
          ],
        ),
      ),
    );
    await settle(tester);

    expect(findKennung('Katalog'), findsOneWidget);
    expect(find.text('Kategorien verwalten'), findsNothing);

    await tester.tap(find.text('Übungen verwalten'));
    await settle(tester);

    expect(find.text('Übungen'), findsWidgets);
    expect(find.text('Bankdrücken'), findsWidgets);
  });
}
