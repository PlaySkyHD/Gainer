import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/ui/core/theme.dart';

import 'color_math.dart';
import 'palette_cases.dart';

/// Graphit grenzt Gruppen über eine Kante ab, nicht über eine Flächenstufe
/// wie iOS, und seine Neutralen sind warm (Spec 3.6). Die Regel gilt für
/// spätere Änderungen, etwa wenn Prüfpunkt 1 die Chroma anhebt.
void main() {
  // iOS-Systemgrau (Seite, Karte, Feld, gedrückt) in Dunkel und Hell.
  const iosGrays = [
    Color(0xFF000000),
    Color(0xFF1C1C1E),
    Color(0xFF2C2C2E),
    Color(0xFF3A3A3C),
    Color(0xFFF2F2F7),
    Color(0xFFFFFFFF),
    Color(0xFFE5E5EA),
    Color(0xFFD1D1D6),
  ];

  for (final palette in paletteCases(GainerColorWorlds.standard)) {
    final c = palette.colors;
    group(palette.name, () {
      test('Panel liegt höchstens 1,06:1 über der Seite', () {
        expect(contrast(c.surface, c.background), lessThanOrEqualTo(1.06));
      });

      test('die Kante grenzt das Panel ab (mindestens 1,3:1)', () {
        expect(contrast(c.edge, c.background), greaterThanOrEqualTo(1.3));
      });

      test('Bedienbares hebt sich stärker ab als Gruppen', () {
        expect(
          contrast(c.elevatedSurface, c.surface),
          greaterThan(contrast(c.surface, c.background)),
        );
      });

      test('Seite, Panel und Feld sind warm', () {
        for (final (role, color) in [
          ('background', c.background),
          ('surface', c.surface),
          ('elevatedSurface', c.elevatedSurface),
        ]) {
          final lch = oklch(color);
          expect(
            lch.hue,
            inInclusiveRange(60, 95),
            reason: '$role ${hex(color)}: Farbton',
          );
          expect(
            lch.chroma,
            greaterThanOrEqualTo(0.007),
            reason: '$role ${hex(color)}: Chroma',
          );
        }
      });

      // Seitenpaletten stehen neben iOS-Apps; Sheet und Fenster liegen
      // eine Stufe heller und näher an iOS-Grau, unterscheiden sich aber
      // über Farbton und Chroma (oben).
      if (palette.isPage) {
        test('Seite, Panel und Feld sind kein iOS-Systemgrau', () {
          for (final color in [c.background, c.surface, c.elevatedSurface]) {
            final nearest = iosGrays
                .map((gray) => deltaE(color, gray))
                .reduce((a, b) => a < b ? a : b);
            expect(
              nearest,
              greaterThanOrEqualTo(0.015),
              reason: '${hex(color)}: ΔE zum nächsten iOS-Grau',
            );
          }
        });
      }
    });
  }

  test('iOS grenzt über die Fläche ab, Graphit nicht', () {
    // Zum Vergleich: iOS-Karte gegen Seite 1,234:1 dunkel und 1,116:1 hell.
    expect(
      contrast(const Color(0xFF1C1C1E), const Color(0xFF000000)),
      greaterThan(1.2),
    );
    expect(
      contrast(GainerColors.dark.surface, GainerColors.dark.background),
      lessThan(1.06),
    );
  });
}
