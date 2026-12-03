import 'package:flutter/cupertino.dart';

import 'gainer_colors.dart';
import 'palettes/graphit.dart';
import 'palettes/mitternacht.dart';

/// Die vier Signalwerte einer Farbwelt. Sheet und Anzeigefenster übernehmen
/// den Dunkelwert ihrer Stufe (Spec 3.1).
@immutable
final class GainerSignalSet {
  const GainerSignalSet({
    required this.dark,
    required this.darkHighContrast,
    required this.light,
    required this.lightHighContrast,
  });

  final Color dark;
  final Color darkHighContrast;
  final Color light;
  final Color lightHighContrast;
}

/// Paletten einer Ebene: Seite und Sheet darüber. Hell sind beide gleich.
@immutable
final class GainerPaletteSet {
  const GainerPaletteSet({required this.page, required this.sheet});

  final GainerColors page;
  final GainerColors sheet;
}

/// Vier Paletten einer Kontraststufe: Seite dunkel, Sheet dunkel, hell (auch
/// Hell-Sheet) und Anzeigefenster.
@immutable
final class GainerLevelPalettes {
  const GainerLevelPalettes({
    required this.dark,
    required this.darkSheet,
    required this.light,
    required this.window,
  });

  final GainerColors dark;
  final GainerColors darkSheet;
  final GainerColors light;
  final GainerColors window;
}

/// Familie von Neutralen (R5 B.1): acht `const`-Paletten mit dem eigenen
/// Standard-Signal. Welten derselben Familie unterscheiden sich nur im
/// Signal; Bedeutungs-, Status- und Makrofarben sind in allen Familien
/// gleich.
@immutable
final class GainerPaletteFamily {
  const GainerPaletteFamily({
    required this.id,
    required this.normal,
    required this.highContrast,
  });

  /// `graphit` oder `mitternacht`, wie im Prüfskript.
  final String id;

  /// Paletten ohne „Kontrast erhöhen“.
  final GainerLevelPalettes normal;

  /// Paletten mit „Kontrast erhöhen“.
  final GainerLevelPalettes highContrast;

  /// Warme Neutrale, flach (Graphit, Iris).
  static const graphit = GainerPaletteFamily(
    id: 'graphit',
    normal: GainerLevelPalettes(
      dark: GraphitPalettes.dark,
      darkSheet: GraphitPalettes.darkSheet,
      light: GraphitPalettes.light,
      window: GraphitPalettes.window,
    ),
    highContrast: GainerLevelPalettes(
      dark: GraphitPalettes.darkHighContrast,
      darkSheet: GraphitPalettes.darkSheetHighContrast,
      light: GraphitPalettes.lightHighContrast,
      window: GraphitPalettes.windowHighContrast,
    ),
  );

  /// Mitternachtsblau mit Stil „Tiefe“.
  static const mitternacht = GainerPaletteFamily(
    id: 'mitternacht',
    normal: GainerLevelPalettes(
      dark: MitternachtPalettes.dark,
      darkSheet: MitternachtPalettes.darkSheet,
      light: MitternachtPalettes.light,
      window: MitternachtPalettes.window,
    ),
    highContrast: GainerLevelPalettes(
      dark: MitternachtPalettes.darkHighContrast,
      darkSheet: MitternachtPalettes.darkSheetHighContrast,
      light: MitternachtPalettes.lightHighContrast,
      window: MitternachtPalettes.windowHighContrast,
    ),
  );

  @override
  String toString() => 'GainerPaletteFamily($id)';
}

/// Eine vom Nutzer wählbare Farbwelt (R5 B.1): eine Familie von Neutralen
/// und vier Signalwerte. Gleiche Signale wie die Familie ergeben deren
/// `const`-Paletten selbst. Registriert in `GainerColorWorlds`.
@immutable
final class GainerColorWorld {
  const GainerColorWorld({
    required this.id,
    required this.name,
    required this.summary,
    required this.family,
    required this.signals,
  });

  /// Gespeicherte Kennung, wird nie umbenannt.
  final String id;

  /// Name in der App, etwa „Graphit“.
  final String name;

  /// Kurzbeschreibung auf der Darstellungsseite.
  final String summary;

  /// Neutrale und Stil der Welt.
  final GainerPaletteFamily family;
  final GainerSignalSet signals;

  /// Seiten- und Sheet-Palette für [brightness]; [highContrast] folgt
  /// „Kontrast erhöhen“.
  GainerPaletteSet palettes(
    Brightness brightness, {
    bool highContrast = false,
  }) {
    final palettes = _palettesOf(this);
    return switch ((brightness, highContrast)) {
      (Brightness.dark, false) => palettes.dark,
      (Brightness.dark, true) => palettes.darkHighContrast,
      (Brightness.light, false) => palettes.light,
      (Brightness.light, true) => palettes.lightHighContrast,
    };
  }

  /// Palette des Anzeigefensters, in Hell und Dunkel gleich.
  GainerColors window({bool highContrast = false}) {
    final palettes = _palettesOf(this);
    return highContrast ? palettes.windowHighContrast : palettes.window;
  }

  @override
  String toString() => 'GainerColorWorld($id)';
}

/// Paletten einer Welt, einmal aus ihrer Familie abgeleitet. Mit den
/// Signalen der Familie (Graphit, Mitternacht) sind es die `const`-Instanzen
/// selbst; Iris tauscht einmalig das Signal.
final class _WorldPalettes {
  _WorldPalettes(GainerColorWorld world)
    : this._(world.family.normal, world.family.highContrast, world.signals);

  _WorldPalettes._(
    GainerLevelPalettes normal,
    GainerLevelPalettes highContrast,
    GainerSignalSet signals,
  ) : dark = GainerPaletteSet(
        page: normal.dark.withSignal(signals.dark),
        sheet: normal.darkSheet.withSignal(signals.dark),
      ),
      darkHighContrast = GainerPaletteSet(
        page: highContrast.dark.withSignal(signals.darkHighContrast),
        sheet: highContrast.darkSheet.withSignal(signals.darkHighContrast),
      ),
      light = _same(normal.light.withSignal(signals.light)),
      lightHighContrast = _same(
        highContrast.light.withSignal(signals.lightHighContrast),
      ),
      window = normal.window.withSignal(signals.dark),
      windowHighContrast = highContrast.window.withSignal(
        signals.darkHighContrast,
      );

  static GainerPaletteSet _same(GainerColors colors) =>
      GainerPaletteSet(page: colors, sheet: colors);

  final GainerPaletteSet dark;
  final GainerPaletteSet darkHighContrast;
  final GainerPaletteSet light;
  final GainerPaletteSet lightHighContrast;
  final GainerColors window;
  final GainerColors windowHighContrast;
}

final _cache = Expando<_WorldPalettes>('GainerColorWorld.palettes');

_WorldPalettes _palettesOf(GainerColorWorld world) =>
    _cache[world] ??= _WorldPalettes(world);
