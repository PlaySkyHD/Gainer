/// Farbmathematik der Prüfregeln aus Spec 3.5, 1:1 aus dem Prüfskript
/// `graphit_palettes.py` mit `colorlib.py` übernommen: WCAG-Kontrast,
/// 8-bit-Mischung, HSV-Farbton, Machado 2009 (Schwere 1,0) und OKLab.
/// Ohne Abhängigkeit außer `dart:ui`-Farben, damit die Tests dieselben Zahlen
/// liefern wie das Skript.
library;

import 'dart:math' as math;

import 'package:flutter/painting.dart';

double _linear(double channel) => channel <= 0.04045
    ? channel / 12.92
    : math.pow((channel + 0.055) / 1.055, 2.4).toDouble();

/// Relative Luminanz nach WCAG 2.x (`colorlib.lum`).
double luminance(Color color) =>
    0.2126 * _linear(color.r) +
    0.7152 * _linear(color.g) +
    0.0722 * _linear(color.b);

/// WCAG-Kontrastverhältnis (`colorlib.cr`).
double contrast(Color a, Color b) {
  final la = luminance(a);
  final lb = luminance(b);
  final lighter = math.max(la, lb);
  final darker = math.min(la, lb);
  return (lighter + .05) / (darker + .05);
}

/// Rundet wie Pythons `round` (Hälften zur geraden Zahl).
int _roundHalfEven(double value) {
  final floor = value.floorToDouble();
  final rest = value - floor;
  final base = floor.toInt();
  if (rest > .5) return base + 1;
  if (rest < .5) return base;
  return base.isEven ? base : base + 1;
}

/// [foreground] zu [alpha] über [background], je Kanal auf 8 bit gerundet
/// (`colorlib.blend`, wie `Color.alphaBlend` mit deckendem Ergebnis).
/// Gedrückte Taste: `blend8(pressShade, fill, .08)` entspricht
/// `Color.lerp(fill, pressShade, .08)`.
Color blend8(Color foreground, Color background, double alpha) {
  int channel(double f, double b) =>
      _roundHalfEven((alpha * f + (1 - alpha) * b) * 255).clamp(0, 255);
  return Color.fromARGB(
    255,
    channel(foreground.r, background.r),
    channel(foreground.g, background.g),
    channel(foreground.b, background.b),
  );
}

/// Abstand zweier HSV-Farbtöne in Grad (`colorlib.hue_dist`).
double hueDistance(Color a, Color b) {
  final distance =
      (HSVColor.fromColor(a).hue - HSVColor.fromColor(b).hue).abs() % 360;
  return distance > 180 ? 360 - distance : distance;
}

/// Farbfehlsichtigkeit nach Machado, Oliveira und Fernandes 2009, Schwere 1,0.
enum ColorVision { normal, protan, deutan, tritan }

const _machado = <ColorVision, List<List<double>>>{
  ColorVision.protan: [
    [0.152286, 1.052583, -0.204868],
    [0.114503, 0.786281, 0.099216],
    [-0.003882, -0.048116, 1.051998],
  ],
  ColorVision.deutan: [
    [0.367322, 0.860646, -0.227968],
    [0.280085, 0.672501, 0.047413],
    [-0.011820, 0.042940, 0.968881],
  ],
  ColorVision.tritan: [
    [1.255528, -0.076749, -0.178779],
    [-0.078411, 0.930809, 0.147602],
    [0.004733, 0.691367, 0.303900],
  ],
};

List<double> _simulate(Color color, ColorVision vision) {
  final linear = [_linear(color.r), _linear(color.g), _linear(color.b)];
  final matrix = _machado[vision];
  if (matrix == null) return linear;
  return [
    for (var i = 0; i < 3; i++)
      (matrix[i][0] * linear[0] +
              matrix[i][1] * linear[1] +
              matrix[i][2] * linear[2])
          .clamp(0.0, 1.0),
  ];
}

double _cbrt(double value) => math.pow(math.max(value, 0), 1 / 3).toDouble();

/// OKLab einer Farbe, wie sie [vision] sieht (`colorlib.oklab`).
(double, double, double) oklab(
  Color color, [
  ColorVision vision = ColorVision.normal,
]) {
  final [r, g, b] = _simulate(color, vision);
  final l = _cbrt(0.4122214708 * r + 0.5363325363 * g + 0.0514459929 * b);
  final m = _cbrt(0.2119034982 * r + 0.6806995451 * g + 0.1073969566 * b);
  final s = _cbrt(0.0883024619 * r + 0.2817188376 * g + 0.6299787005 * b);
  return (
    0.2104542553 * l + 0.7936177850 * m - 0.0040720468 * s,
    1.9779984951 * l - 2.4285922050 * m + 0.4505937099 * s,
    0.0259040371 * l + 0.7827717662 * m - 0.8086757660 * s,
  );
}

/// Euklidischer OKLab-Abstand (`colorlib.de`).
double deltaE(Color a, Color b, [ColorVision vision = ColorVision.normal]) {
  final (l1, a1, b1) = oklab(a, vision);
  final (l2, a2, b2) = oklab(b, vision);
  return math.sqrt(
    math.pow(l1 - l2, 2) + math.pow(a1 - a2, 2) + math.pow(b1 - b2, 2),
  );
}

/// Kleinster Abstand über normale Sicht, Protan, Deutan und Tritan
/// (`colorlib.de_min`).
({double distance, ColorVision vision}) deltaEMin(Color a, Color b) {
  var best = (distance: double.infinity, vision: ColorVision.normal);
  for (final vision in ColorVision.values) {
    final distance = deltaE(a, b, vision);
    if (distance < best.distance) best = (distance: distance, vision: vision);
  }
  return best;
}

/// OKLCH: Helligkeit, Chroma und Farbton in Grad (`colorlib.oklch`).
({double lightness, double chroma, double hue}) oklch(Color color) {
  final (l, a, b) = oklab(color);
  return (
    lightness: l,
    chroma: math.sqrt(a * a + b * b),
    hue: (math.atan2(b, a) * 180 / math.pi) % 360,
  );
}

/// `#RRGGBB` einer deckenden Farbe, für lesbare Fehlermeldungen.
String hex(Color color) =>
    '#${(color.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}';

/// Farbe aus `#RRGGBB`.
Color parseHex(String value) =>
    Color(0xFF000000 | int.parse(value.substring(1), radix: 16));
