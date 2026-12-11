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
  });

  test('je Palette: Merkmal aus ergibt die Rückfallrolle (B.2), Auswahlrahmen '
      'ist der Akzenttext, „Kontrast erhöhen“ ohne Glow und Verlauf', () {
    for (final (world, palette) in allPaletteCases()) {
      final c = palette.colors;
      final style = palette.style;
      final name = '${world.id}/${palette.name}';
      if (style.accentText) {
        expect(c.kicker, c.accentText, reason: '$name: kicker = accentText');
      } else {
        expect(c.accentText, c.primaryText, reason: '$name: accentText');
        expect(c.kicker, c.secondaryText, reason: '$name: kicker');
      }
      if (!style.doneTint) {
        expect(c.doneTint, c.surface, reason: '$name: doneTint');
      }
      if (!style.selectionTint) {
        expect(
          c.selectionFill,
          c.elevatedSurface,
          reason: '$name: selectionFill',
        );
      }
      if (!style.gradient) {
        expect(c.gradientStart, c.signal, reason: '$name: gradientStart');
      }
      expect(c.selectionFrame, c.accentText, reason: '$name: selectionFrame');
      if (palette.highContrast) {
        expect(style.glow, isFalse, reason: '$name: glow');
        expect(style.gradient, isFalse, reason: '$name: gradient');
      }
    }
  });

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
