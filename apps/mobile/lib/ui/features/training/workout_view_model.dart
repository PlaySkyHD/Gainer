import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../data/repositories/insights/year_review_source.dart';
import '../../../data/repositories/profile/personal_data.dart';
import '../../../data/repositories/training/mobility_catalog_provider.dart';
import '../../../data/repositories/training/training_log_repository.dart';
import '../../../data/repositories/training/training_preferences.dart';
import '../../../domain/models/body/body_tracking.dart';
import '../../../domain/models/cardio/cardio_session.dart';
import '../../../domain/models/health/daily_recovery.dart';
import '../../../domain/models/timer/training_rest_settings.dart';
import '../../../domain/models/training/cardio_block.dart';
import '../../../domain/models/training/exercise_catalog_model.dart';
import '../../../domain/models/training/mobility_exercise.dart';
import '../../../domain/models/training/previous_values.dart';
import '../../../domain/models/training/set_outliers.dart';
import '../../../domain/models/training/training_analysis.dart';
import '../../../domain/models/training/training_plan_model.dart';
import '../../../domain/models/training/training_schedule.dart';
import '../../../domain/models/training/training_suggestion.dart';
import '../../../domain/models/training/training_trends.dart';
import '../../../domain/models/training/warmup.dart';
import '../../../domain/models/training/workout_heart_rate.dart';
import '../../../domain/models/training/workout_heart_rate_analysis.dart';
import '../../../domain/models/training/workout_input.dart';
import '../../../domain/models/training/workout_model.dart';
import '../../../domain/models/training/workout_rules.dart';
import '../../../domain/models/training/workout_validation.dart';
import 'active_workout_controller.dart';
import 'rest_timer_controller.dart';
import 'training_format.dart';

enum WorkoutFinishOutcome { finished, failed }

const _maxTitleLength = 160;

/// So lange nach dem Erfassen öffnet ein Tipp auf den Haken den Satz nicht
/// wieder. Ein Doppeltipp mit verschwitzten Fingern soll nicht erfassen und
/// sofort wieder öffnen.
const reopenSetGuard = Duration(milliseconds: 500);

/// Schritt des Dauer-Steppers eines Mobilitätseintrags.
const mobilityDurationStepSeconds = 15;

/// Zustand eines Trainings im Trainingsscreen. Jede Änderung wird sofort
/// lokal angezeigt und über [TrainingLogRepository.saveWorkout] gespeichert.
/// Schlägt das Speichern fehl, bleibt die Änderung in der Ansicht erhalten und
/// kann mit [retrySave] erneut gesendet werden.
///
/// Feldänderungen rufen die Methoden auf, die jeweils eine vollständige
/// Workout-Fassung über [edit] speichern. Ungültige Eingaben kommen nicht bis
/// hierher; die Ansicht prüft sie vorher und ruft dann nichts auf.
class WorkoutViewModel extends ChangeNotifier {
  WorkoutViewModel({
    required this.repository,
    required this.activeWorkout,
    required this.workoutId,
    this.setConfirmations,
  }) : _preferences = repository.preferences {
    _preferences.weightUnit.addListener(_onWeightUnit);
    repository.cardio?.changes.addListener(_onCardioChanged);
    repository.planChanges.addListener(_onPlansChanged);
    setConfirmations?.confirmationChanges.addListener(_onConfirmationsChanged);
    _trainingPresetsSubscription = activeWorkout.restSettings?.watch().listen(
      _onTrainingPresets,
      onError: (Object _) {},
    );
  }

  final TrainingLogRepository repository;
  final ActiveWorkoutController activeWorkout;
  final String workoutId;

  /// Bestätigungen auffälliger Sätze; ohne Quelle gibt es keine Hinweise
  /// (Befehle von Uhr und Sperrbildschirm).
  final YearReviewSource? setConfirmations;

  final TrainingPreferences _preferences;
  Workout? _workout;
  List<Workout> _diary = const [];
  Map<String, String?> _exerciseNotes = const {};
  Set<String> _baseExerciseIds = const {};
  Map<String, MobilityExercise> _mobilityCatalog = const {};
  Map<String, CardioSession> _cardioSessions = const {};
  TrainingPreferenceValues _settings = const TrainingPreferenceValues();
  List<DailyCheckIn> _checkIns = const [];
  List<CatalogExercise> _catalog = const [];
  List<BodyGoal> _bodyGoals = const [];
  List<DailyRecoveryDay> _recoveryDays = const [];
  List<TrainingPlanModel> _plans = const [];
  TrainingRestSettings _trainingPresets = TrainingRestSettings.defaults;
  StreamSubscription<StoredTrainingRestSettings>? _trainingPresetsSubscription;
  TrainingAnalysis? _analysis;

  /// Eingaben, aus denen [_analysis] gerechnet ist (Identität und Starttag).
  ({
    List<Workout> diary,
    List<DailyCheckIn> checkIns,
    List<CatalogExercise> catalog,
    List<BodyGoal> bodyGoals,
    List<DailyRecoveryDay> recoveryDays,
    List<TrainingPlanModel> plans,
    String? planId,
    LocalDay today,
  })?
  _analyzedInputs;
  bool isLoading = false;
  String? errorMessage;
  bool _hasUnsavedChanges = false;
  bool _disposed = false;

  /// Wird gerufen, sobald ein Satz erfasst ist: sofort bei Statusfeld, Uhr
  /// und Vorwerten, bei Tastatureingabe erst mit deren Abschluss
  /// ([settleSet]). Die Ansicht gibt darüber Haptik und VoiceOver-Ansage.
  void Function(String blockId, String setId)? onSetRecorded;

  /// Wird vor jeder Änderung an einer Übung gerufen (Werte, Sätze, Notiz).
  /// Die Ansicht weiß so, in welcher Übung gerade gearbeitet wird; der Stand
  /// davor ist noch angezeigt.
  void Function(String blockId)? onBlockEdited;

  /// Zeitpunkt, zu dem ein Satz zuletzt vollständig wurde, je Satz-ID. Nur im
  /// Speicher, für [wasJustRecorded].
  final Map<String, DateTime> _recordedAt = {};

  /// Satz, den eine getippte Änderung vollständig gemacht hat, dessen
  /// Eingabe aber noch läuft (#816). Nur im Speicher; nach einem Neustart
  /// gilt ein vollständiger Satz wie jeder andere als erfasst.
  ({String blockId, String setId})? _pending;

  /// Bestätigte Sätze samt Jahr, für das sie gelesen wurden.
  ({int year, Set<SetConfirmation> sets})? _confirmed;

  /// Fehlgeschlagene Versuche, „Stimmt so“ zu speichern, je Satz und Werten.
  final Map<SetConfirmation, int> _confirmFailures = {};

  /// Satz, in dem gerade getippt wird, und sein Hinweis vor der ersten Ziffer.
  /// Zwischenstände wie die „8“ von „85“ ändern den Hinweis nicht.
  ({String setId, SetOutlier? before})? _typing;

  /// Übliche Werte zum Verlauf [_usualFrom].
  UsualSetValues? _usual;
  List<Workout>? _usualFrom;

  /// Auffällige Sätze je Satz-ID, gerechnet für diesen Stand.
  ({Workout workout, UsualSetValues usual, Map<String, SetOutlier> bySet})?
  _outliers;

  /// Serialisiert Speichervorgänge, damit sich Schreibzugriffe nicht überholen.
  Future<void> _queue = Future.value();

  /// Zahl der Speichervorgänge, die in [_queue] warten oder laufen.
  int _openSaves = 0;

  Workout? get workout => _workout;

  Workout? _analyzed;
  WorkoutHeartRateAnalysis? _heartRateAnalysis;

  /// Pulsauswertung des beendeten Trainings (#804); null im laufenden
  /// Training oder ohne gespeicherte Reihe. Je Stand einmal gerechnet.
  WorkoutHeartRateAnalysis? get heartRateAnalysis {
    final workout = _workout;
    if (workout == null || workout.isActive) return null;
    if (!identical(workout, _analyzed)) {
      _analyzed = workout;
      _heartRateAnalysis = WorkoutHeartRateAnalysis.of(workout);
    }
    return _heartRateAnalysis;
  }

  /// Satz mit laufender Eingabe: vollständig gespeichert, aber bis zum
  /// Abschluss der Eingabe noch nicht erfasst. null ohne laufende Eingabe.
  String? get pendingSetId => _pending?.setId;

  bool get isActive => _workout?.isActive ?? false;

  bool get hasUnsavedChanges => _hasUnsavedChanges;

  /// Anzeigeeinheit und RIR-Sichtbarkeit des Kontos.
  TrainingPreferenceValues get settings => _settings;

  WeightUnit get weightUnit => _settings.weightUnit;

  /// „Persönliche Daten“ mit der Gewichtseinheit; ohne Wert bietet das Menü
  /// keinen Weg dorthin.
  PersonalData? get personalData => repository.personalData;

  bool get showRir => _settings.showRir;

  /// Die Einheit kommt aus „Persönliche Daten“ und folgt Änderungen dort.
  void _onWeightUnit() {
    final unit = _preferences.weightUnit.value;
    if (_disposed || unit == _settings.weightUnit) return;
    _settings = _settings.copyWith(weightUnit: unit);
    _notify();
  }

  /// Details auf dem Sperrbildschirm freigegeben (Training, Übung, Satzposition).
  bool get liveActivityDetails => _settings.liveActivityDetails;

  /// Unten „Aufwärmen“ und „Normal“ statt einer Taste „Pause starten“.
  bool get restKindButtons => _settings.restKindButtons;

  /// Vorwerte je Block-ID, eine Position je Satz. `null` ohne Vorwert.
  Map<String, List<LoggedSet?>> get previousValues {
    final current = _workout;
    if (current == null) return const {};
    return previousValuesFor(current, _diary);
  }

  /// „Vorschläge als Vorwerte“: Platzhalter der Arbeitssätze zeigen die
  /// Empfehlung der Trainingsanalyse (#897). Synchronisierte Kontoeinstellung.
  bool get suggestionsAsPreviousValues =>
      _trainingPresets.suggestionsAsPreviousValues;

  /// „Vorschlag-Hinweis anzeigen“; wirkt nur mit
  /// [suggestionsAsPreviousValues].
  bool get showSuggestionHint => _trainingPresets.showSuggestionHint;

  void _onTrainingPresets(StoredTrainingRestSettings stored) {
    if (_disposed || stored.settings == _trainingPresets) return;
    _trainingPresets = stored.settings;
    _notify();
  }

  Future<void> setSuggestionsAsPreviousValues(bool enabled) =>
      _saveTrainingPresets(
        _trainingPresets.copyWith(suggestionsAsPreviousValues: enabled),
        () => activeWorkout.restSettings?.save(
          suggestionsAsPreviousValues: enabled,
        ),
      );

  Future<void> setShowSuggestionHint(bool enabled) => _saveTrainingPresets(
    _trainingPresets.copyWith(showSuggestionHint: enabled),
    () => activeWorkout.restSettings?.save(showSuggestionHint: enabled),
  );

  /// Zeigt [next] sofort und speichert ihn über die Quelle der Vorgaben.
  Future<void> _saveTrainingPresets(
    TrainingRestSettings next,
    Future<StoredTrainingRestSettings>? Function() save,
  ) async {
    if (next == _trainingPresets) return;
    final before = _trainingPresets;
    _trainingPresets = next;
    _notify();
    try {
      await save();
    } catch (_) {
      if (_disposed) return;
      _trainingPresets = before;
      errorMessage = 'Die Einstellung konnte nicht gespeichert werden.';
      _notify();
    }
  }

  /// Empfehlung der Trainingsanalyse für die Übung von [block], wenn sie als
  /// Vorwert dient: nur im laufenden Training und mit „Vorschläge als
  /// Vorwerte“. Gerechnet wie in der Trainingsanalyse (3 Monate, `today` =
  /// lokaler Starttag, nur abgeschlossene Trainings), lokal und offline.
  /// Bei zu wenigen Daten (`insufficientData`) gibt es keinen Vorschlag.
  TrainingRecommendation? recommendationFor(WorkoutBlock block) {
    if (!isActive || !suggestionsAsPreviousValues) return null;
    // Empfehlungen gelten für Wiederholungen, auch wenn die Übung inzwischen
    // auf Zeit läuft (#1189).
    if (!block.exerciseTypeSnapshot.hasRepetitions) return null;
    for (final item
        in _currentAnalysis()?.exercises ?? const <ExerciseAnalysis>[]) {
      if (item.exerciseId != block.sourceExerciseId) continue;
      // Zu wenige Daten: keine Änderung und keine Hinweiszeile (#897).
      // Ohne Einheit aus dem Plan stammte der Wert aus einem anderen Plan.
      return item.status == ExerciseProgressStatus.insufficientData ||
              !item.suggestsForPlan
          ? null
          : item.recommendation;
    }
    return null;
  }

  /// Wiederholungsziel des Plans für die Übung im aktiven Training, unabhängig
  /// von den Schaltern für Vorschläge; `null` ohne Ziel, ohne lokalen Plan und
  /// bei Übungen auf Zeit oder Strecke. `workingSets` sind die Arbeitssätze im
  /// Plan.
  ({RepetitionRange range, int workingSets})? planTargetOf(WorkoutBlock block) {
    final planId = _workout?.sourcePlanId;
    if (!isActive ||
        planId == null ||
        !block.exerciseTypeSnapshot.hasRepetitions) {
      return null;
    }
    final entries = _plans
        .where((plan) => plan.planId == planId)
        .expand((plan) => plan.entries)
        .where((entry) => entry.exerciseId == block.sourceExerciseId);
    for (final entry in entries) {
      if (entry.repetitionTarget case final range?) {
        return (range: range, workingSets: entry.workingSets);
      }
    }
    return null;
  }

  /// Analyse je Verlauf, Check-ins, Katalog, Plänen und Starttag nur einmal
  /// rechnen.
  TrainingAnalysis? _currentAnalysis() {
    final workout = _workout;
    if (workout == null) return null;
    final today = localDayOfUtc(workout.startedAtUtc);
    final inputs = _analyzedInputs;
    if (inputs != null &&
        identical(inputs.diary, _diary) &&
        identical(inputs.checkIns, _checkIns) &&
        identical(inputs.catalog, _catalog) &&
        identical(inputs.bodyGoals, _bodyGoals) &&
        identical(inputs.recoveryDays, _recoveryDays) &&
        identical(inputs.plans, _plans) &&
        inputs.planId == workout.sourcePlanId &&
        inputs.today == today) {
      return _analysis;
    }
    _analyzedInputs = (
      diary: _diary,
      checkIns: _checkIns,
      catalog: _catalog,
      bodyGoals: _bodyGoals,
      recoveryDays: _recoveryDays,
      plans: _plans,
      planId: workout.sourcePlanId,
      today: today,
    );
    try {
      _analysis = TrainingAnalysis.compute(
        _diary,
        checkIns: _checkIns,
        catalog: _catalog,
        period: TrendPeriod.threeMonths,
        today: today,
        options: TrainingAnalysisOptions(
          bodyGoals: _bodyGoals,
          recoveryDays: _recoveryDays,
          plans: _plans,
          planIds: [?workout.sourcePlanId],
        ),
      );
    } catch (_) {
      // Ohne Analyse zeigt das Training die Werte vom letzten Mal.
      _analysis = null;
    }
    return _analysis;
  }

  /// Angezeigte Platzhalter je Block-ID: der Vorschlag nach
  /// [suggestedPlaceholders], sonst die Vorwerte ([previousValues]).
  Map<String, List<LoggedSet?>> get placeholderValues {
    final current = _workout;
    if (current == null) return const {};
    final previous = previousValues;
    return {
      for (final block in current.exercises)
        block.workoutExerciseId: suggestedPlaceholders(
          block,
          previous[block.workoutExerciseId] ?? const [],
          recommendationFor(block),
        ),
    };
  }

  /// Offener Hinweis zum Satz [setId]: Er ist erfasst, weicht stark vom
  /// Üblichen ab und ist nicht mit diesen Werten bestätigt. Während im Satz
  /// getippt wird, gilt der Stand davor.
  SetOutlier? openOutlierOf(String setId) {
    if (!isActive || setConfirmations == null) return null;
    final typing = _typing;
    if (typing != null && typing.setId == setId) return typing.before;
    final outlier = _currentOutliers()[setId];
    return outlier == null || _isConfirmed(outlier) ? null : outlier;
  }

  /// Bestätigungen gelten nur im Jahr, aus dem sie stammen: Wechselt der
  /// Starttag das Jahr und scheitert das Lesen, fragt der Hinweis erneut.
  bool _isConfirmed(SetOutlier outlier) {
    final confirmed = _confirmed;
    return confirmed != null &&
        confirmed.year == _confirmationYear &&
        confirmed.sets.contains(confirmationOf(outlier.set));
  }

  /// Ob die Übung einen offenen Hinweis hat; sie klappt dann nicht zu.
  bool hasOpenOutlier(WorkoutBlock block) =>
      block.sets.any((set) => openOutlierOf(set.setId) != null);

  /// Fehlgeschlagene Versuche, genau diesen Hinweis zu bestätigen.
  int confirmFailuresOf(SetOutlier outlier) =>
      _confirmFailures[confirmationOf(outlier.set)] ?? 0;

  Map<String, SetOutlier> _currentOutliers() {
    final workout = _workout!;
    if (!identical(_usualFrom, _diary)) {
      _usualFrom = _diary;
      _usual = UsualSetValues.of(_diary);
    }
    final usual = _usual!;
    final known = _outliers;
    if (known != null &&
        identical(known.workout, workout) &&
        identical(known.usual, usual)) {
      return known.bySet;
    }
    final bySet = {
      for (final outlier in usual.outliersOf(workout))
        outlier.set.setId: outlier,
    };
    _outliers = (workout: workout, usual: usual, bySet: bySet);
    return bySet;
  }

  /// „Stimmt so“: bestätigt die aktuellen Werte des Satzes wie im
  /// Jahresrückblick. Eine laufende Eingabe im Satz ist damit abgeschlossen.
  /// Scheitert das Speichern, bleibt der Hinweis mit [confirmFailuresOf]
  /// stehen.
  Future<void> confirmOutlier(String setId) async {
    settleSet(setId);
    final outlier = openOutlierOf(setId);
    if (outlier == null) return;
    final confirmation = confirmationOf(outlier.set);
    final year = _confirmationYear;
    try {
      final sets = await setConfirmations!.confirm(year, confirmation);
      _applyConfirmed(year, sets);
      _confirmFailures.remove(confirmation);
    } catch (_) {
      _confirmFailures.update(confirmation, (n) => n + 1, ifAbsent: () => 1);
    }
    _notify();
  }

  /// Jahr des lokalen Starttags, wie im Jahresrückblick.
  int get _confirmationYear => localDayOfUtc(_workout!.startedAtUtc).year;

  Future<void> _loadConfirmedSets() async {
    final source = setConfirmations;
    if (source == null || _workout == null) return;
    final year = _confirmationYear;
    _applyConfirmed(year, await source.readConfirmed(year));
  }

  /// Verwirft eine Antwort, wenn der Starttag inzwischen in einem anderen
  /// Jahr liegt; sonst verdrängte sie dessen Bestätigungen.
  void _applyConfirmed(int year, Set<SetConfirmation> sets) {
    if (_disposed || _workout == null || year != _confirmationYear) return;
    _confirmed = (year: year, sets: sets);
  }

  /// Eine Antwort im Jahresrückblick gilt auch im offenen Training.
  void _onConfirmationsChanged() {
    unawaited(_tryLoad(_loadConfirmedSets).then((_) => _notify()));
  }

  /// Hinweiszeile zum Vorschlag der Übung oder `null`: nur mit beiden
  /// Schaltern und einer Empfehlung.
  SuggestionHint? suggestionHintOf(WorkoutBlock block) {
    if (!showSuggestionHint) return null;
    return suggestionHintFor(recommendationFor(block), weightUnit);
  }

  WarmupSettings get warmupSettings => _settings.warmup;

  /// Aufwärmhinweis der Übung oder `null`, wenn keiner erscheinen soll: nur im
  /// aktiven Training, nicht bei abgeschaltetem Hinweis, bereits vorhandenen
  /// Aufwärmsätzen, fehlendem Vorwert-Gewicht oder assistierten Übungen (dort
  /// ist das Gewicht die Unterstützung, Aufwärmen wäre schwerer als der
  /// Arbeitssatz) oder Übungen auf Zeit und Strecke. Er wird nie gespeichert.
  /// [previous] sind die Vorwerte des Blocks (siehe [previousValues]).
  List<WarmupTarget>? warmupHintFor(
    WorkoutBlock block,
    List<LoggedSet?> previous,
  ) {
    if (!isActive ||
        block.exerciseTypeSnapshot == ExerciseKind.assisted ||
        !block.exerciseTypeSnapshot.hasRepetitions ||
        block.sets.any((s) => s.setType == SetType.warmup)) {
      return null;
    }
    final resolved = resolveWarmup(
      _settings.warmup,
      _settings.warmupOverrides[block.sourceExerciseId],
      weightUnit,
    );
    final base = warmupBaseKg(previous);
    if (!resolved.enabled || base == null) return null;
    final targets = warmupTargets(
      baseKg: base,
      steps: resolved.steps,
      rounding: resolved.rounding,
      unit: weightUnit,
    );
    return targets.isEmpty ? null : targets;
  }

  /// Legt die Stufen des Hinweises als erfasste Aufwärmsätze vor dem ersten
  /// Arbeitssatz an. Danach entfällt der Hinweis. Entstehen dabei vollständige
  /// Sätze, wählt das genau einmal die Aufwärmpause vor.
  Future<void> enterWarmupSets(String blockId) {
    final block = _blockById(blockId);
    if (block == null) return Future.value();
    final targets = warmupHintFor(block, previousValues[blockId] ?? const []);
    if (targets == null) return Future.value();
    final sets = [
      for (final target in targets)
        LoggedSet(
          setId: newId(),
          setType: SetType.warmup,
          weightKg: target.weightKg,
          repetitions: target.repetitions,
        ),
    ];
    final edited = _editBlock(
      blockId,
      (block) => block.copyWith(sets: [...sets, ...block.sets]),
    );
    if (sets.any((set) => isSetRecorded(set, block.exerciseTypeSnapshot))) {
      _notifyRestTimer(RestKind.warmup, edited);
    }
    return edited;
  }

  /// True, wenn die Übung im Katalog bekannt ist (auch archiviert).
  bool hasExercise(String exerciseId) => _exerciseNotes.containsKey(exerciseId);

  /// Basisübungen sind schreibgeschützt; ihr Editor zeigt sie nur an.
  bool isBaseExercise(String exerciseId) =>
      _baseExerciseIds.contains(exerciseId);

  /// Übernimmt Änderungen aus dem Übungseditor der Übung [exerciseId]. Wurde
  /// sie in [mergedInto] zusammengeführt, gehören Training und Verlauf sofort
  /// zur Zielübung, auch ungespeicherte Eingaben und wenn das Lesen danach
  /// scheitert: Jedes spätere Speichern schriebe sonst die Quelle zurück (#1208).
  Future<void> refreshExercises(String exerciseId, {String? mergedInto}) async {
    if (mergedInto != null) {
      Workout move(Workout workout) =>
          _withExerciseMoved(workout, exerciseId, mergedInto);
      _workout = switch (_workout) {
        final current? => move(current),
        null => null,
      };
      _diary = _diary.map(move).toList();
      _notify();
    }
    await _enqueue(
      () => _reloadAfterEditor(
        mergedFrom: mergedInto == null ? null : exerciseId,
      ),
    );
    await _enqueueSave();
    await _loadSupportData();
  }

  /// Liest Training und Verlauf zwischen zwei Speichervorgängen. Steht das
  /// gespeicherte Training noch bei der Quelle [mergedFrom], weil ein früheres
  /// Speichern sie zurückschrieb, oder ist es nicht lesbar, gilt der Stand des
  /// Screens und wird erneut gespeichert.
  Future<void> _reloadAfterEditor({String? mergedFrom}) async {
    await _tryLoad(() async {
      final diary = await repository.readDiary();
      if (!_disposed) _diary = diary;
    });
    var behind = mergedFrom != null;
    await _tryLoad(() async {
      final stored = await repository.readWorkout(workoutId);
      behind = stored != null && _usesExercise(stored, mergedFrom);
      if (_disposed || stored == null || behind || _hasUnsavedChanges) return;
      _workout = stored;
      _dropVanishedPending();
    });
    if (behind) _hasUnsavedChanges = true;
    _notify();
    await activeWorkout.load();
  }

  static bool _usesExercise(Workout workout, String? exerciseId) =>
      workout.exercises.any((block) => block.sourceExerciseId == exerciseId);

  /// [workout] mit allen Blöcken der Übung [from] bei der Übung [to].
  static Workout _withExerciseMoved(Workout workout, String from, String to) {
    if (!_usesExercise(workout, from)) return workout;
    return workout.copyWith(
      exercises: [
        for (final block in workout.exercises)
          block.sourceExerciseId == from
              ? block.copyWith(sourceExerciseId: to)
              : block,
      ],
    );
  }

  /// Übungsstammnotiz aus dem Katalog; nur lesend.
  String? exerciseNoteFor(WorkoutBlock block) =>
      _exerciseNotes[block.sourceExerciseId];

  /// Block direkt nach [workoutExerciseId] in der Reihenfolge, falls vorhanden.
  WorkoutBlock? blockAfter(String workoutExerciseId) {
    final exercises = _workout?.exercises;
    if (exercises == null) return null;
    final index = exercises.indexWhere(
      (block) => block.workoutExerciseId == workoutExerciseId,
    );
    if (index < 0 || index + 1 >= exercises.length) return null;
    return exercises[index + 1];
  }

  String newId() => repository.newId();

  // Dehnen & Mobilität

  /// Katalog für die Auswahl; ohne ihn gibt es nichts hinzuzufügen.
  MobilityCatalogProvider? get mobilityCatalog => repository.mobilityCatalog;

  /// Ob „Übung hinzufügen“ im Block möglich ist: Katalog vorhanden und noch
  /// Platz bis zur Obergrenze.
  bool get canAddMobilityEntry =>
      mobilityCatalog != null &&
      (_workout?.mobilityEntries.length ?? 0) <
          MobilityEntry.maxEntriesPerWorkout;

  /// Name aus dem (zwischengespeicherten) Katalog, sonst ein neutraler Name.
  String mobilityNameFor(MobilityEntry entry) =>
      _mobilityCatalog[entry.mobilityExerciseId]?.name ?? mobilityFallbackName;

  /// Hängt einen Eintrag mit Standarddauer und „je Seite“ aus dem Katalog an.
  Future<bool> addMobilityExercise(MobilityExercise exercise) {
    final current = _workout;
    if (current == null ||
        current.mobilityEntries.length >= MobilityEntry.maxEntriesPerWorkout) {
      return Future.value(false);
    }
    _mobilityCatalog = {..._mobilityCatalog, exercise.id: exercise};
    final entry = MobilityEntry(
      mobilityEntryId: newId(),
      mobilityExerciseId: exercise.id,
      durationSeconds: clampMobilityDuration(exercise.defaultDurationSeconds),
      perSide: exercise.perSide,
    );
    return edit(
      (w) => w.copyWith(mobilityEntries: [...w.mobilityEntries, entry]),
    );
  }

  /// Ändert die Dauer um [deltaSeconds], begrenzt auf 5 bis 1.800 s.
  Future<void> stepMobilityDuration(String entryId, int deltaSeconds) {
    final entry = _mobilityEntryById(entryId);
    if (entry == null) return Future.value();
    final next = clampMobilityDuration(entry.durationSeconds + deltaSeconds);
    if (next == entry.durationSeconds) return Future.value();
    return edit(
      (w) => w.copyWith(
        mobilityEntries: [
          for (final candidate in w.mobilityEntries)
            if (candidate.mobilityEntryId == entryId)
              candidate.copyWith(durationSeconds: next)
            else
              candidate,
        ],
      ),
    );
  }

  /// Entfernt den Eintrag. Liefert true, wenn das Entfernen gespeichert ist.
  Future<bool> removeMobilityEntry(String entryId) {
    if (_mobilityEntryById(entryId) == null) return Future.value(false);
    return edit(
      (w) => w.copyWith(
        mobilityEntries: [
          for (final entry in w.mobilityEntries)
            if (entry.mobilityEntryId != entryId) entry,
        ],
      ),
    );
  }

  MobilityEntry? _mobilityEntryById(String entryId) {
    for (final entry in _workout?.mobilityEntries ?? const <MobilityEntry>[]) {
      if (entry.mobilityEntryId == entryId) return entry;
    }
    return null;
  }

  // Cardio-Blöcke

  /// Warum der Block erledigt ist: eine Cardio-Einheit nach
  /// [cardioSessionsByBlock], sonst der Haken von Hand; null, solange er
  /// offen ist.
  CardioBlockDoneBy? cardioDoneBy(WorkoutCardioBlock block) =>
      cardioBlockDoneBy(block, _cardioByBlock);

  /// Die Cardio-Einheit, die den Block erledigt hat; sonst null.
  CardioSession? cardioSessionOf(WorkoutCardioBlock block) =>
      _cardioSessions[_cardioByBlock[block.cardioBlockId]];

  /// Hakt einen Block von Hand ab oder öffnet ihn wieder. Ein durch eine
  /// Cardio-Einheit erledigter Block bleibt erledigt.
  Future<void> toggleCardioBlock(String blockId) {
    final block = _cardioBlockById(blockId);
    if (block == null ||
        cardioDoneBy(block) == CardioBlockDoneBy.cardioSession) {
      return Future.value();
    }
    return edit(
      (w) => w.copyWith(
        cardioBlocks: [
          for (final candidate in w.cardioBlocks)
            if (candidate.cardioBlockId == blockId)
              candidate.copyWith(completed: !candidate.completed)
            else
              candidate,
        ],
      ),
    );
  }

  WorkoutCardioBlock? _cardioBlockById(String blockId) {
    for (final block
        in _workout?.cardioBlocks ?? const <WorkoutCardioBlock>[]) {
      if (block.cardioBlockId == blockId) return block;
    }
    return null;
  }

  /// Cardio-Einheiten und die Blöcke, die sie erledigen; nur nötig, wenn das
  /// Training Cardio-Blöcke hat.
  Future<void> _loadCardioSessions() async {
    final cardio = repository.cardio;
    if (cardio == null || (_workout?.cardioBlocks.isEmpty ?? true)) return;
    final sessions = await cardio.readSessions();
    if (_disposed) return;
    final day = localDayOf(_workout!.startedAtUtc);
    _cardioSessions = {
      for (final session in sessions)
        if (session.cardioBlockId != null ||
            localDayOf(session.startedAtUtc) == day)
          session.sessionId: session,
    };
  }

  /// Je Block-ID die Einheit, die ihn erledigt. Folgt dem Stand des Trainings:
  /// Auch ein Haken von Hand ändert, welchen Block eine freie Einheit erledigt.
  Map<String, String> get _cardioByBlock {
    final workout = _workout;
    if (workout == null || _cardioSessions.isEmpty) return const {};
    return cardioSessionsByBlock(
      workout.cardioBlocks,
      localDayOf(workout.startedAtUtc),
      _cardioSessions.values.map(cardioBlockSessionOf),
    );
  }

  /// Eine Einheit kann während des Trainings dazukommen, etwa aus Apple
  /// Health beim Öffnen der App.
  void _onCardioChanged() {
    unawaited(
      _loadCardioSessions().then((_) => _notify(), onError: (Object _) {}),
    );
  }

  /// Ein geändertes Wiederholungsziel gilt sofort, auch bei offenem Training.
  void _onPlansChanged() {
    unawaited(_loadPlans().then((_) => _notify(), onError: (Object _) {}));
  }

  Future<void> _loadPlans() async {
    final plans = await repository.readPlans(includeArchived: true);
    if (!_disposed && !listEquals(plans, _plans)) _plans = plans;
  }

  /// Namen kommen aus dem lokalen Katalog-Cache; nur wenn dort Einträge des
  /// Trainings fehlen, wird der Katalog geladen.
  Future<void> _loadMobilityNames() async {
    final provider = mobilityCatalog;
    final entries = _workout?.mobilityEntries ?? const <MobilityEntry>[];
    if (provider == null || entries.isEmpty) return;
    var catalog = await provider.readCachedCatalog();
    bool missing(List<MobilityExercise>? items) {
      final known = {
        for (final item in items ?? const <MobilityExercise>[]) item.id,
      };
      return entries.any((entry) => !known.contains(entry.mobilityExerciseId));
    }

    if (missing(catalog)) catalog = await provider.loadCatalog();
    if (_disposed || catalog == null) return;
    _mobilityCatalog = {
      ..._mobilityCatalog,
      for (final item in catalog) item.id: item,
    };
  }

  Future<void> load() async {
    await loadLocal();
    await _loadSupportData();
  }

  /// Lädt für einen Trainingsscreen. [onWorkoutLoaded] meldet ihn an, sobald
  /// das Training gelesen ist, ohne auf Katalog und Netz zu warten. Bis dahin
  /// schließen sich Screen und Befehle von außen aus
  /// ([ActiveWorkoutController.openScreen]).
  Future<void> loadForScreen(void Function() onWorkoutLoaded) async {
    if (_disposed) return;
    isLoading = true;
    _notify();
    await activeWorkout.openScreen(workoutId, () async {
      await loadLocal();
      if (!_disposed) onWorkoutLoaded();
    });
    await _loadSupportData();
  }

  /// Training und Verlauf aus der lokalen Datenbank. Mehr braucht ein Befehl
  /// von Uhr oder Live-Aktivität nicht; er darf nicht auf das Netz warten.
  Future<void> loadLocal() async {
    if (_disposed) return;
    isLoading = true;
    _notify();
    try {
      final loaded = await repository.readWorkout(workoutId);
      if (_disposed) return;
      _workout = loaded;
      errorMessage = loaded == null
          ? 'Das Training ist nicht mehr verfügbar.'
          : null;
    } catch (_) {
      if (!_disposed) {
        errorMessage = 'Das Training konnte nicht geladen werden.';
      }
    } finally {
      if (!_disposed) {
        isLoading = false;
        _notify();
      }
    }
    // Vor dem Verlauf: Ein schon bestätigter Hinweis blitzt so nicht auf.
    await _tryLoad(_loadConfirmedSets);
    await _tryLoad(() async {
      final diary = await repository.readDiary();
      if (!_disposed) _diary = diary;
    });
    _notify();
  }

  /// Stammnotizen, Einstellungen und Eingaben der Analyse. Fehler lassen das
  /// Training bedienbar, nur die jeweilige Zusatzinformation fehlt: ohne Check-ins
  /// rechnet der Vorschlag ohne Körpergewicht und Schlaf, ohne Körperziele
  /// wie im Aufbau, ohne gespeicherte
  /// Trainingsvorgaben gelten die Standardwerte, ohne Pläne fehlen deren
  /// Wiederholungsziele, ohne Mobility-Katalog zeigen
  /// die Einträge einen neutralen Namen, ohne Cardio-Einheiten zählt nur der
  /// Haken von Hand.
  Future<void> _loadSupportData() async {
    await _tryLoad(_loadPlans);
    await _tryLoad(() async {
      final checkIns = await repository.readCheckIns();
      if (!_disposed) _checkIns = checkIns;
    });
    await _tryLoad(() async {
      final goals = await repository.readBodyGoals();
      if (!_disposed) _bodyGoals = goals;
    });
    await _tryLoad(() async {
      final recovery = await repository.readRecoveryDays();
      if (!_disposed) _recoveryDays = recovery;
    });
    await _tryLoad(() async {
      final stored = await activeWorkout.restSettings?.read();
      if (!_disposed && stored != null) _trainingPresets = stored.settings;
    });
    await _tryLoad(_loadExercises);
    await _tryLoad(() async {
      final settings = await _preferences.read();
      if (!_disposed) _settings = settings;
    });
    await _tryLoad(_loadMobilityNames);
    await _tryLoad(_loadCardioSessions);
    _notify();
  }

  /// Führt [load] aus; ein Fehler lässt nur diese Zusatzinformation fehlen.
  Future<void> _tryLoad(Future<void> Function() load) async {
    try {
      await load();
    } catch (_) {
      // Zusatzdaten fehlen nur in der Anzeige; das Training bleibt bedienbar.
    }
  }

  /// Katalog für die Analyse, Stammnotizen und Basisübungen.
  Future<void> _loadExercises() async {
    final exercises = await repository.readExercises(includeArchived: true);
    if (_disposed) return;
    _catalog = exercises;
    _exerciseNotes = {
      for (final exercise in exercises) exercise.id: exercise.notes,
    };
    _baseExerciseIds = {
      for (final exercise in exercises)
        if (exercise.isBase) exercise.id,
    };
  }

  Future<void> setShowRir(bool showRir) =>
      _updateSettings((v) => v.copyWith(showRir: showRir));

  Future<void> setLiveActivityDetails(bool enabled) =>
      _updateSettings((v) => v.copyWith(liveActivityDetails: enabled));

  Future<void> setRestKindButtons(bool enabled) =>
      _updateSettings((v) => v.copyWith(restKindButtons: enabled));

  Future<void> setWarmupSettings(WarmupSettings warmup) =>
      _updateSettings((v) => v.copyWith(warmup: warmup));

  /// Wendet [change] an und speichert es auf dem zuletzt gespeicherten Stand,
  /// damit Werte, die der Pausentimer geändert hat, erhalten bleiben.
  Future<void> _updateSettings(
    TrainingPreferenceValues Function(TrainingPreferenceValues current) change,
  ) async {
    final values = change(_settings);
    if (values == _settings) return;
    _settings = values;
    _notify();
    try {
      await _preferences.update(change);
    } catch (_) {
      if (!_disposed) {
        errorMessage = 'Die Einstellung konnte nicht gespeichert werden.';
        _notify();
      }
    }
  }

  /// Wendet [change] auf das angezeigte Training an und speichert es.
  /// Das Future endet, wenn dieser Stand gespeichert oder der Fehler gemeldet ist.
  /// Liefert true, wenn die Änderung gespeichert ist, false bei einem
  /// Speicherfehler (dann steht er in [errorMessage]).
  Future<bool> edit(Workout Function(Workout current) change) {
    final current = _workout;
    if (current == null) return Future.value(false);
    // Satzzeiten zentral, damit jeder Weg (Statusfeld, Tippen, Uhr, Vorwerte)
    // sie gleich setzt und beim Zurücknehmen leert (#804).
    _workout = stampSetCompletionTimes(
      current,
      change(current),
      repository.nowUtc(),
    );
    _hasUnsavedChanges = true;
    _dropVanishedPending();
    _notify();
    return _enqueueSave();
  }

  /// Sendet eine nach einem Fehler verbliebene Änderung erneut.
  Future<void> retrySave() => _enqueueSave();

  // Metadaten

  /// Fehlermeldung für einen ungültigen Titel, sonst `null`.
  String? validateTitle(String title) {
    final length = title.trim().length;
    if (length < 1 || length > _maxTitleLength) {
      return 'Der Titel muss zwischen 1 und $_maxTitleLength Zeichen lang sein.';
    }
    return null;
  }

  Future<void> setTitle(String title) {
    final trimmed = title.trim();
    if (validateTitle(trimmed) != null) return Future.value();
    return edit((w) => w.copyWith(title: trimmed));
  }

  Future<void> setNotes(String? notes) {
    final normalized = notes == null || notes.isEmpty ? null : notes;
    return edit((w) => w.copyWith(notes: () => normalized));
  }

  /// Fehlermeldung, wenn die Startzeit nicht vor der Endzeit liegt.
  String? validateStartedAt(DateTime startedAt) {
    final endedAt = _workout?.endedAtUtc;
    if (endedAt != null && !startedAt.isBefore(endedAt)) {
      return 'Die Startzeit muss vor der Endzeit liegen.';
    }
    return null;
  }

  /// Fehlermeldung, wenn die Endzeit nicht nach der Startzeit liegt.
  String? validateEndedAt(DateTime endedAt) {
    final startedAt = _workout?.startedAtUtc;
    if (startedAt != null && !endedAt.isAfter(startedAt)) {
      return 'Die Endzeit muss nach der Startzeit liegen.';
    }
    return null;
  }

  /// Ungültige Zeiten bleiben unverändert; die Ansicht zeigt dann den Feldfehler.
  Future<void> setStartedAt(DateTime startedAt) async {
    final utc = startedAt.toUtc();
    if (validateStartedAt(utc) != null) return;
    await edit(
      (w) => w.copyWith(
        startedAtUtc: utc,
        heartRate: () => _heartRateFrom(w, utc),
      ),
    );
    // An einem anderen Tag erledigen andere Einheiten die Cardio-Blöcke.
    await _tryLoad(_loadCardioSessions);
    // Bestätigungen liegen je Jahr.
    await _tryLoad(_loadConfirmedSets);
    _notify();
  }

  /// Die Pulsreihe zählt ab dem Start; ihre Werte behalten die Uhrzeit. Bleibt
  /// kein Wert mit Signal, steht eine leere Reihe da: Ein fehlendes Feld ließe
  /// den Server die alte Reihe am neuen Start behalten, eine leere löscht sie.
  static WorkoutHeartRate? _heartRateFrom(Workout workout, DateTime startUtc) {
    final moved = workout.heartRate?.withStartMovedBy(
      startUtc.difference(workout.startedAtUtc),
    );
    if (moved == null || moved.hasSignal) return moved;
    return WorkoutHeartRate(heartRateBpm: const []);
  }

  Future<void> setEndedAt(DateTime endedAt) {
    final utc = endedAt.toUtc();
    if (validateEndedAt(utc) != null) return Future.value();
    return edit((w) => w.copyWith(endedAtUtc: () => utc));
  }

  // Blöcke

  Future<void> setBlockNotes(String blockId, String? notes) {
    final normalized = notes == null || notes.isEmpty ? null : notes;
    return _editBlock(
      blockId,
      (block) => block.copyWith(notes: () => normalized),
    );
  }

  /// Verbindet den Block mit dem nächsten zu einem Superset. Hat der Block
  /// noch keine Superset-ID, bekommt er eine neue.
  Future<void> connectWithNextBlock(String blockId) {
    final next = blockAfter(blockId);
    final block = _blockById(blockId);
    if (next == null || block == null) return Future.value();
    final supersetId = block.supersetId ?? newId();
    if (block.supersetId == supersetId && next.supersetId == supersetId) {
      return Future.value();
    }
    return edit(
      (w) => w.copyWith(
        exercises: [
          for (final exercise in w.exercises)
            if (exercise.workoutExerciseId == blockId ||
                exercise.workoutExerciseId == next.workoutExerciseId)
              exercise.copyWith(supersetId: () => supersetId)
            else
              exercise,
        ],
      ),
    );
  }

  Future<void> detachFromSuperset(String blockId) => _editBlock(
    blockId,
    (block) => block.supersetId == null
        ? block
        : block.copyWith(supersetId: () => null),
  );

  /// Hängt je Übung einen Block mit einem leeren normalen Satz an. Mit
  /// [asSuperset] teilen die Blöcke eine neue Superset-ID.
  Future<void> addExercises(
    List<CatalogExercise> exercises, {
    bool asSuperset = false,
  }) {
    if (_workout == null || exercises.isEmpty) return Future.value();
    final supersetId = asSuperset && exercises.length > 1 ? newId() : null;
    final blocks = [
      for (final exercise in exercises)
        WorkoutBlock(
          workoutExerciseId: newId(),
          sourceExerciseId: exercise.id,
          exerciseNameSnapshot: exercise.name,
          exerciseTypeSnapshot: exercise.exerciseType,
          supersetId: supersetId,
          sets: [LoggedSet(setId: newId(), setType: SetType.normal)],
        ),
    ];
    return edit((w) => w.copyWith(exercises: [...w.exercises, ...blocks]));
  }

  /// Ersetzt die Übung eines Blocks. Blocknotiz und Satzwerte bleiben, soweit
  /// die neue Übung sie misst (`setForKind`); Vorwerte
  /// beziehen sich danach auf die neue Übung. Liefert true, wenn der Tausch
  /// gespeichert ist.
  Future<bool> replaceExercise(String blockId, CatalogExercise exercise) =>
      _editBlock(
        blockId,
        (block) => block.copyWith(
          sourceExerciseId: exercise.id,
          exerciseNameSnapshot: exercise.name,
          exerciseTypeSnapshot: exercise.exerciseType,
          sets: [
            for (final set in block.sets)
              setForKind(set, exercise.exerciseType),
          ],
        ),
      );

  /// Ordnet die Blöcke in der gegebenen Reihenfolge neu. Blöcke, die nicht in
  /// [orderedBlockIds] stehen, entfallen. Ein Superset, das durch das Entfernen
  /// oder Verschieben nicht mehr zusammenhängt, wird aufgelöst.
  Future<void> arrangeBlocks(List<String> orderedBlockIds) {
    final current = _workout;
    if (current == null) return Future.value();
    final byId = {
      for (final block in current.exercises) block.workoutExerciseId: block,
    };
    final kept = [
      for (final id in orderedBlockIds)
        if (byId[id] != null) byId[id]!,
    ];
    if (listEquals(
      [for (final block in current.exercises) block.workoutExerciseId],
      [for (final block in kept) block.workoutExerciseId],
    )) {
      return Future.value();
    }

    final arranged = [
      for (var i = 0; i < kept.length; i++)
        if (kept[i].supersetId != null &&
            !_connected(kept, i, kept[i].supersetId!))
          kept[i].copyWith(supersetId: () => null)
        else
          kept[i],
    ];
    return edit((w) => w.copyWith(exercises: arranged));
  }

  bool _connected(List<WorkoutBlock> blocks, int index, String supersetId) =>
      (index > 0 && blocks[index - 1].supersetId == supersetId) ||
      (index + 1 < blocks.length && blocks[index + 1].supersetId == supersetId);

  Future<void> removeBlock(String blockId) => arrangeBlocks([
    for (final block in _workout?.exercises ?? const <WorkoutBlock>[])
      if (block.workoutExerciseId != blockId) block.workoutExerciseId,
  ]);

  // Sätze

  /// Setzt das Gewicht. Mit [typing] stammt die Änderung aus einer noch
  /// laufenden Tastatureingabe: Ein dadurch vollständiger Satz gilt erst mit
  /// [settleSet] als erfasst. Ohne [typing] erfasst er sofort.
  Future<void> setWeight(
    String blockId,
    String setId,
    double? kg, {
    bool typing = false,
  }) => _editSet(
    blockId,
    setId,
    (set) => set.copyWith(weightKg: () => kg),
    typing: typing,
  );

  /// Setzt die Wiederholungen; [typing] wie bei [setWeight].
  Future<void> setRepetitions(
    String blockId,
    String setId,
    int? repetitions, {
    bool typing = false,
  }) => _editSet(
    blockId,
    setId,
    (set) => set.copyWith(repetitions: () => repetitions),
    typing: typing,
  );

  /// Setzt die Dauer in Sekunden; [typing] wie bei [setWeight].
  Future<void> setDuration(
    String blockId,
    String setId,
    int? seconds, {
    bool typing = false,
  }) => _editSet(
    blockId,
    setId,
    (set) => set.copyWithMeasured((
      durationSeconds: seconds,
      distanceMeters: set.distanceMeters,
    )),
    typing: typing,
  );

  /// Setzt die Strecke in Metern; [typing] wie bei [setWeight].
  Future<void> setDistance(
    String blockId,
    String setId,
    int? meters, {
    bool typing = false,
  }) => _editSet(
    blockId,
    setId,
    (set) => set.copyWithMeasured((
      durationSeconds: set.durationSeconds,
      distanceMeters: meters,
    )),
    typing: typing,
  );

  /// Setzt den RIR-Wert; [typing] wie bei [setWeight].
  Future<void> setRir(
    String blockId,
    String setId,
    double? rir, {
    bool typing = false,
  }) => _editSet(
    blockId,
    setId,
    (set) => set.copyWith(rir: () => rir),
    typing: typing,
  );

  Future<void> setSetNotes(String blockId, String setId, String? notes) {
    final normalized = notes == null || notes.isEmpty ? null : notes;
    return _editSet(
      blockId,
      setId,
      (set) => set.copyWith(notes: () => normalized),
    );
  }

  Future<void> setSetType(String blockId, String setId, SetType type) =>
      _editSet(blockId, setId, (set) => set.copyWith(setType: type));

  /// Übernimmt die angezeigten Platzhalter ([placeholderValues]: Vorschlag
  /// oder Vorwert) in die leeren Felder des Satzes. Mit [lastTime] (Uhr, die
  /// keine Vorschläge zeigt) sind es die Werte vom letzten Mal
  /// ([previousValues]). Liefert true, wenn die Übernahme gespeichert ist.
  /// Ein Satz mit laufender Eingabe (etwa „Satz erledigt“ der Uhr) gilt
  /// danach als erfasst.
  Future<bool> applyPreviousValues(
    String blockId,
    String setId, {
    bool lastTime = false,
  }) {
    final index = _setIndex(blockId, setId);
    if (index < 0) return Future.value(false);
    settleSet(setId);
    final source = lastTime ? previousValues : placeholderValues;
    final previous = _at(source[blockId], index);
    if (previous == null) return Future.value(false);
    return _editSet(blockId, setId, (set) => withPreviousValues(set, previous));
  }

  /// Übernimmt die Werte der Uhr (#832). Mit [onlyEmpty] füllen sie nur leere
  /// Felder, sonst ersetzen sie Gewicht und Maß; bei Übungen ohne Gewicht zählt
  /// nur das Maß. Werte einer anderen Messart zählen nicht. Eine laufende Eingabe des Satzes
  /// endet zuerst. Ist der Satz danach nicht vollständig, ändert sich nichts.
  /// RIR und Notiz bleiben. Liefert true, wenn eine Änderung gespeichert ist.
  Future<bool> applySetValues(
    String blockId,
    String setId,
    SetValues values, {
    bool onlyEmpty = false,
  }) {
    final index = _setIndex(blockId, setId);
    if (index < 0) return Future.value(false);
    settleSet(setId);
    final block = _blockById(blockId)!;
    final kind = block.exerciseTypeSnapshot;
    final fromWatch = setForKind(
      LoggedSet.withValues(setId: setId, values: values),
      kind,
    );
    LoggedSet merge(LoggedSet set) {
      final merged = onlyEmpty
          ? withPreviousValues(set, fromWatch)
          : set.copyWithValues(fromWatch.values);
      return kind.hasWeight
          ? merged
          : merged.copyWith(weightKg: () => set.weightKg);
    }

    if (!isSetRecorded(merge(block.sets[index]), kind)) {
      return Future.value(false);
    }
    return _editSet(blockId, setId, merge);
  }

  /// Leert alle Werte des Satzes außer RIR, etwa um einen versehentlich
  /// erfassten Satz wieder zu öffnen. Alles andere bleibt. Liefert true, wenn
  /// das Leeren gespeichert ist.
  Future<bool> clearSetValues(String blockId, String setId) =>
      _editSet(blockId, setId, (set) => set.copyWithValues(noSetValues));

  /// Ob der Satz vor weniger als [reopenSetGuard] vollständig wurde.
  bool wasJustRecorded(String setId) {
    final recordedAt = _recordedAt[setId];
    return recordedAt != null &&
        repository.nowUtc().difference(recordedAt) < reopenSetGuard;
  }

  /// Neuer leerer Satz am Ende. Er übernimmt den Typ des letzten Satzes.
  Future<void> addSet(String blockId) {
    final block = _blockById(blockId);
    if (block == null) return Future.value();
    final type = block.sets.isEmpty ? SetType.normal : block.sets.last.setType;
    final set = LoggedSet(setId: newId(), setType: type);
    return _editBlock(
      blockId,
      (block) => block.copyWith(sets: [...block.sets, set]),
    );
  }

  /// Kopie des Satzes direkt dahinter mit neuer ID.
  Future<void> duplicateSet(String blockId, String setId) {
    final index = _setIndex(blockId, setId);
    if (index < 0) return Future.value();
    final copy = _blockById(blockId)!.sets[index].copyWith(setId: newId());
    return _editBlock(blockId, (block) {
      final sets = [...block.sets]..insert(index + 1, copy);
      return block.copyWith(sets: sets);
    });
  }

  /// Entfernt den Satz; der Block bleibt auch ohne Sätze bestehen. Liefert
  /// true, wenn das Entfernen gespeichert ist.
  Future<bool> removeSet(String blockId, String setId) => _editBlock(
    blockId,
    (block) => block.copyWith(
      sets: [
        for (final set in block.sets)
          if (set.setId != setId) set,
      ],
    ),
  );

  /// Verschiebt den Satz um [delta] Positionen innerhalb des Blocks.
  Future<void> moveSet(String blockId, String setId, int delta) {
    final index = _setIndex(blockId, setId);
    final block = _blockById(blockId);
    if (index < 0 || block == null) return Future.value();
    final target = index + delta;
    if (target < 0 || target >= block.sets.length) return Future.value();
    return _editBlock(blockId, (block) {
      final sets = [...block.sets];
      final moved = sets.removeAt(index);
      sets.insert(target, moved);
      return block.copyWith(sets: sets);
    });
  }

  Future<bool> _editBlock(
    String blockId,
    WorkoutBlock Function(WorkoutBlock block) change,
  ) {
    final block = _blockById(blockId);
    if (block == null) return Future.value(false);
    final updated = change(block);
    if (updated == block) return Future.value(false);
    onBlockEdited?.call(blockId);
    return edit(
      (w) => w.copyWith(
        exercises: [
          for (final exercise in w.exercises)
            if (exercise.workoutExerciseId == blockId)
              change(exercise)
            else
              exercise,
        ],
      ),
    );
  }

  Future<bool> _editSet(
    String blockId,
    String setId,
    LoggedSet Function(LoggedSet set) change, {
    bool typing = false,
  }) {
    final index = _setIndex(blockId, setId);
    if (index < 0) return Future.value(false);
    final block = _blockById(blockId)!;
    final set = block.sets[index];
    final updated = change(set);
    if (updated == set) return Future.value(false);
    final kind = block.exerciseTypeSnapshot;
    final completes = !isSetRecorded(set, kind) && isSetRecorded(updated, kind);
    if (typing) _beginTyping(blockId, setId, completes: completes);
    final edited = _editBlock(
      blockId,
      (block) => block.copyWith(
        sets: [
          for (final candidate in block.sets)
            if (candidate.setId == setId) change(candidate) else candidate,
        ],
      ),
    );
    if (completes && !typing) {
      if (_pending?.setId == setId) _release();
      _record(blockId, updated, edited);
    }
    return edited;
  }

  /// Schließt die Eingabe im Satz [setId] ab (#816): Feld verlassen, App im
  /// Hintergrund oder Screen geschlossen. War der Satz durch Tippen
  /// vollständig geworden und ist es noch, gilt er jetzt als erfasst, mit
  /// genau einer Rückmeldung und, sobald er gespeichert ist, einer
  /// Pausenvorwahl. Ist er inzwischen wieder unvollständig, passiert nichts
  /// weiter.
  void settleSet(String setId) {
    _endTyping(setId);
    final pending = _pending;
    if (pending == null || pending.setId != setId) return;
    _release();
    final block = _blockById(pending.blockId);
    final index = _setIndex(pending.blockId, setId);
    if (block != null &&
        index >= 0 &&
        isSetRecorded(block.sets[index], block.exerciseTypeSnapshot)) {
      final saved = _enqueueSave();
      // Auch das letzte Speichern eines geschlossenen Screens hält Befehle auf.
      if (_disposed) activeWorkout.holdUntilSaved(workoutId, saved);
      _record(pending.blockId, block.sets[index], saved);
    }
    _notify();
  }

  /// Schließt eine laufende Eingabe ab, falls es eine gibt.
  void settlePending() {
    final pending = _pending;
    if (pending != null) settleSet(pending.setId);
    final typing = _typing;
    if (typing != null) _endTyping(typing.setId);
  }

  /// Hält den Hinweis des Satzes fest, solange in ihm getippt wird. Macht die
  /// Eingabe ihn vollständig ([completes]), gilt er bis zu ihrem Abschluss als
  /// offen; vor dem Speichern gemerkt, damit ihn schon der nächste Aufbau so
  /// zeigt.
  void _beginTyping(String blockId, String setId, {required bool completes}) {
    if (_typing?.setId != setId) {
      _typing = (setId: setId, before: openOutlierOf(setId));
    }
    if (completes) _hold(blockId, setId);
  }

  /// Ab jetzt gilt der Hinweis zum getippten Wert.
  void _endTyping(String setId) {
    if (_typing?.setId != setId) return;
    _typing = null;
    _notify();
  }

  /// Merkt den Satz als ausstehend und hält ihn für Live Activity und Uhr
  /// offen. Ein anderer ausstehender Satz wird zuerst abgeschlossen.
  void _hold(String blockId, String setId) {
    final previous = _pending;
    if (previous?.setId == setId) return;
    if (previous != null) settleSet(previous.setId);
    _pending = (blockId: blockId, setId: setId);
    activeWorkout.holdPendingSet(workoutId, setId);
  }

  void _release() {
    if (_pending == null) return;
    _pending = null;
    activeWorkout.holdPendingSet(workoutId, null);
  }

  /// Verschwindet der ausstehende Satz (Satz oder Übung gelöscht), endet
  /// seine Eingabe ohne Rückmeldung.
  void _dropVanishedPending() {
    final pending = _pending;
    if (pending != null && _setIndex(pending.blockId, pending.setId) < 0) {
      _release();
    }
  }

  /// Der Satz ist erfasst: Rückmeldung der Ansicht sofort, Pausenvorwahl nach
  /// dem Speichern ([saved]).
  void _record(String blockId, LoggedSet set, Future<bool> saved) {
    _recordedAt[set.setId] = repository.nowUtc();
    onSetRecorded?.call(blockId, set.setId);
    // Ein abgelaufener Pausentimer kehrt erst zur Trainingszeit zurück, wenn
    // ein Satz vollständig ist; Teileingaben tun das nicht.
    _notifyRestTimer(
      set.setType == SetType.warmup ? RestKind.warmup : RestKind.normal,
      saved,
    );
  }

  /// Meldet einen neu erfassten Satz der Art [kind] an den Pausentimer dieses
  /// Trainings, falls es das aktive ist und [saved] gelingt.
  /// [ActiveWorkoutController.lastRestUpdate] schließt das Speichern ein.
  void _notifyRestTimer(RestKind kind, Future<bool> saved) {
    final timer = activeWorkout.restTimer;
    if (timer != null && timer.workoutId == workoutId) {
      unawaited(
        activeWorkout.lastRestUpdate = _onSetRecorded(timer, kind, saved),
      );
    }
  }

  /// Der Satz wählt die nächste Pausenart vor (Aufwärmsatz → Aufwärmen, sonst
  /// Normal, auch Dropsatz). Ein abgelaufener Timer kehrt danach mit ihrer
  /// Vorgabe zurück in „bereit“; mit automatischem Start beginnt sofort die
  /// nächste Pause. Läuft oder pausiert der Timer, behält er seine Restzeit.
  /// Historische Trainings starten nie einen Timer.
  ///
  /// Ohne gespeicherten Satz gibt es keine Pause, und ein späteres „Erneut
  /// versuchen“ holt keine nach. Direkt nach dem App-Start lesen Einstellungen
  /// und Timer noch ihren Stand; der erste Satz wartet darauf (#1208).
  Future<void> _onSetRecorded(
    RestTimerController timer,
    RestKind kind,
    Future<bool> saved,
  ) async {
    if (!await saved) return;
    await _preferences.ensureLoaded();
    await timer.loaded;
    await timer.selectNextKind(kind);
    await timer.onSetRecorded();
    if (isActive && _preferences.autoStartRestTimer.value) {
      await timer.autoStart();
    }
  }

  WorkoutBlock? _blockById(String blockId) {
    for (final block in _workout?.exercises ?? const <WorkoutBlock>[]) {
      if (block.workoutExerciseId == blockId) return block;
    }
    return null;
  }

  int _setIndex(String blockId, String setId) {
    final block = _blockById(blockId);
    if (block == null) return -1;
    return block.sets.indexWhere((set) => set.setId == setId);
  }

  LoggedSet? _at(List<LoggedSet?>? sets, int index) =>
      sets == null || index >= sets.length ? null : sets[index];

  // Training beenden und löschen

  /// Anzahl der Sätze mit fehlenden Pflichtwerten. Die Ansicht fragt nur bei
  /// Werten größer null nach, bevor sie beendet.
  int get missingValueCount => missingValues.count;

  /// Sätze mit fehlenden Pflichtwerten, je Übung in Trainingsreihenfolge.
  /// Anzahl und Übungen stammen aus demselben Stand, damit der Fehlwerte-Dialog
  /// sich nicht widerspricht.
  MissingValueSummary get missingValues {
    final current = _workout;
    if (current == null) return const MissingValueSummary(count: 0, blocks: []);
    final missing = missingValueSets(current);
    final byBlock = <int, List<int>>{};
    for (final entry in missing) {
      byBlock.putIfAbsent(entry.blockIndex, () => []).add(entry.setIndex);
    }
    return MissingValueSummary(
      count: missing.length,
      blocks: [
        for (final MapEntry(key: blockIndex, value: setIndexes)
            in byBlock.entries)
          _missingBlock(current.exercises[blockIndex], setIndexes),
      ],
    );
  }

  MissingValueBlock _missingBlock(WorkoutBlock block, List<int> setIndexes) {
    final labels = setLabels(block.sets);
    return MissingValueBlock(
      exerciseName: block.exerciseNameSnapshot,
      setLabels: [for (final index in setIndexes) labels[index]],
      setCount: block.sets.length,
    );
  }

  /// Beendet das Training. Mit [applyPreviousValues] füllen Vorwerte die leeren
  /// Felder; sonst bleiben fehlende Werte leer. Befehle von Uhr und
  /// Live-Aktivität warten so lange: Einer dazwischen speicherte seinen Stand
  /// ohne Endzeit und öffnete das Training wieder (#1208).
  Future<WorkoutFinishOutcome> requestFinish({
    bool applyPreviousValues = false,
  }) => activeWorkout.editWithoutScreen(
    workoutId,
    () => _finish(applyPreviousValues: applyPreviousValues),
  );

  Future<WorkoutFinishOutcome> _finish({
    required bool applyPreviousValues,
  }) async {
    await _enqueueSave();
    if (_hasUnsavedChanges) return WorkoutFinishOutcome.failed;
    try {
      await repository.finishWorkout(
        workoutId,
        applyPreviousValues: applyPreviousValues,
        heartRate: await activeWorkout.heartRateForFinish(workoutId),
        watchEnergyKcal: await activeWorkout.watchEnergyForFinish(workoutId),
      );
    } catch (_) {
      if (!_disposed) {
        errorMessage = 'Das Training konnte nicht beendet werden.';
        _notify();
      }
      return WorkoutFinishOutcome.failed;
    }
    _notifyFinished();
    await activeWorkout.endRestTimer(workoutId);
    await activeWorkout.load();
    await _reloadSilently();
    return WorkoutFinishOutcome.finished;
  }

  /// Automatisches Sichern in Apple Health im Hintergrund; ein Fehler darin
  /// ändert nichts am beendeten Training.
  void _notifyFinished() {
    final callback = activeWorkout.onWorkoutFinished;
    if (callback == null) return;
    unawaited(Future<void>.sync(callback).catchError((Object _) {}));
  }

  /// Löscht das Training nach Bestätigung durch die Ansicht.
  Future<bool> deleteWorkout() async {
    await _queue;
    try {
      await repository.deleteWorkout(workoutId);
    } catch (_) {
      if (!_disposed) {
        errorMessage = 'Das Training konnte nicht gelöscht werden.';
        _notify();
      }
      return false;
    }
    await activeWorkout.endRestTimer(workoutId);
    await activeWorkout.load();
    return true;
  }

  /// Liefert true, sobald der Stand gespeichert ist; false bei einem Fehler.
  Future<bool> _enqueueSave() => _enqueue(_saveIfChanged);

  /// Führt [work] nach allen früheren Vorgängen aus. [work] wirft nicht.
  Future<T> _enqueue<T>(Future<T> Function() work) {
    _openSaves++;
    final done = _queue.then((_) => work()).whenComplete(() => _openSaves--);
    _queue = done;
    return done;
  }

  Future<bool> _saveIfChanged() async {
    final snapshot = _workout;
    // Schon mit einem früheren Speichern geschrieben.
    if (snapshot == null || !_hasUnsavedChanges) return true;
    _hasUnsavedChanges = false;
    var saved = true;
    try {
      await repository.saveWorkout(snapshot);
      if (!_disposed) errorMessage = null;
    } catch (error) {
      saved = false;
      _hasUnsavedChanges = true;
      if (!_disposed) {
        errorMessage = _saveErrorMessage(error);
      }
    }
    // Auch nach dem Schließen des Screens: Befehle von außen prüfen gegen
    // diesen Stand.
    await activeWorkout.load();
    _notify();
    return saved;
  }

  Future<void> _reloadSilently() async {
    final loaded = await repository.readWorkout(workoutId);
    if (_disposed) return;
    _workout = loaded ?? _workout;
    _notify();
  }

  String _saveErrorMessage(Object error) {
    if (error is WorkoutValidationException && error.fields.isNotEmpty) {
      return error.fields.values.first;
    }
    return 'Speichern fehlgeschlagen. Deine Änderung bleibt auf dem Bildschirm und kann erneut gespeichert werden.';
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    if (_openSaves > 0) activeWorkout.holdUntilSaved(workoutId, _queue);
    // Schließt der Screen mit laufender Eingabe, gilt sie als abgeschlossen.
    // Erst nach dem Abbau: Pausentimer und Controller benachrichtigen ihre
    // Zuhörer, und der Baum ist währenddessen gesperrt.
    final pending = _pending;
    if (pending != null) scheduleMicrotask(() => settleSet(pending.setId));
    _preferences.weightUnit.removeListener(_onWeightUnit);
    repository.cardio?.changes.removeListener(_onCardioChanged);
    repository.planChanges.removeListener(_onPlansChanged);
    setConfirmations?.confirmationChanges.removeListener(
      _onConfirmationsChanged,
    );
    unawaited(_trainingPresetsSubscription?.cancel());
    super.dispose();
  }
}

/// Fehlende Werte beim Beenden: Zahl der Sätze und die betroffenen Übungen.
class MissingValueSummary {
  const MissingValueSummary({required this.count, required this.blocks});

  final int count;
  final List<MissingValueBlock> blocks;
}

/// Eine Übung mit unvollständigen Sätzen und deren Satzlabels („W“, „1“, „D“).
class MissingValueBlock {
  const MissingValueBlock({
    required this.exerciseName,
    required this.setLabels,
    required this.setCount,
  });

  final String exerciseName;
  final List<String> setLabels;

  /// Alle Sätze der Übung, auch vollständige.
  final int setCount;

  bool get allMissing => setLabels.length == setCount;
}
