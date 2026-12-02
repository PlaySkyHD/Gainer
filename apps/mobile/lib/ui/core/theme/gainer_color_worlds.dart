import 'package:flutter/painting.dart';

import 'gainer_color_world.dart';
import 'palettes/graphit.dart';

/// Registry der Farbwelten (Spec 3.3). Eine neue Welt ist ein Eintrag mit
/// vier Signalwerten; sie besteht dieselben Registry- und Kontrasttests und
/// braucht eine Freigabe des Besitzers. Ids werden gespeichert und nie
/// umbenannt.
///
/// Die Signalwerte stammen aus dem Prüfskript `graphit_palettes.py`;
/// `graphit_expected_test.dart` gleicht sie 1:1 ab.
abstract final class GainerColorWorlds {
  /// Signalgelb, der Standard.
  static const signal = GainerColorWorld(
    id: 'signal',
    name: 'Signal',
    summary: 'Signalgelb · Standard',
    signals: GainerSignalSet(
      dark: GraphitPalettes.signalDark,
      darkHighContrast: GraphitPalettes.signalDarkHighContrast,
      light: GraphitPalettes.signalLight,
      lightHighContrast: GraphitPalettes.signalLightHighContrast,
    ),
  );

  /// Das Mint des App-Symbols (OKLCH 0,85 / 0,183 / 158°).
  static const mint = GainerColorWorld(
    id: 'mint',
    name: 'Mint',
    summary: 'Mint wie das App-Symbol',
    signals: GainerSignalSet(
      dark: Color(0xFF3DF2A0),
      darkHighContrast: Color(0xFF6FF7BA),
      light: Color(0xFF3DF2A0),
      lightHighContrast: Color(0xFF3DF2A0),
    ),
  );

  /// Violett (OKLCH 0,72 / 0,161 / 297°). Hell HC ist heller, damit Tinte
  /// auch auf der gedrückten Taste 7:1 hält (Rev. 2).
  static const iris = GainerColorWorld(
    id: 'iris',
    name: 'Iris',
    summary: 'Violett',
    signals: GainerSignalSet(
      dark: Color(0xFFB08CFC),
      darkHighContrast: Color(0xFFC6AAFF),
      light: Color(0xFFB08CFC),
      lightHighContrast: Color(0xFFB894FF),
    ),
  );

  static const standard = signal;

  /// Alle wählbaren Welten in der Reihenfolge der Darstellungsseite.
  static const all = <GainerColorWorld>[signal, mint, iris];

  /// Welt mit [id]; unbekannte oder fehlende Ids ergeben [standard].
  static GainerColorWorld byId(String? id) {
    for (final world in all) {
      if (world.id == id) return world;
    }
    return standard;
  }
}
