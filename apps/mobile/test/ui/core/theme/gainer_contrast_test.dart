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
          // Platzhalter tragen Hinweise wie „zuletzt 82,5“: mindestens 3:1,
          // mit „Kontrast erhöhen“ 4,5:1.
          expect(
            contrast(c.placeholderText, surface.value),
            greaterThanOrEqualTo(highContrast ? 4.5 : 3),
          );
        });
      }

      test('Schrift auf Akzent-Flächen', () {
        expect(contrast(c.onAccent, c.accent), greaterThanOrEqualTo(4.5));
        expect(
          contrast(c.onAccentFill, c.accentFill),
          greaterThanOrEqualTo(highContrast ? 7 : 4.5),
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
      }
    });
  }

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
