import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/ui/core/theme.dart';

/// Farbwelten im Einsatz (Spec 3.7, 8.3, 12.3 T2): `GainerDesign.preview`
/// zeigt eine fremde Welt in fester Helligkeit, etwa auf der Seite
/// „Darstellung“.
void main() {
  group('GainerDesign.preview', () {
    late BuildContext inside;
    late BuildContext outside;

    Future<void> pumpPreview(
      WidgetTester tester, {
      GainerColorWorld world = GainerColorWorlds.mint,
      Brightness brightness = Brightness.dark,
      bool highContrast = false,
      Widget Function(Widget child)? wrapInside,
    }) async {
      Widget probe() => Builder(
        builder: (context) {
          inside = context;
          return const SizedBox.square(dimension: 10);
        },
      );
      await tester.pumpWidget(
        CupertinoApp(
          theme: GainerTheme.light,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
              platformBrightness: Brightness.light,
              highContrast: highContrast,
            ),
            child: GainerDesign(child: child!),
          ),
          home: Builder(
            builder: (context) {
              outside = context;
              return Center(
                child: GainerDesign.preview(
                  world: world,
                  brightness: brightness,
                  child: wrapInside?.call(probe()) ?? probe(),
                ),
              );
            },
          ),
        ),
      );
    }

    testWidgets('liefert die Seitenpalette der fremden Welt und Helligkeit', (
      tester,
    ) async {
      await pumpPreview(tester);

      final mintDark = GainerColorWorlds.mint.palettes(Brightness.dark);
      expect(GainerDesign.colorsOf(inside), same(mintDark.page));
      expect(GainerDesign.colorsOf(inside).signal, const Color(0xFF3DF2A0));
      expect(GainerDesign.worldOf(inside), same(GainerColorWorlds.mint));
      expect(GainerDesign.layerOf(inside), GainerLayer.page);
    });

    testWidgets('setzt Helligkeit für Cupertino, Statusfarben und Text', (
      tester,
    ) async {
      await pumpPreview(tester);

      expect(MediaQuery.platformBrightnessOf(inside), Brightness.dark);
      expect(CupertinoTheme.brightnessOf(inside), Brightness.dark);
      expect(
        GainerStatusColors.info(MediaQuery.platformBrightnessOf(inside)),
        GainerStatusColors.info(Brightness.dark),
      );
      expect(
        DefaultTextStyle.of(inside).style.color,
        GainerColorWorlds.mint.palettes(Brightness.dark).page.primaryText,
      );
    });

    testWidgets('folgt „Kontrast erhöhen“', (tester) async {
      await pumpPreview(tester, highContrast: true);

      final colors = GainerDesign.colorsOf(inside);
      expect(
        colors,
        same(
          GainerColorWorlds.mint
              .palettes(Brightness.dark, highContrast: true)
              .page,
        ),
      );
      expect(colors.signal, const Color(0xFF6FF7BA));
      expect(colors.signalEdge, colors.primaryText);
    });

    testWidgets('helle Vorschau in einer dunklen App', (tester) async {
      await pumpPreview(
        tester,
        world: GainerColorWorlds.iris,
        brightness: Brightness.light,
      );

      final colors = GainerDesign.colorsOf(inside);
      expect(
        colors,
        same(GainerColorWorlds.iris.palettes(Brightness.light).page),
      );
      expect(colors.signal, const Color(0xFFB08CFC));
      // Hell trägt das Signal eine Tintenkontur.
      expect(colors.signalEdge, colors.primaryText);
      expect(MediaQuery.platformBrightnessOf(inside), Brightness.light);
    });

    testWidgets('Sheet und Anzeigefenster in der Vorschau bleiben in der '
        'fremden Welt', (tester) async {
      late BuildContext sheet;
      late BuildContext window;
      await pumpPreview(
        tester,
        wrapInside: (child) => Builder(
          builder: (context) => Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              child,
              GainerDesign.elevated(
                context: context,
                child: Builder(
                  builder: (context) {
                    sheet = context;
                    return const SizedBox.square(dimension: 10);
                  },
                ),
              ),
              GainerDesign.window(
                context: context,
                child: Builder(
                  builder: (context) {
                    window = context;
                    return const SizedBox.square(dimension: 10);
                  },
                ),
              ),
            ],
          ),
        ),
      );

      expect(
        GainerDesign.colorsOf(sheet),
        same(GainerColorWorlds.mint.palettes(Brightness.dark).sheet),
      );
      expect(
        GainerDesign.colorsOf(window),
        same(GainerColorWorlds.mint.window()),
      );
    });

    testWidgets('außerhalb der Vorschau gilt weiter die App', (tester) async {
      await pumpPreview(tester);

      expect(GainerDesign.colorsOf(outside), same(GainerColors.light));
      expect(GainerDesign.worldOf(outside), same(GainerColorWorlds.signal));
      expect(MediaQuery.platformBrightnessOf(outside), Brightness.light);
    });
  });
}
