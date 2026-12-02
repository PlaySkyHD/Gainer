import 'package:gainer_mobile/data/models/api/api_models.dart';
import 'package:gainer_mobile/data/repositories/body/body_repository.dart';
import 'package:gainer_mobile/data/repositories/nutrition/nutrition_repository.dart';
import 'package:gainer_mobile/data/repositories/profile/personal_data.dart';
import 'package:gainer_mobile/data/repositories/sync/local_sync_store.dart';
import 'package:gainer_mobile/data/repositories/training/api_exercise_catalog_provider.dart';
import 'package:gainer_mobile/data/repositories/training/training_log_repository.dart';
import 'package:gainer_mobile/domain/models/body/body_tracking.dart';
import 'package:gainer_mobile/domain/models/nutrition/nutrition.dart';
import 'package:gainer_mobile/domain/models/training/exercise_catalog_model.dart';
import 'package:gainer_mobile/domain/models/training/muscles.dart';
import 'package:gainer_mobile/domain/models/training/training_plan_model.dart';
import 'package:gainer_mobile/domain/models/training/workout_model.dart';

/// Zusätzliche Basisübungen, damit Pläne und Statistik nach echter Nutzung
/// aussehen. Nur synthetische Werte.
const richScreenshotExercises = [
  CatalogExercise(
    id: _squat,
    name: 'Kniebeuge',
    exerciseType: ExerciseKind.strength,
    equipment: 'Langhantel',
    primaryMuscles: [Muscle.quads, Muscle.glutes],
    secondaryMuscles: [Muscle.hamstrings, Muscle.lowerBack],
    isBase: true,
  ),
  CatalogExercise(
    id: _row,
    name: 'Rudern',
    exerciseType: ExerciseKind.strength,
    equipment: 'Langhantel',
    primaryMuscles: [Muscle.lats, Muscle.traps],
    secondaryMuscles: [Muscle.biceps, Muscle.rearDelts],
    isBase: true,
  ),
  CatalogExercise(
    id: _bench,
    name: 'Bankdrücken',
    exerciseType: ExerciseKind.strength,
    equipment: 'Langhantel',
    primaryMuscles: [Muscle.chest],
    secondaryMuscles: [Muscle.frontDelts, Muscle.triceps],
    isBase: true,
  ),
  CatalogExercise(
    id: _dumbbellBench,
    name: 'Kurzhantel-Bankdrücken',
    exerciseType: ExerciseKind.strength,
    equipment: 'Kurzhantel',
    primaryMuscles: [Muscle.chest],
    secondaryMuscles: [Muscle.frontDelts, Muscle.triceps],
    isBase: true,
  ),
  CatalogExercise(
    id: _deadlift,
    name: 'Kreuzheben',
    exerciseType: ExerciseKind.strength,
    equipment: 'Langhantel',
    primaryMuscles: [Muscle.hamstrings, Muscle.glutes, Muscle.lowerBack],
    secondaryMuscles: [Muscle.traps, Muscle.forearms],
    isBase: true,
  ),
  CatalogExercise(
    id: _press,
    name: 'Schulterdrücken',
    exerciseType: ExerciseKind.strength,
    equipment: 'Kurzhantel',
    primaryMuscles: [Muscle.frontDelts, Muscle.sideDelts],
    secondaryMuscles: [Muscle.triceps],
    isBase: true,
  ),
  CatalogExercise(
    id: _pullUp,
    name: 'Klimmzüge',
    exerciseType: ExerciseKind.strength,
    equipment: 'Klimmzugstange',
    primaryMuscles: [Muscle.lats],
    secondaryMuscles: [Muscle.biceps, Muscle.traps],
    isBase: true,
  ),
];

const _squat = '00000000-0000-4000-8000-000000000004';
const _row = '00000000-0000-4000-8000-000000000005';
const _bench = '00000000-0000-4000-8000-000000000101';
const _deadlift = '00000000-0000-4000-8000-000000000102';
const _press = '00000000-0000-4000-8000-000000000103';
const _pullUp = '00000000-0000-4000-8000-000000000104';
const _dumbbellBench = '00000000-0000-4000-8000-000000000105';

/// Füllt das Fixture-Konto mit vier Wochen Verlauf: Gewicht, Mahlzeiten von
/// heute, Ziele, ein gespeichertes Gericht, ein zweiter Plan und beendete
/// Trainings. Alle Werte sind erfunden.
Future<void> seedRichScreenshotData({
  required LocalSyncStore store,
  required BodyRepository body,
  required NutritionRepository nutrition,
  required PersonalData personalData,
  required ExerciseCatalogProvider catalog,
  required String planId,
}) async {
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);

  // Gewicht: von 84,6 kg langsam auf den heutigen Wert 82,4 kg. Kalorien
  // stehen heute im Ernährungstagebuch, nicht mehr im Check-in.
  for (var daysAgo = 27; daysAgo >= 0; daysAgo--) {
    final day = today.subtract(Duration(days: daysAgo));
    await body.saveCheckIn(
      DailyCheckInInput(
        localDate: _date(day),
        weightKg: _weightDaysAgo(daysAgo),
        steps: daysAgo == 0 ? 8460 : 6200 + daysAgo * 173 % 5000,
        sleepMinutes: daysAgo == 0 ? 438 : 400 + daysAgo * 13 % 80,
      ),
    );
  }

  final todayKey = _date(today);
  const meals = [
    (
      'food-entry-2',
      NutritionMeal.lunch,
      'Hähnchenbrust mit Reis',
      380.0,
      NutritionTotals(
        kilocalories: 148,
        proteinGrams: 14,
        carbohydrateGrams: 18,
        fatGrams: 2.2,
      ),
    ),
    (
      'food-entry-3',
      NutritionMeal.lunch,
      'Brokkoli',
      150.0,
      NutritionTotals(
        kilocalories: 35,
        proteinGrams: 2.8,
        carbohydrateGrams: 4,
        fatGrams: 0.4,
      ),
    ),
    (
      'food-entry-4',
      NutritionMeal.snacks,
      'Skyr natur',
      250.0,
      NutritionTotals(
        kilocalories: 63,
        proteinGrams: 11,
        carbohydrateGrams: 4,
        fatGrams: 0.2,
      ),
    ),
    (
      'food-entry-5',
      NutritionMeal.snacks,
      'Banane',
      120.0,
      NutritionTotals(
        kilocalories: 93,
        proteinGrams: 1.1,
        carbohydrateGrams: 20,
        fatGrams: 0.2,
      ),
    ),
  ];
  var position = 2;
  for (final meal in meals) {
    await nutrition.saveEntry(
      todayKey,
      NutritionEntry(
        entryId: meal.$1,
        meal: meal.$2,
        position: position++,
        productName: meal.$3,
        brand: null,
        amountGrams: meal.$4,
        per100Grams: meal.$5,
        source: _bls,
      ),
    );
  }

  // Gestern, damit „Zuletzt verwendet“ Treffer hat.
  final yesterday = _date(today.subtract(const Duration(days: 1)));
  const earlier = [
    (
      'food-entry-y1',
      NutritionMeal.breakfast,
      'Vollkornbrot',
      80.0,
      50.0,
      NutritionTotals(
        kilocalories: 216,
        proteinGrams: 7.4,
        carbohydrateGrams: 37,
        fatGrams: 1.6,
      ),
    ),
    (
      'food-entry-y2',
      NutritionMeal.breakfast,
      'Hühnerei',
      120.0,
      60.0,
      NutritionTotals(
        kilocalories: 137,
        proteinGrams: 11.9,
        carbohydrateGrams: 1.5,
        fatGrams: 9.3,
      ),
    ),
    (
      'food-entry-y3',
      NutritionMeal.snacks,
      'Apfel',
      150.0,
      150.0,
      NutritionTotals(
        kilocalories: 54,
        proteinGrams: 0.3,
        carbohydrateGrams: 11.4,
        fatGrams: 0.4,
      ),
    ),
    (
      'food-entry-y4',
      NutritionMeal.dinner,
      'Lachsfilet',
      180.0,
      null,
      NutritionTotals(
        kilocalories: 202,
        proteinGrams: 20,
        carbohydrateGrams: 0,
        fatGrams: 13.6,
      ),
    ),
  ];
  for (final (index, food) in earlier.indexed) {
    await nutrition.saveEntry(
      yesterday,
      NutritionEntry(
        entryId: food.$1,
        meal: food.$2,
        position: index + 1,
        productName: food.$3,
        brand: null,
        amountGrams: food.$4,
        pieceGrams: food.$5,
        per100Grams: food.$6,
        source: _bls,
      ),
    );
  }

  await nutrition.saveTargets(
    training: const NutritionDayTarget(
      inputMode: NutritionTargetInputMode.grams,
      kilocalories: 2400,
      proteinGrams: 165,
      carbohydrateGrams: 260,
      fatGrams: 75,
    ),
    restDay: const NutritionDayTarget(
      inputMode: NutritionTargetInputMode.grams,
      kilocalories: 2150,
      proteinGrams: 165,
      carbohydrateGrams: 200,
      fatGrams: 75,
    ),
    saltGrams: 6,
    fiberGrams: 30,
  );

  await nutrition.saveReusableMeal(
    ReusableMeal(
      name: 'Overnight Oats',
      description: 'Haferflocken, Skyr und Beeren',
      standardPortion: 1,
      components: [
        ReusableMealComponent(
          componentId: 'oats-1',
          position: 0,
          name: 'Haferflocken',
          brand: null,
          amountGrams: 60,
          per100Grams: const NutritionTotals(
            kilocalories: 372,
            proteinGrams: 13.5,
            carbohydrateGrams: 58.7,
            fatGrams: 7,
          ),
          source: null,
        ),
        ReusableMealComponent(
          componentId: 'oats-2',
          position: 1,
          name: 'Skyr natur',
          brand: null,
          amountGrams: 200,
          per100Grams: const NutritionTotals(
            kilocalories: 63,
            proteinGrams: 11,
            carbohydrateGrams: 4,
            fatGrams: 0.2,
          ),
          source: null,
        ),
      ],
    ),
  );

  // Trainings mit verschobener Uhr, damit sie in der Vergangenheit liegen.
  var clock = today.subtract(const Duration(days: 9, hours: -18));
  final history = TrainingLogRepository(
    store: store,
    catalog: catalog,
    personalData: personalData,
    clock: () => clock,
  );
  final existing = await history.readPlan(planId);
  if (existing != null) {
    await history.updatePlan(
      existing.copyWith(
        entries: const [
          PlanEntry(entryId: 'plan-entry-1', exerciseId: _squat),
          PlanEntry(entryId: 'plan-entry-2', exerciseId: _bench),
          PlanEntry(entryId: 'plan-entry-3', exerciseId: _row),
        ],
      ),
    );
  }
  await history.createPlan(
    TrainingPlanModel(
      planId: '00000000-0000-4000-8000-000000000007',
      name: 'Ganzkörper B',
      previousValueSource: PreviousValueSource.exercise,
      entries: const [
        PlanEntry(entryId: 'plan-b-1', exerciseId: _deadlift),
        PlanEntry(entryId: 'plan-b-4', exerciseId: _dumbbellBench),
        PlanEntry(entryId: 'plan-b-2', exerciseId: _press),
        PlanEntry(entryId: 'plan-b-3', exerciseId: _pullUp),
      ],
    ),
  );

  // Ganzkörper B vor vier Tagen, damit beim Ersetzen von Bankdrücken eine
  // eigene Alternative (Kurzhantel) erscheint.
  clock = today
      .subtract(const Duration(days: 4))
      .add(const Duration(hours: 18));
  final planB = await history.startFromPlan(
    '00000000-0000-4000-8000-000000000007',
  );
  await history.saveWorkout(
    planB.copyWith(
      exercises: [
        for (final block in planB.exercises)
          block.copyWith(
            sets: [
              for (final set in block.sets)
                set.copyWith(
                  weightKg: () => _weightFor(block.sourceExerciseId),
                  repetitions: () => 8,
                ),
            ],
          ),
      ],
    ),
  );
  clock = clock.add(const Duration(minutes: 48));
  await history.finishWorkout(planB.workoutId);

  for (final (daysAgo, base) in const [(9, 0.0), (6, 2.5), (2, 5.0)]) {
    clock = today
        .subtract(Duration(days: daysAgo))
        .add(const Duration(hours: 18));
    final started = await history.startFromPlan(planId);
    final filled = started.copyWith(
      exercises: [
        for (final block in started.exercises)
          block.copyWith(
            sets: [
              for (final (index, set) in block.sets.indexed)
                set.copyWith(
                  weightKg: () => _weightFor(block.sourceExerciseId) + base,
                  repetitions: () => 8 - index % 2,
                ),
            ],
          ),
      ],
    );
    await history.saveWorkout(filled);
    clock = clock.add(const Duration(minutes: 52));
    await history.finishWorkout(started.workoutId);
  }
}

const _bls = NutritionSource(provider: 'BLS 4.0', basisGrams: 100);

double _weightDaysAgo(int daysAgo) {
  final wobble = daysAgo % 3 == 0 ? 0.3 : (daysAgo % 4 == 0 ? -0.2 : 0.0);
  return double.parse(
    (82.4 + daysAgo * 0.08 + (daysAgo == 0 ? 0 : wobble)).toStringAsFixed(1),
  );
}

/// Gewichtsverlauf des Dashboards passend zu den Check-ins: alle drei Tage
/// ein Punkt bis heute.
List<ApiWeightPoint> richScreenshotWeightSeries(DateTime today) => [
  for (var daysAgo = 27; daysAgo >= 0; daysAgo -= 3)
    ApiWeightPoint(
      date: _date(today.subtract(Duration(days: daysAgo))),
      weightKg: _weightDaysAgo(daysAgo),
    ),
];

double _weightFor(String exerciseId) => switch (exerciseId) {
  _squat => 90,
  _bench => 70,
  _row => 60,
  _ => 50,
};

String _date(DateTime value) =>
    '${value.year.toString().padLeft(4, '0')}-${value.month.toString().padLeft(2, '0')}-${value.day.toString().padLeft(2, '0')}';
