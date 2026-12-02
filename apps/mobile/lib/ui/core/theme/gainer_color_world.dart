import 'package:flutter/cupertino.dart';

import 'gainer_colors.dart';
import 'palettes/graphit.dart';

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

/// Eine vom Nutzer wählbare Farbwelt. Neutrale, Bedeutungs- und Statusfarben
/// sind in allen Welten gleich; die Welt ändert nur die Rolle `signal`
/// (Spec 3.1). Registriert in `GainerColorWorlds`.
@immutable
final class GainerColorWorld {
  const GainerColorWorld({
    required this.id,
    required this.name,
    required this.summary,
    required this.signals,
  });

  /// Gespeicherte Kennung, wird nie umbenannt.
  final String id;

  /// Name in der App, etwa „Signal“.
  final String name;

  /// Kurzbeschreibung auf der Darstellungsseite.
  final String summary;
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

/// Paletten einer Welt, einmal aus den Standardkonstanten abgeleitet. Für die
/// Standardwelt sind es die `const`-Instanzen selbst.
final class _WorldPalettes {
  _WorldPalettes(GainerSignalSet signals)
    : dark = GainerPaletteSet(
        page: GraphitPalettes.dark.withSignal(signals.dark),
        sheet: GraphitPalettes.darkSheet.withSignal(signals.dark),
      ),
      darkHighContrast = GainerPaletteSet(
        page: GraphitPalettes.darkHighContrast.withSignal(
          signals.darkHighContrast,
        ),
        sheet: GraphitPalettes.darkSheetHighContrast.withSignal(
          signals.darkHighContrast,
        ),
      ),
      light = _same(GraphitPalettes.light.withSignal(signals.light)),
      lightHighContrast = _same(
        GraphitPalettes.lightHighContrast.withSignal(signals.lightHighContrast),
      ),
      window = GraphitPalettes.window.withSignal(signals.dark),
      windowHighContrast = GraphitPalettes.windowHighContrast.withSignal(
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
    _cache[world] ??= _WorldPalettes(world.signals);
