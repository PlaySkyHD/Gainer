import 'package:clock/clock.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';

import '../training/training_plans_test_support.dart' show usePhoneSize;
import 'training_import_test_support.dart';

void main() {
  void golden(
    String name,
    Future<void> Function(WidgetTester tester, ImportHarness app) open,
  ) => testWidgets(
    '$name matches golden',
    (tester) => withClock(Clock.fixed(importNow), () async {
      usePhoneSize(tester);
      final app = await ImportHarness.create(tester);
      await open(tester, app);
      await expectLater(
        find.byType(CupertinoApp),
        matchesGoldenFile('goldens/${name}_light.png'),
      );
      expect(tester.takeException(), isNull);
    }),
    tags: ['golden'],
  );

  golden('training_import_screenshots', (tester, app) async {
    app.picker.next = 5;
    await app.pump(tester);
    await tapKey(tester, 'training-import-add');
  });

  golden('training_import_review', (tester, app) async {
    app.service.answer = importAnswer(unassigned: [3]);
    await app.openReview(tester);
  });

  golden('training_import_exercise', (tester, app) async {
    await app.openReview(tester);
    await tapKey(tester, 'imported-exercise-0-1');
  });
}
