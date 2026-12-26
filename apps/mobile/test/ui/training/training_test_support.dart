import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/repositories/cardio/cardio_repository.dart';
import 'package:gainer_mobile/data/repositories/privacy/ai_consent_repository.dart';
import 'package:gainer_mobile/data/repositories/profile/personal_data.dart';
import 'package:gainer_mobile/data/repositories/sync/local_sync_store.dart';
import 'package:gainer_mobile/data/repositories/training/api_exercise_catalog_provider.dart';
import 'package:gainer_mobile/data/repositories/training/mobility_catalog_provider.dart';
import 'package:gainer_mobile/data/repositories/training/muscle_suggestion_service.dart';
import 'package:gainer_mobile/data/repositories/training/training_log_repository.dart';
import 'package:gainer_mobile/data/repositories/training/unit_energy_people.dart';
import 'package:gainer_mobile/data/services/local/local_database.dart';
import 'package:gainer_mobile/domain/models/training/workout_model.dart';
import 'package:gainer_mobile/ui/core/theme.dart';

import '../../support/personal_data_support.dart';

const trainingAccountId = '00000000-0000-4000-8000-000000000011';

String testId(int value) =>
    '00000000-0000-4000-8000-${value.toString().padLeft(12, '0')}';

class _NoCatalog implements ExerciseCatalogProvider {
  @override
  bool get lastLoadWasStale => false;

  @override
  Future<BaseCatalog> loadBaseCatalog() async =>
      const BaseCatalog(exercises: []);
}

/// In-Memory-Datenbank mit Repository und steuerbarer Uhr.
class TrainingHarness {
  TrainingHarness._(this.database, this.store, this.repository, this._clock);

  final LocalDatabase database;
  final LocalSyncStore store;
  final TrainingLogRepository repository;
  final _Clock _clock;

  DateTime get now => _clock.value;

  set now(DateTime value) => _clock.value = value;

  /// Mit [personalData] kommt die Gewichtseinheit wie in der App aus
  /// „Persönliche Daten“, und das Trainingsmenü verweist dorthin.
  static Future<TrainingHarness> create({
    DateTime? now,
    MuscleSuggestionService? muscleSuggestions,
    AiConsentRepository? aiConsent,
    bool personalData = false,
    MobilityCatalogProvider? mobilityCatalog,
    bool cardio = false,
    UnitEnergyPersonSource? energyPeople,
    ExerciseCatalogProvider? catalog,
  }) async {
    final database = LocalDatabase(NativeDatabase.memory());
    final store = LocalSyncStore(
      database: database,
      accountId: trainingAccountId,
    );
    final clock = _Clock(now ?? DateTime.utc(2026, 10, 17, 9));
    var id = 100;
    final personal = personalData
        ? personalDataFor(store, now: clock.value)
        : null;
    final repository = TrainingLogRepository(
      store: store,
      catalog: catalog ?? _NoCatalog(),
      ids: () => testId(id++),
      clock: () => clock.value,
      muscleSuggestions: muscleSuggestions,
      aiConsent: aiConsent,
      personalData: personal,
      mobilityCatalog: mobilityCatalog,
      energyPeople: energyPeople,
      // Cardio-Einheiten im selben Store, wie in der App; für Cardio-Blöcke.
      cardio: cardio
          ? CardioRepository(
              store: store,
              ids: () => testId(id++),
              clock: () => clock.value,
            )
          : null,
    );
    return TrainingHarness._(database, store, repository, clock);
  }

  /// „Persönliche Daten“, wenn mit `personalData: true` angelegt.
  PersonalData? get personalData => repository.personalData;

  /// Legt ein Training an. Mit [end] wird es zu diesem Zeitpunkt beendet.
  Future<Workout> seedWorkout({
    required String title,
    required DateTime start,
    DateTime? end,
    List<WorkoutBlock> blocks = const [],
  }) async {
    now = start;
    var workout = await repository.startEmpty(title: title);
    if (blocks.isNotEmpty) {
      workout = await repository.saveWorkout(
        workout.copyWith(exercises: blocks),
      );
    }
    if (end != null) {
      now = end;
      workout = await repository.finishWorkout(workout.workoutId);
    }
    return workout;
  }

  /// Ordnet alle Trainings von der Übung [from] der Übung [to] zu, wie das
  /// Zusammenführen es im lokalen Speicher tut.
  Future<void> moveExercise(String from, String to) async {
    for (final workout in await repository.readDiary()) {
      await repository.saveWorkout(
        workout.copyWith(
          exercises: [
            for (final block in workout.exercises)
              block.sourceExerciseId == from
                  ? block.copyWith(sourceExerciseId: to)
                  : block,
          ],
        ),
      );
    }
  }

  /// Tut so, als hätte der Server alle bisherigen Einträge bestätigt; weitere
  /// Änderungen werden dann als eigene Einträge eingereiht.
  Future<void> markOutboxSent() => database
      .update(database.localOutbox)
      .write(const LocalOutboxCompanion(status: Value('clean')));

  Future<void> dispose() async {
    await personalData?.dispose();
    await database.close();
  }
}

class _Clock {
  _Clock(this.value);
  DateTime value;
}

/// Satzblock mit gewichteten Sätzen für Tests des Tagebuchs.
WorkoutBlock strengthBlock(String name, int sets, {String id = 'block'}) =>
    WorkoutBlock(
      workoutExerciseId: '$id-$name',
      sourceExerciseId: '$id-source-$name',
      exerciseNameSnapshot: name,
      exerciseTypeSnapshot: ExerciseKind.strength,
      sets: [
        for (var i = 0; i < sets; i++)
          LoggedSet(setId: '$id-$name-set-$i', weightKg: 40, repetitions: 10),
      ],
    );

/// Lässt echte Datenbankantworten eintreffen und pumpt danach alle Frames.
Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 10)),
    );
    await tester.pump();
  }
  await tester.pumpAndSettle();
}

/// Verlässt das fokussierte Satzfeld. Ein getippter Satz gilt erst damit als
/// erfasst (Haken, Rückmeldung, Pausenautostart).
Future<void> leaveSetField(WidgetTester tester) async {
  FocusManager.instance.primaryFocus?.unfocus();
  await settle(tester);
}

/// Lässt eine kurze Bestätigung (`showGainerConfirmation`) ablaufen, damit am
/// Testende kein Timer offen bleibt.
Future<void> finishConfirmation(WidgetTester tester) async {
  await tester.pump(const Duration(seconds: 2));
  await tester.pumpAndSettle();
}

/// Hülle für Widget-Tests mit Gainer-Farbrollen in der gewünschten Helligkeit
/// und Farbwelt ([world], Standard Graphit; Mitternacht für Tönung und Glow).
Widget trainingTestApp({
  required Widget home,
  Brightness brightness = Brightness.light,
  double textScale = 1,
  GainerColorWorld world = GainerColorWorlds.standard,
}) => CupertinoApp(
  debugShowCheckedModeBanner: false,
  theme: GainerTheme.forBrightness(brightness),
  builder: (context, child) => MediaQuery(
    data: MediaQuery.of(context).copyWith(
      platformBrightness: brightness,
      textScaler: TextScaler.linear(textScale),
    ),
    child: GainerDesign(colorWorld: world, child: child!),
  ),
  home: home,
);

/// Scrollt die Seite, bis [finder] gebaut ist, und holt ihn ganz ins Bild.
/// Lange Seiten bauen Abschnitte außerhalb des Bildes erst beim Scrollen.
Future<void> scrollIntoView(WidgetTester tester, Finder finder) async {
  final list = find.byType(CustomScrollView).first;
  for (final step in const [-200.0, 200.0]) {
    for (var i = 0; i < 30 && finder.evaluate().isEmpty; i++) {
      await tester.drag(list, Offset(0, step));
      await tester.pump();
    }
  }
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
}

/// Klappt alle zugeklappten erledigten Übungen eines laufenden Trainings auf,
/// für Tests, die mit ihren Satzzeilen arbeiten.
Future<void> expandCompletedBlocks(WidgetTester tester) async {
  final collapsed = find.byWidgetPredicate(
    (widget) =>
        widget.key is ValueKey<String> &&
        (widget.key! as ValueKey<String>).value.startsWith(
          'workout-block-collapsed-',
        ),
  );
  while (collapsed.evaluate().isNotEmpty) {
    await tester.tap(collapsed.first);
    await settle(tester);
  }
}
