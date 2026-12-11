import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/repositories/cardio/cardio_preferences.dart';
import 'package:gainer_mobile/domain/models/cardio/cardio_template.dart';
import 'package:gainer_mobile/ui/features/cardio/cardio_live_screen.dart';
import 'package:gainer_mobile/ui/features/cardio/cardio_start_sheet.dart';
import 'package:gainer_mobile/ui/features/cardio/cardio_template_screens.dart';

import '../../support/legacy_preferences.dart';
import '../training/training_test_support.dart';
import 'cardio_test_support.dart';

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  testWidgets('Live-Ansicht mit Phase', (tester) async {
    phoneSize(tester, height: 900);
    final t0 = DateTime.utc(2026, 10, 18, 10);
    final harness = await tester.runAsync(() => CardioHarness.create(now: t0));
    addTearDown(() => tester.runAsync(harness!.dispose));
    await tester.runAsync(() async {
      await seedCardioPreferences(
        harness!.repository.preferences,
        const CardioPreferenceValues(maxHeartRate: 190),
      );
      await harness.controller.start(template: CardioTemplate.norwegian);
      final at = t0.add(const Duration(minutes: 10, seconds: 46));
      harness
        ..now = at
        ..platform.latestBpm = 148
        ..platform.latestAt = at;
      await harness.controller.poll();
    });
    await tester.pumpWidget(
      trainingTestApp(home: CardioLiveScreen(feature: harness!.feature)),
    );
    await pumpUi(tester);

    expect(tester.takeException(), isNull);
    await expectLater(
      find.byType(CardioLiveScreen),
      matchesGoldenFile('goldens/cardio_live_phase_light.png'),
    );
  }, tags: ['golden']);

  testWidgets('Start-Sheet mit Vorlage', (tester) async {
    phoneSize(tester, height: 1000);
    final harness = await tester.runAsync(CardioHarness.create);
    addTearDown(() => tester.runAsync(harness!.dispose));
    await tester.runAsync(
      () => seedCardioPreferences(
        harness!.repository.preferences,
        const CardioPreferenceValues(
          maxHeartRate: 190,
          lastTemplateId: CardioTemplate.norwegianId,
        ),
      ),
    );
    await tester.pumpWidget(
      trainingTestApp(
        home: Builder(
          builder: (context) => CupertinoPageScaffold(
            child: Center(
              child: CupertinoButton(
                onPressed: () =>
                    showCardioStartSheet(context, harness!.feature),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await pumpUi(tester);

    expect(tester.takeException(), isNull);
    await expectLater(
      find.byType(CupertinoApp),
      matchesGoldenFile('goldens/cardio_start_template_light.png'),
    );
  }, tags: ['golden']);

  testWidgets('Vorlageneditor', (tester) async {
    phoneSize(tester, height: 1000);
    await tester.pumpWidget(
      trainingTestApp(
        home: Builder(
          builder: (context) => CupertinoPageScaffold(
            child: Center(
              child: CupertinoButton(
                onPressed: () => showCardioTemplateEditor(
                  context,
                  template: CardioTemplate.norwegian.copyWith(
                    id: 'x',
                    name: '4×4 (Norwegisch) Kopie',
                  ),
                ),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await pumpUi(tester);

    expect(tester.takeException(), isNull);
    await expectLater(
      find.byType(CupertinoApp),
      matchesGoldenFile('goldens/cardio_template_editor_light.png'),
    );
  }, tags: ['golden']);
}
