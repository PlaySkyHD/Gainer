import 'package:gainer_mobile/domain/models/body/body_tracking.dart';
import 'package:gainer_mobile/domain/models/cardio/cardio_session.dart';
import 'package:gainer_mobile/domain/models/insights/year_review.dart';
import 'package:gainer_mobile/domain/models/training/exercise_catalog_model.dart';
import 'package:gainer_mobile/domain/models/training/muscles.dart';
import 'package:gainer_mobile/domain/models/training/training_schedule.dart';
import 'package:gainer_mobile/domain/models/training/workout_model.dart';

/// Erfundene Trainingsdaten für Tests des Jahresrückblicks.
var _ids = 0;
String _nextId(String prefix) =>
    '$prefix-${(_ids++).toString().padLeft(6, '0')}';

LoggedSet reps(
  num repetitions, {
  double? kg,
  SetType type = SetType.normal,
  String? id,
}) => LoggedSet(
  setId: id ?? _nextId('set'),
  setType: type,
  weightKg: kg,
  repetitions: repetitions.toInt(),
);

WorkoutBlock block(
  String exercise,
  List<LoggedSet> sets, {
  ExerciseKind kind = ExerciseKind.strength,
}) => WorkoutBlock(
  workoutExerciseId: _nextId('block'),
  sourceExerciseId: exercise,
  exerciseNameSnapshot: exercise,
  exerciseTypeSnapshot: kind,
  sets: sets,
);

/// Beendetes Training ab [start] (lokale Zeit).
Workout workout(
  DateTime start, {
  int minutes = 60,
  List<WorkoutBlock> blocks = const [],
  String? planId,
  String title = 'Training',
  String? id,
}) => Workout(
  workoutId: id ?? _nextId('workout'),
  title: title,
  startedAtUtc: start.toUtc(),
  endedAtUtc: start.add(Duration(minutes: minutes)).toUtc(),
  previousValueSource: PreviousValueSource.exercise,
  sourcePlanId: planId,
  exercises: blocks,
);

CardioSession cardio(
  DateTime start, {
  int minutes = 40,
  List<CardioPause> pauses = const [],
  String? completedPlanId,
}) => CardioSession(
  sessionId: _nextId('cardio'),
  startedAtUtc: start.toUtc(),
  endedAtUtc: start.add(Duration(minutes: minutes)).toUtc(),
  heartRateBpm: const [],
  rrIntervalsMs: const [],
  pauses: pauses,
  origin: CardioSessionOrigin(completedPlanId: completedPlanId),
  createdAtUtc: start.toUtc(),
  updatedAtUtc: start.toUtc(),
);

DailyCheckIn checkIn(LocalDay day, double weightKg) => DailyCheckIn(
  localDate: day.toIso(),
  weightKg: weightKg,
  caloriesKcal: null,
  proteinGrams: null,
  carbohydrateGrams: null,
  fatGrams: null,
  steps: null,
  sleepMinutes: null,
  createdAtUtc: day.toDateTime().toUtc().toIso8601String(),
  updatedAtUtc: day.toDateTime().toUtc().toIso8601String(),
);

CatalogExercise exercise(
  String id, {
  List<Muscle> primary = const [],
  List<Muscle> secondary = const [],
}) => CatalogExercise(
  id: id,
  name: id,
  exerciseType: ExerciseKind.strength,
  primaryMuscles: primary,
  secondaryMuscles: secondary,
  isBase: true,
);

/// Reihenfolge aus [plans].
TrainingSchedule sequence(List<String> plans) => TrainingSchedule(
  scheduleId: 'schedule',
  mode: TrainingScheduleMode.sequence,
  validFrom: LocalDay(2026, 1, 1),
  slots: [for (final plan in plans) TrainingScheduleSlot(planId: plan)],
);

/// Mittags am [day]. Tag des Jahres 2026, 0 = 1. Januar.
DateTime noon(int day) => DateTime(2026, 1, 1 + day, 12);

/// [count] leere Trainings an aufeinanderfolgenden Tagen ab [from].
List<Workout> emptyWorkouts(int count, {int from = 0, int minutes = 10}) => [
  for (var i = 0; i < count; i++) workout(noon(from + i), minutes: minutes),
];

YearReview review({
  List<Workout> workouts = const [],
  List<CardioSession> cardioSessions = const [],
  List<DailyCheckIn> checkIns = const [],
  List<CatalogExercise> catalog = const [],
  TrainingSchedule? schedule,
  bool includeWarmups = false,
}) => computeYearReview(
  YearReviewInput(
    year: 2026,
    workouts: workouts,
    cardioSessions: cardioSessions,
    checkIns: checkIns,
    catalog: catalog,
    schedule: schedule,
    includeWarmups: includeWarmups,
  ),
);

extension YearReviewCards on YearReview {
  /// Karte der Art [T]; null, wenn sie entfällt.
  T? card<T extends YearReviewCard>() => cards.whereType<T>().firstOrNull;
}
