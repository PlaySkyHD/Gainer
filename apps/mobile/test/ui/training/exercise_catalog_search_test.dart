import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/domain/models/training/exercise_catalog_model.dart';
import 'package:gainer_mobile/domain/models/training/workout_model.dart';
import 'package:gainer_mobile/ui/features/training/exercise_catalog_format.dart';

void main() {
  const squat = CatalogExercise(
    id: 'squat',
    name: 'Kniebeugen (Langhantel)',
    englishName: 'Barbell Back Squat',
    exerciseType: ExerciseKind.strength,
    isBase: true,
  );
  const own = CatalogExercise(
    id: 'own',
    name: 'Mein Rücken-Zug',
    exerciseType: ExerciseKind.strength,
    isBase: false,
  );

  test('finds a catalog exercise by its English name, also in plural', () {
    expect(matchesCatalogSearch(squat, 'squat'), isTrue);
    expect(matchesCatalogSearch(squat, 'Squats'), isTrue);
    expect(matchesCatalogSearch(squat, 'back squats'), isTrue);
  });

  test('every word must appear in the German or English name', () {
    expect(matchesCatalogSearch(squat, 'kniebeugen barbell'), isTrue);
    expect(matchesCatalogSearch(squat, 'squat kurzhantel'), isFalse);
    expect(matchesCatalogSearch(squat, 'front squat'), isFalse);
  });

  test('German search ignores umlaut spelling and works without English', () {
    expect(matchesCatalogSearch(own, 'ruecken zug'), isTrue);
    expect(matchesCatalogSearch(own, 'row'), isFalse);
  });

  test('a short trailing s is not cut off', () {
    expect(matchesCatalogSearch(squat, 'abs'), isFalse);
  });
}
