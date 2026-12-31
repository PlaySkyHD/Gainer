// Überlauf auf 320 pt mit echter Schrift, knapp unter der Stapel-Schwelle und
// bei Textgröße 2. Die Testschrift ist breiter als Geist.
import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';

import '../core/real_fonts.dart';
import 'training_import_test_support.dart';

void main() {
  setUpAll(loadGainerFonts);

  for (final scale in [1.45, 2.0]) {
    testWidgets('Textgröße $scale auf 320 pt läuft nirgends über', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final app = await ImportHarness.create(tester);
      app.service.answer = importAnswer(unassigned: [2]);
      await app.openReview(tester, textScale: scale);
      for (final (open, last) in [
        ('imported-workout-0', 'imported-workout-skip'),
        ('imported-exercise-0-0', 'imported-exercise-omit'),
        ('imported-exercise-1-0', 'unknown-exercise-omit'),
      ]) {
        await tapKey(tester, open);
        await reveal(tester, byKey(last));
        expect(tester.takeException(), isNull, reason: open);
        Navigator.of(tester.element(byKey(last))).pop();
        await tester.pumpAndSettle();
      }
      await tapKey(tester, 'imported-exercise-1-0');
      await tapKey(tester, 'unknown-exercise-create');
      await reveal(tester, byKey('own-exercise-done'));
      expect(tester.takeException(), isNull);
      Navigator.of(tester.element(byKey('own-exercise-done'))).pop();
      await tester.pumpAndSettle();
      await reveal(tester, byKey('training-import-open-points'));
      expect(tester.takeException(), isNull);
    });
  }
}
