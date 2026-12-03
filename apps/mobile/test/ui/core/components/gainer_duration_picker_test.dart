import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/ui/core/components/components.dart';
import 'package:gainer_mobile/ui/core/theme.dart';

import 'component_harness.dart';

Finder _preset(int seconds) =>
    find.byKey(ValueKey('gainer-duration-preset-$seconds'));

Future<void> _pumpPicker(
  WidgetTester tester, {
  required List<Duration> presets,
  Duration value = const Duration(minutes: 3),
  ValueChanged<Duration>? onChanged,
  String? caption,
  double textScale = 1,
}) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    componentHarness(
      textScale: textScale,
      child: SingleChildScrollView(
        child: GainerDurationPicker(
          value: value,
          caption: caption,
          presets: presets,
          onChanged: onChanged ?? (_) {},
        ),
      ),
    ),
  );
}

void main() {
  group('GainerDurationPicker', () {
    testWidgets('zeigt die Dauer nach der Uhr-Regel ohne Einheit darunter', (
      tester,
    ) async {
      await _pumpPicker(tester, presets: const []);
      expect(find.text('3:00'), findsOneWidget);
      // „3:00“ ist neben Minus und Plus eindeutig; keine Beschriftung.
      expect(find.text('Minuten'), findsNothing);
    });

    testWidgets('eine Beschriftung unter dem Wert lässt sich setzen', (
      tester,
    ) async {
      await _pumpPicker(tester, presets: const [], caption: 'Minuten');
      expect(find.text('Minuten'), findsOneWidget);
    });

    for (final scale in [1.0, 1.3, 2.0]) {
      testWidgets(
        'sechs Vorgaben stehen in drei gleichen Spalten, Textgröße $scale',
        (tester) async {
          Duration? chosen;
          await _pumpPicker(
            tester,
            textScale: scale,
            onChanged: (value) => chosen = value,
            presets: const [
              Duration(minutes: 1),
              Duration(minutes: 2),
              Duration(minutes: 3),
              Duration(minutes: 4),
              Duration(minutes: 5),
              Duration(minutes: 10),
            ],
          );
          expect(tester.takeException(), isNull);
          const seconds = [60, 120, 180, 240, 300, 600];
          final rects = [for (final s in seconds) tester.getRect(_preset(s))];
          for (final rect in rects) {
            expect(
              rect.width,
              moreOrLessEquals(rects.first.width, epsilon: 0.5),
            );
          }
          expect(rects[1].top, rects[0].top);
          expect(rects[2].top, rects[0].top);
          expect(rects[3].top, greaterThan(rects[0].bottom - 1));
          expect(rects[3].left, moreOrLessEquals(rects[0].left, epsilon: 0.5));
          expect(rects[5].top, rects[3].top);

          // Alle Beschriftungen gleich groß, auch „10:00“ neben „1:00“.
          final short = tester.getRect(find.text('1:00'));
          final long = tester.getRect(find.text('10:00'));
          expect(long.height, moreOrLessEquals(short.height, epsilon: 0.01));

          await tester.tap(_preset(600));
          expect(chosen, const Duration(minutes: 10));
        },
      );

      testWidgets('vier Vorgaben stehen in einer Reihe, Textgröße $scale', (
        tester,
      ) async {
        await _pumpPicker(
          tester,
          textScale: scale,
          presets: const [
            Duration(seconds: 30),
            Duration(minutes: 1),
            Duration(seconds: 90),
            Duration(minutes: 2),
          ],
        );
        expect(tester.takeException(), isNull);
        final rects = [
          for (final s in [30, 60, 90, 120]) tester.getRect(_preset(s)),
        ];
        // Kein Umbruch 3 + 1.
        for (final rect in rects) {
          expect(rect.top, rects.first.top);
          expect(rect.width, moreOrLessEquals(rects.first.width, epsilon: 0.5));
        }
      });
    }
  });

  group('GainerStepperButton', () {
    Future<List<int>> pumpStepper(
      WidgetTester tester, {
      required bool repeatOnHold,
    }) async {
      final steps = <int>[];
      await tester.pumpWidget(
        componentHarness(
          child: Center(
            child: GainerStepperButton(
              icon: CupertinoIcons.plus,
              text: '+15',
              unit: 's',
              semanticLabel: '15 Sekunden mehr',
              repeatOnHold: repeatOnHold,
              onStep: () => steps.add(steps.length),
            ),
          ),
        ),
      );
      return steps;
    }

    testWidgets('wiederholt beim Halten standardmäßig', (tester) async {
      final steps = await pumpStepper(tester, repeatOnHold: true);
      final gesture = await tester.startGesture(
        tester.getCenter(find.byType(GainerStepperButton)),
      );
      await tester.pump(const Duration(milliseconds: 1500));
      await gesture.up();
      await tester.pump();
      expect(steps.length, greaterThan(3));
    });

    testWidgets('ohne Wiederholen zählt langes Halten genau einen Schritt', (
      tester,
    ) async {
      final steps = await pumpStepper(tester, repeatOnHold: false);
      final gesture = await tester.startGesture(
        tester.getCenter(find.byType(GainerStepperButton)),
      );
      await tester.pump(const Duration(milliseconds: 1500));
      expect(steps, isEmpty);
      await gesture.up();
      await tester.pump();
      expect(steps, hasLength(1));

      await tester.tap(find.byType(GainerStepperButton));
      await tester.pump();
      expect(steps, hasLength(2));
    });

    testWidgets('Standard 44 pt; mit size 52 eine Fenstertaste mit '
        '„−15 s“ auf einer Zeile', (tester) async {
      Future<void> pump({double? size}) => tester.pumpWidget(
        componentHarness(
          child: Center(
            child: GainerStepperButton(
              icon: CupertinoIcons.minus,
              text: '−15 s',
              semanticLabel: '15 Sekunden weniger',
              size: size,
              onStep: () {},
            ),
          ),
        ),
      );

      await pump();
      expect(
        tester.getSize(find.byType(GainerStepperButton)),
        const Size.square(44),
      );

      await pump(size: 52);
      // Die Fläche wächst animiert (AnimatedContainer).
      await tester.pumpAndSettle();
      expect(
        tester.getSize(find.byType(GainerStepperButton)),
        const Size.square(52),
      );
      final label = find.text('−15 s');
      final style = tester.widget<Text>(label).style!;
      // Eine Zeile: höchstens so hoch wie eine Zeile der Schrift.
      expect(
        tester.getSize(label).height,
        lessThan(style.fontSize! * (style.height ?? 1.4) + 2),
      );
      final face = tester.widget<AnimatedContainer>(
        find.descendant(
          of: find.byType(GainerStepperButton),
          matching: find.byType(AnimatedContainer),
        ),
      );
      final decoration = face.decoration! as BoxDecoration;
      expect(
        decoration.borderRadius,
        BorderRadius.circular(GainerRadii.windowKey),
      );
    });
  });
}
