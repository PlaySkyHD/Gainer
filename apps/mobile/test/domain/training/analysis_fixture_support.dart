import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/domain/models/body/body_tracking.dart';
import 'package:gainer_mobile/domain/models/health/daily_recovery.dart';
import 'package:gainer_mobile/domain/models/training/exercise_alternatives.dart';
import 'package:gainer_mobile/domain/models/training/exercise_catalog_model.dart';
import 'package:gainer_mobile/domain/models/training/muscles.dart';
import 'package:gainer_mobile/domain/models/training/training_analysis.dart';
import 'package:gainer_mobile/domain/models/training/training_plan_model.dart';
import 'package:gainer_mobile/domain/models/training/training_schedule.dart';
import 'package:gainer_mobile/domain/models/training/training_trends.dart';
import 'package:gainer_mobile/domain/models/training/workout_model.dart';

import '../../support/contract_fixture.dart';

/// Gemeinsames Lesen und Schreiben der Fixtures `training-analysis.json`,
/// `exercise-context.json` und `exercise-alternatives.json`.

/// Katalog eines Falls; ohne `name` gilt die ID, ohne `isBase` true.
List<CatalogExercise> fixtureCatalog(Map<String, Object?> testCase) => [
  for (final item in fixtureList(testCase['exercises']))
    fixtureExercise(item! as Map<String, Object?>),
];

CatalogExercise fixtureExercise(Map<String, Object?> json) => CatalogExercise(
  id: json['id']! as String,
  name: (json['name'] ?? json['id'])! as String,
  exerciseType: ExerciseKind.fromWireValue(json['exerciseType']! as String),
  equipment: json['equipment'] as String?,
  bodyweightFactor: (json['bodyweightFactor'] as num?)?.toDouble(),
  weightFactor: (json['weightFactor'] as num?)?.toDouble(),
  primaryMuscles: Muscle.listFromJson(json['primaryMuscles']),
  secondaryMuscles: Muscle.listFromJson(json['secondaryMuscles']),
  isBase: json['isBase'] as bool? ?? true,
  isArchived: json['isArchived'] as bool? ?? false,
);

/// Erholungswerte eines Falls; ohne `recoveryDays` keine.
List<DailyRecoveryDay> fixtureRecoveryDays(Map<String, Object?> testCase) => [
  for (final item in fixtureList(testCase['recoveryDays'] ?? const []))
    DailyRecoveryDay.fromJson(item! as Map<String, dynamic>),
];

/// Pläne eines Falls; ohne `plans` keine.
List<TrainingPlanModel> fixturePlans(Map<String, Object?> testCase) => [
  for (final item in fixtureList(testCase['plans'] ?? const []))
    TrainingPlanModel.fromJson({
      ...item! as Map<String, Object?>,
      'previousValueSource': 'exercise',
    }),
];

TrainingAnalysis computeFixtureAnalysis(Map<String, Object?> testCase) {
  return TrainingAnalysis.compute(
    [
      for (final item in fixtureList(testCase['workouts']))
        Workout.fromJson({
          ...item! as Map<String, Object?>,
          'previousValueSource': 'exercise',
        }),
    ],
    checkIns: [
      for (final item in fixtureList(testCase['checkIns']))
        fixtureCheckIn(item! as Map<String, Object?>),
    ],
    catalog: fixtureCatalog(testCase),
    period: TrendPeriod.values.byName(testCase['period']! as String),
    today: LocalDay.parse(testCase['today']! as String),
    dayOf: berlinDayOf,
    options: TrainingAnalysisOptions(
      bodyGoals: [
        for (final item in fixtureList(testCase['bodyGoals'] ?? const []))
          _bodyGoal(item! as Map<String, Object?>),
      ],
      recoveryDays: fixtureRecoveryDays(testCase),
      plans: fixturePlans(testCase),
      planIds: [?testCase['planId'] as String?],
    ),
  );
}

Map<String, Object?> analysisJson(TrainingAnalysis analysis) => {
  'algorithmVersion': analysis.algorithmVersion,
  'bodyGoal': analysis.bodyGoal?.name,
  'start': analysis.start.toIso(),
  'exercises': [for (final item in analysis.exercises) exerciseJson(item)],
  'overall': {
    'weeks': [
      for (final week in analysis.overall.weeks)
        {
          'start': week.start.toIso(),
          'complete': week.complete,
          'volumeKg': week.volumeKg,
          'workingSets': week.workingSets,
        },
    ],
    'weeklyVolumeChangePercent': analysis.overall.weeklyVolumeChangePercent,
    'exercisesWithFatigue': analysis.overall.exercisesWithFatigue,
    'eligibleExercises': analysis.overall.eligibleExercises,
    'fatigued': analysis.overall.fatigued,
  },
};

Map<String, Object?> exerciseJson(ExerciseAnalysis item) => {
  'exerciseId': item.exerciseId,
  'name': item.name,
  'exerciseType': item.exerciseType.wireValue,
  'status': item.status.name,
  'sessions': [for (final session in item.sessions) sessionJson(session)],
  'bestEstimatedOneRepMaxKg': item.bestEstimatedOneRepMaxKg,
  'sessionsSinceBest': item.sessionsSinceBest,
  'estimatedOneRepMaxFirstKg': item.estimatedOneRepMaxFirstKg,
  'estimatedOneRepMaxLastKg': item.estimatedOneRepMaxLastKg,
  'estimatedOneRepMaxChangePercent': item.estimatedOneRepMaxChangePercent,
  'topWeightChangePercent': item.topWeightChangePercent,
  'topRepetitionsChange': item.topRepetitionsChange,
  'volumeChangePercent': item.volumeChangePercent,
  'volumePerWeekKg': item.volumePerWeekKg,
  'workingSetsPerWeek': item.workingSetsPerWeek,
  'fatigueSignals': [
    for (final signal in item.fatigueSignals)
      {
        'kind': signal.kind.name,
        'sessions': signal.sessions,
        'fromRepetitions': signal.fromRepetitions,
        'toRepetitions': signal.toRepetitions,
        'weightKg': signal.weightKg,
        'zeroRirSets': signal.zeroRirSets,
        'ratedSets': signal.ratedSets,
        'volumeChangePercent': signal.volumeChangePercent,
        'estimatedOneRepMaxChangePercent':
            signal.estimatedOneRepMaxChangePercent,
      },
  ],
  'recommendation': {
    'kind': item.recommendation.kind.name,
    'suggestedWeightKg': item.recommendation.suggestedWeightKg,
    'suggestedRepetitions': item.recommendation.suggestedRepetitions,
    'repetitionRangeLow': item.recommendation.repetitionRangeLow,
    'repetitionRangeHigh': item.recommendation.repetitionRangeHigh,
    'weightStepKg': item.recommendation.weightStepKg,
    'weightChangePercent': item.recommendation.weightChangePercent,
    'sleepMinutes': item.recommendation.sleepMinutes,
    'recovery': switch (item.recommendation.recovery) {
      final brake? => {
        'restingHeartRateBpm': brake.restingHeartRateBpm,
        'averageRestingHeartRateBpm': brake.averageRestingHeartRateBpm,
        'hrvSdnnMs': brake.hrvSdnnMs,
        'averageHrvSdnnMs': brake.averageHrvSdnnMs,
      },
      null => null,
    },
    'bodyGoal': item.recommendation.bodyGoal?.name,
    'holdReason': item.recommendation.holdReason?.name,
    'text': item.recommendation.text(),
    'alternatives': [
      for (final alternative in item.recommendation.alternatives)
        alternativeJson(alternative),
    ],
  },
  'targetPlanId': item.targetPlanId,
  'planTargetWithoutSession': item.planTargetWithoutSession,
  'causes': [
    for (final cause in item.causes)
      {
        'kind': cause.kind.name,
        'muscle': cause.muscle?.wireValue,
        'role': cause.role?.name,
        'firstHalfSetsPerWeek': cause.firstHalfSetsPerWeek,
        'secondHalfSetsPerWeek': cause.secondHalfSetsPerWeek,
        'changePercent': cause.changePercent,
        'otherExerciseId': cause.otherExerciseId,
        'otherExerciseName': cause.otherExerciseName,
        'exercisesWithFatigue': cause.exercisesWithFatigue,
        'eligibleExercises': cause.eligibleExercises,
      },
  ],
};

Map<String, Object?> sessionJson(AnalysisSession session) => {
  'workoutId': session.workoutId,
  'day': session.day.toIso(),
  'workingSets': session.workingSets,
  'volumeKg': session.volumeKg,
  'estimatedOneRepMaxKg': session.estimatedOneRepMaxKg,
  'topWeightKg': session.topWeightKg,
  'topSetMinRepetitions': session.topSetMinRepetitions,
  'topSetMaxRepetitions': session.topSetMaxRepetitions,
  'bodyweightMissing': session.bodyweightMissing,
};

Map<String, Object?> alternativeJson(ExerciseAlternative item) => {
  'exerciseId': item.exerciseId,
  'score': item.score,
  'sameEquipment': item.sameEquipment,
  'isCustom': item.isCustom,
  'sharedPrimaryMuscles': [
    for (final muscle in item.sharedPrimaryMuscles) muscle.wireValue,
  ],
  'sharedOtherMuscles': [
    for (final muscle in item.sharedOtherMuscles) muscle.wireValue,
  ],
  'otherPrimaryMuscles': [
    for (final muscle in item.otherPrimaryMuscles) muscle.wireValue,
  ],
};

/// Jede erwartete Eigenschaft muss passen, und keine berechnete darf fehlen.
void expectFixtureMatches(String path, Object? expected, Object? actual) {
  switch (expected) {
    case final Map<String, Object?> map:
      final actualMap = actual! as Map<String, Object?>;
      expect(actualMap.keys.toSet(), map.keys.toSet(), reason: path);
      for (final entry in map.entries) {
        expectFixtureMatches(
          '$path.${entry.key}',
          entry.value,
          actualMap[entry.key],
        );
      }
    case final List<Object?> list:
      final actualList = actual! as List<Object?>;
      expect(actualList, hasLength(list.length), reason: path);
      for (var i = 0; i < list.length; i++) {
        expectFixtureMatches('$path[$i]', list[i], actualList[i]);
      }
    case final num number:
      expectFixtureNumber(actual as num?, number, path);
    default:
      expect(actual, expected, reason: path);
  }
}

/// Check-in eines Falls; ohne `weightKg` spielt das Gewicht keine Rolle.
DailyCheckIn fixtureCheckIn(Map<String, Object?> json) => DailyCheckIn(
  localDate: json['localDate']! as String,
  weightKg: (json['weightKg'] as num? ?? 80).toDouble(),
  caloriesKcal: null,
  proteinGrams: null,
  carbohydrateGrams: null,
  fatGrams: null,
  steps: null,
  sleepMinutes: (json['sleepMinutes'] as num?)?.toInt(),
  createdAtUtc: '2026-01-01T00:00:00Z',
  updatedAtUtc: '2026-01-01T00:00:00Z',
);

/// Körperziel eines Falls; Gewichte und Anlagezeit spielen für die Analyse
/// keine Rolle.
BodyGoal _bodyGoal(Map<String, Object?> json) => BodyGoal(
  kind: BodyGoalKind.values.byName(json['kind']! as String),
  startWeightKg: 0,
  targetWeightKg: 0,
  startDate: json['startDate']! as String,
  targetDate: null,
  createdAtUtc: '2026-01-01T00:00:00Z',
  endedAtUtc: json['endedAtUtc'] as String?,
);
