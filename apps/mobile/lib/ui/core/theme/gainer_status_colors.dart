import 'package:flutter/cupertino.dart';

import 'gainer_colors.dart';
import 'gainer_design.dart';

/// Statusfarben (Spec 3.2, R5 B.5). Der Normalzustand ist neutral, nur
/// Abweichungen haben Farbe: „Im Zielbereich“ steht in Textfarbe mit Haken,
/// „Zu niedrig“ in Stahlblau mit ↓.
///
/// Status kommt aus der Palette im Kontext ([successOf], [infoOf]): Im Sheet
/// und im Anzeigefenster gilt deren Palette der gewählten Welt. Als Text
/// erreichen beide 4,5:1 auf Seite, Panel und Feld, mit „Kontrast erhöhen“
/// 7:1.
abstract final class GainerStatusColors {
  /// „In Ordnung“: Textfarbe der Palette im Kontext.
  static Color successOf(BuildContext context) =>
      GainerDesign.colorsOf(context).primaryText;

  /// „Zu niedrig“: Stahlblau der Palette im Kontext.
  static Color infoOf(BuildContext context) =>
      GainerDesign.colorsOf(context).info;

  /// „In Ordnung“ der Standardwelt.
  ///
  /// Veraltet (R5): Ersatz successOf/infoOf.
  static Color success(Brightness brightness, {bool highContrast = false}) =>
      GainerColors.forBrightness(
        brightness,
        highContrast: highContrast,
      ).primaryText;

  /// „Zu niedrig“ der Standardwelt.
  ///
  /// Veraltet (R5): Ersatz successOf/infoOf.
  static Color info(Brightness brightness, {bool highContrast = false}) =>
      GainerColors.forBrightness(brightness, highContrast: highContrast).info;
}
