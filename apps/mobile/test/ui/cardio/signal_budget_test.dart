import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/repositories/body/body_repository.dart';
import 'package:gainer_mobile/data/repositories/cardio/cardio_preferences.dart';
import 'package:gainer_mobile/domain/models/cardio/cardio_session.dart';
import 'package:gainer_mobile/ui/core/components/components.dart';
import 'package:gainer_mobile/ui/core/theme.dart';
import 'package:gainer_mobile/ui/features/cardio/cardio_detail_screen.dart';
import 'package:gainer_mobile/ui/features/cardio/cardio_feature.dart';
import 'package:gainer_mobile/ui/features/cardio/cardio_hrv_measurement_screen.dart';
import 'package:gainer_mobile/ui/features/cardio/cardio_live_screen.dart';
import 'package:gainer_mobile/ui/features/cardio/cardio_offer_card.dart';
import 'package:gainer_mobile/ui/features/cardio/cardio_settings_screen.dart';
import 'package:gainer_mobile/ui/features/cardio/cardio_start_sheet.dart';
import 'package:gainer_mobile/ui/features/cardio/cardio_template_screens.dart';
import 'package:gainer_mobile/ui/features/cardio/cardio_zone_bar.dart';

import '../../support/legacy_preferences.dart';
import '../core/signal_budget.dart';
import '../training/training_test_support.dart' hide testId;
import 'cardio_test_support.dart';

/// Signal-Zählung im Cardio-Bereich (Spec 12.1, Punkt 4): Jeder Screen
/// zeigt höchstens vier Signalgruppen und höchstens eine Signaltaste. In der
/// Live-Ansicht trägt nur das Zielband Signal (Council R4 N3): Der
/// Zonenstatus ist Text mit Symbol, „Beenden“ ist rot und tonal.
void main() {
  late CardioHarness harness;
  final t0 = DateTime.utc(2026, 10, 18, 10);

  setUp(() async {
    harness = await CardioHarness.create(now: t0);
  });

  tearDown(() async => harness.dispose());

  /// Öffnet [open] über eine leere Seite, damit darunter kein Signal liegt.
  Future<void> openFrom(
    WidgetTester tester,
    Future<void> Function(BuildContext context) open,
  ) async {
    phoneSize(tester);
    await tester.pumpWidget(
      trainingTestApp(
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

  Future<void> startRunning(WidgetTester tester) async {
    await tester.runAsync(() async {
      await harness.controller.start(
        zone: const CardioTargetZone(lowBpm: 125, highBpm: 140),
      );
      harness.now = t0.add(const Duration(minutes: 5));
      harness.platform.latestBpm = 150;
      harness.platform.latestAt = harness.now;
      await harness.controller.poll();
    });
  }

  testWidgets('Live-Ansicht: nur das Zielband, keine Signaltaste', (
    tester,
  ) async {
    await startRunning(tester);
    await openFrom(
      tester,
      (context) => openCardioLive(context, harness.feature),
    );

    final budget = countSignalSurfaces(tester);
    expect(budget.groups, 1, reason: '$budget');
    expect(budget.progress, 1, reason: '$budget');
    expectSignalBudget(tester, maxKeys: 0);
  });

  testWidgets('Zielbereich ändern: nur „Übernehmen“', (tester) async {
    await startRunning(tester);
    await openFrom(
      tester,
      (context) => openCardioLive(context, harness.feature),
    );
    await tester.tap(find.byKey(const ValueKey('cardio-live-zone')));
    await pumpUi(tester);

    expect(countSignalSurfaces(tester).keys, 1);
    expectSignalBudget(tester);
  });

  testWidgets('Start-Sheet: „Starten“ ist die eine Signaltaste', (
    tester,
  ) async {
    await tester.runAsync(
      () => seedCardioPreferences(
        harness.repository.preferences,
        const CardioPreferenceValues(maxHeartRate: 190),
      ),
    );
    await openFrom(
      tester,
      (context) => showCardioStartSheet(context, harness.feature),
    );

    // Gewählte Zonen-Chips sind Umkehrung, keine Signalfläche.
    await tester.tap(find.byKey(const ValueKey('cardio-zone-chip-2')));
    await tester.pump();
    final budget = countSignalSurfaces(tester);
    expect(budget.keys, 1, reason: '$budget');
    expectSignalBudget(tester);
  });

  testWidgets('Cardio-Angebot: „Starten“ tonal neben „Fertig“ der Seite', (
    tester,
  ) async {
    // Die Zusammenfassung hat ihre eigene Signaltaste „Fertig“; die Karte
    // darf keine zweite bringen (Spec 1).
    phoneSize(tester);
    await tester.pumpWidget(
      trainingTestApp(
        home: CupertinoPageScaffold(
          child: SafeArea(child: CardioOfferCard(feature: harness.feature)),
        ),
      ),
    );
    await pumpUi(tester);

    expect(find.byKey(const ValueKey('cardio-offer-start')), findsOneWidget);
    expect(countSignalSurfaces(tester).groups, 0);
  });

  testWidgets('Einstellungen: Schalter sind Auswahl, kein Signal', (
    tester,
  ) async {
    phoneSize(tester);
    await tester.pumpWidget(
      trainingTestApp(
        home: CardioSettingsScreen(preferences: harness.repository.preferences),
      ),
    );
    await pumpUi(tester);

    expect(find.byType(GainerSwitch), findsWidgets);
    expect(countSignalSurfaces(tester).groups, 0);
  });

  testWidgets('Detail einer Einheit: kein Signal', (tester) async {
    final session = await tester.runAsync(
      () => harness.seedSession(start: DateTime(2026, 10, 18, 10).toUtc()),
    );
    phoneSize(tester);
    await tester.pumpWidget(
      trainingTestApp(
        home: CardioDetailScreen(
          feature: harness.feature,
          sessionId: session!.sessionId,
        ),
      ),
    );
    await settle(tester);

    expect(countSignalSurfaces(tester).groups, 0);
  });

  testWidgets('Vorlageneditor: höchstens „Sichern“ im Kopf', (tester) async {
    await openFrom(
      tester,
      (context) => showCardioTemplateEditor(context).then((_) {}),
    );
    await tester.enterText(
      find.byKey(const ValueKey('cardio-template-name')),
      'Intervalle',
    );
    await tester.pump();

    expectSignalBudget(tester);
  });

  testWidgets('HRV-Messung: höchstens „Messung starten“', (tester) async {
    var id = 900;
    final body = BodyRepository(store: harness.store, ids: () => testId(id++));
    phoneSize(tester);
    await tester.pumpWidget(
      trainingTestApp(
        home: HrvMeasurementScreen(
          feature: CardioFeature(
            repository: harness.repository,
            session: harness.controller,
            health: harness.feature.health,
            body: body,
          ),
        ),
      ),
    );
    await pumpUi(tester);

    expectSignalBudget(tester);
  });

  // R5 H.1 Punkt 4: dieselben Grenzen in Graphit und Mitternacht dunkel,
  // dazu höchstens ein Glow. Das Puls-Panel der Live-Ansicht ist ihre
  // Jetzt-Karte und trägt den einen Glow (R5 C.5, Council R4 N3).
  group('Graphit und Mitternacht dunkel', () {
    Future<void> openIn(
      WidgetTester tester,
      GainerColorWorld world,
      Future<void> Function(BuildContext context) open,
    ) async {
      phoneSize(tester);
      await tester.pumpWidget(
        cardioWorldApp(
          world: world,
          brightness: Brightness.dark,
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

    for (final world in [
      GainerColorWorlds.signal,
      GainerColorWorlds.mitternacht,
    ]) {
      testWidgets('${world.name}: Live-Ansicht mit Zielband und einem Glow', (
        tester,
      ) async {
        await startRunning(tester);
        await openIn(
          tester,
          world,
          (context) => openCardioLive(context, harness.feature),
        );

        expect(find.byKey(CardioZoneBar.lowLabelKey), findsOneWidget);
        expect(countSignalSurfaces(tester).groups, 1);
        expectSignalBudget(tester, maxKeys: 0);
        expect(countGlows(tester), 1);
        final glow = find.ancestor(
          of: find.byKey(const ValueKey('cardio-live-bpm')),
          matching: find.byType(GainerGlow),
        );
        expect(glow, findsOneWidget);
        // Sichtbar nur in Mitternacht dunkel; Graphit hat keinen Glow.
        final colors = GainerDesign.colorsOf(tester.element(glow));
        expect(colors.style.glow, world == GainerColorWorlds.mitternacht);
        // Vollbild auf der Seitenpalette, nicht im Sheet: Nur dort hält
        // Rot („Zu hoch“) auf dem Glow-Hellpunkt 4,5:1 (R5 C.6 Regel 8).
        expect(colors, same(world.palettes(Brightness.dark).page));
      });

      testWidgets('${world.name}: Start-Sheet mit einer Signaltaste, ohne '
          'Glow', (tester) async {
        await openIn(
          tester,
          world,
          (context) => showCardioStartSheet(context, harness.feature),
        );

        expect(countSignalSurfaces(tester).keys, 1);
        expectSignalBudget(tester);
        expect(countGlows(tester), lessThanOrEqualTo(1));
      });
    }
  });
}
