import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../data/repositories/insights/year_review_source.dart';
import '../../../data/repositories/training/training_log_repository.dart';
import '../../../domain/models/timer/training_rest_settings.dart';
import '../../../domain/models/training/workout_heart_rate.dart';
import '../../../domain/models/training/workout_model.dart';
import '../cardio/cardio_feature.dart';
import '../sharing/share_link_feature.dart';
import 'rest_timer_controller.dart';
import 'workout_heart_rate_recorder.dart';
import 'workout_watch_energy_recorder.dart';

/// Offener Trainingsscreen eines Trainings. Befehle der Apple Watch laufen
/// über ihn, damit Eingabe, Haptik und Rückfragen dort ankommen wie bei einem
/// Tipp.
class WorkoutScreenLink {
  const WorkoutScreenLink({
    required this.workoutId,
    required this.applyPreviousValues,
    required this.applySetValues,
    required this.finish,
  });

  final String workoutId;

  /// Wie ein Tipp auf den Satzstatus, aber mit den Werten vom letzten Mal,
  /// die die Uhr zeigt (nie mit einem Vorschlag, #897).
  final Future<bool> Function(String blockId, String setId) applyPreviousValues;

  /// Werte von der Uhr (#832), siehe `WorkoutViewModel.applySetValues`.
  final Future<bool> Function(
    String blockId,
    String setId,
    SetValues values, {
    bool onlyEmpty,
  })
  applySetValues;

  /// Wie „Beenden“ im Screen: Fehlwerte-Dialog, dann Zusammenfassung. Schließt
  /// etwas den Dialog ohne Wahl, merkt der Screen „Beenden“ erneut vor
  /// ([ActiveWorkoutController.requestFinish]).
  final Future<void> Function() finish;
}

/// Hält das laufende Training des Kontos für Tagebuch, Trainingsleiste und
/// Trainingsscreen. Hängt am `AccountScope`, damit ein Kontowechsel einen
/// frischen Zustand ohne Daten des alten Kontos liefert.
///
/// Der Pausentimer lebt hier mit dem aktiven Training, nicht im Screen: Minimieren
/// oder Schließen des Trainingsscreens lässt ihn weiterlaufen, damit die
/// Ablaufbenachrichtigung erhalten bleibt. Er endet mit dem Training. Ebenso
/// die Pulsaufzeichnung (#804).
class ActiveWorkoutController extends ChangeNotifier {
  ActiveWorkoutController(
    this._repository, {
    this.restTimerFactory,
    this.heartRateRecorders,
    this.watchEnergyRecorders,
    this.restSettings,
  });

  final TrainingLogRepository _repository;

  /// Pausen- und Trainingsvorgaben des Kontos, dieselbe Quelle wie der
  /// Pausentimer. Der Trainingsscreen liest daraus „Vorschläge als Vorwerte“
  /// und „Vorschlag-Hinweis anzeigen“ (#897). Ohne Quelle gelten die
  /// Standardwerte.
  final TrainingRestSettingsSource? restSettings;

  /// Baut den Pausentimer je aktivem Training. Ohne Fabrik gibt es keinen Timer.
  final RestTimerController Function(String workoutId)? restTimerFactory;

  /// Baut die Pulsaufzeichnung je aktivem Training. Ohne Fabrik zeichnet
  /// nichts auf.
  final WorkoutHeartRateRecorderFactory? heartRateRecorders;

  /// Baut die Zählung der Uhrenergie je aktivem Training (#831). Ohne Fabrik
  /// zählt nichts.
  final WorkoutWatchEnergyRecorderFactory? watchEnergyRecorders;

  /// `true`, wenn Live Activities in den iOS-Einstellungen aus sind. Der
  /// Live-Activity-Coordinator hält den Wert aktuell.
  final ValueNotifier<bool> liveActivitiesOff = ValueNotifier(false);

  /// Cardio des Kontos; setzt die Shell. Mit Wert bietet die Zusammenfassung
  /// eines beendeten Trainings „Cardio anhängen“ an.
  CardioFeature? cardio;

  /// Teilen-Links des Kontos; setzt die Shell. Mit Wert bietet ein beendetes
  /// Training „Als Link teilen“ an.
  ShareLinkFeature? shareLinks;

  /// Bestätigungen auffälliger Sätze, dieselbe Quelle wie im Jahresrückblick;
  /// setzt das Konto. Ohne sie zeigt der Trainingsscreen keine Hinweise.
  YearReviewSource? setConfirmations;

  /// Öffnet die App-Einstellungen; setzt der Live-Activity-Coordinator.
  Future<void> Function()? openLiveActivitySettings;

  /// Nach dem Beenden eines Trainings durch den Nutzer; setzt das Konto
  /// (automatisches Sichern in Apple Health). Fehler darin brechen nie ab.
  Future<void> Function()? onWorkoutFinished;
  Workout? _active;
  RestTimerController? _restTimer;
  WorkoutHeartRateRecorder? _heartRate;
  bool _staleHeartRateChecked = false;
  WorkoutWatchEnergyRecorder? _watchEnergy;
  bool _staleWatchEnergyChecked = false;

  /// Letzte Scrollposition des Trainingsscreens je Training, nur im Speicher.
  /// Minimieren verwirft den Screen; beim Wiederöffnen steht die Liste dann
  /// wieder dort, wo sie war.
  final Map<String, double> _scrollOffsets = {};

  /// Erledigte Übungen, die beim Verlassen des Trainingsscreens noch offen
  /// standen, je Training. Beim Wiederöffnen klappen sie zu; die gemerkte
  /// Position gilt dann nicht mehr.
  final Map<String, Set<String>> _openCompleteBlocks = {};

  /// Offener Trainingsscreen; null, wenn keiner offen ist.
  WorkoutScreenLink? _screen;

  /// „Beenden“ der Uhr, das auf den Trainingsscreen wartet (Fehlwerte-Dialog).
  String? _finishRequestedFor;

  /// Meldet den offenen Trainingsscreen an; ein neuerer ersetzt den älteren.
  void attachScreen(WorkoutScreenLink screen) => _screen = screen;

  /// Meldet den Screen ab, wenn er noch der angemeldete ist.
  void detachScreen(WorkoutScreenLink screen) {
    if (identical(_screen, screen)) _screen = null;
  }

  /// Offener Trainingsscreen des Trainings [workoutId]; sonst null.
  WorkoutScreenLink? screenFor(String workoutId) =>
      _screen?.workoutId == workoutId ? _screen : null;

  /// Öffnende Trainingsscreens, deren Stand noch lädt.
  final List<({String workoutId, Future<void> done})> _openingScreens = [];

  /// Laufende Änderungen, auf die Befehle und öffnende Screens warten: Befehle
  /// ohne Screen und das Beenden ([editWithoutScreen]) sowie das letzte
  /// Speichern eines schon geschlossenen Screens ([holdUntilSaved]).
  final List<({String workoutId, Future<void> done})> _detachedEdits = [];

  static Future<void>? _pendingIn(
    List<({String workoutId, Future<void> done})> entries,
    String workoutId,
  ) {
    for (final entry in entries) {
      if (entry.workoutId == workoutId) return entry.done;
    }
    return null;
  }

  /// Hält [work] in [entries], bis es endet; ein Fehler gilt als Ende.
  static void _track(
    List<({String workoutId, Future<void> done})> entries,
    String workoutId,
    Future<Object?> work,
  ) {
    late final ({String workoutId, Future<void> done}) entry;
    void remove() => entries.remove(entry);
    entry = (
      workoutId: workoutId,
      done: work.then<void>((_) => remove(), onError: (Object _) => remove()),
    );
    entries.add(entry);
  }

  /// Lädt einen Trainingsscreen mit [load] (samt [attachScreen]).
  ///
  /// Screen und kurzlebiges ViewModel speichern je das ganze Training. Läse
  /// der Screen während einer Änderung von Uhr oder Live-Aktivität, überschriebe
  /// seine nächste Eingabe den gerade erfassten Satz (#1188). Deshalb wartet er
  /// solche Änderungen ab, und Befehle warten auf ihn ([readyForCommand]).
  Future<void> openScreen(String workoutId, Future<void> Function() load) {
    Future<void> run() async {
      while (true) {
        final edit = _pendingIn(_detachedEdits, workoutId);
        if (edit == null) return load();
        await edit;
      }
    }

    final opening = run();
    _track(_openingScreens, workoutId, opening);
    return opening;
  }

  /// Worauf ein Befehl für [workoutId] noch warten muss: einen ladenden
  /// Screen oder eine Änderung ohne Screen; null, wenn er laufen darf.
  Future<void>? readyForCommand(String workoutId) =>
      _pendingIn(_openingScreens, workoutId) ??
      _pendingIn(_detachedEdits, workoutId);

  /// Führt [edit] mit einem eigenen ViewModel aus; ein Screen, der dabei
  /// öffnet, liest erst danach. Vorher muss [readyForCommand] null sein.
  ///
  /// Auch das Beenden läuft hierüber, mit und ohne Screen: Befehle warten es
  /// ab. Aus einem Befehl heraus gilt dieser schon als laufende Änderung.
  Future<T> editWithoutScreen<T>(String workoutId, Future<T> Function() edit) {
    final running = edit();
    _track(_detachedEdits, workoutId, running);
    return running;
  }

  /// Der Screen von [workoutId] ist zu, aber [saved] schreibt noch seine
  /// letzten Eingaben.
  void holdUntilSaved(String workoutId, Future<void> saved) =>
      _track(_detachedEdits, workoutId, saved);

  /// Merkt „Beenden“ für das Training, bis sein Screen es übernimmt.
  void requestFinish(String workoutId) {
    if (_active?.workoutId == workoutId) _finishRequestedFor = workoutId;
  }

  /// True einmal, wenn „Beenden“ für [workoutId] wartet.
  bool takeFinishRequest(String workoutId) {
    if (_finishRequestedFor != workoutId) return false;
    _finishRequestedFor = null;
    return _active?.workoutId == workoutId;
  }

  /// Gibt wartendes „Beenden“ an den offenen Screen von [workoutId] weiter.
  /// Die Shell ruft das, nachdem sie den Screen nach vorn geholt hat; ein
  /// neu geöffneter Screen übernimmt die Anfrage selbst nach dem Laden.
  void deliverFinishRequest(String workoutId) {
    final screen = screenFor(workoutId);
    if (screen == null || !takeFinishRequest(workoutId)) return;
    unawaited(screen.finish());
  }

  /// Abmelden oder Kontowechsel kann den Controller während eines `await`
  /// entsorgen; [notifyListeners] ignoriert danach jede Meldung.
  bool _disposed = false;

  /// Das aktive Training oder null, wenn keines läuft.
  Workout? get active => _active;

  bool get hasActiveWorkout => _active != null;

  /// Pausentimer des aktiven Trainings; null ohne aktives Training oder ohne Fabrik.
  RestTimerController? get restTimer => _restTimer;

  /// Folge des zuletzt erfassten Satzes für den Pausentimer (Pausenart,
  /// automatischer Start). „Satz erledigt“ der Live-Aktivität wartet darauf,
  /// bevor iOS die App wieder anhalten darf (#1188).
  Future<void> lastRestUpdate = Future<void>.value();

  /// Fehler des letzten Ladevorgangs; null, wenn er geklappt hat.
  Object? lastLoadError;

  /// Gemerkte Scrollposition des Trainingsscreens; null ohne Wert.
  double? scrollOffsetFor(String workoutId) => _scrollOffsets[workoutId];

  /// Merkt die Scrollposition, solange das Training aktiv ist. Ein beendetes
  /// oder gelöschtes Training merkt sich nichts.
  void rememberScrollOffset(String workoutId, double offset) {
    if (_active?.workoutId != workoutId) return;
    _scrollOffsets[workoutId] = offset;
  }

  /// Trainings, in denen seit der letzten Pause ein Satz erfasst ist; dort ist
  /// „Pause starten“ die Hauptaktion. Nur im Speicher, damit Minimieren den
  /// Zustand nicht verliert.
  final Set<String> _restSuggested = {};

  /// Ob seit der letzten Pause ein Satz erfasst ist.
  bool restSuggestedFor(String workoutId) => _restSuggested.contains(workoutId);

  /// Merkt, ob „Pause starten“ gerade die Hauptaktion ist, solange das
  /// Training aktiv ist.
  void rememberRestSuggested(String workoutId, bool suggested) {
    if (_active?.workoutId != workoutId) return;
    if (suggested) {
      _restSuggested.add(workoutId);
    } else {
      _restSuggested.remove(workoutId);
    }
  }

  /// Satz mit laufender Eingabe im Trainingsscreen (#816), je Training.
  ({String workoutId, String setId})? _pendingSet;

  /// Satz des aktiven Trainings, dessen Werte schon vollständig gespeichert
  /// sind, dessen Eingabe aber noch läuft. Er gilt bis zum Abschluss als
  /// offen, damit Live Activity und Uhr beim aktuellen Satz bleiben. null
  /// ohne laufende Eingabe.
  String? get pendingSetId {
    final pending = _pendingSet;
    if (pending == null || pending.workoutId != _active?.workoutId) {
      return null;
    }
    return pending.setId;
  }

  /// Hält den Satz [setId] des Trainings [workoutId] offen, bis die Eingabe
  /// abgeschlossen ist; null gibt ihn frei. Das ViewModel des Screens setzt
  /// und löscht den Wert.
  void holdPendingSet(String workoutId, String? setId) {
    final next = setId == null ? null : (workoutId: workoutId, setId: setId);
    if (next == _pendingSet) return;
    if (next == null && _pendingSet?.workoutId != workoutId) return;
    _pendingSet = next;
    notifyListeners();
  }

  /// Erledigte Übungen, die beim letzten Verlassen offen standen; leer ohne
  /// Wert.
  Set<String> openCompleteBlocksFor(String workoutId) =>
      _openCompleteBlocks[workoutId] ?? const {};

  /// Merkt sich beim Verlassen, welche erledigten Übungen noch offen standen,
  /// solange das Training aktiv ist.
  void rememberOpenCompleteBlocks(String workoutId, Set<String> blockIds) {
    if (_active?.workoutId != workoutId) return;
    _openCompleteBlocks[workoutId] = Set.unmodifiable(blockIds);
  }

  /// Liest den Stand aus dem lokalen Speicher. Wird nach jeder Änderung
  /// eines Trainings und nach Synchronisation aufgerufen.
  /// Schlägt das Lesen fehl, bleibt der letzte bekannte Stand erhalten. Der
  /// Aufrufer (z. B. eine Speicher-Queue) bricht dadurch nicht ab.
  Future<void> load() async {
    try {
      final workout = await _repository.readActiveWorkout();
      lastLoadError = null;
      if (_disposed) return;
      if (workout == null) {
        _discardStaleHeartRateOnce();
        _discardStaleWatchEnergyOnce();
      }
      if (_sameAs(workout)) return;
      _active = workout;
      // Endet, verschwindet oder wechselt das Training, verfällt die Position.
      _scrollOffsets.removeWhere((id, _) => id != workout?.workoutId);
      _openCompleteBlocks.removeWhere((id, _) => id != workout?.workoutId);
      _restSuggested.removeWhere((id) => id != workout?.workoutId);
      if (_pendingSet?.workoutId != workout?.workoutId) _pendingSet = null;
      _syncRestTimer();
      _syncHeartRateRecorder();
      _syncWatchEnergyRecorder();
      notifyListeners();
    } catch (error, stackTrace) {
      lastLoadError = error;
      if (kDebugMode) {
        debugPrint(
          'Aktives Training konnte nicht geladen werden: $error\n$stackTrace',
        );
      }
    }
  }

  /// Reihe der Pulsaufzeichnung für das beendete Training [finished], nach
  /// einer letzten Abfrage; null ohne Aufzeichnung oder ohne Messwert. Für
  /// `TrainingLogRepository.finishWorkout`.
  Future<WorkoutHeartRate? Function(Workout finished)?> heartRateForFinish(
    String workoutId,
  ) async {
    final recorder = _heartRate;
    if (recorder == null || recorder.workoutId != workoutId) return null;
    await recorder.poll();
    return recorder.seriesFor;
  }

  /// Uhrenergie für das beendete Training [workoutId] nach einer letzten
  /// Abfrage, auf ganze kcal; null, wenn die Uhr keine geliefert hat. Für
  /// `TrainingLogRepository.finishWorkout`.
  Future<double?> watchEnergyForFinish(String workoutId) async {
    final recorder = _watchEnergy;
    if (recorder == null || recorder.workoutId != workoutId) return null;
    return recorder.energyForFinish();
  }

  /// Gezählte Uhrenergie des aktiven Trainings [workoutId] für den Kopf; null
  /// ohne Zählung.
  ValueListenable<double?>? watchEnergyFor(String workoutId) {
    final recorder = _watchEnergy;
    return recorder?.workoutId == workoutId ? recorder!.energyKcal : null;
  }

  /// Beendet den Pausentimer eines Trainings, das beendet oder gelöscht wurde.
  /// Ein späterer [load] ohne aktives Training fände sonst nichts mehr zu beenden.
  Future<void> endRestTimer(String workoutId) async {
    final timer = _restTimer;
    if (timer == null || timer.workoutId != workoutId) return;
    _restTimer = null;
    await _endTimer(timer);
    notifyListeners();
  }

  /// Hält genau eine Pulsaufzeichnung für das aktive Training. Endet oder
  /// verschwindet das Training, endet sie und löscht ihren Entwurf.
  void _syncHeartRateRecorder() {
    final factory = heartRateRecorders;
    final workout = _active;
    if (factory == null || _heartRate?.workoutId == workout?.workoutId) return;
    final previous = _heartRate;
    _heartRate = null;
    if (previous != null) unawaited(previous.end());
    if (workout == null) return;
    // Der Recorder verwirft selbst einen Entwurf eines anderen Trainings.
    _staleHeartRateChecked = true;
    final recorder = factory.create(workout);
    _heartRate = recorder;
    unawaited(recorder.load().catchError((Object _) {}));
  }

  /// Hält genau eine Zählung der Uhrenergie für das aktive Training, wie die
  /// Pulsaufzeichnung.
  void _syncWatchEnergyRecorder() {
    final factory = watchEnergyRecorders;
    final workout = _active;
    if (factory == null || _watchEnergy?.workoutId == workout?.workoutId) {
      return;
    }
    final previous = _watchEnergy;
    _watchEnergy = null;
    if (previous != null) unawaited(previous.end());
    if (workout == null) return;
    // Der Recorder verwirft selbst einen Stand eines anderen Trainings.
    _staleWatchEnergyChecked = true;
    final recorder = factory.create(workout);
    _watchEnergy = recorder;
    unawaited(recorder.load().catchError((Object _) {}));
  }

  /// Ein Zwischenstand ohne aktives Training ist verwaist; einmal je Konto
  /// verwerfen.
  void _discardStaleWatchEnergyOnce() {
    final factory = watchEnergyRecorders;
    if (factory == null || _watchEnergy != null || _staleWatchEnergyChecked) {
      return;
    }
    _staleWatchEnergyChecked = true;
    unawaited(factory.discardStale());
  }

  /// Ein Entwurf ohne aktives Training ist verwaist (Training anderswo beendet
  /// oder verworfen, App dazwischen beendet); einmal je Konto verwerfen.
  void _discardStaleHeartRateOnce() {
    final factory = heartRateRecorders;
    if (factory == null || _heartRate != null || _staleHeartRateChecked) {
      return;
    }
    _staleHeartRateChecked = true;
    unawaited(factory.discardStale());
  }

  /// Setzt den Timer zurück und gibt ihn frei; das meldet auch den
  /// Lifecycle-Beobachter ab.
  Future<void> _endTimer(RestTimerController timer) async {
    await timer.endForWorkout();
    timer.dispose();
  }

  /// Vollständiger Vergleich, damit auch Satz- und Übungsänderungen die
  /// Beobachter erreichen (z. B. die Live Activity).
  bool _sameAs(Workout? workout) => _active == workout;

  /// Hält genau einen Timer für das aktive Training. Verschwindet das Training
  /// ohne [endRestTimer], etwa durch Sync, wird der Timer hier beendet.
  void _syncRestTimer() {
    final factory = restTimerFactory;
    final workoutId = _active?.workoutId;
    if (factory == null || _restTimer?.workoutId == workoutId) return;
    final previous = _restTimer;
    _restTimer = null;
    if (previous != null) unawaited(_endTimer(previous));
    if (workoutId == null) return;
    final timer = factory(workoutId);
    _restTimer = timer;
    unawaited(timer.load().catchError((Object _) {}));
  }

  @override
  void notifyListeners() {
    if (_disposed) return;
    super.notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _restTimer?.dispose();
    _restTimer = null;
    final heartRate = _heartRate;
    _heartRate = null;
    if (heartRate != null) unawaited(heartRate.close());
    final watchEnergy = _watchEnergy;
    _watchEnergy = null;
    if (watchEnergy != null) unawaited(watchEnergy.close());
    liveActivitiesOff.dispose();
    super.dispose();
  }
}
