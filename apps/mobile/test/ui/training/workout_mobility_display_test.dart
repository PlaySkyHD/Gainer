import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/repositories/training/mobility_catalog_provider.dart';
import 'package:gainer_mobile/domain/models/training/mobility_exercise.dart';
import 'package:gainer_mobile/domain/models/training/workout_model.dart';
import 'package:gainer_mobile/ui/core/components/components.dart';
import 'package:gainer_mobile/ui/features/training/active_workout_controller.dart';
import 'package:gainer_mobile/ui/features/training/training_home_screen.dart';
import 'package:gainer_mobile/ui/features/training/workout_summary_screen.dart';

import '../core/kennung_finder.dart';
import 'training_plans_test_support.dart';
import 'training_test_support.dart';

// Block „Dehnen & Mobilität“ nach dem Training: Tagebuchzeile und
// Zusammenfassung (Issue #423).

const _hamstring = MobilityExercise(
  id: 'm-hamstring',
  name: 'Beinbeuger-Dehnung',
  instructions: 'Beuge dich mit geradem Rücken nach vorn.',
  kind: MobilityKind.stretch,
  regions: ['legs'],
  equipment: 'none',
  perSide: true,
  defaultDurationSeconds: 30,
  catalogVersion: '2026.12.1-mobility',
);
const _wrist = MobilityExercise(
  id: 'm-wrist',
  name: 'Handgelenkkreisen',
  instructions: 'Kreise mit den Handgelenken.',
  kind: MobilityKind.mobility,
  regions: ['arms'],
  equipment: 'none',
  perSide: false,
  defaultDurationSeconds: 60,
  catalogVersion: '2026.12.1-mobility',
);

class _Catalog implements MobilityCatalogProvider {
  @override
  bool get lastLoadWasStale => false;

  @override
  Future<List<MobilityExercise>?> readCachedCatalog() async => const [
    _hamstring,
    _wrist,
  ];

  @override
  Future<List<MobilityExercise>> loadCatalog() async => const [
    _hamstring,
    _wrist,
  ];
}

MobilityEntry _entry(String id, MobilityExercise exercise, int seconds) =>
    MobilityEntry(
      mobilityEntryId: id,
      mobilityExerciseId: exercise.id,
      durationSeconds: seconds,
      perSide: exercise.perSide,
    );

/// Sechs Einträge mit zusammen 420 s: 3 × 60 s je Seite (360 s) und
/// 3 × 20 s.
final _sixEntries = [
  for (var i = 0; i < 3; i++) _entry('side-$i', _hamstring, 60),
  for (var i = 0; i < 3; i++) _entry('plain-$i', _wrist, 20),
];

void main() {
  late TrainingHarness harness;
  late ActiveWorkoutController active;

  setUp(() async {
    harness = await TrainingHarness.create(mobilityCatalog: _Catalog());
    active = ActiveWorkoutController(harness.repository);
  });

  tearDown(() async {
    active.dispose();
    await harness.dispose();
  });

  Future<String> seedFinished(
    WidgetTester tester, {
    required String title,
    required DateTime start,
    List<MobilityEntry> entries = const [],
  }) async {
    final workout = await tester.runAsync(() async {
      final finished = await harness.seedWorkout(
        title: title,
        start: start,
        end: start.add(const Duration(hours: 1)),
        blocks: [strengthBlock('Bankdrücken', 2, id: title)],
      );
      return harness.repository.saveWorkout(
        finished.copyWith(mobilityEntries: entries),
      );
    });
    return workout!.workoutId;
  }

  Future<void> pumpHome(WidgetTester tester, {double textScale = 1}) async {
    usePhoneSize(tester);
    await tester.pumpWidget(
      trainingTestApp(
        textScale: textScale,
        home: TrainingHomeScreen(
          repository: harness.repository,
          activeWorkout: active,
        ),
      ),
    );
    await settle(tester);
  }

  Future<void> pumpSummary(
    WidgetTester tester,
    String workoutId, {
    double textScale = 1,
  }) async {
    usePhoneSize(tester);
    await tester.pumpWidget(
      trainingTestApp(
        textScale: textScale,
        home: WorkoutSummaryScreen(
          repository: harness.repository,
          workoutId: workoutId,
        ),
      ),
    );
    await settle(tester);
  }

  testWidgets('Tagebuch zeigt Anzahl und Gesamtdauer des Blocks', (
    tester,
  ) async {
    await seedFinished(
      tester,
      title: 'Push',
      start: DateTime(2026, 10, 15, 18).toUtc(),
      entries: _sixEntries,
    );
    await seedFinished(
      tester,
      title: 'Pull',
      start: DateTime(2026, 10, 14, 18).toUtc(),
      entries: [_entry('one', _wrist, 30)],
    );
    await seedFinished(
      tester,
      title: 'Beine',
      start: DateTime(2026, 10, 13, 18).toUtc(),
    );
    await pumpHome(tester);

    expect(find.text('Dehnen & Mobilität · 6 Übungen · 7 min'), findsOneWidget);
    expect(find.text('Dehnen & Mobilität · 1 Übung · 1 min'), findsOneWidget);
    expect(find.textContaining('Dehnen & Mobilität'), findsNWidgets(2));
    expect(tester.takeException(), isNull);
  });

  testWidgets('Zusammenfassung listet Einträge mit Dauer und Gesamtdauer', (
    tester,
  ) async {
    final id = await seedFinished(
      tester,
      title: 'Push',
      start: DateTime.utc(2026, 10, 17, 8),
      entries: [_entry('a', _hamstring, 60), _entry('b', _wrist, 30)],
    );
    await pumpSummary(tester, id);

    final card = find.byKey(const ValueKey('summary-mobility'));
    await tester.scrollUntilVisible(card, 200);
    expect(
      find.descendant(of: card, matching: findKennung('Dehnen & Mobilität')),
      findsOneWidget,
    );
    expect(find.text('2 Übungen'), findsOneWidget);
    expect(find.text('Beinbeuger-Dehnung'), findsOneWidget);
    expect(find.text('60 s je Seite'), findsOneWidget);
    expect(find.text('Handgelenkkreisen'), findsOneWidget);
    expect(find.text('30 s'), findsOneWidget);
    // 2 × 60 s + 30 s = 150 s → 3 min (kaufmännisch gerundet).
    expect(find.text('Gesamt'), findsOneWidget);
    final total = tester.widget<GainerReadout>(
      find.byKey(const ValueKey('summary-mobility-total')),
    );
    expect((total.value, total.unit), ('3', 'min'));
    // Volumen nur aus den Sätzen: 2 × 40 kg × 10.
    final volume = tester.widget<GainerReadout>(
      find.byKey(const ValueKey('summary-volume')),
    );
    expect((volume.value, volume.unit), ('800', 'kg'));
  });

  testWidgets('Zusammenfassung ohne Einträge zeigt keinen Block', (
    tester,
  ) async {
    final id = await seedFinished(
      tester,
      title: 'Push',
      start: DateTime.utc(2026, 10, 17, 8),
    );
    await pumpSummary(tester, id);

    await tester.drag(find.byType(ListView), const Offset(0, -2000));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('summary-mobility')), findsNothing);
  });

  // Die Zusammenfassung stapelt ab 1,3; knapp darunter und 2,0 auf 320 pt
  // prüft `graphit_overflow_test.dart`. Hier 2,0 mit dem Tagebuch.
  testWidgets('Textgröße 2.0: Tagebuch und Zusammenfassung', (tester) async {
    final id = await seedFinished(
      tester,
      title: 'Push',
      start: DateTime(2026, 10, 15, 18).toUtc(),
      entries: _sixEntries,
    );
    await pumpHome(tester, textScale: 2);
    expect(find.text('Dehnen & Mobilität · 6 Übungen · 7 min'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await pumpSummary(tester, id, textScale: 2);
    final total = find.text('Gesamt');
    await tester.scrollUntilVisible(total, 200);
    expect(total, findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
