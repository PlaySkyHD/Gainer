import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/domain/models/training/body_map_export.dart';

/// Die Teilen-Seite des Servers zeichnet dieselbe Körperkarte wie die App.
void main() {
  test('checked-in body map matches the generator output', () {
    final file = File(bodyMapExportPath);
    expect(
      file.existsSync() && file.readAsStringSync() == bodyMapExportJson(),
      isTrue,
      reason:
          '$bodyMapExportPath weicht von der Geometrie der App ab. '
          'In apps/mobile neu erzeugen: $bodyMapExportCommand',
    );
  });
}
