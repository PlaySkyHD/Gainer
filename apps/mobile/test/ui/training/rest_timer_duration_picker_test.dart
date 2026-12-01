import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/ui/features/training/rest_timer_option_sheets.dart';

import 'training_test_support.dart';

void main() {
  Finder preset(int seconds) =>
      find.byKey(ValueKey('gainer-duration-preset-$seconds'));

  for (final scale in [1.0, 2.0]) {
    testWidgets('Vorgaben stehen in gleichen Spalten, Textgröße $scale', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      Duration? chosen;
      await tester.pumpWidget(
        trainingTestApp(
          textScale: scale,
          home: CupertinoPageScaffold(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: RestTimerDurationPicker(
                value: const Duration(minutes: 3),
                onChanged: (value) => chosen = value,
              ),
            ),
          ),
        ),
      );

      expect(tester.takeException(), isNull);
      const seconds = [30, 60, 90, 120, 180, 300];
      final rects = [for (final s in seconds) tester.getRect(preset(s))];
      // Zwei Reihen zu je drei gleich breiten Spalten statt 4 + 2.
      for (final rect in rects) {
        expect(rect.width, moreOrLessEquals(rects.first.width, epsilon: 0.5));
      }
      expect(rects[1].top, rects[0].top);
      expect(rects[2].top, rects[0].top);
      expect(rects[3].top, greaterThan(rects[0].bottom - 1));
      expect(rects[3].left, moreOrLessEquals(rects[0].left, epsilon: 0.5));
      expect(rects[5].top, rects[3].top);
      // Beschriftung nach der Uhr-Regel, gleich groß in allen Spalten.
      expect(find.text('0:30'), findsOneWidget);
      expect(find.text('1:30'), findsOneWidget);
      expect(
        tester.getRect(find.text('0:30')).height,
        moreOrLessEquals(tester.getRect(find.text('1:30')).height),
      );
      // „3:00“ steht ohne „Minuten“ darunter.
      expect(find.text('Minuten'), findsNothing);

      await tester.tap(preset(90));
      expect(chosen, const Duration(seconds: 90));
    });
  }
}
