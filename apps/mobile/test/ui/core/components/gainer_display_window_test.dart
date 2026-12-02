import 'dart:ui' show ImageFilter;

import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/ui/core/components/gainer_display_window.dart';
import 'package:gainer_mobile/ui/core/theme.dart';

import '../theme/color_math.dart';
import 'display_harness.dart';

Future<BuildContext> _pump(
  WidgetTester tester, {
  Brightness brightness = Brightness.light,
  bool highContrast = false,
}) async {
  late BuildContext inner;
  await tester.pumpWidget(
    displayHarness(
      brightness: brightness,
      highContrast: highContrast,
      padding: EdgeInsets.zero,
      child: Align(
        alignment: Alignment.bottomCenter,
        child: GainerDisplayWindow(
          child: Builder(
            builder: (context) {
              inner = context;
              return const SizedBox(height: 60, child: Text('1:24'));
            },
          ),
        ),
      ),
    ),
  );
  return inner;
}

BoxDecoration _surface(WidgetTester tester) => tester
    .widgetList<DecoratedBox>(
      find.descendant(
        of: find.byType(GainerDisplayWindow),
        matching: find.byType(DecoratedBox),
      ),
    )
    .map((box) => box.decoration)
    .whereType<BoxDecoration>()
    .firstWhere((decoration) => decoration.border != null);

void main() {
  for (final brightness in Brightness.values) {
    for (final highContrast in [false, true]) {
      testWidgets('Fensterpalette bei Plattform ${brightness.name}'
          '${highContrast ? ' mit Kontrast erhöhen' : ''}', (tester) async {
        final inner = await _pump(
          tester,
          brightness: brightness,
          highContrast: highContrast,
        );
        final window = highContrast
            ? GainerColors.windowHighContrast
            : GainerColors.window;
        expect(GainerDesign.colorsOf(inner), same(window));
        expect(GainerDesign.layerOf(inner), GainerLayer.window);
        expect(MediaQuery.platformBrightnessOf(inner), Brightness.dark);

        // Fläche `background` zu 96 %, 1-px-Kante, Radius 20.
        final surface = _surface(tester);
        expect(surface.color, window.background.withValues(alpha: 0.96));
        expect(surface.border, Border.all(color: window.edge));
        expect(surface.borderRadius, BorderRadius.circular(GainerRadii.window));

        // Text auf dem Fenster über der Seite (Spec 3.5).
        final page = GainerColors.forBrightness(
          brightness,
          highContrast: highContrast,
        ).background;
        final fill = blend8(window.background, page, 0.96);
        expect(contrast(window.primaryText, fill), greaterThanOrEqualTo(7));
        expect(
          contrast(window.secondaryText, fill),
          greaterThanOrEqualTo(highContrast ? 7 : 4.5),
        );
        expect(contrast(window.signal, fill), greaterThanOrEqualTo(3));
      });
    }
  }

  testWidgets('Schatten der Seite, Unschärfe 20, Rand 10 pt', (tester) async {
    for (final brightness in Brightness.values) {
      await _pump(tester, brightness: brightness);
      final shadow = tester
          .widgetList<DecoratedBox>(
            find.descendant(
              of: find.byType(GainerDisplayWindow),
              matching: find.byType(DecoratedBox),
            ),
          )
          .map((box) => box.decoration)
          .whereType<BoxDecoration>()
          .firstWhere((decoration) => decoration.boxShadow != null);
      expect(shadow.boxShadow, GainerShadows.floating(brightness));
    }
    // Oben schwebend fällt der Schatten nach unten.
    for (final brightness in Brightness.values) {
      await tester.pumpWidget(
        displayHarness(
          brightness: brightness,
          padding: EdgeInsets.zero,
          child: const Align(
            alignment: Alignment.topCenter,
            child: GainerDisplayWindow(top: true, child: SizedBox(height: 44)),
          ),
        ),
      );
      final shadow = tester
          .widgetList<DecoratedBox>(
            find.descendant(
              of: find.byType(GainerDisplayWindow),
              matching: find.byType(DecoratedBox),
            ),
          )
          .map((box) => box.decoration)
          .whereType<BoxDecoration>()
          .firstWhere((decoration) => decoration.boxShadow != null);
      expect(shadow.boxShadow, GainerShadows.floatingTop(brightness));
      expect(shadow.boxShadow!.single.offset, const Offset(0, 10));
    }
    await _pump(tester);
    final blur = tester.widget<BackdropFilter>(find.byType(BackdropFilter));
    expect(blur.filter, ImageFilter.blur(sigmaX: 20, sigmaY: 20));
    final window = tester.getRect(find.byType(GainerDisplayWindow));
    final surface = tester.getRect(find.byType(BackdropFilter));
    expect(surface.left - window.left, 10);
    expect(window.right - surface.right, 10);
  });

  testWidgets('Text ohne eigene Farbe steht hell auf dem Fenster', (
    tester,
  ) async {
    await _pump(tester);
    final style = DefaultTextStyle.of(tester.element(find.text('1:24'))).style;
    expect(style.color, GainerColors.window.primaryText);
  });
}
