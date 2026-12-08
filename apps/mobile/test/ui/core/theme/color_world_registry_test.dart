import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/domain/models/appearance/appearance_settings.dart';
import 'package:gainer_mobile/ui/core/theme.dart';
import 'package:gainer_mobile/ui/core/theme/palettes/mitternacht.dart';

import 'color_math.dart';
import 'palette_cases.dart';

/// Registry der Farbwelten (Spec 3.3, R5 B). Welten derselben Familie
/// unterscheiden sich nur im Signal; Bedeutungs-, Status- und Makrofarben
/// sind in allen Welten gleich. Mitternacht hat eigene Neutrale.
void main() {
  group('Registry', () {
    test('Graphit ist der Standard und die erste Welt', () {
      expect(GainerColorWorlds.standard, same(GainerColorWorlds.signal));
      expect(GainerColorWorlds.all.first, same(GainerColorWorlds.signal));
      expect(GainerColorWorlds.signal.id, 'signal');
      expect(GainerColorWorlds.signal.name, 'Graphit');
      expect(GainerColorWorlds.signal.summary, 'Limette · Standard');
      expect(
        GainerColorWorlds.signal.family,
        same(GainerPaletteFamily.graphit),
      );
    });

    test('Ids und Namen sind eindeutig', () {
      const worlds = GainerColorWorlds.all;
      expect(worlds.map((w) => w.id).toSet(), hasLength(worlds.length));
      expect(worlds.map((w) => w.name).toSet(), hasLength(worlds.length));
    });

    test('byId findet jede Welt und fällt sonst auf Graphit zurück', () {
      for (final world in GainerColorWorlds.all) {
        expect(GainerColorWorlds.byId(world.id), same(world));
      }
      expect(GainerColorWorlds.byId(null), same(GainerColorWorlds.standard));
      expect(GainerColorWorlds.byId(''), same(GainerColorWorlds.standard));
      expect(GainerColorWorlds.byId('volt'), same(GainerColorWorlds.standard));
    });

    test('Signalwerte der Standardwelt: Limette (R5 C.1)', () {
      final signals = GainerColorWorlds.signal.signals;
      expect(hex(signals.dark), '#CCF82F');
      expect(hex(signals.light), '#BAFF3F');
      expect(hex(signals.darkHighContrast), '#E6FF7A');
      expect(hex(signals.lightHighContrast), '#BAFF3F');
    });

    test('drei Welten in der Reihenfolge der Darstellungsseite', () {
      expect(GainerColorWorlds.all, [
        same(GainerColorWorlds.signal),
        same(GainerColorWorlds.mitternacht),
        same(GainerColorWorlds.iris),
      ]);
      expect(GainerColorWorlds.all.map((w) => w.id), [
        'signal',
        'mitternacht',
        'iris',
      ]);
    });

    test('Mitternacht: Mint auf eigener Familie (R5 C.1)', () {
      const world = GainerColorWorlds.mitternacht;
      expect(world.id, 'mitternacht');
      expect(world.name, 'Mitternacht');
      expect(world.summary, 'Mint auf Blau wie das App-Symbol');
      expect(world.family, same(GainerPaletteFamily.mitternacht));
      expect(hex(world.signals.dark), '#3DF2A0');
      expect(hex(world.signals.light), '#3DF2A0');
      expect(hex(world.signals.darkHighContrast), '#6FF7BA');
      expect(hex(world.signals.lightHighContrast), '#3DF2A0');
    });

    test('Iris: Lavendel in allen Stufen auf Graphit (R5 C.1)', () {
      const iris = GainerColorWorlds.iris;
      expect(iris.id, 'iris');
      expect(iris.name, 'Iris');
      expect(iris.summary, 'Lavendel');
      expect(iris.family, same(GainerPaletteFamily.graphit));
      for (final value in [
        iris.signals.dark,
        iris.signals.light,
        iris.signals.darkHighContrast,
        iris.signals.lightHighContrast,
      ]) {
        expect(hex(value), '#D2C4FF');
      }
    });

    test('alte Id „mint“ führt zu Mitternacht (R5 B.6)', () {
      expect(GainerColorWorlds.legacyIds, {'mint': 'mitternacht'});
      expect(
        GainerColorWorlds.byId('mint'),
        same(GainerColorWorlds.mitternacht),
      );
      expect(GainerColorWorlds.byId('iris'), same(GainerColorWorlds.iris));
      // Ids sind klein geschrieben und werden nie umbenannt.
      expect(GainerColorWorlds.byId('Mint'), same(GainerColorWorlds.standard));
    });

    test('Oberfläche und Domain kennen dieselben alten Ids', () {
      expect(
        GainerColorWorlds.legacyIds,
        AppearanceSettings.legacyColorWorldIds,
      );
      expect(
        AppearanceSettings.defaultColorWorldId,
        GainerColorWorlds.standard.id,
      );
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
      const world = GainerColorWorlds.signal;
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

    test('Mitternacht liefert MitternachtPalettes selbst', () {
      const world = GainerColorWorlds.mitternacht;
      GainerPaletteSet set(Brightness b, {bool hc = false}) =>
          world.palettes(b, highContrast: hc);
      expect(set(Brightness.dark).page, same(MitternachtPalettes.dark));
      expect(set(Brightness.dark).sheet, same(MitternachtPalettes.darkSheet));
      expect(set(Brightness.light).page, same(MitternachtPalettes.light));
      expect(set(Brightness.light).sheet, same(MitternachtPalettes.light));
      expect(
        set(Brightness.dark, hc: true).page,
        same(MitternachtPalettes.darkHighContrast),
      );
      expect(
        set(Brightness.dark, hc: true).sheet,
        same(MitternachtPalettes.darkSheetHighContrast),
      );
      expect(
        set(Brightness.light, hc: true).page,
        same(MitternachtPalettes.lightHighContrast),
      );
      expect(world.window(), same(MitternachtPalettes.window));
      expect(
        world.window(highContrast: true),
        same(MitternachtPalettes.windowHighContrast),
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

  final standard = {
    for (final c in paletteCases(GainerColorWorlds.standard)) c.name: c,
  };

  group('Iris gegen Graphit (gleiche Familie)', () {
    for (final palette in paletteCases(GainerColorWorlds.iris)) {
      test('${palette.name}: Neutrale gleich, nur signal, signalEdge (dunkel '
          'ohne HC) und gradientStart unterscheiden sich', () {
        final c = palette.colors;
        final base = standard[palette.name]!.colors;
        expect(_familyRoles(c), _familyRoles(base));
        expect(c.signal, palette.signalOf(GainerColorWorlds.iris));
        expect(
          c.signalEdge,
          palette.darkish && !palette.highContrast ? c.signal : base.signalEdge,
        );
        expect(c.gradientStart, c.signal);
      });

      test('${palette.name}: Iris bleibt flach, Tiefe-Rollen fallen zurück '
          '(Akzent und Tönung gehören zu Graphit)', () {
        final c = palette.colors;
        expect(c.style, same(GainerWorldStyle.flat));
        expect(c.accentText, c.primaryText, reason: 'accentText');
        expect(c.kicker, c.secondaryText, reason: 'kicker');
        expect(c.doneTint, c.surface, reason: 'doneTint');
        expect(c.selectionFill, c.elevatedSurface, reason: 'selectionFill');
        expect(c.selectionFrame, c.primaryText, reason: 'selectionFrame');
      });
    }
  });

  group('Graphit dunkel: Limette als Akzent (Council R4 N1)', () {
    for (final name in ['dark', 'darkSheet', 'darkHC', 'darkSheetHC']) {
      test('$name: Akzenttext, Kicker und Auswahlrahmen in Limette', () {
        final c = standard[name]!.colors;
        expect(c.accentText, c.signal);
        expect(c.kicker, c.signal);
        expect(c.selectionFrame, c.signal);
      });
    }
    test('Tönung nur ohne „Kontrast erhöhen“, 9 % Limette über dem Panel', () {
      expect(hex(standard['dark']!.colors.doneTint), '#252611');
      expect(hex(standard['darkSheet']!.colors.doneTint), '#2F301B');
      for (final name in ['darkHC', 'darkSheetHC']) {
        final c = standard[name]!.colors;
        expect(c.doneTint, c.surface, reason: name);
      }
    });
    test('Fenster und hell bleiben flach', () {
      for (final name in ['window', 'windowHC', 'light', 'lightHC']) {
        final c = standard[name]!.colors;
        expect(c.style, same(GainerWorldStyle.flat), reason: name);
        expect(c.accentText, c.primaryText, reason: name);
        expect(c.doneTint, c.surface, reason: name);
      }
    });
  });

  group('Bedeutungs-, Status- und Makrofarben', () {
    for (final (world, palette) in allPaletteCases()) {
      test('${world.id}/${palette.name} gleicht Graphit', () {
        final base = standard[palette.name]!.colors;
        expect(_meaningRoles(palette.colors), _meaningRoles(base));
      });
    }
  });

  for (final (world, palette) in allPaletteCases()) {
    test(
      '${world.id}/${palette.name}: Signal hält Abstand zu Bedeutungs- '
      'und Makrofarben',
      () => _signalDistance(palette),
    );
  }

  test('Welten unterscheiden sich untereinander (ΔE ≥ 0,12)', () {
    const worlds = GainerColorWorlds.all;
    for (var i = 0; i < worlds.length; i++) {
      for (var j = i + 1; j < worlds.length; j++) {
        final a = worlds[i].signals;
        final b = worlds[j].signals;
        for (final (stage, x, y) in [
          ('dark', a.dark, b.dark),
          ('darkHC', a.darkHighContrast, b.darkHighContrast),
          ('light', a.light, b.light),
          ('lightHC', a.lightHighContrast, b.lightHighContrast),
        ]) {
          expect(
            deltaE(x, y),
            greaterThanOrEqualTo(0.12),
            reason: '${worlds[i].id}–${worlds[j].id}@$stage',
          );
        }
      }
    }
  });

  _machadoCases();
}

void _signalDistance(PaletteCase palette) {
  final c = palette.colors;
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
  final pairs = [
    ('signal', c.signal, 'warning', c.warning),
    ('signal', c.signal, 'destructive', c.destructive),
    ('signal', c.signal, 'info', c.info),
    ('signal', c.signal, 'primaryText', c.primaryText),
    ('signal', c.signal, 'protein', c.protein),
    ('signal', c.signal, 'carbohydrate', c.carbohydrate),
    ('signal', c.signal, 'fat', c.fat),
    if (c.gradientStart != c.signal) ...[
      ('gradientStart', c.gradientStart, 'warning', c.warning),
      ('gradientStart', c.gradientStart, 'info', c.info),
      ('gradientStart', c.gradientStart, 'protein', c.protein),
      ('gradientStart', c.gradientStart, 'carbohydrate', c.carbohydrate),
      ('gradientStart', c.gradientStart, 'fat', c.fat),
    ],
  ];
  for (final (aName, a, bName, b) in pairs) {
    final cvd = deltaEMin(a, b);
    expect(
      cvd.distance,
      greaterThanOrEqualTo(0.045),
      reason: 'ΔE $aName–$bName (${cvd.vision.name})',
    );
  }
}

void _machadoCases() {
  group('Machado-Helfer (Basisfälle aus dem Prüfskript)', () {
    // Werte aus colorlib.de_min, fünf Stellen. Die Graphit-Fälle mit Gelb
    // (Rev. 2) bleiben als Rechenprobe der Helfer.
    for (final (label, a, b, expected) in [
      ('Gelb–Warnung dunkel', 0xFFFFC81F, 0xFFFF7A3D, 0.13442),
      ('Gelb–Warnung hell', 0xFFFFC81F, 0xFFA33A08, 0.35552),
      ('Gelb–Rot dunkel', 0xFFFFC81F, 0xFFFF576D, 0.19206),
      ('Gelb–Info dunkel HC (Rev. 2)', 0xFFFFD23F, 0xFFC3D5E8, 0.10732),
      ('Warnung–Rot dunkel', 0xFFFF7A3D, 0xFFFF576D, 0.05655),
      ('Warnung–Rot hell', 0xFFA33A08, 0xFF912634, 0.05223),
      ('Warnung–Rot dunkel HC', 0xFFFF9466, 0xFFFF758A, 0.05592),
      ('Mint–Info dunkel HC (Rev. 2)', 0xFF6FF7BA, 0xFFC3D5E8, 0.07234),
      ('Mint–Warnung dunkel', 0xFF3DF2A0, 0xFFFF7A3D, 0.13613),
      // Neue Basisfälle R5 (C.8).
      ('Limette–Papier dunkel', 0xFFCCF82F, 0xFFF2F0EA, 0.05328),
      ('Limette–Papier dunkel HC', 0xFFE6FF7A, 0xFFFFFFFF, 0.04797),
      ('Limette–Kohlenhydrate dunkel HC', 0xFFE6FF7A, 0xFFFFCF6B, 0.06724),
      ('Limette–Kohlenhydrate dunkel', 0xFFCCF82F, 0xFFFFC247, 0.06519),
      ('Lavendel–Info dunkel HC', 0xFFD2C4FF, 0xFFC4EAFC, 0.07454),
      ('Lavendel–Protein dunkel HC', 0xFFD2C4FF, 0xFF8DB5FF, 0.06372),
      ('Fett–Warnung dunkel', 0xFFE879D9, 0xFFFF7A3D, 0.07958),
      ('Protein–Fett dunkel HC', 0xFF8DB5FF, 0xFFF294E2, 0.04944),
      ('Kohlenhydrate–Warnung hell HC', 0xFF806000, 0xFF8A2E00, 0.07117),
      ('Mint–Kohlenhydrate dunkel', 0xFF3DF2A0, 0xFFFFC247, 0.09486),
      ('Akzenttext hell–Rot hell', 0xFF08705D, 0xFF912634, 0.06384),
    ]) {
      test(label, () {
        expect(
          deltaEMin(Color(a), Color(b)).distance,
          closeTo(expected, 0.00001),
        );
      });
    }

    test('engste Sicht der neuen Basisfälle (C.8)', () {
      for (final (a, b, vision) in [
        (0xFFCCF82F, 0xFFF2F0EA, ColorVision.tritan),
        (0xFFE6FF7A, 0xFFFFFFFF, ColorVision.tritan),
        (0xFFE6FF7A, 0xFFFFCF6B, ColorVision.deutan),
        (0xFFD2C4FF, 0xFFC4EAFC, ColorVision.deutan),
        (0xFFD2C4FF, 0xFF8DB5FF, ColorVision.protan),
        (0xFFE879D9, 0xFFFF7A3D, ColorVision.tritan),
        (0xFF8DB5FF, 0xFFF294E2, ColorVision.protan),
        (0xFF806000, 0xFF8A2E00, ColorVision.deutan),
        (0xFF08705D, 0xFF912634, ColorVision.deutan),
      ]) {
        expect(
          deltaEMin(Color(a), Color(b)).vision,
          vision,
          reason: '${hex(Color(a))}–${hex(Color(b))}',
        );
      }
    });

    test('Tritanopie ist der engste Fall bei Warnung und Rot hell', () {
      expect(
        deltaEMin(const Color(0xFFA33A08), const Color(0xFF912634)).vision,
        ColorVision.tritan,
      );
    });

    test('OKLCH der Signalwerte (R5 C.1)', () {
      for (final (value, lightness, chroma, hue) in [
        (0xFFCCF82F, 0.916, 0.2115, 122.2),
        (0xFF3DF2A0, 0.854, 0.1834, 158.2),
        (0xFFD2C4FF, 0.852, 0.0824, 295.5),
        // Gelb aus Graphit Rev. 2 als Rechenprobe.
        (0xFFFFC81F, 0.86, 0.170, 88.0),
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

/// Neutrale Rollen, die innerhalb einer Familie fest sind: alles außer
/// `signal`, `signalEdge`, `gradientStart` und den Tiefe-Rollen, die am
/// Signal der Welt hängen (Graphit dunkel: Limette, Iris: Rückfall).
List<Object> _familyRoles(GainerColors c) => [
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
  c.selectionFill,
  ..._meaningRoles(c),
];

/// Bedeutungs-, Status- und Makrofarben: in allen Welten je Palette gleich.
List<Object> _meaningRoles(GainerColors c) => [
  c.warning,
  c.warningFill,
  c.onWarningFill,
  c.destructive,
  c.destructiveFill,
  c.onDestructiveFill,
  c.info,
  c.macros,
];
