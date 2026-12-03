import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/ui/core/components/components.dart';
import 'package:gainer_mobile/ui/core/theme.dart';
import 'package:gainer_mobile/ui/features/cardio/cardio_warmup_picker.dart';

import '../training/training_test_support.dart';

void main() {
  Future<List<int>> pump(WidgetTester tester, int seconds) async {
    final changes = <int>[];
    var value = seconds;
    await tester.pumpWidget(
      trainingTestApp(
        home: CupertinoPageScaffold(
          child: Center(
            child: StatefulBuilder(
              builder: (context, setState) => CardioWarmupPicker(
                seconds: value,
                onChanged: (next) => setState(() {
                  changes.add(next);
                  value = next;
                }),
              ),
            ),
          ),
        ),
      ),
    );
    return changes;
  }

  Finder less() => find.byKey(const ValueKey('cardio-warmup-less'));
  Finder more() => find.byKey(const ValueKey('cardio-warmup-more'));

  /// Gezeigte Stufe: Minuten als Anzeige („3“ mit „min“), sonst „Ohne“.
  String shown(WidgetTester tester) {
    final readout = find.byKey(const ValueKey('cardio-warmup-value'));
    if (readout.evaluate().isEmpty) return 'Ohne';
    final widget = tester.widget<GainerReadout>(readout);
    return '${widget.value} ${widget.unit}';
  }

  testWidgets('Werkzeugtasten 44 × 44 mit Radius 12 statt Segmenten', (
    tester,
  ) async {
    await pump(tester, 180);

    expect(find.byType(GainerSegmentedControl<int>), findsNothing);
    expect(shown(tester), '3 min');
    for (final button in [less(), more()]) {
      final size = tester.getSize(button);
      expect(size.width, greaterThanOrEqualTo(44));
      expect(size.height, greaterThanOrEqualTo(44));
      // Rechteckige Taste statt Kreis (Spec 5.2, Anhang B).
      final face = tester.widget<AnimatedContainer>(
        find.descendant(of: button, matching: find.byType(AnimatedContainer)),
      );
      expect(
        (face.decoration! as BoxDecoration).borderRadius,
        BorderRadius.circular(GainerRadii.toolKey),
      );
    }
  });

  testWidgets('Minuten als Anzeige in Geist Mono mit Einheit', (tester) async {
    await pump(tester, 180);
    final readout = tester.widget<GainerReadout>(
      find.byKey(const ValueKey('cardio-warmup-value')),
    );
    expect(readout.value, '3');
    expect(readout.unit, 'min');
    expect(readout.size, GainerReadoutSize.s);
    final semantics = tester.ensureSemantics();
    expect(find.bySemanticsLabel('Aufwärmen 3 min'), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('schaltet in den Stufen 0, 1, 2, 3 und 5 min', (tester) async {
    final changes = await pump(tester, 180);

    await tester.tap(more());
    await tester.pump();
    expect(shown(tester), '5 min');
    expect(tester.widget<GainerStepperButton>(more()).onStep, isNull);

    for (var i = 0; i < 4; i++) {
      await tester.tap(less());
      await tester.pump();
    }
    expect(find.text('Ohne'), findsOneWidget);
    expect(tester.widget<GainerStepperButton>(less()).onStep, isNull);
    expect(changes, [300, 180, 120, 60, 0]);
  });
}
