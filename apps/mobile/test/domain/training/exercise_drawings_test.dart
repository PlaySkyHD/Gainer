import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/domain/models/training/exercise_drawings.dart';

void main() {
  test('jede Zuordnung nennt ID und Namen aus dem Übungskatalog', () {
    final catalog = jsonDecode(
      File('../../src/Gainer.Infrastructure/Catalog/exercise-catalog.v3.json')
          .readAsStringSync(),
    ) as Map<String, dynamic>;
    final names = {
      for (final entry in catalog['entries'] as List)
        (entry as Map)['id']: entry['name'],
    };
    for (final drawing in ExerciseDrawing.values) {
      for (final MapEntry(key: id, value: name) in drawing.exercises.entries) {
        expect(names[id], name, reason: drawing.fileName);
        // Stünde eine Übung in zwei Zeichnungen, gewänne still die letzte.
        expect(ExerciseDrawing.forExercise(id), drawing, reason: name);
      }
    }
  });

  test('ausgeliefert ist genau, was zugeordnet ist, je als ein Pfad', () {
    final frame = RegExp(
      r'^<svg xmlns="http://www\.w3\.org/2000/svg" '
      r'viewBox="[\d.-]+ [\d.-]+ [\d.-]+ [\d.-]+">'
      r'<path fill-rule="evenodd" d="[MmLlHhVvCcSsQqTtAaZz\d\s,.-]+"/></svg>\n$',
    );
    final files = {
      for (final file in Directory('assets/exercises').listSync())
        if (!file.path.endsWith('LICENSE.txt'))
          file.path: (file as File).readAsStringSync(),
    };
    expect(files.keys.toSet(), {
      for (final drawing in ExerciseDrawing.values) ...[
        drawing.startAsset,
        drawing.endAsset,
      ],
    });
    for (final MapEntry(key: path, value: svg) in files.entries) {
      expect(frame.hasMatch(svg), isTrue, reason: path);
    }
  });
}
