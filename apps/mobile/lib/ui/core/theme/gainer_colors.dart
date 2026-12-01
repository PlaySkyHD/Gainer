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
    required this.disabledText,
    required this.destructiveFill,
    required this.onDestructiveFill,
    required this.warningFill,
    required this.onWarningFill,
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
  ///
  /// Alle Paletten erfüllen WCAG 2.2 AA (Text 4,5:1, Grafiken 3:1) auf Seite,
  /// Karte und Feld; geprüft in `gainer_contrast_test.dart`.
  final Color accentFill;

  /// Schrift auf [accentFill] (Kontrast mindestens 4,5:1).
  final Color onAccentFill;

  /// Deaktivierte Beschriftungen und Symbole: bewusst blass. WCAG nimmt
  /// inaktive Bedienelemente vom Kontrast aus; Hinweise gehören in
  /// [placeholderText], das 4,5:1 erreicht.
  final Color disabledText;

  /// Volle rote Fläche, etwa beim Wischen zum Löschen, mit
  /// [onDestructiveFill] als Schrift (mindestens 4,5:1).
  final Color destructiveFill;
  final Color onDestructiveFill;

  /// Orange Fläche mit Symbol, etwa „Anhalten“ im Pausentimer wie in der
  /// iOS-Uhr; [onWarningFill] erreicht darauf mindestens 4,5:1.
  final Color warningFill;
  final Color onWarningFill;

  static const dark = GainerColors(
    background: Color(0xFF000000),
    surface: Color(0xFF1C1C1E),
    elevatedSurface: Color(0xFF2C2C2E),
    separator: Color(0xFF38383A),
    highlight: Color(0xFF3A3A3C),
    primaryText: Color(0xFFFFFFFF),
    secondaryText: Color(0xFFAEAEB2),
    placeholderText: Color(0xFF939395),
    accent: Color(0xFF45CFDD),
    onAccent: Color(0xFF002A2E),
    warning: Color(0xFFFFA400),
    destructive: Color(0xFFFF7B73),
    carbohydrate: Color(0xFF3DBE5A),
    protein: Color(0xFF4C9BFF),
    fat: Color(0xFFFF6FA3),
    segmentTrack: Color(0xFF2C2C2E),
    segmentThumb: Color(0xFF636366),
    accentFill: Color(0xFF127F8A),
    onAccentFill: Color(0xFFFFFFFF),
    disabledText: Color(0xFF636366),
    destructiveFill: Color(0xFFC4302B),
    onDestructiveFill: Color(0xFFFFFFFF),
    warningFill: Color(0xFFFFA400),
    onWarningFill: Color(0xFF2A1600),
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
    placeholderText: Color(0xFFA3A3A6),
    accent: Color(0xFF45CFDD),
    onAccent: Color(0xFF002A2E),
    warning: Color(0xFFFFA400),
    destructive: Color(0xFFFF7B73),
    carbohydrate: Color(0xFF3DBE5A),
    protein: Color(0xFF4C9BFF),
    fat: Color(0xFFFF6FA3),
    segmentTrack: Color(0xFF3A3A3C),
    segmentThumb: Color(0xFF636366),
    accentFill: Color(0xFF127F8A),
    onAccentFill: Color(0xFFFFFFFF),
    disabledText: Color(0xFF6E6E73),
    destructiveFill: Color(0xFFC4302B),
    onDestructiveFill: Color(0xFFFFFFFF),
    warningFill: Color(0xFFFFA400),
    onWarningFill: Color(0xFF2A1600),
  );

  static const light = GainerColors(
    background: Color(0xFFF2F2F7),
    surface: Color(0xFFFFFFFF),
    elevatedSurface: Color(0xFFEBEBF0),
    separator: Color(0xFFD8D8DD),
    highlight: Color(0xFFD1D1D6),
    primaryText: Color(0xFF1C1C1E),
    secondaryText: Color(0xFF636366),
    placeholderText: Color(0xFF6A6A70),
    accent: Color(0xFF007680),
    onAccent: Color(0xFFFFFFFF),
    warning: Color(0xFF995C00),
    destructive: Color(0xFFCF1754),
    carbohydrate: Color(0xFF1E8E3E),
    protein: Color(0xFF2A78D6),
    fat: Color(0xFFD23F7A),
    segmentTrack: Color(0xFFE3E3E8),
    segmentThumb: Color(0xFFFFFFFF),
    accentFill: Color(0xFF007680),
    onAccentFill: Color(0xFFFFFFFF),
    disabledText: Color(0xFFAEAEB2),
    destructiveFill: Color(0xFFCF1754),
    onDestructiveFill: Color(0xFFFFFFFF),
    warningFill: Color(0xFFF5891F),
    onWarningFill: Color(0xFF2A1600),
  );

  /// „Kontrast erhöhen“ (iOS-Bedienungshilfen): Fließtext mindestens 7:1,
  /// Platzhalter 4,5:1, Trennlinien 3:1.
  static const lightHighContrast = GainerColors(
    background: Color(0xFFF2F2F7),
    surface: Color(0xFFFFFFFF),
    elevatedSurface: Color(0xFFEBEBF0),
    separator: Color(0xFF9393A1),
    highlight: Color(0xFFC7C7CC),
    primaryText: Color(0xFF1C1C1E),
    secondaryText: Color(0xFF4D4D50),
    placeholderText: Color(0xFF5D5D62),
    accent: Color(0xFF00565E),
    onAccent: Color(0xFFFFFFFF),
    warning: Color(0xFF704300),
    destructive: Color(0xFF9A113E),
    carbohydrate: Color(0xFF1E8E3E),
    protein: Color(0xFF2A78D6),
    fat: Color(0xFFD23F7A),
    segmentTrack: Color(0xFF9393A8),
    segmentThumb: Color(0xFFFFFFFF),
    accentFill: Color(0xFF00565E),
    onAccentFill: Color(0xFFFFFFFF),
    disabledText: Color(0xFF8E8E93),
    destructiveFill: Color(0xFF9A113E),
    onDestructiveFill: Color(0xFFFFFFFF),
    warningFill: Color(0xFF704300),
    onWarningFill: Color(0xFFFFFFFF),
  );

  static const darkHighContrast = GainerColors(
    background: Color(0xFF000000),
    surface: Color(0xFF1C1C1E),
    elevatedSurface: Color(0xFF2C2C2E),
    separator: Color(0xFF757579),
    highlight: Color(0xFF3A3A3C),
    primaryText: Color(0xFFFFFFFF),
    secondaryText: Color(0xFFCBCBCD),
    placeholderText: Color(0xFFB5B5B8),
    accent: Color(0xFF72DBE5),
    onAccent: Color(0xFF002A2E),
    warning: Color(0xFFFFB340),
    destructive: Color(0xFFFFA59F),
    carbohydrate: Color(0xFF3DBE5A),
    protein: Color(0xFF4C9BFF),
    fat: Color(0xFFFF6FA3),
    segmentTrack: Color(0xFF1C1C1E),
    segmentThumb: Color(0xFF757579),
    accentFill: Color(0xFF0E626B),
    onAccentFill: Color(0xFFFFFFFF),
    disabledText: Color(0xFF8E8E93),
    destructiveFill: Color(0xFFB3261E),
    onDestructiveFill: Color(0xFFFFFFFF),
    warningFill: Color(0xFFFFB340),
    onWarningFill: Color(0xFF2A1600),
  );

  static const darkElevatedHighContrast = GainerColors(
    background: Color(0xFF1C1C1E),
    surface: Color(0xFF2C2C2E),
    elevatedSurface: Color(0xFF3A3A3C),
    separator: Color(0xFF74747A),
    highlight: Color(0xFF48484A),
    primaryText: Color(0xFFFFFFFF),
    secondaryText: Color(0xFFCBCBCD),
    placeholderText: Color(0xFFB5B5B8),
    accent: Color(0xFF72DBE5),
    onAccent: Color(0xFF002A2E),
    warning: Color(0xFFFFB340),
    destructive: Color(0xFFFFA59F),
    carbohydrate: Color(0xFF3DBE5A),
    protein: Color(0xFF4C9BFF),
    fat: Color(0xFFFF6FA3),
    segmentTrack: Color(0xFF2C2C2E),
    segmentThumb: Color(0xFF757579),
    accentFill: Color(0xFF0E626B),
    onAccentFill: Color(0xFFFFFFFF),
    disabledText: Color(0xFF8E8E93),
    destructiveFill: Color(0xFFB3261E),
    onDestructiveFill: Color(0xFFFFFFFF),
    warningFill: Color(0xFFFFB340),
    onWarningFill: Color(0xFF2A1600),
  );

  /// Helle Sheets nutzen dieselben Rollen wie Seiten.
  static const lightElevated = light;
  static const lightElevatedHighContrast = lightHighContrast;

  /// Rollen für eine Ebene über der Seite (Sheets, Dialoge).
  GainerColors get elevated => identical(this, dark)
      ? darkElevated
      : identical(this, darkHighContrast)
      ? darkElevatedHighContrast
      : this;

  /// Rollen für Hell oder Dunkel; [highContrast] folgt „Kontrast erhöhen“
  /// in den iOS-Bedienungshilfen.
  static GainerColors forBrightness(
    Brightness brightness, {
    bool highContrast = false,
  }) => switch ((brightness, highContrast)) {
    (Brightness.dark, false) => dark,
    (Brightness.dark, true) => darkHighContrast,
    (Brightness.light, false) => light,
    (Brightness.light, true) => lightHighContrast,
  };
}
