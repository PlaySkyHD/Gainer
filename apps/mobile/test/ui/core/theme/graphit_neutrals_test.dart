import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/ui/core/theme.dart';

import 'color_math.dart';
import 'palette_cases.dart';

/// Neutrale je Familie (Spec 3.6, R5 C.6 Regel 12). Graphit grenzt Gruppen
/// über eine Kante ab, nicht über eine Flächenstufe wie iOS, und ist warm.
/// Mitternacht ist kühl, darf dunkel eine Stufe tiefer gehen (Stil „Tiefe“)
/// und hält dunkel Abstand zum iOS-Grau.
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

  for (final family in [
    (
      world: GainerColorWorlds.signal,
      hue: (60.0, 95.0),
      chroma: 0.007,
      iosDistance: (PaletteCase c) => c.isPage,
    ),
    (
      world: GainerColorWorlds.mitternacht,
      hue: (255.0, 275.0),
      chroma: 0.005,
      // Hell ist bewusst kühles Papier (R5 A.2).
      iosDistance: (PaletteCase c) => c.name == 'dark' || c.name == 'darkHC',
    ),
  ]) {
    final id = family.world.family.id;
    for (final palette in paletteCases(family.world)) {
      final c = palette.colors;
      group('$id/${palette.name}', () {
        test('Panel liegt höchstens style.maxSurfaceStep über der Seite', () {
          expect(
            contrast(c.surface, c.background),
            lessThanOrEqualTo(palette.style.maxSurfaceStep),
          );
          if (id == 'graphit') {
            expect(contrast(c.surface, c.background), lessThanOrEqualTo(1.06));
          }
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

        test('Seite, Panel und Feld im Farbton der Familie', () {
          final (low, high) = family.hue;
          for (final (role, color) in [
            ('background', c.background),
            ('surface', c.surface),
            ('elevatedSurface', c.elevatedSurface),
          ]) {
            final lch = oklch(color);
            expect(
              lch.hue,
              inInclusiveRange(low, high),
              reason: '$role ${hex(color)}: Farbton',
            );
            expect(
              lch.chroma,
              greaterThanOrEqualTo(family.chroma),
              reason: '$role ${hex(color)}: Chroma',
            );
          }
        });

        if (family.iosDistance(palette)) {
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
