import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/domain/models/training/starter_plans.dart';

void main() {
  // Eine ID, die der Server nicht kennt, lehnt er beim Sync ab.
  test('jede Übung steht mit ID und Name im Übungskatalog des Servers', () {
    final catalog = jsonDecode(
      File('../../src/Gainer.Infrastructure/Catalog/exercise-catalog.v3.json')
          .readAsStringSync(),
    ) as Map<String, dynamic>;
    final names = {
      for (final entry in catalog['entries'] as List)
        (entry as Map)['id']: entry['name'],
    };
    for (final exercise in StarterExercise.values) {
      expect(names[exercise.id], exercise.catalogName, reason: exercise.name);
    }
  });
}
