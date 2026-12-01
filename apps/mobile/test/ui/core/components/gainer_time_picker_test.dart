import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/ui/core/components/components.dart';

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
}
