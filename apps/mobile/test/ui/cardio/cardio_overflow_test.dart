import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/repositories/body/body_repository.dart';
import 'package:gainer_mobile/data/repositories/cardio/cardio_preferences.dart';
import 'package:gainer_mobile/domain/models/cardio/cardio_draft.dart';
import 'package:gainer_mobile/domain/models/cardio/cardio_session.dart';
import 'package:gainer_mobile/domain/models/cardio/cardio_template.dart';
import 'package:gainer_mobile/ui/features/cardio/cardio_detail_screen.dart';
import 'package:gainer_mobile/ui/features/cardio/cardio_feature.dart';
import 'package:gainer_mobile/ui/features/cardio/cardio_hrv_measurement_screen.dart';
import 'package:gainer_mobile/ui/features/cardio/cardio_live_screen.dart';
import 'package:gainer_mobile/ui/features/cardio/cardio_settings_screen.dart';
import 'package:gainer_mobile/ui/features/cardio/cardio_start_sheet.dart';
import 'package:gainer_mobile/ui/features/cardio/cardio_template_screens.dart';
import 'package:gainer_mobile/ui/features/cardio/cardio_zone_bar.dart';

import '../../support/legacy_preferences.dart';
import '../core/kennung_finder.dart';
import '../core/real_fonts.dart';
import '../training/training_test_support.dart' hide testId;
import 'cardio_test_support.dart';

/// Überlauf im Cardio-Bereich mit echten Schriften (Spec 4.5, 12.1 Punkt 2):
/// Geist Mono ist schmaler als die Testschrift, Kennungen und Anzeigen
/// messen nur mit ihr richtig. Jeder Screen auf 320 pt bei Textgröße 2,0
/// und knapp unter seiner Stapelschwelle; jede geprüfte Zeile wird vorher
/// ins Bild geholt.
void main() {
  late CardioHarness harness;
  final t0 = DateTime.utc(2026, 10, 18, 10);

  setUpAll(loadGainerFonts);

  setUp(() async {
    harness = await CardioHarness.create(now: t0);
  });

  tearDown(() async => harness.dispose());

  void narrow(WidgetTester tester) {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  Future<void> openFrom(
    WidgetTester tester,
    double textScale,
    Future<void> Function(BuildContext context) open,
  ) async {
    narrow(tester);
    await tester.pumpWidget(
      trainingTestApp(
        textScale: textScale,
        home: Builder(
          builder: (context) => CupertinoPageScaffold(
            child: Center(
              child: CupertinoButton(
                onPressed: () => open(context),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await pumpUi(tester);
  }

  Future<void> pumpPage(
    WidgetTester tester,
    double textScale,
    Widget page,
  ) async {
    narrow(tester);
    await tester.pumpWidget(trainingTestApp(textScale: textScale, home: page));
    await pumpUi(tester);
  }

  /// Holt jede Zeile ins Bild und prüft, dass nichts überläuft.
  Future<void> expectRows(WidgetTester tester, List<Finder> rows) async {
    for (final row in rows) {
      await scrollIntoView(tester, row);
      expect(row, findsWidgets);
      expect(tester.takeException(), isNull, reason: '$row');
    }
  }

  Future<void> startRunning(
    WidgetTester tester, {
    CardioTemplate? template,
  }) async {
    await tester.runAsync(() async {
      await harness.controller.start(
        zone: template == null
            ? const CardioTargetZone(lowBpm: 125, highBpm: 140)
            : null,
        template: template,
      );
      harness.now = t0.add(const Duration(minutes: 12, seconds: 34));
      harness.platform.latestBpm = 188;
      harness.platform.latestAt = harness.now;
      harness.platform.samples.addAll([
        for (var i = 1; i <= 20; i++)
          CardioSample(
            sequence: i,
            atUtc: t0.add(Duration(seconds: 30 * i)),
            bpm: 150 + i,
          ),
        // Puls kurz vor dem Ende, damit nach dem Beenden die Erholung läuft.
        CardioSample(
          sequence: 21,
          atUtc: harness.now.subtract(const Duration(seconds: 3)),
          bpm: 188,
        ),
      ]);
      await harness.controller.poll();
    });
  }

  const template = CardioTemplate(
    id: 'tpl-long',
    name: 'Schwellenintervalle lang',
    phases: [
      CardioTemplatePhase(
        name: 'Einrollen locker',
        durationSeconds: 1200,
        target: CardioBpmTarget(110, 125),
      ),
      CardioTemplatePhase(
        name: 'Schwelle',
        durationSeconds: 600,
        target: CardioBpmTarget(150, 165),
      ),
    ],
  );

  // Auf 320 pt stehen die laufenden Werte immer untereinander; die
  // Phasenkarte stapelt über 1,5.
  for (final scale in [1.5, 2.0]) {
    testWidgets('Live-Ansicht mit Phase bei $scale', (tester) async {
      await startRunning(tester, template: template);
      await openFrom(
        tester,
        scale,
        (context) => openCardioLive(context, harness.feature),
      );
      await expectRows(tester, [
        find.byKey(const ValueKey('cardio-live-bpm')),
        find.byKey(CardioZoneBar.lowLabelKey),
        find.byKey(CardioZoneBar.highLabelKey),
        find.byKey(const ValueKey('cardio-live-state')),
        find.byKey(const ValueKey('cardio-phase-title')),
        find.byKey(const ValueKey('cardio-phase-countdown')),
        find.byKey(const ValueKey('cardio-phase-next')),
        find.byKey(const ValueKey('cardio-live-zone')),
        findKennung('Max-Puls'),
        find.byKey(const ValueKey('cardio-live-sensor')),
        find.byKey(const ValueKey('cardio-finish')),
      ]);
    });
  }

  // Ein schmales Band (5 bpm) bei großer Schrift: Die Grenzzahlen rücken
  // auseinander, statt sich zu überlagern, und bleiben im Panel.
  testWidgets('Zonenbalken mit schmalem Band bei 2,0', (tester) async {
    await tester.runAsync(() async {
      await harness.controller.start(
        zone: const CardioTargetZone(lowBpm: 125, highBpm: 130),
      );
      harness.now = t0.add(const Duration(minutes: 3));
      harness.platform.latestBpm = 128;
      harness.platform.latestAt = harness.now;
      await harness.controller.poll();
    });
    await openFrom(
      tester,
      2,
      (context) => openCardioLive(context, harness.feature),
    );
    final low = find.byKey(CardioZoneBar.lowLabelKey);
    final high = find.byKey(CardioZoneBar.highLabelKey);
    await expectRows(tester, [low, high]);

    final bar = tester.getRect(find.byType(CardioZoneBar));
    final lowRect = tester.getRect(low);
    final highRect = tester.getRect(high);
    expect(lowRect.right, lessThanOrEqualTo(highRect.left));
    expect(lowRect.left, greaterThanOrEqualTo(bar.left));
    expect(highRect.right, lessThanOrEqualTo(bar.right + 0.5));
    expect(tester.takeException(), isNull);
  });

  testWidgets('Erholung bei 2,0', (tester) async {
    await startRunning(tester);
    await tester.runAsync(harness.controller.finish);
    await openFrom(
      tester,
      2,
      (context) => openCardioLive(context, harness.feature),
    );
    await expectRows(tester, [
      findKennung('Erholung'),
      find.byKey(const ValueKey('cardio-recovery-countdown')),
      find.byKey(const ValueKey('cardio-recovery-bpm')),
      find.byKey(const ValueKey('cardio-recovery-skip')),
    ]);
  });

  // Die Aufwärmzeile stapelt über 1,3.
  for (final scale in [1.3, 2.0]) {
    testWidgets('Start-Sheet bei $scale', (tester) async {
      await tester.runAsync(
        () => seedCardioPreferences(
          harness.repository.preferences,
          // Die längste Sportart.
          const CardioPreferenceValues(
            maxHeartRate: 190,
            lastActivityType: CardioActivityType.skiErgometer,
          ),
        ),
      );
      await openFrom(
        tester,
        scale,
        (context) => showCardioStartSheet(context, harness.feature),
      );
      await tester.tap(find.byKey(const ValueKey('cardio-zone-chip-2')));
      await tester.pump();
      await expectRows(tester, [
        find.byKey(const ValueKey('cardio-start-activity')),
        find.byKey(const ValueKey('cardio-start-warmup')),
        find.byKey(const ValueKey('cardio-warmup-value')),
        find.byKey(const ValueKey('cardio-zone-chip-5')),
        find.byKey(const ValueKey('cardio-start')),
      ]);
    });
  }

  for (final scale in [1.3, 2.0]) {
    testWidgets('Einstellungen bei $scale', (tester) async {
      await pumpPage(
        tester,
        scale,
        CardioSettingsScreen(preferences: harness.repository.preferences),
      );
      await expectRows(tester, [
        find.byKey(const ValueKey('cardio-settings-heart-data')),
        find.byKey(const ValueKey('cardio-settings-offer')),
        find.byKey(const ValueKey('cardio-settings-weekly')),
        find.byKey(const ValueKey('cardio-settings-alerts')),
        find.byKey(const ValueKey('cardio-warmup-more')),
        find.byKey(const ValueKey('cardio-settings-voice')),
        find.byKey(const ValueKey('cardio-settings-voice-interval')),
      ]);
    });
  }

  testWidgets('Detail bei 2,0', (tester) async {
    final session = await tester.runAsync(
      () => harness.seedSession(start: DateTime(2026, 10, 18, 10).toUtc()),
    );
    await pumpPage(
      tester,
      2,
      CardioDetailScreen(
        feature: harness.feature,
        sessionId: session!.sessionId,
      ),
    );
    await expectRows(tester, [
      findKennung('Kennzahlen'),
      find.byKey(const ValueKey('cardio-edit-ergometer')),
      find.byKey(const ValueKey('cardio-export')),
    ]);
  });

  testWidgets('HRV-Messung läuft bei 2,0', (tester) async {
    var id = 900;
    final body = BodyRepository(store: harness.store, ids: () => testId(id++));
    await pumpPage(
      tester,
      2,
      HrvMeasurementScreen(
        feature: CardioFeature(
          repository: harness.repository,
          session: harness.controller,
          health: harness.feature.health,
          body: body,
        ),
      ),
    );
    await expectRows(tester, [findKennung('Ruhepuls · Zonen')]);
    await scrollIntoView(tester, find.byKey(const ValueKey('hrv-start')));
    await tester.tap(find.byKey(const ValueKey('hrv-start')));
    await pumpUi(tester);
    await expectRows(tester, [
      findKennung('Einschwingen'),
      find.byKey(const ValueKey('hrv-countdown')),
      find.byKey(const ValueKey('hrv-cancel')),
    ]);
  });

  testWidgets('Vorlage und Phase bei 2,0', (tester) async {
    await openFrom(
      tester,
      2,
      (context) => showCardioTemplateEditor(context).then((_) {}),
    );
    expect(find.byKey(const ValueKey('cardio-template-add-phase')), findsOne);
    expect(tester.takeException(), isNull);
    await tester.tap(find.byKey(const ValueKey('cardio-template-add-phase')));
    await pumpUi(tester);
    expect(find.byKey(const ValueKey('cardio-phase-save')), findsOne);
    expect(tester.takeException(), isNull);
  });
}
