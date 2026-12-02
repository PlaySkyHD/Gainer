/// Die acht Paletten einer Farbwelt mit den Eigenschaften, nach denen die
/// Prüfregeln aus Spec 3.5 unterscheiden. Namen wie im Prüfskript
/// `graphit_palettes.py`.
library;

import 'package:flutter/cupertino.dart';
import 'package:gainer_mobile/ui/core/theme.dart';

final class PaletteCase {
  const PaletteCase(this.name, this.colors, {required this.highContrast});

  /// `dark`, `darkSheet`, `light`, `lightHC`, `darkHC`, `darkSheetHC`,
  /// `window` oder `windowHC`.
  final String name;
  final GainerColors colors;
  final bool highContrast;

  /// Dunkle Paletten und die immer dunklen Anzeigefenster.
  bool get darkish => !name.startsWith('light');

  bool get isWindow => name.startsWith('window');

  /// Seitenpaletten (über ihnen liegen Tableiste und Anzeigefenster).
  bool get isPage =>
      const {'dark', 'light', 'lightHC', 'darkHC'}.contains(name);

  /// Helligkeit, nach der Statusfarben gewählt werden: Sheets und Fenster
  /// sind dunkel.
  Brightness get statusBrightness =>
      darkish ? Brightness.dark : Brightness.light;

  /// Signalwert der Welt für diese Palette: Sheet und Fenster übernehmen den
  /// Dunkelwert ihrer Stufe (`SIGNAL_SLOT` im Skript).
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
  return [
    PaletteCase('dark', dark.page, highContrast: false),
    PaletteCase('darkSheet', dark.sheet, highContrast: false),
    PaletteCase(
      'light',
      world.palettes(Brightness.light).page,
      highContrast: false,
    ),
    PaletteCase(
      'lightHC',
      world.palettes(Brightness.light, highContrast: true).page,
      highContrast: true,
    ),
    PaletteCase('darkHC', darkHighContrast.page, highContrast: true),
    PaletteCase('darkSheetHC', darkHighContrast.sheet, highContrast: true),
    PaletteCase('window', world.window(), highContrast: false),
    PaletteCase(
      'windowHC',
      world.window(highContrast: true),
      highContrast: true,
    ),
  ];
}

/// Seite unter einem Anzeigefenster: (Fensterpalette, Seitenpalette).
List<(PaletteCase, PaletteCase)> windowOverPages(GainerColorWorld world) {
  final cases = {for (final c in paletteCases(world)) c.name: c};
  return [
    for (final page in ['dark', 'light', 'darkHC', 'lightHC'])
      (cases[page.endsWith('HC') ? 'windowHC' : 'window']!, cases[page]!),
  ];
}
