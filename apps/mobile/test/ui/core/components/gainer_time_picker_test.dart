import 'package:flutter/cupertino.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/ui/core/components/components.dart';
import 'package:gainer_mobile/ui/core/theme.dart';

import 'component_harness.dart';

Widget _picker({
  required bool suggestion,
  required ValueChanged<int> onChanged,
  VoidCallback? onCompleted,
}) => CupertinoApp(
  home: CupertinoPageScaffold(
    child: Center(
      child: GainerTimeOfDayPicker(
        minuteOfDay: 23 * 60,
        minuteStep: 5,
        suggestion: suggestion,
        onChanged: onChanged,
        onCompleted: onCompleted,
      ),
    ),
  ),
);

void main() {
  testWidgets('ein Vorschlag lässt sich mit einem Tipp übernehmen', (
    tester,
  ) async {
    final changes = <int>[];
    var completed = 0;
    await tester.pumpWidget(
      _picker(
        suggestion: true,
        onChanged: changes.add,
        onCompleted: () => completed++,
      ),
    );

    await tester.tap(find.text('23:00 übernehmen'));
    await tester.pump();

    expect(changes, [23 * 60]);
    expect(completed, 1);
  });

  testWidgets('ohne Vorschlag gibt es nichts zu übernehmen', (tester) async {
    await tester.pumpWidget(_picker(suggestion: false, onChanged: (_) {}));
    expect(find.byKey(const ValueKey('gainer-time-accept')), findsNothing);
  });

  group('Graphit', () {
    Widget harnessPicker({bool suggestion = false}) => componentHarness(
      child: SingleChildScrollView(
        child: GainerTimeOfDayPicker(
          minuteOfDay: 23 * 60,
          minuteStep: 5,
          suggestion: suggestion,
          onChanged: (_) {},
        ),
      ),
    );

    testWidgets('Stunde und Minute zeigen den Druck beim Aufsetzen und '
        'wechseln erst beim Loslassen; Abbrechen nimmt ihn zurück', (
      tester,
    ) async {
      await tester.pumpWidget(harnessPicker());
      const colors = GainerColors.light;
      final hour = find.byKey(const ValueKey('gainer-time-hour'));
      final minute = find.byKey(const ValueKey('gainer-time-minute'));
      // Gezeichnete Fläche der großen Anzeige.
      Color face(Finder part) =>
          (tester
                      .widget<DecoratedBox>(
                        find
                            .descendant(
                              of: part,
                              matching: find.byType(DecoratedBox),
                            )
                            .first,
                      )
                      .decoration
                  as BoxDecoration)
              .color!;
      final pressedMinute = Color.alphaBlend(
        GainerPressFeedback.pressedOverlay(colors.pressShade, 1),
        colors.elevatedSurface,
      );
      expect(face(minute), colors.elevatedSurface);

      var gesture = await tester.startGesture(tester.getCenter(minute));
      await tester.pump(kPressTimeout);
      await tester.pumpAndSettle();
      expect(face(minute), isSameColorAs(pressedMinute));
      expect(face(hour), colors.selectionFill);

      await gesture.cancel();
      await tester.pumpAndSettle();
      expect(face(minute), colors.elevatedSurface);
      expect(face(hour), colors.selectionFill);

      gesture = await tester.startGesture(tester.getCenter(minute));
      await tester.pump(kPressTimeout);
      expect(face(hour), colors.selectionFill);
      await gesture.up();
      await tester.pumpAndSettle();
      expect(face(minute), colors.selectionFill);
      expect(face(hour), colors.elevatedSurface);
    });

    testWidgets('gedrückte Werkzeugtaste dunkelt zum Druckschatten ab', (
      tester,
    ) async {
      await tester.pumpWidget(harnessPicker());
      const colors = GainerColors.light;
      final stepper = find.byType(GainerStepperButton).first;
      final gesture = await tester.startGesture(tester.getCenter(stepper));
      await tester.pump(kPressTimeout);
      final face =
          tester
                  .widget<AnimatedContainer>(
                    find.descendant(
                      of: stepper,
                      matching: find.byType(AnimatedContainer),
                    ),
                  )
                  .decoration!
              as BoxDecoration;
      expect(
        face.color,
        Color.lerp(colors.elevatedSurface, colors.pressShade, 0.08),
      );
      await gesture.up();
      await tester.pumpAndSettle();
    });
  });
}
