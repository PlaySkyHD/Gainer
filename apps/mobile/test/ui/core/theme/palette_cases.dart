/// Die acht Paletten einer Farbwelt mit den Eigenschaften, nach denen die
/// Prüfregeln aus Spec 3.5 und R5 C.6 unterscheiden. Namen wie im
/// Prüfskript `r5_palettes.py`.
library;

import 'package:flutter/cupertino.dart';
import 'package:gainer_mobile/ui/core/theme.dart';

final class PaletteCase {
  const PaletteCase(
    this.name,
    this.colors, {
    required this.highContrast,
    required this.family,
  });

  /// `dark`, `darkSheet`, `light`, `lightHC`, `darkHC`, `darkSheetHC`,
  /// `window` oder `windowHC`.
  final String name;
  final GainerColors colors;
  final bool highContrast;

  /// Familie der Neutralen (`graphit` oder `mitternacht`).
  final GainerPaletteFamily family;

  /// Stil der Palette (R5 B.3).
  GainerWorldStyle get style => colors.style;

  /// Dunkle Paletten und die immer dunklen Anzeigefenster.
  bool get darkish => !name.startsWith('light');

  bool get isWindow => name.startsWith('window');

  /// Seitenpaletten (über ihnen liegen Tableiste und Anzeigefenster).
  bool get isPage =>
      const {'dark', 'light', 'lightHC', 'darkHC'}.contains(name);

  /// Signalwert der Welt für diese Palette: Sheet und Fenster übernehmen den
  /// Dunkelwert ihrer Stufe (`SLOT` im Skript).
  Color signalOf(GainerColorWorld world) => switch ((darkish, highContrast)) {
    (true, false) => world.signals.dark,
    (true, true) => world.signals.darkHighContrast,
    (false, false) => world.signals.light,
    (false, true) => world.signals.lightHighContrast,
  };

  /// Schlüssel im JSON des Skripts (`dark`, `darkHC`, `light`, `lightHC`).
  String get slot => '${darkish ? 'dark' : 'light'}${highContrast ? 'HC' : ''}';

  @override
  String toString() => name;
}

/// Alle acht Paletten von [world], wie `GainerDesign` sie ausgibt.
List<PaletteCase> paletteCases(GainerColorWorld world) {
  final dark = world.palettes(Brightness.dark);
  final darkHighContrast = world.palettes(Brightness.dark, highContrast: true);
  PaletteCase of(String name, GainerColors colors, {required bool hc}) =>
      PaletteCase(name, colors, highContrast: hc, family: world.family);
  return [
    of('dark', dark.page, hc: false),
    of('darkSheet', dark.sheet, hc: false),
    of('light', world.palettes(Brightness.light).page, hc: false),
    of(
      'lightHC',
      world.palettes(Brightness.light, highContrast: true).page,
      hc: true,
    ),
    of('darkHC', darkHighContrast.page, hc: true),
    of('darkSheetHC', darkHighContrast.sheet, hc: true),
    of('window', world.window(), hc: false),
    of('windowHC', world.window(highContrast: true), hc: true),
  ];
}

/// Alle Welten × alle acht Paletten.
List<(GainerColorWorld, PaletteCase)> allPaletteCases() => [
  for (final world in GainerColorWorlds.all)
    for (final palette in paletteCases(world)) (world, palette),
];

/// Seite unter einem Anzeigefenster: (Fensterpalette, Seitenpalette).
List<(PaletteCase, PaletteCase)> windowOverPages(GainerColorWorld world) {
  final cases = {for (final c in paletteCases(world)) c.name: c};
  return [
    for (final page in ['dark', 'light', 'darkHC', 'lightHC'])
      (cases[page.endsWith('HC') ? 'windowHC' : 'window']!, cases[page]!),
  ];
}
