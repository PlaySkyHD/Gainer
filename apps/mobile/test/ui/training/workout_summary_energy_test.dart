import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/domain/models/body/user_profile.dart';
import 'package:gainer_mobile/domain/models/training/unit_energy.dart';
import 'package:gainer_mobile/domain/models/training/workout_model.dart';
import 'package:gainer_mobile/ui/features/training/workout_summary_screen.dart';

import '../../support/unit_energy_support.dart';
import 'training_plans_test_support.dart';
import 'training_test_support.dart';

/// Energie in der Krafttraining-Zusammenfassung (#820).
void main() {
  late TrainingHarness harness;
  late FixedEnergyPeople people;
  final start = DateTime.utc(2026, 10, 17, 8);
  final end = DateTime.utc(2026, 10, 17, 8, 58);
  const metNote =
      'Aktive Energie geschätzt aus Trainingsdauer und Körpergewicht. Mit '
      'Apple Watch wird sie gemessen.';
  final note = find.byKey(const ValueKey('summary-energy-note'));

  /// Sichtbarer Text der Unterzeile; `find.textContaining` läse dort den
  /// VoiceOver-Text der Energie.
  Finder line(String text) => find.byWidgetPredicate(
    (widget) =>
        widget is Text &&
        widget.key == const ValueKey('summary-line') &&
        widget.textSpan!
            .toPlainText(includeSemanticsLabels: false)
            .contains(text),
  );

  setUp(() async {
    people = FixedEnergyPeople.man();
    harness = await TrainingHarness.create(energyPeople: people);
  });

  tearDown(() async => harness.dispose());

  Future<Workout> seed(WidgetTester tester) async => (await tester.runAsync(
    () => harness.seedWorkout(
      title: 'Push',
      start: start,
      end: end,
      blocks: [strengthBlock('Bankdrücken', 2)],
    ),
  ))!;

  Future<void> pumpSummary(
    WidgetTester tester,
    String workoutId, {
    double textScale = 1,
    DateTime? today,
  }) async {
    usePhoneSize(tester);
    await tester.pumpWidget(
      trainingTestApp(
        textScale: textScale,
        home: WorkoutSummaryScreen(
          repository: harness.repository,
          workoutId: workoutId,
          today: today,
        ),
      ),
    );
    await settle(tester);
  }

  testWidgets('geschätzte Energie in der Unterzeile mit Erklärung', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final workout = await seed(tester);
    expect(workout.energy.energyKcal, 200);
    await pumpSummary(tester, workout.workoutId);

    expect(line('· 58 min · ≈ 200 kcal aktiv'), findsOneWidget);
    expect(find.text(metNote), findsOneWidget);
    expect(
      find.bySemanticsLabel(
        RegExp(
          r'58 min, etwa 200 Kilokalorien aktiv, geschätzt aus '
          r'Trainingsdauer und Körpergewicht',
        ),
      ),
      findsOneWidget,
    );
    // Die Kennzahlenreihe bleibt dreispaltig.
    expect(find.bySemanticsLabel(RegExp(r'^Sätze, ')), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp(r'^Energie')), findsNothing);
    semantics.dispose();
  });

  testWidgets('das Datum der Unterzeile gilt vom übergebenen Tag aus', (
    tester,
  ) async {
    final workout = await seed(tester);
    await pumpSummary(
      tester,
      workout.workoutId,
      today: DateTime(2026, 10, 17, 12),
    );
    expect(line('Heute · 58 min'), findsOneWidget);

    await pumpSummary(
      tester,
      workout.workoutId,
      today: DateTime(2027, 1, 4, 12),
    );
    expect(line('17. Okt. 2026 · 58 min'), findsOneWidget);
  });

  testWidgets('Energie der Uhr steht ohne „≈“ und ohne Erklärung', (
    tester,
  ) async {
    final finished = await seed(tester);
    final measured = await tester.runAsync(
      () => harness.repository.saveWorkout(
        finished.copyWith(
          energy: const UnitEnergyValue(
            energyKcal: 321,
            method: UnitEnergyMethod.watch,
          ),
        ),
      ),
    );
    await pumpSummary(tester, measured!.workoutId);

    expect(line('· 58 min · 321 kcal aktiv'), findsOneWidget);
    expect(note, findsNothing);
  });

  testWidgets('ohne Körpergewicht fehlt die Energie mit Grund', (tester) async {
    people.person = const UnitEnergyPerson(sex: ProfileSex.male, ageYears: 35);
    final workout = await seed(tester);
    expect(workout.energy, UnitEnergyValue.none);
    await pumpSummary(tester, workout.workoutId);

    expect(find.textContaining('kcal'), findsNothing);
    expect(find.text('Gewicht fehlt für die Schätzung'), findsOneWidget);
  });

  for (final scale in [1.0, 1.3, 2.0]) {
    testWidgets('Energie und Erklärung bei Textgröße $scale ohne Überlauf', (
      tester,
    ) async {
      final workout = await seed(tester);
      await pumpSummary(tester, workout.workoutId, textScale: scale);

      expect(line('· 58 min · ≈ 200 kcal aktiv'), findsOneWidget);
      expect(find.text(metNote), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
