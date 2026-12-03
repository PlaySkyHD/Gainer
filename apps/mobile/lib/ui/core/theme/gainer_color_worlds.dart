import 'package:flutter/painting.dart';

import 'gainer_color_world.dart';
import 'palettes/graphit.dart';
import 'palettes/mitternacht.dart';

/// Registry der Farbwelten (Spec 3.3, R5 B.4). Eine neue Welt ist ein Eintrag
/// mit Familie und vier Signalwerten; sie besteht dieselben Registry- und
/// Kontrasttests und braucht eine Freigabe des Besitzers. Ids werden
/// gespeichert und nie umbenannt; ersetzte Welten stehen in [legacyIds].
///
/// Die Werte stammen aus dem Prüfskript `r5_palettes.py`;
/// `color_worlds_expected_test.dart` gleicht sie 1:1 ab.
abstract final class GainerColorWorlds {
  /// Graphit mit Limette, der Standard. Die Id bleibt `signal`.
  static const signal = GainerColorWorld(
    id: 'signal',
    name: 'Graphit',
    summary: 'Limette · Standard',
    family: GainerPaletteFamily.graphit,
    signals: GainerSignalSet(
      dark: GraphitPalettes.signalDark,
      darkHighContrast: GraphitPalettes.signalDarkHighContrast,
      light: GraphitPalettes.signalLight,
      lightHighContrast: GraphitPalettes.signalLightHighContrast,
    ),
  );

  /// Mint auf Mitternachtsblau wie das App-Symbol, mit Stil „Tiefe“.
  /// Ersetzt die frühere Welt „Mint“ (gespeichert `mint`).
  static const mitternacht = GainerColorWorld(
    id: 'mitternacht',
    name: 'Mitternacht',
    summary: 'Mint auf Blau wie das App-Symbol',
    family: GainerPaletteFamily.mitternacht,
    signals: GainerSignalSet(
      dark: MitternachtPalettes.signalDark,
      darkHighContrast: MitternachtPalettes.signalDarkHighContrast,
      light: MitternachtPalettes.signalLight,
      lightHighContrast: MitternachtPalettes.signalLightHighContrast,
    ),
  );

  /// Lavendel (OKLCH 0,852 / 0,082 / 295°) auf den Neutralen von Graphit, in
  /// allen vier Stufen gleich.
  static const iris = GainerColorWorld(
    id: 'iris',
    name: 'Iris',
    summary: 'Lavendel',
    family: GainerPaletteFamily.graphit,
    signals: GainerSignalSet(
      dark: _lavender,
      darkHighContrast: _lavender,
      light: _lavender,
      lightHighContrast: _lavender,
    ),
  );

  static const _lavender = Color(0xFFD2C4FF);

  static const standard = signal;

  /// Alle wählbaren Welten in der Reihenfolge der Darstellungsseite.
  static const all = <GainerColorWorld>[signal, mitternacht, iris];

  /// Ersetzte Ids und ihre Nachfolgerin. Dieselbe Tabelle steht in
  /// `AppearanceSettings.legacyColorWorldIds` (die Domain importiert die
  /// Oberfläche nicht); ein Test hält beide gleich.
  static const legacyIds = {'mint': 'mitternacht'};

  /// Welt mit [id]; alte Ids lösen erst über [legacyIds] auf, unbekannte
  /// oder fehlende ergeben [standard].
  static GainerColorWorld byId(String? id) {
    final resolved = legacyIds[id] ?? id;
    for (final world in all) {
      if (world.id == resolved) return world;
    }
    return standard;
  }
}
