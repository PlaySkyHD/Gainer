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

  testWidgets('Schritte nennen ihre Einheit', (tester) async {
    await tester.pumpWidget(_picker(suggestion: false, onChanged: (_) {}));
    expect(find.text('−5'), findsOneWidget);
    expect(find.text('+5'), findsOneWidget);
    expect(find.text('min'), findsNWidgets(2));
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

    testWidgets('große Anzeige in Geist Mono 600, gewählter Teil als '
        'Auswahlform', (tester) async {
      await tester.pumpWidget(harnessPicker());
      final colors = GainerColors.light;
      final hour = find.byKey(const ValueKey('gainer-time-hour'));
      final hourText = tester.widget<Text>(
        find.descendant(of: hour, matching: find.text('23')),
      );
      expect(hourText.style?.fontFamily, GainerFonts.mono);
      expect(hourText.style?.fontWeight, FontWeight.w600);
      expect(hourText.style?.fontSize, GainerTypography.readoutXL.fontSize);
      expect(hourText.style?.color, colors.primaryText);
      final face =
          tester
                  .widget<AnimatedContainer>(
                    find.descendant(
                      of: hour,
                      matching: find.byType(AnimatedContainer),
                    ),
                  )
                  .decoration!
              as BoxDecoration;
      expect(face.color, colors.selectionFill);
      expect((face.border! as Border).top.color, colors.selectionFrame);
      expect((face.border! as Border).top.width, 1.5);
      expect(face.borderRadius, BorderRadius.circular(GainerRadii.chip));
      final minuteText = tester.widget<Text>(
        find.descendant(
          of: find.byKey(const ValueKey('gainer-time-minute')),
          matching: find.text('00'),
        ),
      );
      expect(minuteText.style?.color, colors.primaryText);
    });

    testWidgets('Rasterzellen in Geist 600 mit tnum, gewählt als Auswahlform', (
      tester,
    ) async {
      await tester.pumpWidget(harnessPicker());
      final colors = GainerColors.light;
      final chosen = find.byKey(const ValueKey('gainer-time-hour-23'));
      final text = tester.widget<Text>(
        find.descendant(of: chosen, matching: find.text('23')),
      );
      expect(text.style?.fontFamily, GainerFonts.sans);
      expect(text.style?.fontWeight, FontWeight.w600);
      expect(
        text.style?.fontFeatures,
        contains(const FontFeature.tabularFigures()),
      );
      expect(text.style?.color, colors.primaryText);
      final face =
          tester
                  .widget<AnimatedContainer>(
                    find.descendant(
                      of: chosen,
                      matching: find.byType(AnimatedContainer),
                    ),
                  )
                  .decoration!
              as BoxDecoration;
      expect(face.color, colors.selectionFill);
      expect(face.borderRadius, BorderRadius.circular(GainerRadii.chip));
      // Ohne Häkchen: Das Raster hat dafür keinen Platz.
      expect(
        find.descendant(
          of: chosen,
          matching: find.byIcon(CupertinoIcons.checkmark_alt),
        ),
        findsNothing,
      );
    });

    testWidgets('Minus und Plus sind Werkzeugtasten, die Schrittweite steht '
        'in footnote', (tester) async {
      await tester.pumpWidget(harnessPicker());
      final colors = GainerColors.light;
      final stepper = find.byType(GainerStepperButton).first;
      expect(tester.getSize(stepper), const Size.square(GainerSizes.toolKey));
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
      expect(face.color, colors.elevatedSurface);
      expect(face.borderRadius, BorderRadius.circular(GainerRadii.toolKey));
      expect(face.shape, BoxShape.rectangle);
      final step = tester.widget<Text>(find.text('−5')).style!;
      expect(step.fontSize, GainerTypography.footnote.fontSize);
      expect(step.color, colors.accent);
    });

    testWidgets('Dauerwert in Geist Mono 600 mit 52 pt', (tester) async {
      await tester.pumpWidget(
        componentHarness(
          child: SingleChildScrollView(
            child: GainerDurationPicker(
              value: const Duration(minutes: 3),
              onChanged: (_) {},
            ),
          ),
        ),
      );
      final style = tester
          .widget<Text>(find.byKey(const ValueKey('gainer-duration-value')))
          .style!;
      expect(style.fontFamily, GainerFonts.mono);
      expect(style.fontWeight, FontWeight.w600);
      expect(style.fontSize, 52);
    });

    testWidgets('Stunde und Minute zeigen den Druck beim Aufsetzen und '
        'wechseln erst beim Loslassen; Abbrechen nimmt ihn zurück', (
      tester,
    ) async {
      await tester.pumpWidget(harnessPicker());
      final colors = GainerColors.light;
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
      final colors = GainerColors.light;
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
