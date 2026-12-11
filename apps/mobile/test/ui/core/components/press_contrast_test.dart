import 'dart:ui' show BlendMode, Color;

import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/ui/core/components/components.dart';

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
  test('gedrückte Tasten bleiben lesbar', () {
    for (final (world, palette) in allPaletteCases()) {
      final colors = palette.colors;
      final label = '${world.id}/${palette.name}';
      Color pressed(Color fill) =>
          GainerPressFeedback.pressedFill(fill, colors.pressShade, 1);
      final field = pressed(colors.elevatedSurface);
      expect(
        contrast(colors.primaryText, field),
        greaterThanOrEqualTo(4.5),
        reason: label,
      );
      expect(
        contrast(colors.destructive, field),
        greaterThanOrEqualTo(4.5),
        reason: label,
      );
      expect(
        contrast(colors.onSignal, pressed(colors.signal)),
        greaterThanOrEqualTo(palette.highContrast ? 7 : 4.5),
        reason: label,
      );
      if (palette.highContrast) {
        expect(
          contrast(colors.fieldBorder, field),
          greaterThanOrEqualTo(3),
          reason: label,
        );
      }
    }
  });

  test('Hervorhebung färbt Panel und Seite zu `highlight`, Text und Zeichen '
      'bleiben', () {
    for (final (world, palette) in allPaletteCases()) {
      final colors = palette.colors;
      final label = '${world.id}/${palette.name}';
      final mode = GainerHighlight.blendModeOf(colors);
      expect(
        mode,
        palette.darkish ? BlendMode.lighten : BlendMode.darken,
        reason: label,
      );
      for (final surface in [colors.surface, colors.background]) {
        expect(
          _channels(_blend(surface, colors.highlight, mode)),
          _channels(colors.highlight),
        );
      }
      // Inhalt jenseits von `highlight` bleibt unverändert; das Signal
      // verschiebt sich hell nur während des Drucks (80–120 ms) leicht.
      // Mitternacht hat ein blaues `highlight` (#1E2A40 …): Dort hebt das
      // Aufhellen den Blaukanal der Warnung (#FF7A3D) während des Drucks
      // um höchstens 5 Stufen; sie bleibt lesbar (R5).
      final tolerance = palette.family.id == 'mitternacht' ? 5 : 0;
      for (final role in [
        colors.primaryText,
        colors.secondaryText,
        colors.placeholderText,
        colors.control,
        colors.macro,
        // Das Anzeigefenster hat keine Listenzeilen mit Warn- oder
        // Fehlertext (Spec 3.5).
        if (!palette.isWindow) ...[colors.warning, colors.destructive],
        colors.needle,
      ]) {
        final blended = _blend(role, colors.highlight, mode);
        final shift = [
          for (final (i, channel) in _channels(blended).indexed)
            (channel - _channels(role)[i]).abs(),
        ];
        expect(
          shift,
          everyElement(lessThanOrEqualTo(tolerance)),
          reason: label,
        );
      }
      if (!palette.isWindow) {
        final warning = _blend(colors.warning, colors.highlight, mode);
        expect(
          contrast(warning, colors.highlight),
          greaterThanOrEqualTo(4.5),
          reason: label,
        );
      }
    }
  });
}
