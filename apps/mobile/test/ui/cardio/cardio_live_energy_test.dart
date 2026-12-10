import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/domain/models/body/user_profile.dart';
import 'package:gainer_mobile/domain/models/cardio/cardio_draft.dart';
import 'package:gainer_mobile/domain/models/training/unit_energy.dart';
import 'package:gainer_mobile/ui/features/cardio/cardio_live_screen.dart';

import '../training/training_test_support.dart';
import 'cardio_test_support.dart';

/// Live-Energie aus dem Puls in der Cardio-Ansicht (#820).
void main() {
  late CardioHarness harness;
  late FixedEnergyPeople people;
  final t0 = DateTime.utc(2026, 10, 18, 10);
  final tile = find.byKey(const ValueKey('cardio-live-energy'));

  setUp(() async {
    people = FixedEnergyPeople.man();
    harness = await CardioHarness.create(now: t0, energyPeople: people);
  });

  tearDown(() async => harness.dispose());

  /// Puls [bpm] alle 5 s von [from] bis [to] (Sekunden nach dem Start).
  void beat(int from, int to, int bpm) {
    final platform = harness.platform;
    for (var second = from; second < to; second += 5) {
      platform.samples.add(
        CardioSample(
          sequence: platform.samples.length + 1,
          atUtc: t0.add(Duration(seconds: second + 1)),
          bpm: bpm,
        ),
      );
    }
  }

  /// Rad mit Gurt, 12 Minuten bei Puls 140.
  Future<void> rideTwelveMinutes(WidgetTester tester) async {
    await tester.runAsync(() async {
      await harness.controller.start();
      beat(0, 720, 140);
      harness.now = t0.add(const Duration(minutes: 12));
      harness.platform.latestBpm = 140;
      harness.platform.latestAt = harness.now;
      await harness.controller.poll();
    });
  }

  Future<void> openLive(WidgetTester tester, {double textScale = 1}) async {
    phoneSize(tester);
    await tester.pumpWidget(
      trainingTestApp(
        textScale: textScale,
        home: Builder(
          builder: (context) => CupertinoPageScaffold(
            child: Center(
              child: CupertinoButton(
                onPressed: () => openCardioLive(context, harness.feature),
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

  testWidgets('mit Gurt steht die Pulsschätzung unter den laufenden Werten', (
    tester,
  ) async {
    await rideTwelveMinutes(tester);
    expect(
      harness.controller.liveEnergy,
      const UnitEnergyValue(
        energyKcal: 147,
        method: UnitEnergyMethod.heartRate,
        algorithm: UnitEnergy.algorithmVersion,
      ),
    );

    await openLive(tester);
    await scrollIntoView(tester, tile);
    expect(find.text('≈ 147 kcal'), findsOneWidget);
    expect(find.text('Energie aus Puls geschätzt.'), findsOneWidget);
    expect(
      find.bySemanticsLabel(
        'Energie etwa 147 Kilokalorien, aus Puls geschätzt',
      ),
      findsOneWidget,
    );
  });

  testWidgets('in der Pause bleibt der Wert stehen', (tester) async {
    await rideTwelveMinutes(tester);
    await tester.runAsync(harness.controller.pause);
    await tester.runAsync(() async {
      // Der Gurt misst in der Pause weiter; das zählt nicht.
      beat(720, 900, 170);
      harness.now = t0.add(const Duration(minutes: 15));
      harness.platform.latestBpm = 170;
      harness.platform.latestAt = harness.now;
      await harness.controller.poll();
    });
    expect(harness.controller.liveEnergy?.energyKcal, 147);

    await openLive(tester);
    await scrollIntoView(tester, tile);
    expect(find.text('≈ 147 kcal'), findsOneWidget);
  });

  testWidgets('ohne Pulsquelle gibt es keine Energie-Kachel', (tester) async {
    await tester.runAsync(() async {
      await harness.controller.start();
      harness.now = t0.add(const Duration(minutes: 12));
      await harness.controller.poll();
    });
    expect(harness.controller.liveEnergy, isNull);

    await openLive(tester);
    await scrollIntoView(tester, find.byKey(const ValueKey('cardio-finish')));
    expect(tile, findsNothing);
    expect(find.text('Energie aus Puls geschätzt.'), findsNothing);
  });

  test('ohne Geschlecht oder Alter keine Pulsschätzung', () async {
    people.person = const UnitEnergyPerson(weightKg: 80, heightCm: 180);
    await harness.controller.start();
    beat(0, 720, 140);
    harness.now = t0.add(const Duration(minutes: 12));
    await harness.controller.poll();

    expect(harness.controller.liveEnergy, isNull);

    people.person = const UnitEnergyPerson(
      weightKg: 80,
      sex: ProfileSex.female,
      ageYears: 35,
    );
    // Die Körperwerte gelten ab dem Start; erst die nächste Einheit liest neu.
    expect(harness.controller.liveEnergy, isNull);
  });

  for (final scale in [1.0, 1.3, 2.0]) {
    testWidgets('Kachel bei Textgröße $scale ohne Überlauf', (tester) async {
      await rideTwelveMinutes(tester);
      await openLive(tester, textScale: scale);
      await scrollIntoView(tester, tile);
      expect(tile, findsOneWidget);
      expect(find.text('≈ 147 kcal'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
