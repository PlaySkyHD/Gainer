import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/ui/core/theme.dart';

/// WCAG 2.x Kontrastverhältnis aus der relativen Luminanz.
double contrast(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  final lighter = la > lb ? la : lb;
  final darker = la > lb ? lb : la;
  return (lighter + .05) / (darker + .05);
}

/// Prüft die Paletten gegen WCAG 2.2 AA (Text 4,5:1, Bedienelemente und
/// Grafiken 3:1), wie es auch die Human Interface Guidelines verlangen.
/// Mit „Kontrast erhöhen“ gilt für Fließtext AAA (7:1).
void main() {
  const palettes = {
    'light': (GainerColors.light, false),
    'dark': (GainerColors.dark, false),
    'darkElevated': (GainerColors.darkElevated, false),
    'lightHighContrast': (GainerColors.lightHighContrast, true),
    'darkHighContrast': (GainerColors.darkHighContrast, true),
    'darkElevatedHighContrast': (GainerColors.darkElevatedHighContrast, true),
  };
  for (final MapEntry(key: name, value: (c, highContrast))
      in palettes.entries) {
    group(name, () {
      // Text steht auf Seite, Karte und Feld bzw. Knopf.
      final surfaces = {
        'background': c.background,
        'surface': c.surface,
        'elevatedSurface': c.elevatedSurface,
      };
      final body = highContrast ? 7.0 : 4.5;

      for (final surface in surfaces.entries) {
        test('Text auf ${surface.key}', () {
          expect(
            contrast(c.primaryText, surface.value),
            greaterThanOrEqualTo(7),
          );
          expect(
            contrast(c.secondaryText, surface.value),
            greaterThanOrEqualTo(body),
          );
          // Akzent, Warnung und Rot stehen auch als Text und auf tonalen
          // Knöpfen (elevatedSurface).
          for (final (role, color) in [
            ('accent', c.accent),
            ('warning', c.warning),
            ('destructive', c.destructive),
          ]) {
            expect(
              contrast(color, surface.value),
              greaterThanOrEqualTo(4.5),
              reason: '$role auf ${surface.key}',
            );
          }
          // Platzhalter tragen Hinweise wie „zuletzt 82,5“ und gelten als
          // Text (WCAG 1.4.3); mit „Kontrast erhöhen“ mit Reserve.
          expect(
            contrast(c.placeholderText, surface.value),
            greaterThanOrEqualTo(highContrast ? 5.5 : 4.5),
          );
          // Makrofarben stehen als Punkte und Balken auf allen Flächen.
          for (final macro in [c.protein, c.carbohydrate, c.fat]) {
            expect(contrast(macro, surface.value), greaterThanOrEqualTo(3));
          }
        });
      }

      test('Schrift auf gefüllten Flächen', () {
        final filled = highContrast ? 7.0 : 4.5;
        expect(contrast(c.onAccent, c.accent), greaterThanOrEqualTo(filled));
        expect(
          contrast(c.onAccentFill, c.accentFill),
          greaterThanOrEqualTo(filled),
        );
        // Wischen zum Löschen: weiße Schrift auf voller roter Fläche.
        expect(
          contrast(c.onDestructiveFill, c.destructiveFill),
          greaterThanOrEqualTo(4.5),
        );
        // Anhalten-Knopf des Pausentimers: Symbol auf oranger Fläche.
        expect(
          contrast(c.onWarningFill, c.warningFill),
          greaterThanOrEqualTo(4.5),
        );
      });

      test('Warnung und Rot sind auch farblich klar getrennt', () {
        final warning = HSVColor.fromColor(c.warning).hue;
        final red = HSVColor.fromColor(c.destructive).hue;
        final distance = (warning - red).abs() % 360;
        expect(
          distance > 180 ? 360 - distance : distance,
          greaterThanOrEqualTo(20),
        );
      });

      test('Deaktiviertes ist blasser als Hinweise', () {
        expect(
          contrast(c.disabledText, c.surface),
          lessThan(contrast(c.placeholderText, c.surface)),
        );
      });

      test('Makro-, Warn- und Akzentbalken heben sich von der Spur ab', () {
        for (final color in [
          c.protein,
          c.carbohydrate,
          c.fat,
          c.accent,
          c.warning,
        ]) {
          expect(contrast(color, c.elevatedSurface), greaterThanOrEqualTo(3));
        }
      });

      test('Platzhalter bleibt von Sekundärtext unterscheidbar', () {
        expect(
          contrast(c.placeholderText, c.primaryText),
          greaterThanOrEqualTo(1.8),
        );
        expect(c.placeholderText, isNot(c.secondaryText));
      });

      if (highContrast) {
        test('Trennlinien sind mit „Kontrast erhöhen“ deutlich', () {
          expect(contrast(c.separator, c.surface), greaterThanOrEqualTo(3));
        });

        test('Segment-Auswahl hebt sich mit „Kontrast erhöhen“ ab', () {
          expect(
            contrast(c.segmentThumb, c.segmentTrack),
            greaterThanOrEqualTo(3),
          );
          expect(
            contrast(c.primaryText, c.segmentThumb),
            greaterThanOrEqualTo(4.5),
          );
          expect(
            contrast(c.primaryText, c.segmentTrack),
            greaterThanOrEqualTo(4.5),
          );
        });
      }
    });
  }

  test('Statusfarben erreichen als Text 4,5:1, mit „Kontrast erhöhen“ 7:1', () {
    for (final (brightness, palette, highContrast) in [
      (Brightness.light, GainerColors.light, false),
      (Brightness.light, GainerColors.lightHighContrast, true),
      (Brightness.dark, GainerColors.dark, false),
      (Brightness.dark, GainerColors.darkHighContrast, true),
    ]) {
      for (final color in [
        GainerStatusColors.success(brightness, highContrast: highContrast),
        GainerStatusColors.info(brightness, highContrast: highContrast),
      ]) {
        for (final surface in [
          palette.background,
          palette.surface,
          palette.elevatedSurface,
        ]) {
          expect(
            contrast(color, surface),
            greaterThanOrEqualTo(highContrast ? 7 : 4.5),
          );
        }
      }
    }
  });

  test('„Kontrast erhöhen“ wählt die kontrastreichen Rollen', () {
    expect(
      GainerColors.forBrightness(Brightness.light, highContrast: true),
      same(GainerColors.lightHighContrast),
    );
    expect(
      GainerColors.forBrightness(Brightness.dark, highContrast: true).elevated,
      same(GainerColors.darkElevatedHighContrast),
    );
    expect(GainerColors.dark.elevated, same(GainerColors.darkElevated));
  });

  testWidgets('GainerDesign folgt „Kontrast erhöhen“', (tester) async {
    late GainerColors seen;
    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(
          platformBrightness: Brightness.light,
          highContrast: true,
        ),
        child: GainerDesign(
          child: Builder(
            builder: (context) {
              seen = GainerDesign.colorsOf(context);
              return const SizedBox.shrink();
            },
          ),
        ),
      ),
    );
    expect(seen, same(GainerColors.lightHighContrast));
  });
}
