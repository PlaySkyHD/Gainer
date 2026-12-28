import 'package:flutter/cupertino.dart';

/// Farbrollen des Jahresrückblicks, in allen Farbwelten sowie in Hell und
/// Dunkel gleich (Spec „Eigene Farben des Jahresrückblicks“).
abstract final class GainerYearReviewColors {
  static const ink = Color(0xFF14130F);

  /// Tinte mit „Kontrast erhöhen“.
  static const inkHighContrast = Color(0xFF000000);
  static const night = Color(0xFF0E0C09);
  static const paper = Color(0xFFF2EEE6);
  static const lime = Color(0xFFCCF82F);
  static const orange = Color(0xFFFF7A3D);
  static const blue = Color(0xFF6EA0FF);
  static const yellow = Color(0xFFFFC247);
  static const pink = Color(0xFFE879D9);
  static const darkGreen = Color(0xFF1F3D2B);
}

/// Fläche einer Karte mit den Farben, die darauf stehen.
enum YearReviewSurface {
  night(GainerYearReviewColors.night, isDark: true),
  paper(GainerYearReviewColors.paper),
  lime(GainerYearReviewColors.lime),
  orange(GainerYearReviewColors.orange),
  blue(GainerYearReviewColors.blue),
  yellow(GainerYearReviewColors.yellow),
  pink(GainerYearReviewColors.pink),
  darkGreen(GainerYearReviewColors.darkGreen, isDark: true);

  const YearReviewSurface(this.background, {this.isDark = false});

  final Color background;
  final bool isDark;

  /// Text und Zeichnung auf [background].
  Color foreground({bool highContrast = false}) {
    if (isDark) return GainerYearReviewColors.paper;
    return highContrast
        ? GainerYearReviewColors.inkHighContrast
        : GainerYearReviewColors.ink;
  }

  /// [foreground] passend zu „Kontrast erhöhen“ im Kontext.
  Color foregroundOf(BuildContext context) =>
      foreground(highContrast: MediaQuery.highContrastOf(context));

  /// Hervorhebung auf dunklen Flächen; auf hellen gilt die Tinte.
  Color accentOf(BuildContext context) =>
      isDark ? GainerYearReviewColors.lime : foregroundOf(context);
}
