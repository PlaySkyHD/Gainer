import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/ui/core/theme.dart';

/// Rahmen mit Helligkeit, Textskalierung und „Kontrast erhöhen“ wie in der
/// App (CupertinoApp + GainerDesign).
Widget componentHarness({
  required Widget child,
  Brightness brightness = Brightness.light,
  double textScale = 1,
  bool highContrast = false,
  GainerColorWorld world = GainerColorWorlds.standard,
}) {
  return CupertinoApp(
    debugShowCheckedModeBanner: false,
    theme: GainerTheme.forWorld(world, brightness, highContrast: highContrast),
    home: Builder(
      builder: (context) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          platformBrightness: brightness,
          textScaler: TextScaler.linear(textScale),
          highContrast: highContrast,
        ),
        child: GainerDesign(
          colorWorld: world,
          // Die Seitenfarbe kommt aus der Palette unter `GainerDesign`.
          child: Builder(
            builder: (context) => ColoredBox(
              color: GainerDesign.colorsOf(context).background,
              child: Padding(
                padding: const EdgeInsets.all(GainerSpacing.m),
                child: child,
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

/// Ein Golden je Baustein-Zustand: hell, Textgröße 1, unter
/// `goldens/<name>_light.png`. Dunkel und „Kontrast erhöhen“ ändern nur
/// Farben (Kontraste prüft `theme/gainer_contrast_test.dart`) und bekommen
/// kein Bild. [depth] ergänzt Mitternacht dunkel, weil der Stil „Tiefe“ dort
/// Glow und Verlauf zeichnet (`goldens/<name>_mitternacht_dark.png`).
///
/// Dazu ein Widget-Test ohne Bild: Bei Textgröße 2,0 läuft nichts über.
/// [overflowCheck] aus, wenn die Datei Textgrößen schon eigens prüft.
/// [animated] für Motive mit endlos laufender Animation (Spinner): dort wird
/// nur ein Frame gepumpt.
void expectComponentGolden(
  String name,
  Widget Function() build, {
  Size size = const Size(390, 844),
  bool animated = false,
  bool depth = false,
  bool overflowCheck = true,
}) {
  Future<GlobalKey> pump(
    WidgetTester tester, {
    Brightness brightness = Brightness.light,
    double textScale = 1,
    GainerColorWorld world = GainerColorWorlds.standard,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final boundary = GlobalKey();
    await tester.pumpWidget(
      RepaintBoundary(
        key: boundary,
        child: componentHarness(
          child: build(),
          brightness: brightness,
          textScale: textScale,
          world: world,
        ),
      ),
    );
    if (animated) {
      await tester.pump();
    } else {
      await tester.pumpAndSettle();
    }
    return boundary;
  }

  testWidgets('$name light', (tester) async {
    final boundary = await pump(tester);
    await expectLater(
      find.byKey(boundary),
      matchesGoldenFile('goldens/${name}_light.png'),
    );
    expect(tester.takeException(), isNull);
  }, tags: ['golden']);

  if (depth) {
    testWidgets('$name mitternacht_dark', (tester) async {
      final boundary = await pump(
        tester,
        brightness: Brightness.dark,
        world: GainerColorWorlds.mitternacht,
      );
      await expectLater(
        find.byKey(boundary),
        matchesGoldenFile('goldens/${name}_mitternacht_dark.png'),
      );
      expect(tester.takeException(), isNull);
    }, tags: ['golden']);
  }

  if (overflowCheck) {
    testWidgets('$name bei Textgröße 2,0 ohne Überlauf', (tester) async {
      await pump(tester, textScale: 2);
      expect(tester.takeException(), isNull);
    });
  }
}

/// Die Enter-Taste ist die Standardbestätigung der Tastatur; Dialoge dürfen darauf nicht reagieren.
Future<void> pressReturn(WidgetTester tester) =>
    tester.sendKeyEvent(LogicalKeyboardKey.enter);
