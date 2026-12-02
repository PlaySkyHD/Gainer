import 'gainer_color_world.dart';
import 'palettes/graphit.dart';

/// Registry der Farbwelten (Spec 3.3). Eine neue Welt ist ein Eintrag mit
/// vier Signalwerten; sie besteht dieselben Registry- und Kontrasttests und
/// braucht eine Freigabe des Besitzers. Ids werden gespeichert und nie
/// umbenannt.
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

  static const standard = signal;

  /// Alle wählbaren Welten in der Reihenfolge der Darstellungsseite.
  static const all = <GainerColorWorld>[signal];

  /// Welt mit [id]; unbekannte oder fehlende Ids ergeben [standard].
  static GainerColorWorld byId(String? id) {
    for (final world in all) {
      if (world.id == id) return world;
    }
    return standard;
  }
}
