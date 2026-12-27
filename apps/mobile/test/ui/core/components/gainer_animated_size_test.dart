import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/ui/core/components/components.dart';

/// Größenwechsel mit und ohne „Bewegung reduzieren“.
void main() {
  const duration = Duration(milliseconds: 200);

  Future<void> pump(
    WidgetTester tester, {
    required double height,
    required bool reduceMotion,
    Widget? content,
  }) => tester.pumpWidget(
    CupertinoApp(
      home: MediaQuery(
        data: MediaQueryData(disableAnimations: reduceMotion),
        child: Align(
          alignment: Alignment.topCenter,
          child: GainerAnimatedSize(
            duration: duration,
            child: SizedBox(width: 200, height: height, child: content),
          ),
        ),
      ),
    ),
  );

  double height(WidgetTester tester) =>
      tester.getSize(find.byType(GainerAnimatedSize)).height;

  testWidgets('springt bei reduzierter Bewegung im selben Bild', (
    tester,
  ) async {
    await pump(tester, height: 100, reduceMotion: true);
    for (final next in [300.0, 50.0]) {
      await pump(tester, height: next, reduceMotion: true);
      expect(tester.takeException(), isNull);
      expect(height(tester), next);
    }
  });

  testWidgets('gleitet sonst; Umschalten behält eine Eingabe', (tester) async {
    const field = CupertinoTextField();
    await pump(tester, height: 100, reduceMotion: false, content: field);
    await tester.enterText(find.byType(CupertinoTextField), '82,5');
    final editable = tester.state<EditableTextState>(find.byType(EditableText));

    await pump(tester, height: 300, reduceMotion: false, content: field);
    await tester.pump(duration ~/ 2);
    expect(height(tester), inExclusiveRange(100, 300));

    // Mitten im Gleiten umgeschaltet, dann wieder zurück.
    for (final reduceMotion in [true, false]) {
      await pump(
        tester,
        height: 300,
        reduceMotion: reduceMotion,
        content: field,
      );
      expect(height(tester), 300);
      expect(tester.state(find.byType(EditableText)), same(editable));
      expect(editable.textEditingValue.text, '82,5');
      expect(tester.testTextInput.isVisible, isTrue);
    }
  });
}
