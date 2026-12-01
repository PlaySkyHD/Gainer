import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/domain/models/training/mobility_exercise.dart';
import 'package:gainer_mobile/domain/models/training/muscle_regions.dart';

Map<String, dynamic> _json() => {
  'id': '0c4bab96-a5c1-58e1-bd9f-dc86e83e1a50',
  'name': 'Beinbeuger-Dehnung',
  'englishName': 'Hamstring Stretch',
  'instructions': 'Beuge dich nach vorn.',
  'kind': 'stretch',
  'regions': ['legs', 'back'],
  'equipment': 'none',
  'perSide': true,
  'defaultDurationSeconds': 30,
  'catalogVersion': '2026.12.1-mobility',
};

void main() {
  test('liest einen Eintrag und schreibt ihn unverändert zurück', () {
    final exercise = MobilityExercise.fromJson(_json());

    expect(exercise.name, 'Beinbeuger-Dehnung');
    expect(exercise.englishName, 'Hamstring Stretch');
    expect(exercise.kind, MobilityKind.stretch);
    expect(exercise.perSide, isTrue);
    expect(exercise.defaultDurationSeconds, 30);
    expect(exercise.toJson(), _json());
    expect(MobilityExercise.fromJson(exercise.toJson()), exercise);
  });

  test('Regionen erscheinen in Anzeigereihenfolge', () {
    final exercise = MobilityExercise.fromJson(_json());

    expect(exercise.regionValues, [MuscleRegion.back, MuscleRegion.legs]);
  });

  test('alle Arten haben Server-Wert und Beschriftung', () {
    expect(
      [for (final kind in MobilityKind.values) kind.wireValue],
      ['stretch', 'mobility', 'foamRoll'],
    );
    expect(MobilityKind.fromWireValue('foamRoll').label, 'Faszienrolle');
  });

  test('unbekannte Art und fehlende Felder werden abgelehnt', () {
    expect(
      () => MobilityExercise.fromJson({..._json(), 'kind': 'cardio'}),
      throwsFormatException,
    );
    expect(
      () => MobilityExercise.fromJson({..._json()}..remove('perSide')),
      throwsFormatException,
    );
  });
}
