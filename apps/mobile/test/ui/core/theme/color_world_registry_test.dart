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

    test('drei Welten in der Reihenfolge der Darstellungsseite', () {
      expect(GainerColorWorlds.all, [
        same(GainerColorWorlds.signal),
        same(GainerColorWorlds.mint),
        same(GainerColorWorlds.iris),
      ]);
      expect(GainerColorWorlds.all.map((w) => w.id), [
        'signal',
        'mint',
        'iris',
      ]);
    });

    test('Mint: Icon-Mint als Signal (Spec 3.3)', () {
      final mint = GainerColorWorlds.mint;
      expect(mint.id, 'mint');
      expect(mint.name, 'Mint');
      expect(mint.summary, 'Mint wie das App-Symbol');
      expect(hex(mint.signals.dark), '#3DF2A0');
      expect(hex(mint.signals.light), '#3DF2A0');
      expect(hex(mint.signals.darkHighContrast), '#6FF7BA');
      expect(hex(mint.signals.lightHighContrast), '#3DF2A0');
    });

    test('Iris: Violett, hell HC heller für die gedrückte Taste '
        '(Spec 3.3, Rev. 2)', () {
      final iris = GainerColorWorlds.iris;
      expect(iris.id, 'iris');
      expect(iris.name, 'Iris');
      expect(iris.summary, 'Violett');
      expect(hex(iris.signals.dark), '#B08CFC');
      expect(hex(iris.signals.light), '#B08CFC');
      expect(hex(iris.signals.darkHighContrast), '#C6AAFF');
      expect(hex(iris.signals.lightHighContrast), '#B894FF');
    });

    test('byId findet Mint und Iris über ihre gespeicherte Id', () {
      expect(GainerColorWorlds.byId('mint'), same(GainerColorWorlds.mint));
      expect(GainerColorWorlds.byId('iris'), same(GainerColorWorlds.iris));
      // Ids sind klein geschrieben und werden nie umbenannt.
      expect(GainerColorWorlds.byId('Mint'), same(GainerColorWorlds.standard));
    });

    test('Fenster und Sheets übernehmen den Dunkelwert ihrer Stufe', () {
      for (final world in GainerColorWorlds.all) {
        final signals = world.signals;
        expect(world.window().signal, signals.dark, reason: world.id);
        expect(
          world.window(highContrast: true).signal,
          signals.darkHighContrast,
          reason: world.id,
        );
        expect(
          world.palettes(Brightness.dark).sheet.signal,
          signals.dark,
          reason: world.id,
        );
        expect(
          world.palettes(Brightness.dark, highContrast: true).sheet.signal,
          signals.darkHighContrast,
          reason: world.id,
        );
      }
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

    test('Hell nutzt für Sheets die Seitenpalette jeder Welt', () {
      for (final world in GainerColorWorlds.all) {
        for (final hc in [false, true]) {
          final set = world.palettes(Brightness.light, highContrast: hc);
          expect(set.sheet, same(set.page), reason: world.id);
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
      // Die engsten Paare der Welten Mint und Iris (Spec 3.3).
      ('Mint–Info dunkel HC', 0xFF6FF7BA, 0xFFC3D5E8, 0.07234),
      ('Iris–Info dunkel HC', 0xFFC6AAFF, 0xFFC3D5E8, 0.08541),
      ('Iris–Info dunkel', 0xFFB08CFC, 0xFFA6BED6, 0.09177),
      ('Mint–Warnung dunkel', 0xFF3DF2A0, 0xFFFF7A3D, 0.13613),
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

    test('Engste Sicht bei Mint–Info ist Deuteranopie, bei Iris–Info '
        'Tritanopie', () {
      expect(
        deltaEMin(const Color(0xFF6FF7BA), const Color(0xFFC3D5E8)).vision,
        ColorVision.deutan,
      );
      expect(
        deltaEMin(const Color(0xFFC6AAFF), const Color(0xFFC3D5E8)).vision,
        ColorVision.tritan,
      );
    });

    test('OKLCH der Signalwerte (Spec 3.3)', () {
      for (final (value, lightness, chroma, hue) in [
        (0xFFFFC81F, 0.86, 0.170, 88.0),
        (0xFF3DF2A0, 0.85, 0.183, 158.0),
        (0xFFB08CFC, 0.72, 0.161, 297.0),
      ]) {
        final lch = oklch(Color(value));
        final name = hex(Color(value));
        expect(lch.lightness, closeTo(lightness, 0.005), reason: name);
        expect(lch.chroma, closeTo(chroma, 0.0005), reason: name);
        expect(lch.hue, closeTo(hue, 0.5), reason: name);
      }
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
