import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/ui/core/components/components.dart';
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

  testWidgets('runde Knöpfe mit mindestens 44 pt statt schmaler Segmente', (
    tester,
  ) async {
    await pump(tester, 180);

    expect(find.byType(GainerSegmentedControl<int>), findsNothing);
    expect(find.text('3 min'), findsOneWidget);
    for (final button in [less(), more()]) {
      final size = tester.getSize(button);
      expect(size.width, greaterThanOrEqualTo(44));
      expect(size.height, greaterThanOrEqualTo(44));
    }
  });

  testWidgets('schaltet in den Stufen 0, 1, 2, 3 und 5 min', (tester) async {
    final changes = await pump(tester, 180);

    await tester.tap(more());
    await tester.pump();
    expect(find.text('5 min'), findsOneWidget);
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
