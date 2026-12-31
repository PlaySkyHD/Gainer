import 'package:flutter/foundation.dart';

import '../../../domain/models/insights/year_review.dart';
import '../../../domain/models/training/set_outliers.dart';
import '../../../domain/models/training/training_schedule.dart';
import '../../../domain/models/training/workout_input.dart';
import '../../../domain/models/training/workout_model.dart';
import '../cardio/cardio_repository.dart';
import '../sync/local_sync_store.dart';
import '../training/statistics_warmup_setting.dart';
import '../training/training_log_repository.dart';

/// Metadaten-Schlüssel des Jahres, dessen Karte ausgeblendet ist. Gerätelokal
/// und kontogebunden, nicht synchronisiert.
const yearReviewDismissedYearKey = 'yearReview:dismissedYear';

/// Metadaten-Schlüssel des Jahres, dessen Rückblick zuletzt geöffnet wurde.
const yearReviewSeenYearKey = 'yearReview:seenYear';

/// Metadaten-Schlüssel des ausgeschalteten Tons, für alle Jahre. Ebenfalls
/// gerätelokal und kontogebunden.
const yearReviewSoundOffKey = 'yearReview:soundOff';

/// Metadaten-Schlüssel der mit „Stimmt so“ bestätigten Sätze eines Jahres.
String yearReviewConfirmedSetsKey(int year) => 'yearReview:confirmedSets:$year';

/// Eine Bestätigung gilt nur für genau diese Werte des Satzes.
typedef SetConfirmation = ({String setId, double? weightKg, int? repetitions});

SetConfirmation confirmationOf(LoggedSet set) =>
    (setId: set.setId, weightKg: set.weightKg, repetitions: set.repetitions);

/// Alle Daten des Rückblicks, noch mit den offenen Sätzen.
class YearReviewData {
  const YearReviewData({
    required this.input,
    this.confirmed = const {},
    this.weightUnit = WeightUnit.kg,
  });

  final YearReviewInput input;
  final Set<SetConfirmation> confirmed;
  final WeightUnit weightUnit;

  YearReviewData withConfirmed(Set<SetConfirmation> confirmed) =>
      YearReviewData(
        input: input,
        confirmed: confirmed,
        weightUnit: weightUnit,
      );

  /// Auffällige Sätze des Jahres ohne Bestätigung.
  List<SetOutlier> get openSets {
    final year = input.year;
    return [
      for (final outlier in findSetOutliers(
        input.workouts.where((workout) => _yearOf(workout) <= year),
        checks: (workout) => _yearOf(workout) == year,
      ))
        if (!confirmed.contains(confirmationOf(outlier.set))) outlier,
    ];
  }

  /// Rückblick ohne die Sätze [open]; Tag und Dauer ihrer Trainings zählen.
  YearReview reviewWithout(List<SetOutlier> open) {
    final setIds = {for (final outlier in open) outlier.set.setId};
    return computeYearReview(
      setIds.isEmpty
          ? input
          : input.withWorkouts([
              for (final workout in input.workouts)
                withoutSets(workout, setIds),
            ]),
    );
  }

  static int _yearOf(Workout workout) =>
      localDayOfUtc(workout.startedAtUtc).year;
}

/// Liest die Daten des Jahresrückblicks und merkt sich Bestätigungen und die
/// ausgeblendete Karte.
abstract interface class YearReviewSource {
  /// Meldet jede gespeicherte Änderung der Bestätigungen, auch eine nach dem
  /// Schließen des Rückblicks.
  Listenable get confirmationChanges;

  Future<YearReviewData> read(int year);

  /// Trainingstage des Jahres, ohne den übrigen Rückblick zu lesen.
  Future<int> readTrainingDays(int year);

  Future<bool> isDismissed(int year);

  Future<void> dismiss(int year);

  /// Ob der Rückblick auf diesem Gerät schon geöffnet wurde.
  Future<bool> isSeen(int year);

  Future<void> markSeen(int year);

  /// Ob der Rückblick Ton spielt; ohne gespeicherte Wahl ja.
  Future<bool> isSoundOn();

  Future<void> setSoundOn(bool on);

  /// Bestätigungen des Jahres, ohne den übrigen Rückblick zu lesen.
  Future<Set<SetConfirmation>> readConfirmed(int year);

  /// Speichert „Stimmt so“ und liefert alle Bestätigungen des Jahres.
  Future<Set<SetConfirmation>> confirm(int year, SetConfirmation set);

  /// Nimmt [confirm] zurück und liefert die übrigen Bestätigungen.
  Future<Set<SetConfirmation>> revoke(int year, SetConfirmation set);
}

/// Jahresrückblick aus den lokalen Repositories, also auch offline. Je Konto
/// gibt es eine Quelle, damit Übersicht, Statistik und Rückblick dieselben
/// Änderungen sehen.
class LocalYearReviewSource implements YearReviewSource {
  LocalYearReviewSource({required this.training, this.cardio, this.onHandled});

  final TrainingLogRepository training;
  final CardioRepository? cardio;

  /// Läuft, nachdem gespeichert ist, dass der Rückblick geöffnet oder seine
  /// Karte ausgeblendet wurde.
  final void Function()? onHandled;

  /// Letzter Schreibvorgang; der nächste beginnt erst danach, sonst ginge bei
  /// schnellem Tippen eine Bestätigung verloren.
  Future<void> _lastWrite = Future.value();

  final _confirmationChanges = ValueNotifier(0);

  @override
  Listenable get confirmationChanges => _confirmationChanges;

  LocalSyncStore get _store => training.store;

  @override
  Future<YearReviewData> read(int year) async => YearReviewData(
    input: YearReviewInput(
      year: year,
      workouts: await training.readDiary(),
      cardioSessions: await cardio?.readSessions() ?? const [],
      checkIns: await training.readCheckIns(),
      catalog: await training.readExercisesOffline(),
      schedule: await training.schedule.read(),
      includeWarmups: await readIncludeWarmupSets(_store),
    ),
    confirmed: await readConfirmed(year),
    weightUnit: await _weightUnit(),
  );

  @override
  Future<int> readTrainingDays(int year) async => yearTrainingDays(
    year,
    workouts: await training.readDiary(),
    cardioSessions: await cardio?.readSessions() ?? const [],
  ).length;

  @override
  Future<bool> isDismissed(int year) async =>
      await _store.readSyncMetadata(yearReviewDismissedYearKey) == year;

  @override
  Future<void> dismiss(int year) => _handle(yearReviewDismissedYearKey, year);

  @override
  Future<bool> isSeen(int year) async =>
      await _store.readSyncMetadata(yearReviewSeenYearKey) == year;

  @override
  Future<void> markSeen(int year) => _handle(yearReviewSeenYearKey, year);

  Future<void> _handle(String key, int year) => _write(() async {
    await _store.writeSyncMetadata(key, year);
    onHandled?.call();
  });

  @override
  Future<bool> isSoundOn() async =>
      await _store.readSyncMetadata(yearReviewSoundOffKey) != true;

  @override
  Future<void> setSoundOn(bool on) =>
      _write(() => _store.writeSyncMetadata(yearReviewSoundOffKey, !on));

  @override
  Future<Set<SetConfirmation>> confirm(int year, SetConfirmation set) =>
      _update(year, (confirmed) => {...confirmed, set});

  @override
  Future<Set<SetConfirmation>> revoke(int year, SetConfirmation set) =>
      _update(year, (confirmed) => {...confirmed}..remove(set));

  Future<Set<SetConfirmation>> _update(
    int year,
    Set<SetConfirmation> Function(Set<SetConfirmation> confirmed) change,
  ) => _write(() async {
    final changed = change(await readConfirmed(year));
    await _store.writeSyncMetadata(yearReviewConfirmedSetsKey(year), [
      for (final (:setId, :weightKg, :repetitions) in changed)
        {'setId': setId, 'weightKg': weightKg, 'repetitions': repetitions},
    ]);
    _confirmationChanges.value++;
    return changed;
  });

  Future<T> _write<T>(Future<T> Function() write) {
    final result = _lastWrite.then((_) => write());
    // Ein Fehler gehört dem Aufrufer und hält die nächsten nicht auf.
    _lastWrite = result.then<void>((_) {}, onError: (_) {});
    return result;
  }

  /// Gespeicherte Bestätigungen; Unlesbares gilt als nicht bestätigt.
  @override
  Future<Set<SetConfirmation>> readConfirmed(int year) async {
    final raw = await _store.readSyncMetadata(yearReviewConfirmedSetsKey(year));
    if (raw is! List) return const {};
    return {
      for (final entry in raw)
        if (entry case {
          'setId': final String setId,
          'weightKg': final num? weightKg,
          'repetitions': final num? repetitions,
        })
          (
            setId: setId,
            weightKg: weightKg?.toDouble(),
            repetitions: repetitions?.toInt(),
          ),
    };
  }

  Future<WeightUnit> _weightUnit() async {
    try {
      return (await training.preferences.read()).weightUnit;
    } on Object {
      return WeightUnit.kg;
    }
  }
}
