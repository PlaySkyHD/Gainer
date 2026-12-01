/// Farbtöne, die Bereiche aus den Rollen mischen (getönte Etiketten,
/// Diagrammstufen, ruhige Markierungen). Sie entstehen aus der Palette und
/// halten WCAG 2.2 AA in jeder Palette: Text auf Tönung 4,5:1, Grafiken
/// 3:1, mit „Kontrast erhöhen“ 4,5:1. Geprüft in `contrast_tones_test.dart`.
library;

import 'dart:math' as math;

import 'package:flutter/cupertino.dart';

import '../../core/theme.dart';

/// WCAG-2.x-Kontrastverhältnis aus der relativen Luminanz.
double contrastRatio(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  final lighter = la > lb ? la : lb;
  final darker = la > lb ? lb : la;
  return (lighter + .05) / (darker + .05);
}

/// Mindestkontrast für Grafiken und Bedienränder (WCAG 1.4.11); mit
/// „Kontrast erhöhen“ wie Text.
double graphicContrast({required bool highContrast}) =>
    highContrast ? 4.5 : 3.0;

/// Erste Farbe auf dem Weg [path] (Teilstrecken linear gemischt), die gegen
/// den Anfang des Wegs (bzw. gegen alle Farben in [against]) mindestens
/// [ratio] erreicht; sonst das Ende des Wegs.
Color toneAtContrast(List<Color> path, double ratio, {List<Color>? against}) {
  assert(path.length >= 2, 'Ein Weg braucht Anfang und Ende.');
  const steps = 256;
  final bases = against ?? [path.first];
  final segments = path.length - 1;
  for (var step = 1; step <= steps; step++) {
    final position = segments * step / steps;
    final index = position.floor().clamp(0, segments - 1);
    final tone = Color.lerp(path[index], path[index + 1], position - index)!;
    if (bases.every((base) => contrastRatio(tone, base) >= ratio)) {
      return tone;
    }
  }
  return path.last;
}

/// [count] Stufen auf dem Weg [path], gleichmäßig im Kontrast zum Anfang
/// verteilt: die erste erreicht [first], die letzte ist das Ende des Wegs.
List<Color> contrastRamp(
  List<Color> path, {
  required double first,
  required int count,
}) {
  if (count == 1) return [toneAtContrast(path, first)];
  final last = contrastRatio(path.last, path.first);
  return [
    for (var level = 0; level < count; level++)
      level == count - 1
          ? path.last
          : toneAtContrast(
              path,
              first * math.pow(last / first, level / (count - 1)),
            ),
  ];
}

/// Tiefster Ton einer Akzentskala: hell dunkler, dunkel heller als der
/// Akzent, damit Stufen auch dort unterscheidbar bleiben, wo der Akzent
/// selbst nur knapp über der Fläche liegt.
Color deepAccent(GainerColors colors) =>
    Color.lerp(colors.accent, colors.primaryText, .4)!;

/// Deckende Fläche eines getönten Etiketts in [role] (Akzent, Warnung, Rot):
/// die Rolle zu 10 % über der Karte. Text in [role] erreicht darauf
/// 4,5:1, egal ob das Etikett auf Karte oder Seite liegt.
Color roleTint(GainerColors colors, Color role) =>
    Color.alphaBlend(role.withValues(alpha: .10), colors.surface);

/// Ruhige Grafik, die gerade noch sicher zu sehen ist (leerer Auswahlkreis,
/// Marker „nichts erfasst“): Sekundärtext so weit zur Fläche hin gemischt,
/// dass er auf Seite und Karte die Grafik-Schwelle hält.
Color quietGraphic(GainerColors colors, {required bool highContrast}) =>
    _quietGraphics.putIfAbsent(
      (colors, highContrast),
      () => toneAtContrast(
        [colors.surface, colors.secondaryText],
        graphicContrast(highContrast: highContrast),
        against: [colors.background, colors.surface],
      ),
    );

/// Je Palette einmal gerechnet; Listen bauen den Kreis für jede Zeile.
final _quietGraphics = <(GainerColors, bool), Color>{};
