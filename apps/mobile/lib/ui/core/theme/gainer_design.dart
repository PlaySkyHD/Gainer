import 'package:flutter/cupertino.dart';

import 'gainer_color_world.dart';
import 'gainer_color_worlds.dart';
import 'gainer_colors.dart';
import 'gainer_cupertino_theme.dart';
import 'gainer_world_style.dart';

/// Ebene, deren Palette gerade gilt (Spec 3.7).
enum GainerLayer {
  /// Seite.
  page,

  /// Sheet über der Seite; dunkel eine Stufe heller.
  sheet,

  /// Anzeigefenster: in Hell und Dunkel dunkel.
  window,
}

/// Stellt die Farbrollen der gewählten Farbwelt passend zur aktuellen
/// Helligkeit und „Kontrast erhöhen“ bereit. Ohne Vorfahr-Widget leitet
/// `colorsOf` die Rollen der Standardwelt aus dem `CupertinoTheme` ab.
class GainerDesign extends StatelessWidget {
  const GainerDesign({
    required this.child,
    this.colorWorld = GainerColorWorlds.standard,
    super.key,
  });

  final GainerColorWorld colorWorld;
  final Widget child;

  static GainerColors colorsOf(BuildContext context) =>
      _scopeOf(context)?.colors ?? _fallback(context).page;

  /// Stil der Palette im Kontext (R5 B.3): im Sheet der der Sheet-Palette,
  /// im Anzeigefenster der der Fensterpalette.
  static GainerWorldStyle styleOf(BuildContext context) =>
      colorsOf(context).style;

  /// Gewählte Farbwelt; ohne Vorfahr-Widget die Standardwelt.
  static GainerColorWorld worldOf(BuildContext context) =>
      _scopeOf(context)?.world ?? GainerColorWorlds.standard;

  /// Ebene, deren Palette gerade gilt.
  static GainerLayer layerOf(BuildContext context) =>
      _scopeOf(context)?.layer ?? GainerLayer.page;

  /// Symbolgröße im Inhalt, die wie SF Symbols mit der Textgröße wächst
  /// (höchstens um den Faktor 1,75). Leisten und Tableiste bleiben fest.
  static double glyph(BuildContext context, double size) {
    final scale = MediaQuery.textScalerOf(context).scale(17) / 17;
    return size * scale.clamp(1.0, 1.75);
  }

  /// Gibt [child] die Rollen der nächsthöheren Ebene, etwa im Sheet:
  /// dunkel sind Fläche und Zeilen dort heller als auf der Seite. Sheets im
  /// Anzeigefenster laufen nicht hierüber, sondern über den Sheet-Rahmen.
  static Widget elevated({
    required BuildContext context,
    required Widget child,
  }) {
    final scope = _scopeOf(context);
    final world = scope?.world ?? GainerColorWorlds.standard;
    final set = scope?.set ?? _fallback(context);
    return _GainerDesignScope(
      world: world,
      set: set,
      layer: GainerLayer.sheet,
      colors: set.sheet,
      child: child,
    );
  }

  /// Gibt [child] die Rollen des Anzeigefensters (Pausenleiste,
  /// Pausentimer, minimiertes Training, Bestätigung): in Hell und Dunkel
  /// dieselbe dunkle Palette, mit „Kontrast erhöhen“ die HC-Fassung.
  ///
  /// Setzt auch `CupertinoTheme` und `MediaQuery.platformBrightness` auf
  /// dunkel, damit Cupertino-Bausteine im Fenster dunkel zeichnen;
  /// Statusfarben kommen aus der Fensterpalette (`GainerStatusColors.infoOf`).
  static Widget window({required BuildContext context, required Widget child}) {
    final scope = _scopeOf(context);
    final world = scope?.world ?? GainerColorWorlds.standard;
    final media = MediaQuery.maybeOf(context) ?? const MediaQueryData();
    final colors = world.window(highContrast: media.highContrast);
    return MediaQuery(
      data: media.copyWith(platformBrightness: Brightness.dark),
      child: CupertinoTheme(
        data: gainerCupertinoTheme(colors, Brightness.dark),
        // Text ohne eigene Farbe erbt sonst die Tinte der hellen Seite.
        child: DefaultTextStyle.merge(
          style: TextStyle(color: colors.primaryText),
          child: _GainerDesignScope(
            world: world,
            set: scope?.set ?? _fallback(context),
            layer: GainerLayer.window,
            colors: colors,
            child: child,
          ),
        ),
      ),
    );
  }

  /// Gibt [child] die Seitenpalette der Farbwelt [world] in [brightness],
  /// unabhängig von der gewählten Welt und Helligkeit der App: für
  /// Vorschauen wie auf der Seite „Darstellung“ (Spec 8.3). „Kontrast
  /// erhöhen“ gilt wie in der App.
  ///
  /// Setzt wie [window] auch `CupertinoTheme`,
  /// `MediaQuery.platformBrightness` und die Textfarbe, damit Statusfarben,
  /// Sheets und Text ohne eigene Farbe der Vorschau folgen.
  static Widget preview({
    required GainerColorWorld world,
    required Brightness brightness,
    required Widget child,
  }) =>
      _GainerDesignPreview(world: world, brightness: brightness, child: child);

  static _GainerDesignScope? _scopeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_GainerDesignScope>();

  /// Paletten der Standardwelt nach dem `CupertinoTheme`, wenn kein
  /// `GainerDesign` darüber liegt (einzelne Bausteine in Tests).
  static GainerPaletteSet _fallback(BuildContext context) =>
      GainerColorWorlds.standard.palettes(
        CupertinoTheme.of(context).brightness ?? Brightness.light,
        highContrast: MediaQuery.maybeHighContrastOf(context) ?? false,
      );

  @override
  Widget build(BuildContext context) {
    final brightness = MediaQuery.platformBrightnessOf(context);
    // „Kontrast erhöhen“ in den iOS-Bedienungshilfen schaltet auf die
    // kontrastreichen Rollen, auch für Cupertino-Bausteine.
    final highContrast = MediaQuery.highContrastOf(context);
    final set = colorWorld.palettes(brightness, highContrast: highContrast);
    final scope = _GainerDesignScope(
      world: colorWorld,
      set: set,
      layer: GainerLayer.page,
      colors: set.page,
      child: child,
    );
    if (!highContrast) return scope;
    return CupertinoTheme(
      data: gainerCupertinoTheme(set.page, brightness),
      child: scope,
    );
  }
}

/// Vorschau einer Farbwelt in fester Helligkeit, siehe
/// [GainerDesign.preview].
class _GainerDesignPreview extends StatelessWidget {
  const _GainerDesignPreview({
    required this.world,
    required this.brightness,
    required this.child,
  });

  final GainerColorWorld world;
  final Brightness brightness;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.maybeOf(context) ?? const MediaQueryData();
    final set = world.palettes(brightness, highContrast: media.highContrast);
    return MediaQuery(
      data: media.copyWith(platformBrightness: brightness),
      child: CupertinoTheme(
        data: gainerCupertinoTheme(set.page, brightness),
        child: DefaultTextStyle.merge(
          style: TextStyle(color: set.page.primaryText),
          child: _GainerDesignScope(
            world: world,
            set: set,
            layer: GainerLayer.page,
            colors: set.page,
            child: child,
          ),
        ),
      ),
    );
  }
}

class _GainerDesignScope extends InheritedWidget {
  const _GainerDesignScope({
    required this.world,
    required this.set,
    required this.layer,
    required this.colors,
    required super.child,
  });

  final GainerColorWorld world;
  final GainerPaletteSet set;
  final GainerLayer layer;
  final GainerColors colors;

  @override
  bool updateShouldNotify(_GainerDesignScope oldWidget) =>
      colors != oldWidget.colors ||
      world != oldWidget.world ||
      layer != oldWidget.layer ||
      set != oldWidget.set;
}
