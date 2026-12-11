import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/domain/models/training/exercise_catalog_model.dart';
import 'package:gainer_mobile/domain/models/training/muscles.dart';
import 'package:gainer_mobile/domain/models/training/workout_model.dart';
import 'package:gainer_mobile/ui/core/components/components.dart';
import 'package:gainer_mobile/ui/features/training/body_map.dart';
import 'package:gainer_mobile/ui/features/training/exercise_editor_screen.dart';
import 'package:gainer_mobile/ui/features/training/exercise_library_screen.dart';
import 'package:gainer_mobile/ui/features/training/muscle_map_screen.dart';
import 'package:gainer_mobile/ui/features/training/training_statistics_section.dart';

import '../core/kennung_finder.dart';
import 'exercise_catalog_test_support.dart';
import 'muscle_map_test_support.dart';
import 'training_plans_test_support.dart';
import 'training_test_support.dart';

void main() {
  late TrainingHarness harness;
  late MuscleScenario scenario;

  setUp(() async {
    harness = await TrainingHarness.create(now: DateTime.utc(2026, 10, 20, 9));
    scenario = await seedMuscleScenario(harness);
  });

  tearDown(() => harness.dispose());

  Future<void> pumpScreen(WidgetTester tester, {String? planId}) async {
    usePhoneSize(tester);
    await tester.pumpWidget(
      trainingTestApp(
        home: MuscleMapScreen(
          repository: harness.repository,
          initialPlanId: planId,
        ),
      ),
    );
    await settle(tester);
  }

  String valueOf(WidgetTester tester, Muscle muscle) {
    final row = find.byKey(ValueKey('muscle-row-${muscle.name}'));
    final texts = tester.widgetList<Text>(
      find.descendant(of: row, matching: find.byType(Text)),
    );
    return texts.last.data!;
  }

  Future<void> showRow(WidgetTester tester, Muscle muscle) =>
      scrollIntoView(tester, find.byKey(ValueKey('muscle-row-${muscle.name}')));

  testWidgets('Statistik öffnet die Muskelübersicht', (tester) async {
    usePhoneSize(tester);
    await tester.pumpWidget(
      trainingTestApp(
        home: CupertinoPageScaffold(
          child: SingleChildScrollView(
            child: TrainingStatisticsSection(repository: harness.repository),
          ),
        ),
      ),
    );
    await settle(tester);

    await tester.ensureVisible(
      find.byKey(const ValueKey('statistics-muscles')),
    );
    await tester.tap(find.byKey(const ValueKey('statistics-muscles')));
    await settle(tester);

    expect(find.byType(MuscleMapScreen), findsOneWidget);
    expect(find.byType(BodyMap), findsOneWidget);
  });

  testWidgets('Übungen ohne Muskeln lassen sich direkt nachtragen', (
    tester,
  ) async {
    await pumpScreen(tester);
    final row = find.byKey(ValueKey('missing-muscles-${scenario.curlId}'));
    await scrollIntoView(tester, row);
    expect(findKennung('Ohne Muskeln'), findsOneWidget);

    await tester.tap(row);
    await settle(tester);
    expect(find.byType(ExerciseEditorScreen), findsOneWidget);
    await scrollIntoView(
      tester,
      find.byKey(const ValueKey('muscle-option-biceps')),
    );
    await tester.tap(find.byKey(const ValueKey('muscle-option-biceps')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('exercise-save')));
    await settle(tester);

    expect(find.byType(MuscleMapScreen), findsOneWidget);
    expect(findKennung('Ohne Muskeln'), findsNothing);
    await showRow(tester, Muscle.biceps);
    // Curls 3 Sätze als Hauptmuskel plus 1,5 aus Klimmzügen.
    expect(valueOf(tester, Muscle.biceps), '4,5 Sätze');
  });

  testWidgets(
    '„Alle Übungen ohne Muskeln“ zeigt auch Übungen außerhalb der Pläne',
    (tester) async {
      await tester.runAsync(() async {
        Future<CatalogExercise> create(String name) =>
            harness.repository.createCustomExercise(
              CatalogExercise(
                id: harness.repository.newId(),
                name: name,
                exerciseType: ExerciseKind.strength,
                isBase: false,
              ),
            );
        await create('Facepulls');
        final archived = await create('Alte Übung');
        await harness.repository.archiveCustomExercise(archived.id);
      });
      await pumpScreen(tester);
      final row = find.byKey(const ValueKey('muscle-map-all-without-muscles'));
      await scrollIntoView(tester, row);

      // Curls aus dem Pull-Plan und Facepulls ohne Plan; archivierte und
      // schreibgeschützte Basisübungen zählen nicht.
      expect(
        find.descendant(of: row, matching: find.text('2')),
        findsOneWidget,
      );

      await tester.tap(row);
      await settle(tester);

      expect(find.byType(ExerciseLibraryScreen), findsOneWidget);
      final toggle = tester.widget<GainerSwitch>(
        find.byKey(const ValueKey('exercise-library-without-muscles')),
      );
      expect(toggle.value, isTrue);
      expect(find.text('Facepulls'), findsOneWidget);
      expect(find.text('Curls'), findsOneWidget);
      expect(find.text('Bankdrücken'), findsNothing);
      expect(find.text('Alte Übung'), findsNothing);
    },
  );

  testWidgets('ohne offene Übungen zeigt die Zeile „Keine“ und öffnet nichts', (
    tester,
  ) async {
    await tester.runAsync(() async {
      final curl = (await harness.repository.readExercises()).firstWhere(
        (exercise) => exercise.id == scenario.curlId,
      );
      await harness.repository.updateCustomExercise(
        curl.copyWith(primaryMuscles: const [Muscle.biceps]),
      );
    });
    await pumpScreen(tester);
    final row = find.byKey(const ValueKey('muscle-map-all-without-muscles'));
    await scrollIntoView(tester, row);

    expect(
      find.descendant(of: row, matching: find.text('Keine')),
      findsOneWidget,
    );
    await tester.tap(row);
    await settle(tester);
    expect(find.byType(ExerciseLibraryScreen), findsNothing);
  });

  testWidgets('Plan aus dem Aufruf, alle Pläne und Trainiert im Zeitraum', (
    tester,
  ) async {
    await pumpScreen(tester, planId: scenario.pull.planId);

    // Vorgewählt ist der Plan aus dem Aufruf; er zeigt nur seine Sätze.
    expect(find.text('Alle Pläne'), findsNothing);
    await showRow(tester, Muscle.chest);
    expect(valueOf(tester, Muscle.lats), '3 Sätze');
    expect(valueOf(tester, Muscle.chest), 'Nicht trainiert');

    // Alle Pläne summieren; Hilfsmuskeln zählen halb.
    final plan = find.byKey(const ValueKey('muscle-map-plan'));
    await scrollIntoView(tester, plan);
    await tester.tap(plan);
    await settle(tester);
    await tester.tap(find.text('Alle Pläne').last);
    await settle(tester);
    await showRow(tester, Muscle.chest);
    expect(valueOf(tester, Muscle.chest), '4 Sätze');
    expect(valueOf(tester, Muscle.biceps), '1,5 Sätze');

    await scrollIntoView(tester, find.text('Trainiert'));
    await tester.tap(find.text('Trainiert'));
    await settle(tester);
    await showRow(tester, Muscle.quads);
    // Zwei Trainings in 7 Tagen mit je 3 Arbeitssätzen, Aufwärmen zählt nicht.
    expect(valueOf(tester, Muscle.quads), '6 Sätze');

    await scrollIntoView(tester, find.text('Ø 28 Tage'));
    await tester.tap(find.text('Ø 28 Tage'));
    await settle(tester);
    await showRow(tester, Muscle.quads);
    // Dazu ein Training vor 20 Tagen: 9 Sätze / 4 Wochen.
    expect(valueOf(tester, Muscle.quads), '2,3 Sätze');
  });

  testWidgets('Tipp auf die Karte öffnet den Muskel', (tester) async {
    await pumpScreen(tester);
    final map = find.byType(BodyMap);
    final box = tester.getRect(map);
    // Linke Brust der Vorderansicht bei (86, 102) im 408 × 430-Raster.
    await tester.tapAt(
      box.topLeft + Offset(86 * box.width / 408, 102 * box.height / 430),
    );
    await settle(tester);

    expect(find.text('Brust'), findsWidgets);
    expect(find.text('Bankdrücken'), findsOneWidget);
  });

  testWidgets('Textgröße 2 läuft nicht über', (tester) async {
    usePhoneSize(tester);
    await tester.pumpWidget(
      trainingTestApp(
        textScale: 2,
        home: MuscleMapScreen(repository: harness.repository),
      ),
    );
    await settle(tester);
    await showRow(tester, Muscle.calves);

    expect(tester.takeException(), isNull);
  });

  testWidgets('neue Übung bekommt einen Muskel-Vorschlag aus dem Namen', (
    tester,
  ) async {
    usePhoneSize(tester);
    await tester.pumpWidget(
      catalogHost(
        buildRoute: (_) => ExerciseEditorScreen(repository: harness.repository),
      ),
    );
    await tester.tap(find.byKey(const ValueKey('open-under-test')));
    await settle(tester);

    await tester.enterText(
      find.byKey(const ValueKey('exercise-name')),
      'Bankdrücken Schrägbank',
    );
    await tester.pump();
    final apply = find.byKey(
      const ValueKey('exercise-muscle-suggestion-apply'),
    );
    await scrollIntoView(tester, apply);
    expect(find.text('Vorschlag: wie „Bankdrücken“'), findsOneWidget);

    await tester.tap(apply);
    await tester.pump();

    expect(apply, findsNothing);
    final primary = tester.widgetList<Text>(
      find.descendant(
        of: find.byKey(const ValueKey('exercise-primary-muscles')),
        matching: find.byType(Text),
      ),
    );
    expect(primary.last.data, 'Brust');
  });
}
