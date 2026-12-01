import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/repositories/training/mobility_catalog_provider.dart';
import 'package:gainer_mobile/domain/models/training/mobility_exercise.dart';
import 'package:gainer_mobile/ui/features/training/exercise_library_screen.dart';

import 'exercise_catalog_test_support.dart';
import 'training_plans_test_support.dart';
import 'training_test_support.dart';

const _hamstring = MobilityExercise(
  id: 'm-hamstring',
  name: 'Beinbeuger-Dehnung',
  englishName: 'Hamstring Stretch',
  instructions: 'Beuge dich mit geradem Rücken nach vorn.',
  kind: MobilityKind.stretch,
  regions: ['legs'],
  equipment: 'none',
  perSide: true,
  defaultDurationSeconds: 30,
  catalogVersion: '2026.12.1-mobility',
);
const _roller = MobilityExercise(
  id: 'm-roller',
  name: 'Rückendehnung (Faszienrolle)',
  englishName: 'Roller Back Stretch',
  instructions: 'Rolle langsam nach hinten.',
  kind: MobilityKind.foamRoll,
  regions: ['back'],
  equipment: 'Faszienrolle',
  perSide: false,
  defaultDurationSeconds: 60,
  catalogVersion: '2026.12.1-mobility',
);
const _wrist = MobilityExercise(
  id: 'm-wrist',
  name: 'Handgelenkkreisen',
  englishName: 'Wrist Circles',
  instructions: 'Kreise mit den Handgelenken.',
  kind: MobilityKind.mobility,
  regions: ['arms'],
  equipment: 'none',
  perSide: false,
  defaultDurationSeconds: 30,
  catalogVersion: '2026.12.1-mobility',
);

class _FakeMobilityCatalog implements MobilityCatalogProvider {
  _FakeMobilityCatalog({this.offline = false});

  final bool offline;
  int networkLoads = 0;

  @override
  bool get lastLoadWasStale => offline;

  @override
  Future<List<MobilityExercise>?> readCachedCatalog() async => const [
    _hamstring,
    _roller,
    _wrist,
  ];

  @override
  Future<List<MobilityExercise>> loadCatalog() async {
    networkLoads++;
    return const [_hamstring, _roller, _wrist];
  }
}

Future<CatalogHarness> _open(
  WidgetTester tester,
  MobilityCatalogProvider? provider, {
  double textScale = 1.0,
}) async {
  usePhoneSize(tester);
  final harness = await tester.runAsync(
    () => CatalogHarness.create(mobilityCatalog: provider),
  );
  if (harness == null) throw StateError('Harness nicht erstellt.');
  addTearDown(() => tester.runAsync(harness.dispose));
  await tester.pumpWidget(
    trainingTestApp(
      textScale: textScale,
      home: ExerciseLibraryScreen(repository: harness.repository),
    ),
  );
  await settle(tester);
  return harness;
}

Future<void> _openMobility(WidgetTester tester) async {
  await tester.tap(find.text('Dehnen & Mobilität'));
  await settle(tester);
}

void main() {
  testWidgets('ohne Mobilitätskatalog gibt es kein Segment', (tester) async {
    await _open(tester, null);

    expect(find.text('Dehnen & Mobilität'), findsNothing);
    expect(find.text('Bankdrücken'), findsWidgets);
  });

  testWidgets('Segment zeigt den Katalog mit Art und Regionen', (tester) async {
    await _open(tester, _FakeMobilityCatalog());
    await _openMobility(tester);

    expect(find.text('Beinbeuger-Dehnung'), findsOneWidget);
    expect(find.text('Dehnen · Beine'), findsOneWidget);
    expect(find.text('Faszienrolle · Rücken'), findsOneWidget);
    expect(find.text('Bankdrücken'), findsNothing);
  });

  testWidgets('Suche findet Einträge unter dem englischen Namen', (
    tester,
  ) async {
    await _open(tester, _FakeMobilityCatalog());
    await _openMobility(tester);

    await tester.enterText(find.byType(CupertinoSearchTextField), 'hamstring');
    await settle(tester);
    expect(find.text('Beinbeuger-Dehnung'), findsOneWidget);
    expect(find.text('Handgelenkkreisen'), findsNothing);

    await tester.enterText(find.byType(CupertinoSearchTextField), 'circles');
    await settle(tester);
    expect(find.text('Handgelenkkreisen'), findsOneWidget);
    expect(find.text('Beinbeuger-Dehnung'), findsNothing);
  });

  testWidgets('Filter nach Art blendet andere Einträge aus', (tester) async {
    await _open(tester, _FakeMobilityCatalog());
    await _openMobility(tester);

    await tester.tap(find.byKey(const ValueKey('mobility-catalog-kind')));
    await settle(tester);
    await tester.tap(find.text('Faszienrolle').last);
    await settle(tester);

    expect(find.text('Rückendehnung (Faszienrolle)'), findsOneWidget);
    expect(find.text('Beinbeuger-Dehnung'), findsNothing);
  });

  testWidgets('Filter nach Region blendet andere Einträge aus', (tester) async {
    await _open(tester, _FakeMobilityCatalog());
    await _openMobility(tester);

    await tester.tap(find.byKey(const ValueKey('mobility-catalog-region')));
    await settle(tester);
    await tester.tap(find.text('Arme').last);
    await settle(tester);

    expect(find.text('Handgelenkkreisen'), findsOneWidget);
    expect(find.text('Beinbeuger-Dehnung'), findsNothing);
  });

  testWidgets('Detail-Sheet zeigt Anleitung, je Seite und Dauer', (
    tester,
  ) async {
    await _open(tester, _FakeMobilityCatalog());
    await _openMobility(tester);

    await tester.tap(find.byKey(const ValueKey('mobility-row-m-hamstring')));
    await settle(tester);

    expect(
      find.text('Beuge dich mit geradem Rücken nach vorn.'),
      findsOneWidget,
    );
    expect(find.text('30 s je Seite'), findsOneWidget);
    expect(find.text('Ja'), findsOneWidget);
  });

  testWidgets('offen auch ohne Netz: Cache-Stand wird markiert', (
    tester,
  ) async {
    await _open(tester, _FakeMobilityCatalog(offline: true));
    await _openMobility(tester);

    expect(find.text('Beinbeuger-Dehnung'), findsOneWidget);
    expect(
      find.text('Stand aus dem lokalen Speicher, ohne Verbindung geladen.'),
      findsOneWidget,
    );
  });

  for (final scale in const [1.3, 2.0]) {
    testWidgets('Katalog läuft bei Textgröße $scale nicht über', (
      tester,
    ) async {
      await _open(tester, _FakeMobilityCatalog(), textScale: scale);
      await _openMobility(tester);

      for (final id in const ['m-hamstring', 'm-roller', 'm-wrist']) {
        final row = find.byKey(ValueKey('mobility-row-$id'));
        await scrollIntoView(tester, row);
        expect(row, findsOneWidget);
      }
      await tester.tap(find.byKey(const ValueKey('mobility-row-m-roller')));
      await settle(tester);
      expect(find.text('Rolle langsam nach hinten.'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
