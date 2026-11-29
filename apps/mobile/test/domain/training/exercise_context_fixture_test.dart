import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/domain/models/training/exercise_alternatives.dart';
import 'package:gainer_mobile/domain/models/training/exercise_context.dart';
import 'package:gainer_mobile/domain/models/training/training_plan_model.dart';

import '../../support/contract_fixture.dart';
import 'analysis_fixture_support.dart';

/// Kontext und Alternativen einer Übung rechnen wie der Server
/// (`get_exercise_context`, `get_exercise_alternatives`).
void main() {
  group('exercise-context.json', () {
    for (final testCase in loadFixtureCases('exercise-context.json')) {
      test('Fall ${testCase['name']}', () {
        expectFixtureMatches(
          'expected',
          testCase['expected'],
          contextJson(computeFixtureContext(testCase)),
        );
      });
    }
  });

  group('exercise-alternatives.json', () {
    for (final testCase in loadFixtureCases('exercise-alternatives.json')) {
      test('Fall ${testCase['name']}', () {
        expectFixtureMatches(
          'expected',
          testCase['expected'],
          alternativesJson(testCase),
        );
      });
    }
  });
}

ExerciseContext computeFixtureContext(Map<String, Object?> testCase) {
  final catalog = ExerciseCatalogIndex.of(fixtureCatalog(testCase));
  final exerciseId = testCase['exerciseId']! as String;
  return ExerciseContext.compute(
    computeFixtureAnalysis(testCase),
    catalog.find(exerciseId)!,
    catalog: catalog,
    plans: [
      for (final item in fixtureList(testCase['plans']))
        TrainingPlanModel.fromJson({
          ...item! as Map<String, Object?>,
          'previousValueSource': 'exercise',
        }),
    ],
    sessions: testCase['sessions']! as int,
  );
}

Map<String, Object?> contextJson(ExerciseContext context) => {
  'start': context.start.toIso(),
  'primaryMuscles': [
    for (final muscle in context.muscles.primary) muscle.wireValue,
  ],
  'secondaryMuscles': [
    for (final muscle in context.muscles.secondary) muscle.wireValue,
  ],
  'plans': [
    for (final plan in context.plans)
      {
        'planId': plan.planId,
        'planName': plan.planName,
        'position': plan.position,
        'entryCount': plan.entryCount,
        'warmupSets': plan.warmupSets,
        'workingSets': plan.workingSets,
        'notes': plan.notes,
      },
  ],
  'recentSessions': [
    for (final session in context.recentSessions) sessionJson(session),
  ],
  'analysis': switch (context.analysis) {
    final analysis? => {
      'status': analysis.status.name,
      'recommendationKind': analysis.recommendation.kind.name,
      'alternatives': [
        for (final item in analysis.recommendation.alternatives)
          item.exerciseId,
      ],
      'causeKinds': [for (final cause in analysis.causes) cause.kind.name],
    },
    null => null,
  },
  'muscleShares': [
    for (final share in context.muscleShares)
      {
        'muscle': share.muscle.wireValue,
        'role': share.role.name,
        'exerciseSetsPerWeek': share.exerciseSetsPerWeek,
        'muscleSetsPerWeek': share.muscleSetsPerWeek,
        'sharePercent': share.sharePercent,
      },
  ],
};

List<Object?> alternativesJson(Map<String, Object?> testCase) {
  final catalog = ExerciseCatalogIndex.of(fixtureCatalog(testCase));
  final target = catalog.find(testCase['target']! as String)!;
  return [
    for (final item in rankExerciseAlternatives(
      target,
      catalog,
      limit: testCase['limit']! as int,
    ))
      alternativeJson(item),
  ];
}
