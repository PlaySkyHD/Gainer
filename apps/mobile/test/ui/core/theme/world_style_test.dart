import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/ui/core/theme.dart';

import 'palette_cases.dart';

/// Stil je Palette (R5 B.3) und Rückfallrollen (B.2): Ist ein Stilmerkmal
/// aus, trägt die Tiefe-Rolle ihre neutrale Farbe, damit Widgets nie nach
/// Welt verzweigen.
void main() {
  group('Stil je Palette (B.3)', () {
    for (final world in [GainerColorWorlds.signal, GainerColorWorlds.iris]) {
      test('${world.id} ist in allen Paletten flach', () {
        for (final palette in paletteCases(world)) {
          expect(
            palette.style,
            same(GainerWorldStyle.flat),
            reason: palette.name,
          );
        }
      });
    }

    test('Mitternacht: Tiefe dunkel, nur Akzent hell, HC ohne Glow', () {
      final cases = {
        for (final c in paletteCases(GainerColorWorlds.mitternacht))
          c.name: c.style,
      };
      expect(cases, {
        'dark': GainerWorldStyle.depthDark,
        'darkSheet': GainerWorldStyle.depthDark,
        'window': GainerWorldStyle.depthDark,
        'light': GainerWorldStyle.depthLight,
        'darkHC': GainerWorldStyle.depthDarkHighContrast,
        'darkSheetHC': GainerWorldStyle.depthDarkHighContrast,
        'windowHC': GainerWorldStyle.depthDarkHighContrast,
        'lightHC': GainerWorldStyle.depthLightHighContrast,
      });
    });

    test('Stilkonstanten wie in der Spec', () {
      const flat = GainerWorldStyle.flat;
      expect(flat.maxSurfaceStep, 1.06);
      expect([
        flat.accentText,
        flat.glow,
        flat.gradient,
        flat.doneTint,
        flat.selectionTint,
      ], everyElement(isFalse));
      const deep = GainerWorldStyle.depthDark;
      expect(deep.maxSurfaceStep, 1.15);
      expect(deep.glowOpacity, 0.12);
      expect(deep.glow, isTrue);
      expect([
        deep.accentText,
        deep.gradient,
        deep.doneTint,
        deep.selectionTint,
      ], everyElement(isTrue));
      const light = GainerWorldStyle.depthLight;
      expect(light.maxSurfaceStep, 1.06);
      expect(light.accentText, isTrue);
      expect([
        light.glow,
        light.gradient,
        light.doneTint,
        light.selectionTint,
      ], everyElement(isFalse));
      const darkHc = GainerWorldStyle.depthDarkHighContrast;
      expect(darkHc.maxSurfaceStep, 1.15);
      expect([darkHc.glow, darkHc.gradient], everyElement(isFalse));
      expect([
        darkHc.accentText,
        darkHc.doneTint,
        darkHc.selectionTint,
      ], everyElement(isTrue));
      expect(GainerWorldStyle.depthLightHighContrast, GainerWorldStyle.flat);
    });
  });

  for (final (world, palette) in allPaletteCases()) {
    final c = palette.colors;
    final style = palette.style;
    group('${world.id}/${palette.name}', () {
      test('Merkmal aus ergibt die Rückfallrolle (B.2)', () {
        if (style.accentText) {
          expect(c.kicker, c.accentText, reason: 'kicker = accentText');
        } else {
          expect(c.accentText, c.primaryText, reason: 'accentText');
          expect(c.kicker, c.secondaryText, reason: 'kicker');
        }
        if (!style.doneTint) {
          expect(c.doneTint, c.surface, reason: 'doneTint');
        }
        if (!style.selectionTint) {
          expect(c.selectionFill, c.elevatedSurface, reason: 'selectionFill');
        }
        if (!style.gradient) {
          expect(c.gradientStart, c.signal, reason: 'gradientStart');
        }
      });

      test('Auswahlrahmen ist immer der Akzenttext', () {
        expect(c.selectionFrame, c.accentText);
      });

      if (palette.highContrast) {
        test('„Kontrast erhöhen“: kein Glow, kein Verlauf', () {
          expect(style.glow, isFalse);
          expect(style.gradient, isFalse);
        });
      }
    });
  }

  group('GainerDesign.styleOf', () {
    Future<Map<String, GainerWorldStyle>> stylesIn(
      WidgetTester tester, {
      required Brightness brightness,
      GainerColorWorld world = GainerColorWorlds.mitternacht,
    }) async {
      final seen = <String, GainerWorldStyle>{};
      await tester.pumpWidget(
        MediaQuery(
          data: MediaQueryData(platformBrightness: brightness),
          child: GainerDesign(
            colorWorld: world,
            child: Builder(
              builder: (context) {
                seen['page'] = GainerDesign.styleOf(context);
                return Column(
                  children: [
                    GainerDesign.elevated(
                      context: context,
                      child: Builder(
                        builder: (context) {
                          seen['sheet'] = GainerDesign.styleOf(context);
                          return const SizedBox.shrink();
                        },
                      ),
                    ),
                    GainerDesign.window(
                      context: context,
                      child: Builder(
                        builder: (context) {
                          seen['window'] = GainerDesign.styleOf(context);
                          return const SizedBox.shrink();
                        },
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      );
      return seen;
    }

    testWidgets('Mitternacht hell: Seite hell, Fenster Tiefe', (tester) async {
      final styles = await stylesIn(tester, brightness: Brightness.light);
      expect(styles['page'], GainerWorldStyle.depthLight);
      expect(styles['sheet'], GainerWorldStyle.depthLight);
      // Im Anzeigefenster gilt der Stil der Fensterpalette.
      expect(styles['window'], GainerWorldStyle.depthDark);
    });

    testWidgets('Mitternacht dunkel: Seite, Sheet und Fenster Tiefe', (
      tester,
    ) async {
      final styles = await stylesIn(tester, brightness: Brightness.dark);
      expect(styles.values, everyElement(GainerWorldStyle.depthDark));
    });

    testWidgets('Graphit ist überall flach', (tester) async {
      final styles = await stylesIn(
        tester,
        brightness: Brightness.dark,
        world: GainerColorWorlds.signal,
      );
      expect(styles.values, everyElement(GainerWorldStyle.flat));
    });
  });
}
