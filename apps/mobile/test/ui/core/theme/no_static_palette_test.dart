import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Nichts in `lib/` rendert fest die Standardwelt (R5 B.4): Außer der
/// Fassade `GainerTheme` in `ui/core/theme.dart` und den Dateien unter
/// `ui/core/theme/` liest niemand die statischen Paletten. Sonst stünde unter
/// Mitternacht plötzlich Graphit.
void main() {
  test('lib/ nutzt die statische Palettenfassade nicht', () {
    final patterns = [
      RegExp(
        r'GainerColors\.(dark|darkElevated|light|lightHighContrast|'
        r'darkHighContrast|darkElevatedHighContrast|lightElevated|'
        r'lightElevatedHighContrast|window|windowHighContrast|'
        r'forBrightness)\b',
      ),
      RegExp(r'GraphitPalettes\.'),
      RegExp(r'MitternachtPalettes\.'),
      RegExp(r'GainerColorWorlds\.standard\b'),
      RegExp(r'GainerTheme\.(forBrightness|light|dark)\b'),
    ];
    final offenders = <String>[];
    for (final entity in Directory('lib').listSync(recursive: true)) {
      if (entity is! File || !entity.path.endsWith('.dart')) continue;
      final path = entity.path.replaceAll(r'\', '/');
      if (path == 'lib/ui/core/theme.dart' ||
          path.startsWith('lib/ui/core/theme/')) {
        continue;
      }
      final lines = entity.readAsLinesSync();
      for (final (index, line) in lines.indexed) {
        final code = line.trimLeft();
        if (code.startsWith('//')) continue;
        for (final pattern in patterns) {
          if (pattern.hasMatch(code)) {
            offenders.add('$path:${index + 1}: ${code.trim()}');
          }
        }
      }
    }
    expect(offenders, isEmpty);
  });
}
