import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/ui/core/theme.dart';

import 'color_math.dart';
import 'palette_cases.dart';

/// Registry der Farbwelten (Spec 3.3, 3.5 Punkt 4 und 3.7). Jede Welt ändert
/// nur das Signal; Neutrale und Bedeutungsfarben sind fest. T2 ergänzt Mint
/// und Iris als Einträge, die diese Tests dann automatisch prüfen.
void main() {
  group('Registry', () {
    test('Signal ist der Standard und die erste Welt', () {
      expect(GainerColorWorlds.standard, same(GainerColorWorlds.signal));
      expect(GainerColorWorlds.all.first, same(GainerColorWorlds.signal));
      expect(GainerColorWorlds.signal.id, 'signal');
      expect(GainerColorWorlds.signal.name, 'Signal');
      expect(GainerColorWorlds.signal.summary, 'Signalgelb · Standard');
    });

    test('Ids und Namen sind eindeutig', () {
      final worlds = GainerColorWorlds.all;
      expect(worlds.map((w) => w.id).toSet(), hasLength(worlds.length));
      expect(worlds.map((w) => w.name).toSet(), hasLength(worlds.length));
    });

    test('byId findet jede Welt und fällt sonst auf Signal zurück', () {
      for (final world in GainerColorWorlds.all) {
        expect(GainerColorWorlds.byId(world.id), same(world));
      }
      expect(GainerColorWorlds.byId(null), same(GainerColorWorlds.standard));
      expect(GainerColorWorlds.byId(''), same(GainerColorWorlds.standard));
      expect(GainerColorWorlds.byId('volt'), same(GainerColorWorlds.standard));
    });

    test('Signalwerte der Standardwelt (Spec 3.3)', () {
      final signals = GainerColorWorlds.signal.signals;
      expect(hex(signals.dark), '#FFC81F');
      expect(hex(signals.light), '#FFC81F');
      expect(hex(signals.darkHighContrast), '#FFD23F');
      expect(hex(signals.lightHighContrast), '#FFC81F');
    });

    test('die Standardwelt liefert die festen Paletten selbst', () {
      final world = GainerColorWorlds.signal;
      GainerPaletteSet set(Brightness b, {bool hc = false}) =>
          world.palettes(b, highContrast: hc);
      expect(set(Brightness.dark).page, same(GainerColors.dark));
      expect(set(Brightness.dark).sheet, same(GainerColors.darkElevated));
      expect(set(Brightness.light).page, same(GainerColors.light));
      expect(set(Brightness.light).sheet, same(GainerColors.lightElevated));
      expect(
        set(Brightness.dark, hc: true).page,
        same(GainerColors.darkHighContrast),
      );
      expect(
        set(Brightness.dark, hc: true).sheet,
        same(GainerColors.darkElevatedHighContrast),
      );
      expect(
        set(Brightness.light, hc: true).page,
        same(GainerColors.lightHighContrast),
      );
      expect(
        set(Brightness.light, hc: true).sheet,
        same(GainerColors.lightElevatedHighContrast),
      );
      expect(world.window(), same(GainerColors.window));
      expect(
        world.window(highContrast: true),
        same(GainerColors.windowHighContrast),
      );
      expect(GainerColors.lightElevated, same(GainerColors.light));
      expect(
        GainerColors.lightElevatedHighContrast,
        same(GainerColors.lightHighContrast),
      );
    });

    test('Paletten einer Welt entstehen einmal und bleiben gleich', () {
      for (final world in GainerColorWorlds.all) {
        for (final brightness in Brightness.values) {
          for (final hc in [false, true]) {
            final first = world.palettes(brightness, highContrast: hc);
            final second = world.palettes(brightness, highContrast: hc);
            expect(first.page, same(second.page));
            expect(first.sheet, same(second.sheet));
          }
        }
        expect(world.window(), same(world.window()));
      }
    });

    test('elevated findet das Sheet jeder Welt', () {
      for (final world in GainerColorWorlds.all) {
        for (final brightness in Brightness.values) {
          for (final hc in [false, true]) {
            final set = world.palettes(brightness, highContrast: hc);
            expect(set.page.elevated, same(set.sheet), reason: world.id);
          }
        }
      }
    });
  });

  for (final world in GainerColorWorlds.all) {
    group('Farbwelt ${world.id}', () {
      final standard = {
        for (final c in paletteCases(GainerColorWorlds.standard)) c.name: c,
      };

      for (final palette in paletteCases(world)) {
        final c = palette.colors;
        test('${palette.name}: nur das Signal unterscheidet die Welt', () {
          final base = standard[palette.name]!.colors;
          expect(_fixedRoles(c), _fixedRoles(base));
          expect(c.signal, palette.signalOf(world));
          expect(
            c.signalEdge,
            palette.darkish && !palette.highContrast
                ? c.signal
                : base.signalEdge,
          );
        });

        test(
          '${palette.name}: Signal hält Abstand zu den Bedeutungsfarben',
          () {
            final info = GainerStatusColors.info(
              palette.statusBrightness,
              highContrast: palette.highContrast,
            );
            for (final (role, color) in [
              ('warning', c.warning),
              ('destructive', c.destructive),
            ]) {
              expect(
                hueDistance(c.signal, color),
                greaterThanOrEqualTo(25),
                reason: 'Farbton Signal–$role',
              );
            }
            for (final (role, color) in [
              ('warning', c.warning),
              ('destructive', c.destructive),
              ('info', info),
              ('primaryText', c.primaryText),
            ]) {
              final cvd = deltaEMin(c.signal, color);
              expect(
                cvd.distance,
                greaterThanOrEqualTo(0.045),
                reason: 'ΔE Signal–$role (${cvd.vision.name})',
              );
            }
          },
        );
      }
    });
  }

  test('Welten unterscheiden sich untereinander (ΔE ≥ 0,12)', () {
    final worlds = GainerColorWorlds.all;
    for (var i = 0; i < worlds.length; i++) {
      for (var j = i + 1; j < worlds.length; j++) {
        expect(
          deltaE(worlds[i].signals.dark, worlds[j].signals.dark),
          greaterThanOrEqualTo(0.12),
          reason: '${worlds[i].id}–${worlds[j].id}',
        );
      }
    }
  });

  group('Machado-Helfer (Basisfälle aus dem Prüfskript)', () {
    // Werte aus colorlib.de_min (Spec 3.5, Farbwelt Signal), fünf Stellen.
    for (final (label, a, b, expected) in [
      ('Signal–Warnung dunkel', 0xFFFFC81F, 0xFFFF7A3D, 0.13442),
      ('Signal–Warnung hell', 0xFFFFC81F, 0xFFA33A08, 0.35552),
      ('Signal–Rot dunkel', 0xFFFFC81F, 0xFFFF576D, 0.19206),
      ('Signal–Info dunkel HC', 0xFFFFD23F, 0xFFC3D5E8, 0.10732),
      ('Warnung–Rot dunkel', 0xFFFF7A3D, 0xFFFF576D, 0.05655),
      ('Warnung–Rot hell', 0xFFA33A08, 0xFF912634, 0.05223),
      ('Warnung–Rot dunkel HC', 0xFFFF9466, 0xFFFF758A, 0.05592),
    ]) {
      test(label, () {
        expect(
          deltaEMin(Color(a), Color(b)).distance,
          closeTo(expected, 0.00001),
        );
      });
    }

    test('Tritanopie ist der engste Fall bei Warnung und Rot hell', () {
      expect(
        deltaEMin(const Color(0xFFA33A08), const Color(0xFF912634)).vision,
        ColorVision.tritan,
      );
    });

    test('OKLCH der Signalwerte (Spec 3.3)', () {
      final lch = oklch(const Color(0xFFFFC81F));
      expect(lch.lightness, closeTo(0.86, 0.005));
      expect(lch.chroma, closeTo(0.170, 0.0005));
      expect(lch.hue, closeTo(88, 0.5));
    });
  });
}

/// Alle Rollen außer `signal`/`accentFill` und `signalEdge`.
List<Color> _fixedRoles(GainerColors c) => [
  c.background,
  c.surface,
  c.elevatedSurface,
  c.separator,
  c.edge,
  c.fieldBorder,
  c.highlight,
  c.track,
  c.segmentTrack,
  c.segmentThumb,
  c.primaryText,
  c.secondaryText,
  c.placeholderText,
  c.disabledText,
  c.control,
  c.accent,
  c.onAccent,
  c.onAccentFill,
  c.macro,
  c.pressShade,
  c.warning,
  c.warningFill,
  c.onWarningFill,
  c.destructive,
  c.destructiveFill,
  c.onDestructiveFill,
];
