import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/ui/core/theme.dart';

/// Rahmen für die b2-Bausteine (Tasten, Anzeigen, Skalen, Fenster) mit
/// „Kontrast erhöhen“. Anders als `componentHarness` liegen Helligkeit,
/// Textgröße und `GainerDesign` im `builder` der App: So erreichen sie auch
/// das Root-Overlay, in dem die Bestätigung steht.
Widget displayHarness({
  required Widget child,
  Brightness brightness = Brightness.light,
  bool highContrast = false,
  double textScale = 1,
  bool disableAnimations = false,
  EdgeInsetsGeometry padding = const EdgeInsets.all(GainerSpacing.m),
  GainerColorWorld world = GainerColorWorlds.standard,
}) {
  return CupertinoApp(
    debugShowCheckedModeBanner: false,
    theme: GainerTheme.forWorld(world, brightness, highContrast: highContrast),
    builder: (context, navigator) => MediaQuery(
      data: MediaQuery.of(context).copyWith(
        platformBrightness: brightness,
        highContrast: highContrast,
        disableAnimations: disableAnimations,
        textScaler: TextScaler.linear(textScale),
      ),
      child: GainerDesign(colorWorld: world, child: navigator!),
    ),
    home: Builder(
      builder: (context) => ColoredBox(
        color: GainerDesign.colorsOf(context).background,
        child: Padding(padding: padding, child: child),
      ),
    ),
  );
}

/// Abnahme-Varianten der Bausteine (Spec 6.3): Hell, Dunkel, Hell HC,
/// Dunkel HC und Textgröße 2,0.
const displayVariants =
    <({String suffix, Brightness brightness, bool highContrast, double scale})>[
      (
        suffix: 'light',
        brightness: Brightness.light,
        highContrast: false,
        scale: 1,
      ),
      (
        suffix: 'dark',
        brightness: Brightness.dark,
        highContrast: false,
        scale: 1,
      ),
      (
        suffix: 'light_hc',
        brightness: Brightness.light,
        highContrast: true,
        scale: 1,
      ),
      (
        suffix: 'dark_hc',
        brightness: Brightness.dark,
        highContrast: true,
        scale: 1,
      ),
      (
        suffix: 'text_scale_2',
        brightness: Brightness.light,
        highContrast: false,
        scale: 2,
      ),
    ];

/// Ein Golden je Variante unter `goldens/display_<name>_<variante>.png`.
/// [after] läuft nach dem Vergleich, etwa um Timer auslaufen zu lassen.
/// Ohne [settle] wird nur ein Bild gepumpt (endlose Spinner).
void expectDisplayGoldens(
  String name,
  Widget Function() build, {
  Size size = const Size(390, 640),
  bool settle = true,
  Future<void> Function(WidgetTester tester)? before,
  Future<void> Function(WidgetTester tester)? after,
}) {
  for (final variant in displayVariants) {
    testWidgets('$name ${variant.suffix}', (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final boundary = GlobalKey();
      await tester.pumpWidget(
        RepaintBoundary(
          key: boundary,
          child: displayHarness(
            child: build(),
            brightness: variant.brightness,
            highContrast: variant.highContrast,
            textScale: variant.scale,
          ),
        ),
      );
      if (settle) {
        await tester.pumpAndSettle();
      } else {
        await tester.pump();
      }
      if (before != null) await before(tester);
      await expectLater(
        find.byKey(boundary),
        matchesGoldenFile('goldens/display_${name}_${variant.suffix}.png'),
      );
      expect(tester.takeException(), isNull);
      if (after != null) await after(tester);
    }, tags: ['golden']);
  }
}
