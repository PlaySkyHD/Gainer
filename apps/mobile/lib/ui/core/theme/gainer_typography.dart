import 'dart:math' as math;

import 'package:flutter/cupertino.dart';

import 'gainer_fonts.dart';

const _sans = GainerFonts.sans;
const _mono = GainerFonts.mono;

/// Schriftrollen ohne Farbe; die Farbe kommt aus `GainerColors`.
/// Größen sind logische Pixel und werden von Dynamic Type skaliert.
///
/// Die alten Namen behalten Größe und Gewicht, nur die Familie wechselt auf
/// Geist (Spec 4.2). Die neuen Rollen tragen Zeilenhöhe und Laufweite; die
/// Bereiche stellen in ihren Paketen auf sie um.
abstract final class GainerTypography {
  static const largeTitle = TextStyle(
    inherit: false,
    fontFamily: _sans,
    fontSize: 34,
    fontWeight: FontWeight.w700,
  );
  static const title = TextStyle(
    inherit: false,
    fontFamily: _sans,
    fontSize: 17,
    fontWeight: FontWeight.w600,
  );
  static const cardTitle = TextStyle(
    inherit: false,
    fontFamily: _sans,
    fontSize: 17,
    fontWeight: FontWeight.w600,
  );
  static const body = TextStyle(
    inherit: false,
    fontFamily: _sans,
    fontSize: 17,
    fontWeight: FontWeight.w400,
  );

  /// Werte im Text, mit Ziffern fester Breite.
  static const value = TextStyle(
    inherit: false,
    fontFamily: _sans,
    fontSize: 17,
    fontWeight: FontWeight.w400,
    fontFeatures: [FontFeature.tabularFigures()],
  );
  static const label = TextStyle(
    inherit: false,
    fontFamily: _sans,
    fontSize: 13,
    fontWeight: FontWeight.w400,
  );
  static const caption = TextStyle(
    inherit: false,
    fontFamily: _sans,
    fontSize: 12,
    fontWeight: FontWeight.w400,
  );

  /// Countdown und Trainingszeit in Geist Mono: Die Anzeige springt nicht.
  static const timer = TextStyle(
    inherit: false,
    fontFamily: _mono,
    fontSize: 17,
    fontWeight: FontWeight.w600,
    fontFeatures: [FontFeature.tabularFigures()],
  );

  // Neue Rollen (Spec 4.2).

  /// Seitentitel „Übersicht“ (über `GainerScaffold`).
  static const display = TextStyle(
    inherit: false,
    fontFamily: _sans,
    fontSize: 30,
    height: 34 / 30,
    fontWeight: FontWeight.w600,
    letterSpacing: -0.6,
  );

  /// Trainingstitel wie „Ganzkörper A“.
  static const titleLarge = TextStyle(
    inherit: false,
    fontFamily: _sans,
    fontSize: 24,
    height: 28 / 24,
    fontWeight: FontWeight.w600,
    letterSpacing: -0.24,
  );

  /// Übungsname wie „Bankdrücken“.
  static const titleMedium = TextStyle(
    inherit: false,
    fontFamily: _sans,
    fontSize: 19,
    height: 24 / 19,
    fontWeight: FontWeight.w600,
  );

  /// Sheet-Titel und Zeilentitel (wie [title], mit Zeilenhöhe).
  static const headline = TextStyle(
    inherit: false,
    fontFamily: _sans,
    fontSize: 17,
    height: 22 / 17,
    fontWeight: FontWeight.w600,
  );

  /// Tasten (56 hoch).
  static const button = TextStyle(
    inherit: false,
    fontFamily: _sans,
    fontSize: 17,
    height: 22 / 17,
    fontWeight: FontWeight.w600,
  );

  /// Kopftasten (36 hoch) und Chips.
  static const buttonCompact = TextStyle(
    inherit: false,
    fontFamily: _sans,
    fontSize: 16,
    height: 20 / 16,
    fontWeight: FontWeight.w600,
  );

  /// „zuletzt 82,5 kg · gestern“, Übungsliste unter dem Titel.
  static const meta = TextStyle(
    inherit: false,
    fontFamily: _sans,
    fontSize: 15,
    height: 20 / 15,
    fontWeight: FontWeight.w400,
  );

  /// „noch 60 g“, „kcal übrig“, Fußnoten und zu lange Abschnittsköpfe.
  static const footnote = TextStyle(
    inherit: false,
    fontFamily: _sans,
    fontSize: 13,
    height: 18 / 13,
    fontWeight: FontWeight.w500,
  );

  /// Tableiste; skaliert nicht mit der Textgröße.
  static const tabLabel = TextStyle(
    inherit: false,
    fontFamily: _sans,
    fontSize: 11,
    height: 13 / 11,
    fontWeight: FontWeight.w600,
  );

  /// Kennung in Versalien über `GainerKennung`, etwa „SATZ 3 VON 3“.
  static const kennung = TextStyle(
    inherit: false,
    fontFamily: _mono,
    fontSize: 12,
    height: 16 / 12,
    fontWeight: FontWeight.w500,
    letterSpacing: 0.72,
  );

  /// Gewicht im Check-in.
  static const readoutHero = TextStyle(
    inherit: false,
    fontFamily: _mono,
    fontSize: 64,
    height: 1,
    fontWeight: FontWeight.w600,
  );

  /// „kcal übrig“, Gewicht auf der Karte, Restpause.
  static const readoutXL = TextStyle(
    inherit: false,
    fontFamily: _mono,
    fontSize: 44,
    height: 1,
    fontWeight: FontWeight.w600,
  );

  /// Leitzahl im Kalorienbogen („1.136“, R5 D.1).
  static const readoutL = TextStyle(
    inherit: false,
    fontFamily: _mono,
    fontSize: 36,
    height: 1,
    fontWeight: FontWeight.w600,
  );

  /// Eingetragene Satzwerte, Kacheln.
  static const readoutM = TextStyle(
    inherit: false,
    fontFamily: _mono,
    fontSize: 22,
    height: 26 / 22,
    fontWeight: FontWeight.w600,
  );

  /// Vorwerte als Platzhalter in der Satzzeile, in `placeholderText`.
  static const readoutMPlaceholder = TextStyle(
    inherit: false,
    fontFamily: _mono,
    fontSize: 22,
    height: 26 / 22,
    fontWeight: FontWeight.w400,
  );

  /// „1.264 kcal gegessen“, „2.400 kcal Ziel“; skaliert voll.
  static const readoutS = TextStyle(
    inherit: false,
    fontFamily: _mono,
    fontSize: 17,
    height: 22 / 17,
    fontWeight: FontWeight.w600,
  );

  /// Skalen-Endbeschriftung „2.400 Ziel“, Zahlen der Waage.
  static const scaleLabel = TextStyle(
    inherit: false,
    fontFamily: _mono,
    fontSize: 11,
    height: 13 / 11,
    fontWeight: FontWeight.w500,
  );

  /// Einheit neben einer Anzeige („kg“, „kcal“): 40 % der Zahl, mindestens
  /// 11 pt, Geist Mono 500, auf der Grundlinie der Zahl. Farbe
  /// `secondaryText`.
  static TextStyle unit(TextStyle readout) => TextStyle(
    inherit: false,
    fontFamily: _mono,
    fontSize: math.max(11, (readout.fontSize ?? 17) * 0.4),
    fontWeight: FontWeight.w500,
  );
}
