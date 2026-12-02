import 'package:flutter/cupertino.dart';

/// Radien in pt (Spec 5.2). Bedienelemente sind Rechtecke mit Radius 6 bis
/// 14, Werkzeugtasten 44 × 44 mit Radius 12; Haken sind Quadrate.
abstract final class GainerRadii {
  /// Panel, Kachel, Listenabschnitt (auch mit nur einer Zeile).
  static const double panel = 12;

  /// Bisheriger Name für [panel].
  static const double card = panel;

  /// Sheets oben.
  static const double sheet = 24;

  /// Eingabe, Satzfeld, Suchfeld.
  static const double field = 8;

  /// Gewichtsanzeige im Check-in.
  static const double readoutField = 10;

  /// Taste (56 hoch).
  static const double key = 12;

  /// Kopftaste (36 hoch).
  static const double headerKey = 8;

  /// Werkzeugtaste 44 × 44.
  static const double toolKey = 12;

  /// Tasten im Anzeigefenster (52 × 52).
  static const double windowKey = 14;

  /// Chip (36 hoch).
  static const double chip = 8;

  /// Satznummer 26 × 26.
  static const double setLabel = 6;

  /// Satz-Haken 40 × 40.
  static const double check = 8;

  /// Tableiste.
  static const double tabBar = 18;

  /// Gewählter Tab (66 × 50).
  static const double tabSelection = 12;

  /// Pausenleiste, minimiertes Training; die Bestätigung nutzt 12.
  static const double window = 20;

  /// Skalenspur 8 pt (Leitskala).
  static const double scale = 2;

  /// Skalenspur 4 pt (Makro- und Segmentskala).
  static const double scaleSmall = 1;

  /// Rahmen des Aktionssymbols (20 × 20).
  static const double actionGlyph = 5;

  /// Pillenform für Altfälle.
  @Deprecated('Tasten statt Pillen: key, headerKey oder chip. Entfernung in Z.')
  static const BorderRadius pill = BorderRadius.all(Radius.circular(999));

  /// Mischte Größe und Form.
  @Deprecated(
    'GainerSizes.toolKey mit GainerRadii.toolKey nutzen. Entfernung in Z.',
  )
  static const double iconButtonDiameter = 44;
}

/// Feste Größen in pt (Spec 5.2).
abstract final class GainerSizes {
  /// Mindest-Trefferfläche.
  static const double minHit = 44;
  static const double toolKey = 44;
  static const double key = 56;
  static const double headerKey = 36;
  static const double chip = 36;
  static const double windowKey = 52;

  /// Satzzeile: Höhe, Feld, Satznummer und Haken mit Trefferflächen.
  static const double setRow = 52;
  static const double setField = 42;
  static const double setLabel = 26;
  static const double setLabelHit = 44;
  static const double setCheck = 40;
  static const double setCheckHit = 52;

  /// Breite der Spalten für Satznummer und Haken.
  static const double setSide = 52;

  static const double tabBar = 62;
  static const Size tabSelection = Size(66, 50);

  /// Aktionssymbol (Rahmen 20 × 20).
  static const double actionGlyph = 20;

  /// Zeiger der Skalen: 2 pt breit, 16 hoch auf der Leitskala (Spur 8),
  /// 12 auf Makro- und Segmentskala (Spur 4), 22 auf der Waage.
  static const double needleWidth = 2;
  static const double needleHeight = 16;
  static const double needleHeightSmall = 12;
  static const double scaleNeedleHeight = 22;

  /// Mindestüberstand des Zeigers über die Spur je Seite.
  static const double needleOverhang = 4;

  /// Teilstrich der Leitskala und sein Abstand unter der Spur.
  static const Size tick = Size(1, 5);
  static const double tickGap = 2;
}

/// Abstände in pt.
abstract final class GainerSpacing {
  static const double xxs = 4;
  static const double xs = 8;
  static const double s = 12;

  /// Seitenrand.
  static const double m = 16;

  /// Abschnitt.
  static const double l = 24;

  /// Abstand zwischen Panels.
  static const double panelGap = 10;

  /// Innenabstand eines Panels.
  static const EdgeInsets panelPadding = EdgeInsets.fromLTRB(16, 14, 16, 16);

  /// Abstand zwischen Satzzeilen.
  static const double setGap = 6;
}
