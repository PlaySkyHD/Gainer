import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/cupertino.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/ui/core/theme.dart';
import 'package:gainer_mobile/ui/features/training/contrast_tones.dart';

/// Seitenpaletten: Helligkeit und „Kontrast erhöhen“.
const pagePalettes = <String, (Brightness, bool)>{
  'light': (Brightness.light, false),
  'dark': (Brightness.dark, false),
  'lightHighContrast': (Brightness.light, true),
  'darkHighContrast': (Brightness.dark, true),
};

/// Alle Paletten mit „Kontrast erhöhen“, auch die der Sheets.
const allPalettes = <String, (GainerColors, bool)>{
  'light': (GainerColors.light, false),
  'dark': (GainerColors.dark, false),
  'darkElevated': (GainerColors.darkElevated, false),
  'lightHighContrast': (GainerColors.lightHighContrast, true),
  'darkHighContrast': (GainerColors.darkHighContrast, true),
  'darkElevatedHighContrast': (GainerColors.darkElevatedHighContrast, true),
};

/// [child] in der Palette aus [brightness] und [highContrast], wie unter
/// `GainerDesign` in der App; [elevated] wie in einem Sheet. [world] wählt
/// die Farbwelt, etwa Mitternacht für Tönung und Glow (R5 D.6).
Widget inPalette(
  Widget child, {
  required Brightness brightness,
  required bool highContrast,
  bool elevated = false,
  GainerColorWorld world = GainerColorWorlds.standard,
}) => CupertinoApp(
  theme: CupertinoThemeData(brightness: brightness),
  home: Builder(
    builder: (context) => MediaQuery(
      data: MediaQuery.of(context)
          .copyWith(platformBrightness: brightness, highContrast: highContrast),
      child: GainerDesign(
        colorWorld: world,
        child: Builder(
          builder: (context) => CupertinoPageScaffold(
            child: Center(
              child: elevated
                  ? GainerDesign.elevated(context: context, child: child)
                  : child,
            ),
          ),
        ),
      ),
    ),
  ),
);

/// Sichtbare Flächen der Vorfahren von [finder], von innen nach außen.
/// Unsichtbare (etwa die Druck-Hervorhebung in Ruhe) zählen nicht.
Iterable<Color> _fills(WidgetTester tester, Finder finder) sync* {
  for (final box in tester.widgetList(
    find.ancestor(
      of: finder,
      matching: find.byWidgetPredicate(
        (widget) => widget is DecoratedBox || widget is ColoredBox,
      ),
    ),
  )) {
    final color = switch (box) {
      DecoratedBox(decoration: BoxDecoration(:final color?)) => color,
      ColoredBox(:final color) => color,
      _ => null,
    };
    if (color != null && color.a > 0) yield color;
  }
}

/// Füllfarbe der nächsten sichtbaren Fläche um [finder], auch halbtransparent
/// (für [expectReadableOnTint], das sie über Seite und Karte mischt).
Color fillAround(WidgetTester tester, Finder finder) =>
    _fills(tester, finder).firstOrNull ??
    (throw StateError('Keine gefüllte Fläche um $finder'));

/// Tatsächlich sichtbare Farbe unter [finder]: die Flächen bis zur ersten
/// deckenden, halbtransparente darüber gemischt.
Color backdropAround(WidgetTester tester, Finder finder) {
  final layers = <Color>[];
  for (final color in _fills(tester, finder)) {
    layers.add(color);
    if (color.a >= 1) break;
  }
  if (layers.isEmpty || layers.last.a < 1) {
    throw StateError('Keine deckende Fläche um $finder');
  }
  return layers.reversed.reduce((under, over) => Color.alphaBlend(over, under));
}

/// Text in [text] auf der (auch halbtransparenten) Fläche [fill] erreicht
/// 4,5:1, ob die Fläche auf der Seite oder auf einer Karte liegt.
void expectReadableOnTint(
  Color text,
  Color fill,
  GainerColors colors, {
  required String reason,
}) {
  for (final (name, under) in [
    ('Seite', colors.background),
    ('Karte', colors.surface),
  ]) {
    expect(
      contrastRatio(text, Color.alphaBlend(fill, under)),
      greaterThanOrEqualTo(4.5),
      reason: '$reason auf $name',
    );
  }
}

/// Bild eines Bereichs in Gerätepixeln; [at] liest in logischen Punkten.
class Pixels {
  Pixels._(this._bytes, this._width, this._origin, this.ratio);

  final ByteData _bytes;
  final int _width;
  final Offset _origin;

  /// Gerätepixel je Punkt, wie auf dem iPhone 3.
  final double ratio;

  Color at(double x, double y) {
    final px = ((_origin.dx + x) * ratio).floor();
    final py = ((_origin.dy + y) * ratio).floor();
    final i = (py * _width + px) * 4;
    return Color.fromARGB(
      _bytes.getUint8(i + 3),
      _bytes.getUint8(i),
      _bytes.getUint8(i + 1),
      _bytes.getUint8(i + 2),
    );
  }
}

/// Pixel von [finder] (logische Punkte ab dessen oberer linker Ecke) aus dem
/// Bild der nächsten RepaintBoundary darüber, mit Geräte-Auflösung gemalt.
Future<Pixels> pixelsOf(
  WidgetTester tester,
  Finder finder, {
  double ratio = 3,
}) async {
  final boundary = tester.renderObject<RenderRepaintBoundary>(
    find.ancestor(of: finder, matching: find.byType(RepaintBoundary)).first,
  );
  final origin =
      tester.getTopLeft(finder) - boundary.localToGlobal(Offset.zero);
  final (bytes, width) = (await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: ratio);
    final data = await image.toByteData();
    final width = image.width;
    image.dispose();
    return (data!, width);
  }))!;
  return Pixels._(bytes, width, origin, ratio);
}

/// Höchster Kontrast gegen [against] im Fenster ±[dx]/±[dy] um [center]
/// (Gerätepixel für Gerätepixel): Ist eine Linie dort zu sehen, erreicht
/// mindestens ein Pixel die Schwelle.
double maxContrastNear(
  Pixels pixels, {
  required Offset center,
  required Color against,
  double dx = 0,
  double dy = 4,
}) {
  final step = 1 / pixels.ratio;
  var best = 1.0;
  for (var y = center.dy - dy; y <= center.dy + dy; y += step) {
    for (var x = center.dx - dx; x <= center.dx + dx; x += step) {
      best = math.max(best, contrastRatio(pixels.at(x, y), against));
    }
  }
  return best;
}
