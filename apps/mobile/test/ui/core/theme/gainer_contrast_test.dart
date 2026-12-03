import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/ui/core/theme.dart';

import 'color_math.dart';
import 'palette_cases.dart';

/// Prüft jede Farbwelt in allen acht Paletten gegen WCAG 2.2 AA (Text 4,5:1,
/// Bedienelemente und Grafiken 3:1) und die Graphit-Regeln aus Spec 3.5,
/// Punkte 1 bis 3. Mit „Kontrast erhöhen“ gilt für Fließtext AAA (7:1).
/// Gerechnet wie das Prüfskript `graphit_palettes.py` (8-bit-Mischungen).
void main() {
  void atLeast(double value, double limit, String reason) =>
      expect(value, greaterThanOrEqualTo(limit), reason: reason);

  for (final world in GainerColorWorlds.all) {
    for (final palette in paletteCases(world)) {
      final c = palette.colors;
      final hc = palette.highContrast;
      final body = hc ? 7.0 : 4.5;
      final name = '${world.id}/${palette.name}';
      final surfaces = {
        'background': c.background,
        'surface': c.surface,
        'elevatedSurface': c.elevatedSurface,
      };
      Color pressed(Color fill) => blend8(c.pressShade, fill, .08);

      group(name, () {
        // Punkt 1: bestehende Regeln.
        for (final MapEntry(key: surfaceName, value: surface)
            in surfaces.entries) {
          test('Text und Grafik auf $surfaceName', () {
            atLeast(contrast(c.primaryText, surface), 7, 'primaryText');
            atLeast(contrast(c.secondaryText, surface), body, 'secondaryText');
            for (final (role, color) in [
              ('accent', c.accent),
              ('warning', c.warning),
              ('destructive', c.destructive),
            ]) {
              atLeast(contrast(color, surface), 4.5, role);
            }
            // Platzhalter tragen Vorwerte wie „zuletzt 82,5“ und gelten als
            // Text (WCAG 1.4.3).
            atLeast(
              contrast(c.placeholderText, surface),
              hc ? 5.5 : 4.5,
              'placeholderText',
            );
            atLeast(contrast(c.macro, surface), 3, 'macro');
            // Punkt 3: Steuerkontur und Zeiger.
            atLeast(contrast(c.control, surface), 3, 'control');
            atLeast(contrast(c.needle, surface), 3, 'needle');
            final (success, info) = _status(palette);
            atLeast(contrast(success, surface), body, 'success');
            atLeast(contrast(info, surface), body, 'info');
          });
        }

        test('Schrift auf gefüllten Flächen', () {
          final filled = hc ? 7.0 : 4.5;
          atLeast(contrast(c.onAccent, c.accent), filled, 'Umkehrung');
          atLeast(contrast(c.onSignal, c.signal), filled, 'onSignal/signal');
          atLeast(
            contrast(c.onDestructiveFill, c.destructiveFill),
            4.5,
            'onDestructiveFill',
          );
          atLeast(
            contrast(c.onWarningFill, c.warningFill),
            4.5,
            'onWarningFill',
          );
        });

        test('Warnung und Rot sind getrennt, auch bei Farbfehlsichtigkeit', () {
          atLeast(hueDistance(c.warning, c.destructive), 20, 'Farbton');
          final cvd = deltaEMin(c.warning, c.destructive);
          atLeast(cvd.distance, 0.045, 'ΔE ${cvd.vision.name}');
        });

        test('Deaktiviertes ist blasser als Hinweise', () {
          expect(
            contrast(c.disabledText, c.surface),
            lessThan(contrast(c.placeholderText, c.surface)),
          );
        });

        test('Balken heben sich vom Feld ab', () {
          for (final (role, color) in [
            ('macro', c.macro),
            ('accent', c.accent),
            ('warning', c.warning),
          ]) {
            atLeast(contrast(color, c.elevatedSurface), 3, role);
          }
        });

        test('Platzhalter bleibt von Sekundärtext unterscheidbar', () {
          atLeast(contrast(c.placeholderText, c.primaryText), 1.8, 'Abstand');
          expect(c.placeholderText, isNot(c.secondaryText));
        });

        if (hc) {
          test('Kanten und Segmente mit „Kontrast erhöhen“', () {
            atLeast(contrast(c.separator, c.surface), 3, 'separator');
            atLeast(contrast(c.edge, c.surface), 3, 'edge/surface');
            atLeast(contrast(c.edge, c.background), 3, 'edge/background');
            atLeast(contrast(c.fieldBorder, c.surface), 3, 'fieldBorder');
            atLeast(
              contrast(c.segmentThumb, c.segmentTrack),
              3,
              'segmentThumb',
            );
            atLeast(contrast(c.primaryText, c.segmentThumb), 4.5, 'Thumb');
            atLeast(contrast(c.primaryText, c.segmentTrack), 4.5, 'Track');
          });
        } else {
          test('Kante gruppiert Panels (dekorativ)', () {
            atLeast(contrast(c.edge, c.background), 1.3, 'edge/background');
            atLeast(contrast(c.edge, c.surface), 1.25, 'edge/surface');
            expect(c.fieldBorder.a, 0, reason: 'Feldkontur nur in HC');
          });
        }

        // Punkt 2: Rolle auf eigener 10-%-Tönung über dem Panel.
        test('Akzent, Warnung und Rot auf eigener Tönung', () {
          for (final (role, color) in [
            ('accent', c.accent),
            ('warning', c.warning),
            ('destructive', c.destructive),
          ]) {
            atLeast(contrast(color, blend8(color, c.surface, .10)), 4.5, role);
          }
        });

        // Punkt 3: neue Regeln.
        test('Skala: Zeiger, Makro und Warnung auf der Spur', () {
          atLeast(contrast(c.needle, c.track), 3, 'needle/track');
          atLeast(contrast(c.macro, c.track), 3, 'macro/track');
          atLeast(contrast(c.warning, c.track), 3, 'warning/track');
          expect(c.needle, c.primaryText);
        });

        if (palette.darkish) {
          test('Signal hebt sich im Dunkeln ab', () {
            atLeast(contrast(c.signal, c.track), 3, 'signal/track');
            atLeast(contrast(c.signal, c.background), 3, 'signal/background');
            atLeast(contrast(c.signal, c.surface), 3, 'signal/surface');
          });
        }
        if (!palette.darkish || hc) {
          test('Signalflächen tragen eine Kontur', () {
            atLeast(contrast(c.signalEdge, c.surface), 3, 'surface');
            atLeast(contrast(c.signalEdge, c.background), 3, 'background');
            atLeast(contrast(c.signalEdge, c.track), 3, 'track');
          });
        } else {
          test('Signalkontur ist im Dunkeln unsichtbar', () {
            expect(c.signalEdge, c.signal);
          });
        }

        test('Umkehrung hebt sich von Seite und Panel ab', () {
          atLeast(contrast(c.accent, c.background), 3, 'background');
          atLeast(contrast(c.accent, c.surface), 3, 'surface');
        });

        if (palette.isPage) {
          test('Tableiste (Panel zu 94 % über der Seite)', () {
            final bar = blend8(c.surface, c.background, .94);
            atLeast(contrast(c.secondaryText, bar), body, 'secondaryText');
            atLeast(contrast(c.accent, bar), 3, 'Umkehrung');
          });
        }

        test('Segment-Labels sind lesbar', () {
          final free = hc ? c.primaryText : c.secondaryText;
          atLeast(contrast(free, c.segmentTrack), 4.5, 'frei');
          atLeast(contrast(c.primaryText, c.segmentThumb), 4.5, 'gewählt');
        });

        test('Inhalt gedrückter Tasten bleibt lesbar', () {
          atLeast(
            contrast(c.primaryText, pressed(c.elevatedSurface)),
            4.5,
            'tonal',
          );
          atLeast(
            contrast(c.destructive, pressed(c.elevatedSurface)),
            4.5,
            'destructive',
          );
          atLeast(
            contrast(c.onSignal, pressed(c.signal)),
            hc ? 7 : 4.5,
            'Signal',
          );
          if (hc) {
            atLeast(
              contrast(c.fieldBorder, pressed(c.elevatedSurface)),
              3,
              'HC-Kontur',
            );
          }
        });

        test('Gedrückte Zeile hebt sich ab und bleibt lesbar', () {
          atLeast(contrast(c.highlight, c.surface), 1.2, 'highlight/surface');
          atLeast(contrast(c.primaryText, c.highlight), 7, 'primaryText');
          atLeast(contrast(c.secondaryText, c.highlight), body, 'secondary');
          atLeast(
            contrast(c.placeholderText, c.highlight),
            hc ? 5.5 : 4.5,
            'placeholder',
          );
          atLeast(contrast(c.control, c.highlight), 3, 'control');
          // Das Anzeigefenster hat keine Listenzeilen.
          if (!palette.isWindow) {
            atLeast(contrast(c.destructive, c.highlight), 4.5, 'destructive');
            atLeast(contrast(c.warning, c.highlight), 4.5, 'warning');
          }
        });

        test('Flächenstufe Panel/Seite höchstens 1,06', () {
          expect(contrast(c.surface, c.background), lessThanOrEqualTo(1.06));
        });
      });
    }

    group('${world.id}: Anzeigefenster zu 96 % über der Seite', () {
      for (final (window, page) in windowOverPages(world)) {
        test('${window.name} über ${page.name}', () {
          final w = window.colors;
          final under = page.colors.background;
          final surface = blend8(w.background, under, .96);
          atLeast(contrast(w.primaryText, surface), 7, 'primaryText');
          atLeast(
            contrast(w.secondaryText, surface),
            window.highContrast ? 7 : 4.5,
            'secondaryText',
          );
          atLeast(contrast(w.signal, surface), 3, 'signal');
          atLeast(contrast(w.needle, w.track), 3, 'needle/track');
          atLeast(contrast(w.signal, w.track), 3, 'signal/track');
          if (page.darkish) {
            atLeast(
              contrast(w.edge, under),
              window.highContrast ? 3 : 1.3,
              'Fensterkante',
            );
          } else {
            atLeast(contrast(surface, under), 3, 'gegen helle Seite');
          }
        });
      }
    });
  }

  test('„Kontrast erhöhen“ wählt die kontrastreichen Rollen', () {
    expect(
      GainerColors.forBrightness(Brightness.light, highContrast: true),
      same(GainerColors.lightHighContrast),
    );
    final standard = GainerColorWorlds.standard;
    expect(
      standard.palettes(Brightness.dark, highContrast: true).sheet,
      same(GainerColors.darkElevatedHighContrast),
    );
    expect(
      standard.palettes(Brightness.dark).sheet,
      same(GainerColors.darkElevated),
    );
    expect(standard.palettes(Brightness.light).sheet, same(GainerColors.light));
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

/// Statusfarben der Palette: Sheets und Fenster wählen wie die dunkle Seite
/// ihrer Stufe (zur Laufzeit über `GainerDesign.window`).
(Color, Color) _status(PaletteCase palette) => (
  GainerStatusColors.success(
    palette.statusBrightness,
    highContrast: palette.highContrast,
  ),
  GainerStatusColors.info(
    palette.statusBrightness,
    highContrast: palette.highContrast,
  ),
);
