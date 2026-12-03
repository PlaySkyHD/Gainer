import 'package:flutter/cupertino.dart';

import '../theme.dart';

/// Auswahl heißt Fläche + Rahmen (R5 D.7): Fläche `selectionFill`, Rahmen
/// 1,5 pt `selectionFrame`, innen gezeichnet, damit die Form ihre Größe
/// behält; Inhalt in Textfarbe 600. Gilt für Tab, Chip, Segment,
/// Kalendertag, Monats- und Jahreswahl sowie Zeit- und Dauerwahl.
///
/// In Graphit hell und Iris ist die Fläche das Feld und der Rahmen
/// Textfarbe, in Graphit dunkel das Feld mit Limette-Rahmen, in Mitternacht
/// dunkel eine Mint-Tönung mit Mint-Rahmen, hell das Feld mit Rahmen
/// `#08705D`. Die Auswahl ist ohne Farbe am Rahmen (≥ 3:1)
/// erkennbar. Umkehrung bleibt nur für Schalter, Initialen-Quadrat,
/// Auswahlquadrat der Farbwelt und die aktuelle Satznummer der Kurzansicht.
abstract final class GainerSelection {
  /// Breite des Rahmens.
  static const frameWidth = 1.5;

  /// Rahmen als Vordergrund einer Form. Nicht gewählt bleibt er da, nur
  /// durchsichtig: so blendet die Auswahl über, statt zu springen.
  static BoxDecoration frame(
    GainerColors colors, {
    required bool selected,
    required BorderRadius radius,
  }) => BoxDecoration(
    border: Border.all(
      color: selected
          ? colors.selectionFrame
          : colors.selectionFrame.withValues(alpha: 0),
      width: frameWidth,
    ),
    borderRadius: radius,
  );
}
