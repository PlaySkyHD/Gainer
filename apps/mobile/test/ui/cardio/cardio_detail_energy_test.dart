import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/domain/models/body/user_profile.dart';
import 'package:gainer_mobile/domain/models/cardio/cardio_session.dart';
import 'package:gainer_mobile/ui/core/components/components.dart';
import 'package:gainer_mobile/ui/features/cardio/cardio_detail_screen.dart';

import '../training/training_test_support.dart';
import 'cardio_test_support.dart';

/// Energie mit Herkunft im Cardio-Detail (#820).
void main() {
  late CardioHarness harness;
  late FixedEnergyPeople people;
  final start = DateTime(2026, 10, 18, 10).toUtc();
  final energyRow = find.byKey(const ValueKey('cardio-detail-energy'));

  setUp(() async {
    people = FixedEnergyPeople.man();
    harness = await CardioHarness.create(energyPeople: people);
  });

  tearDown(() async => harness.dispose());

  Future<CardioSession> seed(
    WidgetTester tester, {
    double? powerWatts = 150,
    double? energyKcal,
    String? source,
  }) async {
    final end = start.add(const Duration(minutes: 30));
    harness.now = end;
    final saved = await tester.runAsync(
      () => harness.repository.saveFinished(
        CardioSession(
          sessionId: harness.repository.newSessionId(),
          startedAtUtc: start,
          endedAtUtc: end,
          heartRateBpm: const [],
          rrIntervalsMs: const [],
          averagePowerWatts: powerWatts,
          energyKcal: energyKcal,
          source: source,
          createdAtUtc: end,
          updatedAtUtc: end,
        ),
      ),
    );
    return saved!;
  }

  Future<void> openDetail(
    WidgetTester tester,
    String sessionId, {
    double textScale = 1,
  }) async {
    phoneSize(tester, height: 1400);
    await tester.pumpWidget(
      trainingTestApp(
        textScale: textScale,
        home: CardioDetailScreen(
          feature: harness.feature,
          sessionId: sessionId,
        ),
      ),
    );
    await settle(tester);
  }

  Finder inEnergyRow(String text) =>
      find.descendant(of: energyRow, matching: find.text(text));

  Future<void> editEnergy(WidgetTester tester, {String? energy}) async {
    await tester.tap(find.byKey(const ValueKey('cardio-edit-ergometer')));
    await settle(tester);
    if (energy != null) {
      await tester.enterText(
        find.byKey(const ValueKey('cardio-field-energy')),
        energy,
      );
    }
    await tester.tap(find.byKey(const ValueKey('cardio-ergometer-save')));
    await settle(tester);
  }

  Future<CardioSession> stored(WidgetTester tester, String id) async =>
      (await tester.runAsync(() => harness.repository.readSession(id)))!;

  testWidgets('Schätzung mit „≈“ und Herkunft', (tester) async {
    final session = await seed(tester);
    await openDetail(tester, session.sessionId);

    expect(inEnergyRow('Energie'), findsOneWidget);
    expect(inEnergyRow('≈ 295 kcal'), findsOneWidget);
    expect(inEnergyRow('aus Leistung geschätzt'), findsOneWidget);
  });

  testWidgets('importierte Energie ohne „≈“ aus Apple Health', (tester) async {
    final session = await seed(
      tester,
      powerWatts: null,
      energyKcal: 412,
      source: CardioSessionSource.healthKit,
    );
    await openDetail(tester, session.sessionId);

    expect(inEnergyRow('412 kcal'), findsOneWidget);
    expect(inEnergyRow('aus Apple Health'), findsOneWidget);
  });

  testWidgets('ohne Körpergewicht steht der Grund', (tester) async {
    people.person = const UnitEnergyPerson(sex: ProfileSex.male, ageYears: 35);
    final session = await seed(tester);
    expect(session.energyKcal, isNull);
    await openDetail(tester, session.sessionId);

    expect(inEnergyRow('–'), findsOneWidget);
    expect(inEnergyRow('Gewicht fehlt für die Schätzung'), findsOneWidget);
  });

  testWidgets('unverändertes Feld bleibt Schätzung, eine Zahl gilt von Hand, '
      'Leeren schätzt neu', (tester) async {
    final session = await seed(tester);
    final id = session.sessionId;
    await openDetail(tester, id);

    // Nur die Distanz: die Energie bleibt die Schätzung.
    await tester.tap(find.byKey(const ValueKey('cardio-edit-ergometer')));
    await settle(tester);
    await tester.enterText(
      find.byKey(const ValueKey('cardio-field-distance')),
      '12',
    );
    await tester.tap(find.byKey(const ValueKey('cardio-ergometer-save')));
    await settle(tester);
    expect((await stored(tester, id)).energyMethod, UnitEnergyMethod.power);
    expect(inEnergyRow('aus Leistung geschätzt'), findsOneWidget);

    await editEnergy(tester, energy: '300');
    expect(
      (await stored(tester, id)).energy,
      const UnitEnergyValue(energyKcal: 300, method: UnitEnergyMethod.manual),
    );
    expect(inEnergyRow('300 kcal'), findsOneWidget);
    expect(inEnergyRow('von Hand'), findsOneWidget);

    // Unverändert gespeichert bleibt es von Hand.
    await editEnergy(tester);
    expect((await stored(tester, id)).energyMethod, UnitEnergyMethod.manual);

    await editEnergy(tester, energy: '');
    expect((await stored(tester, id)).energyMethod, UnitEnergyMethod.power);
    expect(inEnergyRow('≈ 295 kcal'), findsOneWidget);
  });

  for (final scale in [1.3, 2.0]) {
    testWidgets('Herkunft bei Textgröße $scale ohne Überlauf', (tester) async {
      final session = await seed(tester);
      await openDetail(tester, session.sessionId, textScale: scale);
      await tester.ensureVisible(energyRow);
      await settle(tester);

      expect(inEnergyRow('aus Leistung geschätzt'), findsOneWidget);
      expect(find.byType(GainerListRow), findsWidgets);
      expect(tester.takeException(), isNull);
    });
  }
}
