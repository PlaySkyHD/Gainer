import 'package:flutter/cupertino.dart';

/// Statusfarben, die die Rollenpalette nicht kennt: „in Ordnung“ (Grün) und
/// „zu niedrig“ (Blau), etwa für den Zielbereich beim Cardio.
///
/// Als Text erreichen beide 4,5:1 auf Seite, Karte und Feld, mit
/// [highContrast] („Kontrast erhöhen“) 7:1.
abstract final class GainerStatusColors {
  static Color success(Brightness brightness, {bool highContrast = false}) =>
      switch ((brightness, highContrast)) {
        (Brightness.dark, false) => const Color(0xFF30D158),
        (Brightness.dark, true) => const Color(0xFF37D35E),
        (Brightness.light, false) => const Color(0xFF177B36),
        (Brightness.light, true) => const Color(0xFF115A27),
      };

  static Color info(Brightness brightness, {bool highContrast = false}) =>
      switch ((brightness, highContrast)) {
        (Brightness.dark, _) => const Color(0xFF64D2FF),
        (Brightness.light, false) => const Color(0xFF096BC5),
        (Brightness.light, true) => const Color(0xFF074E91),
      };

  /// Cardio-Markierung im Kalender, passend zum Herz-Symbol.
  static Color cardio(Brightness brightness) => brightness == Brightness.dark
      ? const Color(0xFFFF6B93)
      : const Color(0xFFD62F62);
}
