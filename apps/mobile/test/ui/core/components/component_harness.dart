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

/// Golden-Varianten je Komponente: hell, dunkel und Textskalierung 2.0.
const goldenVariants = <({String suffix, Brightness brightness, double scale})>[
  (suffix: 'light', brightness: Brightness.light, scale: 1),
  (suffix: 'dark', brightness: Brightness.dark, scale: 1),
  (suffix: 'text_scale_2', brightness: Brightness.light, scale: 2),
];

/// Golden-Varianten der Graphit-Bausteine (Spec 6.3): hell, dunkel, hell und
/// dunkel mit „Kontrast erhöhen“ sowie Textskalierung 2.0.
const graphitGoldenVariants =
    <({String suffix, Brightness brightness, double scale, bool highContrast})>[
      (
        suffix: 'light',
        brightness: Brightness.light,
        scale: 1,
        highContrast: false,
      ),
      (
        suffix: 'dark',
        brightness: Brightness.dark,
        scale: 1,
        highContrast: false,
      ),
      (
        suffix: 'light_hc',
        brightness: Brightness.light,
        scale: 1,
        highContrast: true,
      ),
      (
        suffix: 'dark_hc',
        brightness: Brightness.dark,
        scale: 1,
        highContrast: true,
      ),
      (
        suffix: 'text_scale_2',
        brightness: Brightness.light,
        scale: 2,
        highContrast: false,
      ),
    ];

/// Golden-Varianten der R5-Bausteine: [graphitGoldenVariants] und
/// zusätzlich Mitternacht dunkel (Stil „Tiefe“).
final r5GoldenVariants =
    <
      ({
        String suffix,
        Brightness brightness,
        double scale,
        bool highContrast,
        GainerColorWorld world,
      })
    >[
      for (final variant in graphitGoldenVariants)
        (
          suffix: variant.suffix,
          brightness: variant.brightness,
          scale: variant.scale,
          highContrast: variant.highContrast,
          world: GainerColorWorlds.standard,
        ),
      (
        suffix: 'mitternacht_dark',
        brightness: Brightness.dark,
        scale: 1,
        highContrast: false,
        world: GainerColorWorlds.mitternacht,
      ),
    ];

/// Wie [expectGraphitGoldenVariants], aber mit [r5GoldenVariants].
void expectR5GoldenVariants(
  String name,
  Widget Function() build, {
  Size size = const Size(390, 844),
}) {
  for (final variant in r5GoldenVariants) {
    testWidgets('$name ${variant.suffix}', (tester) async {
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
            brightness: variant.brightness,
            textScale: variant.scale,
            highContrast: variant.highContrast,
            world: variant.world,
          ),
        ),
      );
      await tester.pumpAndSettle();
      await expectLater(
        find.byKey(boundary),
        matchesGoldenFile('goldens/${name}_${variant.suffix}.png'),
      );
      expect(tester.takeException(), isNull);
    }, tags: ['golden']);
  }
}

/// Wie [expectGoldenVariants], aber mit [graphitGoldenVariants].
void expectGraphitGoldenVariants(
  String name,
  Widget Function() build, {
  Size size = const Size(390, 844),
}) {
  for (final variant in graphitGoldenVariants) {
    testWidgets('$name ${variant.suffix}', (tester) async {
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
            brightness: variant.brightness,
            textScale: variant.scale,
            highContrast: variant.highContrast,
          ),
        ),
      );
      await tester.pumpAndSettle();
      await expectLater(
        find.byKey(boundary),
        matchesGoldenFile('goldens/${name}_${variant.suffix}.png'),
      );
      expect(tester.takeException(), isNull);
    }, tags: ['golden']);
  }
}

/// `animated` für Motive mit endlos laufender Animation (Spinner): dort wird nur ein Frame gepumpt.
void expectGoldenVariants(
  String name,
  Widget Function() build, {
  Size size = const Size(390, 844),
  bool animated = false,
}) {
  for (final variant in goldenVariants) {
    testWidgets('$name ${variant.suffix}', (tester) async {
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
            brightness: variant.brightness,
            textScale: variant.scale,
          ),
        ),
      );
      if (animated) {
        await tester.pump();
      } else {
        await tester.pumpAndSettle();
      }
      await expectLater(
        find.byKey(boundary),
        matchesGoldenFile('goldens/${name}_${variant.suffix}.png'),
      );
      expect(tester.takeException(), isNull);
    }, tags: ['golden']);
  }
}

/// Die Enter-Taste ist die Standardbestätigung der Tastatur; Dialoge dürfen darauf nicht reagieren.
Future<void> pressReturn(WidgetTester tester) =>
    tester.sendKeyEvent(LogicalKeyboardKey.enter);
