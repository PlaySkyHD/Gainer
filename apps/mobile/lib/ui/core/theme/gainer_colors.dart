import 'package:flutter/cupertino.dart';

/// Farbrollen der App. Widgets lesen nur Rollen, nie Hex-Werte.
@immutable
final class GainerColors {
  const GainerColors({
    required this.background,
    required this.surface,
    required this.elevatedSurface,
    required this.separator,
    required this.highlight,
    required this.primaryText,
    required this.secondaryText,
    required this.placeholderText,
    required this.accent,
    required this.onAccent,
    required this.warning,
    required this.destructive,
    required this.carbohydrate,
    required this.protein,
    required this.fat,
    required this.segmentTrack,
    required this.segmentThumb,
    required this.accentFill,
    required this.onAccentFill,
  });

  final Color background;
  final Color surface;
  final Color elevatedSurface;
  final Color separator;

  /// Hervorhebung einer gedrückten Zeile, wie bei iOS-Tabellenzellen.
  final Color highlight;
  final Color primaryText;
  final Color secondaryText;
  final Color placeholderText;
  final Color accent;
  final Color onAccent;
  final Color warning;
  final Color destructive;

  /// Makrofarben für Punkt und Balken; Werte und Namen bleiben in Textfarben.
  /// Mit dem Paletten-Validator für Farbfehlsichtigkeit geprüft.
  final Color carbohydrate;
  final Color protein;
  final Color fat;

  /// Spur und Auswahl der Segment-Steuerung: die Auswahl liegt heller auf
  /// der Spur, dunkel als graue Kapsel, hell als weiße.
  final Color segmentTrack;
  final Color segmentThumb;

  /// Fläche gefüllter Hauptknöpfe; dunkel ein tiefes Türkis mit weißer
  /// Schrift wie iOS-Knöpfe im Dunkelmodus, damit große Knöpfe nicht lauter
  /// sind als der Inhalt.
  final Color accentFill;

  /// Schrift auf [accentFill] (Kontrast mindestens 4,5:1).
  final Color onAccentFill;

  static const dark = GainerColors(
    background: Color(0xFF000000),
    surface: Color(0xFF1C1C1E),
    elevatedSurface: Color(0xFF2C2C2E),
    separator: Color(0xFF38383A),
    highlight: Color(0xFF3A3A3C),
    primaryText: Color(0xFFFFFFFF),
    secondaryText: Color(0xFFAEAEB2),
    placeholderText: Color(0xFF636366),
    accent: Color(0xFF45CFDD),
    onAccent: Color(0xFF002A2E),
    warning: Color(0xFFFFA400),
    destructive: Color(0xFFFF453A),
    carbohydrate: Color(0xFF3DBE5A),
    protein: Color(0xFF4C9BFF),
    fat: Color(0xFFFF6FA3),
    segmentTrack: Color(0xFF2C2C2E),
    segmentThumb: Color(0xFF636366),
    accentFill: Color(0xFF127F8A),
    onAccentFill: Color(0xFFFFFFFF),
  );

  /// Dunkle Sheets liegen eine Ebene höher: Fläche wie eine Karte, Zeilen
  /// heller als die Fläche, wie bei iOS.
  static const darkElevated = GainerColors(
    background: Color(0xFF1C1C1E),
    surface: Color(0xFF2C2C2E),
    elevatedSurface: Color(0xFF3A3A3C),
    separator: Color(0xFF444448),
    highlight: Color(0xFF48484A),
    primaryText: Color(0xFFFFFFFF),
    secondaryText: Color(0xFFAEAEB2),
    placeholderText: Color(0xFF6E6E73),
    accent: Color(0xFF45CFDD),
    onAccent: Color(0xFF002A2E),
    warning: Color(0xFFFFA400),
    destructive: Color(0xFFFF453A),
    carbohydrate: Color(0xFF3DBE5A),
    protein: Color(0xFF4C9BFF),
    fat: Color(0xFFFF6FA3),
    segmentTrack: Color(0xFF3A3A3C),
    segmentThumb: Color(0xFF636366),
    accentFill: Color(0xFF127F8A),
    onAccentFill: Color(0xFFFFFFFF),
  );

  static const light = GainerColors(
    background: Color(0xFFF2F2F7),
    surface: Color(0xFFFFFFFF),
    elevatedSurface: Color(0xFFEBEBF0),
    separator: Color(0xFFD8D8DD),
    highlight: Color(0xFFD1D1D6),
    primaryText: Color(0xFF1C1C1E),
    secondaryText: Color(0xFF636366),
    placeholderText: Color(0xFFAEAEB2),
    accent: Color(0xFF00808B),
    onAccent: Color(0xFFFFFFFF),
    warning: Color(0xFFE9651F),
    destructive: Color(0xFFDD2C00),
    carbohydrate: Color(0xFF1E8E3E),
    protein: Color(0xFF2A78D6),
    fat: Color(0xFFD23F7A),
    segmentTrack: Color(0xFFE3E3E8),
    segmentThumb: Color(0xFFFFFFFF),
    accentFill: Color(0xFF00808B),
    onAccentFill: Color(0xFFFFFFFF),
  );

  /// Helle Sheets nutzen dieselben Rollen wie Seiten.
  static const lightElevated = light;

  /// Rollen für eine Ebene über der Seite (Sheets, Dialoge).
  GainerColors get elevated => identical(this, dark) ? darkElevated : this;

  static GainerColors forBrightness(Brightness brightness) =>
      brightness == Brightness.dark ? dark : light;
}
