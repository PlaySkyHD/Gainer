import 'package:flutter/cupertino.dart';

import 'gainer_colors.dart';
import 'palettes/graphit.dart';

/// Statusfarben, fest in allen Farbwelten (Spec 3.2). Der Normalzustand ist
/// neutral, nur Abweichungen haben Farbe: „Im Zielbereich“ steht in
/// Textfarbe mit Haken, „Zu niedrig“ in Stahlblau mit ↓.
///
/// Als Text erreichen beide 4,5:1 auf Seite, Panel und Feld, auch im Sheet
/// und im Anzeigefenster, mit [highContrast] („Kontrast erhöhen“) 7:1.
/// Sheets und Fenster wählen mit der dunklen Helligkeit; im Fenster setzt
/// `GainerDesign.window` sie.
abstract final class GainerStatusColors {
  /// „In Ordnung“: Textfarbe, erkennbar an Symbol und Wort.
  static Color success(Brightness brightness, {bool highContrast = false}) =>
      GainerColors.forBrightness(
        brightness,
        highContrast: highContrast,
      ).primaryText;

  /// „Zu niedrig“: Stahlblau.
  static Color info(Brightness brightness, {bool highContrast = false}) =>
      switch ((brightness, highContrast)) {
        (Brightness.dark, false) => GraphitPalettes.infoDark,
        (Brightness.dark, true) => GraphitPalettes.infoDarkHighContrast,
        (Brightness.light, false) => GraphitPalettes.infoLight,
        (Brightness.light, true) => GraphitPalettes.infoLightHighContrast,
      };

  /// Cardio ist keine eigene Farbe mehr; die Kalendermarke unterscheidet
  /// sich durch ihre Form (Raute). Liefert die Werte von [success].
  @Deprecated('Kalendermarke Cardio in primaryText. Entfernung in Paket Z.')
  static Color cardio(Brightness brightness) => success(brightness);
}
