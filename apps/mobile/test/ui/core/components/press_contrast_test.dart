import 'dart:ui' show BlendMode, Color;

import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/ui/core/components/components.dart';
import 'package:gainer_mobile/ui/core/theme.dart';

import '../theme/color_math.dart';
import '../theme/palette_cases.dart';

/// 8-Bit-Kanäle einer Farbe.
List<int> _channels(Color color) => [
  (color.r * 255).round(),
  (color.g * 255).round(),
  (color.b * 255).round(),
];

/// Ergebnis von `lighten` bzw. `darken` mit voller Deckkraft.
Color _blend(Color destination, Color source, BlendMode mode) {
  final d = _channels(destination);
  final s = _channels(source);
  final out = [
    for (var i = 0; i < 3; i++)
      mode == BlendMode.lighten
          ? (d[i] > s[i] ? d[i] : s[i])
          : (d[i] < s[i] ? d[i] : s[i]),
  ];
  return Color.fromARGB(255, out[0], out[1], out[2]);
}

/// Druckzustände der b2-Bausteine gegen die Regeln aus Spec 3.5 (Rev. 2), in
/// allen Farbwelten und allen acht Paletten.
void main() {
  for (final world in GainerColorWorlds.all) {
    for (final palette in paletteCases(world)) {
      final colors = palette.colors;
      final label = '${world.id}/${palette.name}';

      test('$label: gedrückte Tasten bleiben lesbar', () {
        Color pressed(Color fill) =>
            GainerPressFeedback.pressedFill(fill, colors.pressShade, 1);
        final field = pressed(colors.elevatedSurface);
        expect(contrast(colors.primaryText, field), greaterThanOrEqualTo(4.5));
        expect(contrast(colors.destructive, field), greaterThanOrEqualTo(4.5));
        expect(
          contrast(colors.onSignal, pressed(colors.signal)),
          greaterThanOrEqualTo(palette.highContrast ? 7 : 4.5),
        );
        if (palette.highContrast) {
          expect(contrast(colors.fieldBorder, field), greaterThanOrEqualTo(3));
        }
      });

      test('$label: Hervorhebung färbt Panel und Seite zu `highlight`, Text '
          'und Zeichen bleiben', () {
        final mode = GainerHighlight.blendModeOf(colors);
        expect(mode, palette.darkish ? BlendMode.lighten : BlendMode.darken);
        for (final surface in [colors.surface, colors.background]) {
          expect(
            _channels(_blend(surface, colors.highlight, mode)),
            _channels(colors.highlight),
          );
        }
        // Inhalt jenseits von `highlight` bleibt unverändert; das Signal
        // verschiebt sich hell nur während des Drucks (80–120 ms) leicht.
        for (final role in [
          colors.primaryText,
          colors.secondaryText,
          colors.placeholderText,
          colors.control,
          colors.macro,
          colors.warning,
          colors.destructive,
          colors.needle,
        ]) {
          expect(
            _channels(_blend(role, colors.highlight, mode)),
            _channels(role),
          );
        }
      });
    }
  }
}
