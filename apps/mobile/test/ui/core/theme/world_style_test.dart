import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/ui/core/theme.dart';

import 'palette_cases.dart';

/// Stil je Palette (R5 B.3) und Rückfallrollen (B.2): Ist ein Stilmerkmal
/// aus, trägt die Tiefe-Rolle ihre neutrale Farbe, damit Widgets nie nach
/// Welt verzweigen.
void main() {
  group('Stil je Palette (B.3)', () {
    test('Iris ist in allen Paletten flach', () {
      for (final palette in paletteCases(GainerColorWorlds.iris)) {
        expect(
          palette.style,
          same(GainerWorldStyle.flat),
          reason: palette.name,
        );
      }
    });

    test('Graphit: Akzent dunkel auf Seite und Sheet, Fenster und hell flach '
        '(Council R4 N1)', () {
      final cases = {
        for (final c in paletteCases(GainerColorWorlds.signal)) c.name: c.style,
      };
      expect(cases, {
        'dark': GainerWorldStyle.accentDark,
        'darkSheet': GainerWorldStyle.accentDark,
        'window': GainerWorldStyle.flat,
        'light': GainerWorldStyle.flat,
        'darkHC': GainerWorldStyle.accentDarkHighContrast,
        'darkSheetHC': GainerWorldStyle.accentDarkHighContrast,
        'windowHC': GainerWorldStyle.flat,
        'lightHC': GainerWorldStyle.flat,
      });
    });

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

    test('Akzent-Stil: Limette als Text und erledigte Tönung, sonst flach', () {
      const accent = GainerWorldStyle.accentDark;
      expect(accent.maxSurfaceStep, 1.06);
      expect([accent.accentText, accent.doneTint], everyElement(isTrue));
      expect([
        accent.glow,
        accent.gradient,
        accent.selectionTint,
      ], everyElement(isFalse));
      // „Kontrast erhöhen“: nur Akzenttext (≥ 7:1), keine Tönung.
      const accentHc = GainerWorldStyle.accentDarkHighContrast;
      expect(accentHc.maxSurfaceStep, 1.06);
      expect(accentHc.accentText, isTrue);
      expect([
        accentHc.glow,
        accentHc.gradient,
        accentHc.doneTint,
        accentHc.selectionTint,
      ], everyElement(isFalse));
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

    testWidgets('Graphit dunkel: Seite und Sheet Akzent, Fenster flach', (
      tester,
    ) async {
      final styles = await stylesIn(
        tester,
        brightness: Brightness.dark,
        world: GainerColorWorlds.signal,
      );
      expect(styles['page'], GainerWorldStyle.accentDark);
      expect(styles['sheet'], GainerWorldStyle.accentDark);
      expect(styles['window'], GainerWorldStyle.flat);
    });

    testWidgets('Graphit hell und Iris sind überall flach', (tester) async {
      final light = await stylesIn(
        tester,
        brightness: Brightness.light,
        world: GainerColorWorlds.signal,
      );
      expect(light.values, everyElement(GainerWorldStyle.flat));
      final iris = await stylesIn(
        tester,
        brightness: Brightness.dark,
        world: GainerColorWorlds.iris,
      );
      expect(iris.values, everyElement(GainerWorldStyle.flat));
    });
  });
}
