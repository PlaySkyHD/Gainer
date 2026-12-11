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

/// Ein Golden je Baustein-Gruppe unter `goldens/display_<name>_light.png`
/// (hell, Textgröße 1). Dunkel und „Kontrast erhöhen“ ändern nur Farben und
/// bekommen kein Bild; Textgröße 2,0 prüft ein Test ohne Bild auf Überlauf.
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
  Future<GlobalKey> pump(WidgetTester tester, {double textScale = 1}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final boundary = GlobalKey();
    await tester.pumpWidget(
      RepaintBoundary(
        key: boundary,
        child: displayHarness(child: build(), textScale: textScale),
      ),
    );
    if (settle) {
      await tester.pumpAndSettle();
    } else {
      await tester.pump();
    }
    if (before != null) await before(tester);
    return boundary;
  }

  testWidgets('$name light', (tester) async {
    final boundary = await pump(tester);
    await expectLater(
      find.byKey(boundary),
      matchesGoldenFile('goldens/display_${name}_light.png'),
    );
    expect(tester.takeException(), isNull);
    if (after != null) await after(tester);
  }, tags: ['golden']);

  testWidgets('$name bei Textgröße 2,0 ohne Überlauf', (tester) async {
    await pump(tester, textScale: 2);
    expect(tester.takeException(), isNull);
    if (after != null) await after(tester);
  });
}
