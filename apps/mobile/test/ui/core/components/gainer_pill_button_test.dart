import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/ui/core/components/components.dart';

import 'component_harness.dart';

Future<void> _pump(
  WidgetTester tester, {
  required String label,
  required double width,
  double textScale = 1,
  bool expand = true,
}) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    componentHarness(
      textScale: textScale,
      child: Align(
        alignment: Alignment.topCenter,
        child: SizedBox(
          width: width,
          child: GainerPillButton(
            label: label,
            icon: CupertinoIcons.timer,
            expand: expand,
            onPressed: () {},
          ),
        ),
      ),
    ),
  );
}

/// Der Absatz der Beschriftung; das Symbol selbst zeichnet ebenfalls einen
/// RichText, daher nach dem Wort suchen.
Finder _labelText() => find.descendant(
  of: find.byType(GainerPillButton),
  matching: find.byWidgetPredicate(
    (widget) =>
        widget is RichText &&
        RegExp('Pause|Weiter').hasMatch(widget.text.toPlainText()),
  ),
);

void main() {
  testWidgets('einzeilig: Symbol im Text vor dem ersten Wort, mittig', (
    tester,
  ) async {
    // Die Testschrift zeichnet jedes Zeichen 1 em breit; „Pause starten“
    // passt so gerade in eine Zeile.
    await _pump(tester, label: 'Pause starten', width: 358);
    expect(tester.takeException(), isNull);
    // Die Beschriftung bleibt als Text auffindbar.
    expect(find.text('Pause starten'), findsOneWidget);
    expect(
      find.descendant(
        of: _labelText().first,
        matching: find.byIcon(CupertinoIcons.timer),
      ),
      findsOneWidget,
    );
    final icon = tester.getRect(find.byIcon(CupertinoIcons.timer));
    final text = tester.getRect(_labelText().first);
    expect(icon.left, moreOrLessEquals(text.left, epsilon: 0.5));
    expect(icon.center.dy, moreOrLessEquals(text.center.dy, epsilon: 2));
    final button = tester.getRect(find.byType(GainerPillButton));
    expect(text.center.dx, moreOrLessEquals(button.center.dx, epsilon: 1));
  });

  for (final scale in [1.3, 2.0]) {
    testWidgets(
      'umbrochene Beschriftung: Symbol am ersten Wort, Textgröße $scale',
      (tester) async {
        await _pump(
          tester,
          label: 'Pause starten · 3:00',
          width: 220,
          textScale: scale,
        );
        expect(tester.takeException(), isNull);
        // Mehrzeilig: das Symbol steht im Text (WidgetSpan) in der ersten
        // Zeile, nicht allein und nicht links neben dem ganzen Block.
        expect(
          find.descendant(
            of: _labelText().first,
            matching: find.byIcon(CupertinoIcons.timer),
          ),
          findsOneWidget,
        );
        final icon = tester.getRect(find.byIcon(CupertinoIcons.timer));
        final text = tester.getRect(_labelText().first);
        expect(text.height, greaterThan(icon.height * 1.5));
        expect(icon.left, greaterThanOrEqualTo(text.left - 0.5));
        expect(icon.center.dy, lessThan(text.top + text.height / 2));
      },
    );
  }

  for (final (scale, size) in [(1.0, 18.0), (2.0, 31.5)]) {
    testWidgets('das Symbol wächst gedeckelt mit der Schrift ($scale)', (
      tester,
    ) async {
      await _pump(
        tester,
        label: 'Los',
        width: 358,
        textScale: scale,
        expand: false,
      );
      // Wie SF Symbols höchstens 1,75-fach, nicht doppelt skaliert.
      // getRect enthält die Skalierung des WidgetSpans, getSize nicht.
      final icon = tester.getRect(find.byIcon(CupertinoIcons.timer));
      expect(icon.height, moreOrLessEquals(size, epsilon: 0.5));
    });
  }

  testWidgets('ein langes Wort schrumpft samt Symbol in eine Zeile', (
    tester,
  ) async {
    await _pump(tester, label: 'Weitertrainieren', width: 150, textScale: 2);
    expect(tester.takeException(), isNull);
    final icon = tester.getRect(find.byIcon(CupertinoIcons.timer));
    final text = tester.getRect(_labelText().first);
    // Eine Zeile: Symbol und Wort auf einer Höhe, nichts bricht mitten im
    // Wort um.
    expect(icon.center.dy, moreOrLessEquals(text.center.dy, epsilon: 2));
    expect(text.height, lessThan(icon.height * 2));
    final button = tester.getRect(find.byType(GainerPillButton));
    expect(text.right, lessThanOrEqualTo(button.right));
  });
}
