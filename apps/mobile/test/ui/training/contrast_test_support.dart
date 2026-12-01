import 'package:flutter/cupertino.dart';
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
/// `GainerDesign` in der App; [elevated] wie in einem Sheet.
Widget inPalette(
  Widget child, {
  required Brightness brightness,
  required bool highContrast,
  bool elevated = false,
}) => CupertinoApp(
  theme: CupertinoThemeData(brightness: brightness),
  home: Builder(
    builder: (context) => MediaQuery(
      data: MediaQuery.of(context)
          .copyWith(platformBrightness: brightness, highContrast: highContrast),
      child: GainerDesign(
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

/// Füllfarbe der nächsten Fläche um [finder].
Color fillAround(WidgetTester tester, Finder finder) {
  for (final box in tester.widgetList<DecoratedBox>(
    find.ancestor(of: finder, matching: find.byType(DecoratedBox)),
  )) {
    if (box.decoration case BoxDecoration(:final color?)) return color;
  }
  throw StateError('Keine gefüllte Fläche um $finder');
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
