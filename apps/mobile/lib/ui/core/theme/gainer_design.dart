import 'package:flutter/cupertino.dart';

import 'gainer_colors.dart';

/// Stellt die Farbrollen passend zur aktuellen System-Helligkeit bereit.
/// Ohne Vorfahr-Widget leitet `colorsOf` die Rollen aus dem `CupertinoTheme` ab.
class GainerDesign extends StatelessWidget {
  const GainerDesign({required this.child, super.key});

  final Widget child;

  static GainerColors colorsOf(BuildContext context) {
    final scope = context
        .dependOnInheritedWidgetOfExactType<_GainerDesignScope>();
    if (scope != null) return scope.colors;
    return GainerColors.forBrightness(
      CupertinoTheme.of(context).brightness ?? Brightness.light,
      highContrast: MediaQuery.maybeHighContrastOf(context) ?? false,
    );
  }

  /// Symbolgröße im Inhalt, die wie SF Symbols mit der Textgröße wächst
  /// (höchstens um den Faktor 1,75). Leisten und Tableiste bleiben fest.
  static double glyph(BuildContext context, double size) {
    final scale = MediaQuery.textScalerOf(context).scale(17) / 17;
    return size * scale.clamp(1.0, 1.75);
  }

  /// Gibt [child] die Rollen der nächsthöheren Ebene, etwa im Sheet:
  /// dunkel sind Fläche und Zeilen dort heller als auf der Seite.
  static Widget elevated({
    required BuildContext context,
    required Widget child,
  }) => _GainerDesignScope(colors: colorsOf(context).elevated, child: child);

  @override
  Widget build(BuildContext context) {
    final brightness = MediaQuery.platformBrightnessOf(context);
    // „Kontrast erhöhen“ in den iOS-Bedienungshilfen schaltet auf die
    // kontrastreichen Rollen, auch für Cupertino-Bausteine.
    final highContrast = MediaQuery.highContrastOf(context);
    final colors = GainerColors.forBrightness(
      brightness,
      highContrast: highContrast,
    );
    final scope = _GainerDesignScope(colors: colors, child: child);
    if (!highContrast) return scope;
    return CupertinoTheme(
      data: CupertinoTheme.of(context).copyWith(
        primaryColor: colors.accent,
        primaryContrastingColor: colors.onAccent,
        textTheme: CupertinoTheme.of(context).textTheme.copyWith(
          primaryColor: colors.accent,
          actionTextStyle: CupertinoTheme.of(context).textTheme.actionTextStyle
              .copyWith(color: colors.accent),
        ),
      ),
      child: scope,
    );
  }
}

class _GainerDesignScope extends InheritedWidget {
  const _GainerDesignScope({required this.colors, required super.child});

  final GainerColors colors;

  @override
  bool updateShouldNotify(_GainerDesignScope oldWidget) =>
      colors != oldWidget.colors;
}
