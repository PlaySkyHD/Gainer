import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/services/platform/platform_ports.dart';
import 'package:gainer_mobile/ui/core/theme.dart';
import 'package:gainer_mobile/ui/features/cardio/cardio_format.dart';

void main() {
  testWidgets('GainerDesign provides different roles for light and dark', (
    tester,
  ) async {
    late GainerColors colors;
    Widget app() => CupertinoApp(
      builder: (context, child) => GainerDesign(child: child!),
      home: Builder(
        builder: (context) {
          colors = GainerDesign.colorsOf(context);
          return const SizedBox.shrink();
        },
      ),
    );

    tester.platformDispatcher.platformBrightnessTestValue = Brightness.light;
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    await tester.pumpWidget(app());
    expect(colors.background, GainerColors.light.background);

    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    tester.binding.handlePlatformBrightnessChanged();
    await tester.pump();
    expect(colors.background, GainerColors.dark.background);
    expect(colors.background, isNot(GainerColors.light.background));
  });

  testWidgets(
    'a system brightness change keeps the text field value and focus',
    (tester) async {
      tester.platformDispatcher.platformBrightnessTestValue = Brightness.light;
      addTearDown(tester.platformDispatcher.clearAllTestValues);
      final controller = TextEditingController();
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        CupertinoApp(
          builder: (context, child) => GainerDesign(child: child!),
          home: CupertinoPageScaffold(
            child: Center(
              child: CupertinoTextField(
                key: const ValueKey('weight'),
                controller: controller,
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.byKey(const ValueKey('weight')));
      await tester.enterText(find.byKey(const ValueKey('weight')), '82,5');
      await tester.pump();

      tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
      tester.binding.handlePlatformBrightnessChanged();
      await tester.pump();

      expect(controller.text, '82,5');
      final field = tester.widget<EditableText>(find.byType(EditableText));
      expect(field.focusNode.hasFocus, isTrue);
    },
  );

  group('Ebenen', () {
    Widget scoped({
      required Brightness brightness,
      bool highContrast = false,
      required Widget Function(BuildContext context) builder,
    }) => MediaQuery(
      data: MediaQueryData(
        platformBrightness: brightness,
        highContrast: highContrast,
      ),
      child: CupertinoTheme(
        data: GainerTheme.forBrightness(brightness),
        child: GainerDesign(child: Builder(builder: builder)),
      ),
    );

    testWidgets('die Seite trägt die Standardwelt', (tester) async {
      late GainerColorWorld world;
      late GainerLayer layer;
      await tester.pumpWidget(
        scoped(
          brightness: Brightness.dark,
          builder: (context) {
            world = GainerDesign.worldOf(context);
            layer = GainerDesign.layerOf(context);
            return const SizedBox.shrink();
          },
        ),
      );
      expect(world, same(GainerColorWorlds.standard));
      expect(layer, GainerLayer.page);
    });

    testWidgets('elevated nimmt das Sheet der Welt', (tester) async {
      late GainerColors dark;
      late GainerLayer layer;
      await tester.pumpWidget(
        scoped(
          brightness: Brightness.dark,
          builder: (context) => GainerDesign.elevated(
            context: context,
            child: Builder(
              builder: (context) {
                dark = GainerDesign.colorsOf(context);
                layer = GainerDesign.layerOf(context);
                return const SizedBox.shrink();
              },
            ),
          ),
        ),
      );
      expect(dark, same(GainerColors.darkElevated));
      expect(layer, GainerLayer.sheet);

      late GainerColors light;
      await tester.pumpWidget(
        scoped(
          brightness: Brightness.light,
          builder: (context) => GainerDesign.elevated(
            context: context,
            child: Builder(
              builder: (context) {
                light = GainerDesign.colorsOf(context);
                return const SizedBox.shrink();
              },
            ),
          ),
        ),
      );
      expect(light, same(GainerColors.light));
    });

    for (final highContrast in [false, true]) {
      testWidgets('das Anzeigefenster ist bei heller Plattform dunkel '
          '(Kontrast erhöhen: $highContrast)', (tester) async {
        late GainerColors colors;
        late GainerLayer layer;
        late Brightness platform;
        late Brightness? cupertino;
        late Color info;
        late Color success;
        late Color below;
        late Color inZone;
        late Color? textColor;
        await tester.pumpWidget(
          scoped(
            brightness: Brightness.light,
            highContrast: highContrast,
            builder: (context) => GainerDesign.window(
              context: context,
              child: Builder(
                builder: (context) {
                  colors = GainerDesign.colorsOf(context);
                  layer = GainerDesign.layerOf(context);
                  platform = MediaQuery.platformBrightnessOf(context);
                  cupertino = CupertinoTheme.of(context).brightness;
                  textColor = CupertinoTheme.of(context)
                      .textTheme
                      .textStyle
                      .color;
                  final hc = MediaQuery.highContrastOf(context);
                  info = GainerStatusColors.info(platform, highContrast: hc);
                  success = GainerStatusColors.success(
                    platform,
                    highContrast: hc,
                  );
                  below = cardioZoneColor(
                    context,
                    colors,
                    HeartRateZoneState.below,
                  );
                  inZone = cardioZoneColor(
                    context,
                    colors,
                    HeartRateZoneState.inZone,
                  );
                  return const SizedBox.shrink();
                },
              ),
            ),
          ),
        );
        expect(
          colors,
          same(
            highContrast
                ? GainerColors.windowHighContrast
                : GainerColors.window,
          ),
        );
        expect(layer, GainerLayer.window);
        expect(platform, Brightness.dark);
        expect(cupertino, Brightness.dark);
        expect(textColor, colors.primaryText);
        final darkInfo = GainerStatusColors.info(
          Brightness.dark,
          highContrast: highContrast,
        );
        expect(info, darkInfo);
        expect(below, darkInfo);
        expect(
          success,
          GainerStatusColors.success(
            Brightness.dark,
            highContrast: highContrast,
          ),
        );
        expect(inZone, success);
      });
    }

    testWidgets('Text ohne eigene Farbe ist im Fenster hell', (tester) async {
      tester.platformDispatcher.platformBrightnessTestValue = Brightness.light;
      addTearDown(tester.platformDispatcher.clearAllTestValues);
      late Color? outside;
      late Color? inside;
      await tester.pumpWidget(
        CupertinoApp(
          theme: GainerTheme.forBrightness(Brightness.light),
          builder: (context, child) => GainerDesign(child: child!),
          home: Builder(
            builder: (context) {
              outside = DefaultTextStyle.of(context).style.color;
              return GainerDesign.window(
                context: context,
                child: Builder(
                  builder: (context) {
                    inside = DefaultTextStyle.of(context).style.color;
                    return const SizedBox.shrink();
                  },
                ),
              );
            },
          ),
        ),
      );
      expect(outside, GainerColors.light.primaryText);
      expect(inside, GainerColors.window.primaryText);
    });

    testWidgets('Kontrast erhöhen: Cupertino-Text nimmt die HC-Rollen', (
      tester,
    ) async {
      late Color? textColor;
      late Color primary;
      await tester.pumpWidget(
        scoped(
          brightness: Brightness.light,
          highContrast: true,
          builder: (context) {
            textColor = CupertinoTheme.of(context).textTheme.textStyle.color;
            primary = CupertinoTheme.of(context).primaryColor;
            return const SizedBox.shrink();
          },
        ),
      );
      expect(textColor, GainerColors.lightHighContrast.primaryText);
      expect(primary, GainerColors.lightHighContrast.accent);
    });
  });

  group('Status und Stil aus dem Kontext (R5 B.5)', () {
    Widget inWorld(
      GainerColorWorld world,
      Brightness brightness,
      Widget Function(BuildContext context) builder,
    ) => MediaQuery(
      data: MediaQueryData(platformBrightness: brightness),
      child: GainerDesign(
        colorWorld: world,
        child: Builder(builder: builder),
      ),
    );

    testWidgets('Mitternacht dunkel: Erfolg ist die eigene Textfarbe', (
      tester,
    ) async {
      late Color success;
      late Color info;
      late GainerWorldStyle style;
      await tester.pumpWidget(
        inWorld(GainerColorWorlds.mitternacht, Brightness.dark, (context) {
          success = GainerStatusColors.successOf(context);
          info = GainerStatusColors.infoOf(context);
          style = GainerDesign.styleOf(context);
          return const SizedBox.shrink();
        }),
      );
      expect(success, const Color(0xFFF2F5FA));
      expect(success, isNot(GainerColors.dark.primaryText));
      expect(info, const Color(0xFFA6BED6));
      expect(style, GainerWorldStyle.depthDark);
    });

    testWidgets('im Fenster bei heller Plattform gilt die Fenster-Info', (
      tester,
    ) async {
      late Color info;
      late Color success;
      await tester.pumpWidget(
        inWorld(
          GainerColorWorlds.signal,
          Brightness.light,
          (context) => GainerDesign.window(
            context: context,
            child: Builder(
              builder: (context) {
                info = GainerStatusColors.infoOf(context);
                success = GainerStatusColors.successOf(context);
                return const SizedBox.shrink();
              },
            ),
          ),
        ),
      );
      expect(info, const Color(0xFFA6BED6));
      expect(success, GainerColors.window.primaryText);
    });

    testWidgets('Statusfassade zeigt auf die Standardwelt', (tester) async {
      expect(
        GainerStatusColors.info(Brightness.dark, highContrast: true),
        const Color(0xFFC4EAFC),
      );
      expect(
        GainerStatusColors.success(Brightness.light),
        GainerColors.light.primaryText,
      );
    });
  });
}
