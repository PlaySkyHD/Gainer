import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/domain/models/appearance/appearance_settings.dart';
import 'package:gainer_mobile/ui/core/theme.dart';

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

  test('Iris gegen Graphit: Neutrale gleich, nur signal, signalEdge (dunkel '
      'ohne HC) und gradientStart unterscheiden sich', () {
    for (final palette in paletteCases(GainerColorWorlds.iris)) {
      final c = palette.colors;
      final base = standard[palette.name]!.colors;
      expect(_familyRoles(c), _familyRoles(base), reason: palette.name);
      expect(c.signal, palette.signalOf(GainerColorWorlds.iris));
      expect(
        c.signalEdge,
        palette.darkish && !palette.highContrast ? c.signal : base.signalEdge,
        reason: palette.name,
      );
      expect(c.gradientStart, c.signal, reason: palette.name);
    }
  });

  test('Graphit dunkel: Akzenttext, Kicker und Auswahlrahmen in Limette '
      '(Council R4 N1)', () {
    for (final name in ['dark', 'darkSheet', 'darkHC', 'darkSheetHC']) {
      final c = standard[name]!.colors;
      expect(c.accentText, c.signal, reason: name);
      expect(c.kicker, c.signal, reason: name);
      expect(c.selectionFrame, c.signal, reason: name);
    }
  });

  test('Bedeutungs-, Status- und Makrofarben gleichen in jeder Welt Graphit; '
      'das Signal hält Abstand zu ihnen', () {
    for (final (world, palette) in allPaletteCases()) {
      final base = standard[palette.name]!.colors;
      expect(
        _meaningRoles(palette.colors),
        _meaningRoles(base),
        reason: '${world.id}/${palette.name}',
      );
      _signalDistance(palette);
    }
  });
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

/// Rechenprobe der Farbhelfer gegen Werte aus dem Prüfskript
/// (colorlib.de_min und OKLCH, fünf Stellen): je Sehschwäche ein Fall.
void _machadoCases() {
  test('Machado-Helfer und OKLCH rechnen wie das Prüfskript', () {
    for (final (a, b, distance, vision) in [
      (0xFFCCF82F, 0xFFF2F0EA, 0.05328, ColorVision.tritan),
      (0xFFE6FF7A, 0xFFFFCF6B, 0.06724, ColorVision.deutan),
      (0xFF8DB5FF, 0xFFF294E2, 0.04944, ColorVision.protan),
      (0xFFA33A08, 0xFF912634, 0.05223, ColorVision.tritan),
    ]) {
      final cvd = deltaEMin(Color(a), Color(b));
      final name = '${hex(Color(a))}–${hex(Color(b))}';
      expect(cvd.distance, closeTo(distance, 0.00001), reason: name);
      expect(cvd.vision, vision, reason: name);
    }
    for (final (value, lightness, chroma, hue) in [
      (0xFFCCF82F, 0.916, 0.2115, 122.2),
      (0xFFD2C4FF, 0.852, 0.0824, 295.5),
    ]) {
      final lch = oklch(Color(value));
      final name = hex(Color(value));
      expect(lch.lightness, closeTo(lightness, 0.005), reason: name);
      expect(lch.chroma, closeTo(chroma, 0.0005), reason: name);
      expect(lch.hue, closeTo(hue, 0.5), reason: name);
    }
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
