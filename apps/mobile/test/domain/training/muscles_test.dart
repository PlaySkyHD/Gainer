import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/domain/models/training/exercise_catalog_model.dart';
import 'package:gainer_mobile/domain/models/training/muscles.dart';
import 'package:gainer_mobile/domain/models/training/workout_model.dart';

CatalogExercise _exercise(
  String id,
  String name, {
  List<Muscle> primary = const [],
  List<Muscle> secondary = const [],
  ExerciseKind kind = ExerciseKind.strength,
}) => CatalogExercise(
  id: id,
  name: name,
  exerciseType: kind,
  primaryMuscles: primary,
  secondaryMuscles: secondary,
  isBase: false,
);

final _bench = _exercise(
  'bench',
  'Bankdrücken',
  primary: [Muscle.chest],
  secondary: [Muscle.triceps],
);
void main() {
  test('muscle lists ignore unknown and repeated keys', () {
    expect(Muscle.listFromJson(['chest', 'pecs', 'chest', 'lats']), [
      Muscle.chest,
      Muscle.lats,
    ]);
    expect(Muscle.listFromJson(null), isEmpty);
  });

  test('every muscle appears in exactly one picker group', () {
    final grouped = [for (final (_, muscles) in muscleGroups) ...muscles];
    expect(grouped.toSet(), Muscle.values.toSet());
    expect(grouped, hasLength(Muscle.values.length));
    final back = muscleGroups.firstWhere((group) => group.$1 == 'Rücken').$2;
    expect(
      back.indexOf(Muscle.rotatorCuff),
      back.indexOf(Muscle.rearDelts) + 1,
    );
  });

  test('unknown muscle keys of a newer version survive a round trip', () {
    final json = {
      ..._bench.toJson(),
      'primaryMuscles': ['chest', 'futureMuscle'],
      'secondaryMuscles': ['futureMuscle', 'triceps', 'futureMuscle', 7],
    };
    final exercise = CatalogExercise.fromJson(json);

    expect(exercise.primaryMuscles, [Muscle.chest]);
    expect(exercise.unknownPrimaryMuscles, ['futureMuscle']);
    expect(exercise.secondaryMuscles, [Muscle.triceps]);
    expect(exercise.unknownSecondaryMuscles, ['futureMuscle']);

    final edited = exercise.copyWith(primaryMuscles: [Muscle.rotatorCuff]);
    expect(edited.toJson()['primaryMuscles'], ['rotatorCuff', 'futureMuscle']);
    expect(edited.toJson()['secondaryMuscles'], ['triceps', 'futureMuscle']);
    expect(CatalogExercise.fromJson(exercise.toJson()), exercise);
  });
}
