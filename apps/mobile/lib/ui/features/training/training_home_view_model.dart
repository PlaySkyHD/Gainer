import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../data/repositories/cardio/cardio_repository.dart';
import '../../../data/repositories/training/training_log_repository.dart';
import '../../../domain/models/cardio/cardio_session.dart';
import '../../../domain/models/training/exercise_catalog_model.dart';
import '../../../domain/models/training/training_schedule.dart';
import '../../../domain/models/training/workout_model.dart';
import 'active_workout_controller.dart';
import 'training_format.dart';
import 'training_plans_view_model.dart';

/// Tagebuch und Start-/Löschaktionen des Trainings-Tabs.
class TrainingHomeViewModel extends ChangeNotifier {
  TrainingHomeViewModel({
    required this.repository,
    required this.activeWorkout,
    this.cardio,
  }) : _activeWorkoutId = activeWorkout.active?.workoutId {
    activeWorkout.addListener(_onActiveWorkoutChanged);
  }

  final TrainingLogRepository repository;
  final ActiveWorkoutController activeWorkout;

  /// Cardio-Einheiten; null blendet Cardio im Tagebuch aus.
  final CardioRepository? cardio;

  /// Nicht gelöschte Trainings, neueste zuerst.
  List<Workout> diary = const [];

  /// Nicht gelöschte Cardio-Einheiten, neueste zuerst.
  List<CardioSession> cardioSessions = const [];

  /// Trainings und Cardio-Einheiten nach Startzeit, neueste zuerst.
  List<DiaryItem> get items => mergeDiaryItems(diary, cardioSessions);

  /// Rhythmus-Vorschau für heute; null, solange sie nicht geladen ist.
  TrainingScheduleProjection? projection;

  /// Übungen des Katalogs für die Übungszeile der Karte „Heute“.
  List<CatalogExercise> exercises = const [];

  /// Übungen eines Plans für die Karte „Heute“ (R5 E #8), nach derselben
  /// Regel wie in der Übersicht.
  List<String> exerciseNamesOf(String planId) =>
      planExerciseNames(projection?.plan(planId), exercises);

  /// Vorschau für die Karte „Heute“ im Tagebuch, nur wenn heute ein Training
  /// geplant und noch offen ist und keines läuft. Erledigt, Ruhetag, Pause, ohne
  /// Rhythmus und „Fortsetzen“ bleiben den Plänen und der Minileiste. In der
  /// Reihenfolge gilt der Plan „als Nächstes“ als offen, solange heute noch
  /// kein Training beendet wurde.
  TrainingScheduleProjection? get openToday {
    final current = projection;
    final schedule = current?.schedule;
    if (current == null ||
        schedule == null ||
        activeWorkout.active != null ||
        current.breakOn(current.today) != null) {
      return null;
    }
    if (schedule.isSequence) {
      final open =
          current.nextInSequence() != null &&
          current.lastCompletedOn(current.today) == null;
      return open ? current : null;
    }
    final today = current.day(current.today).trainings;
    return today.any((training) => training.isOpen) ? current : null;
  }

  bool isLoading = false;
  String? errorMessage;
  bool _disposed = false;

  /// Zuletzt gesehenes aktives Training. Wechselt es, etwa durch einen Start
  /// aus den Plänen oder ein Beenden über die Trainingsleiste, fehlt das
  /// Training sonst bis zum nächsten Neuladen im Tagebuch.
  String? _activeWorkoutId;

  void _onActiveWorkoutChanged() {
    final workoutId = activeWorkout.active?.workoutId;
    if (workoutId == _activeWorkoutId) return;
    _activeWorkoutId = workoutId;
    unawaited(loadDiary());
  }

  Future<void> loadDiary() async {
    if (_disposed) return;
    isLoading = true;
    errorMessage = null;
    _notify();
    try {
      final loaded = await repository.readDiary();
      final loadedCardio = await cardio?.readSessions() ?? const [];
      if (_disposed) return;
      diary = loaded;
      cardioSessions = loadedCardio;
    } catch (_) {
      if (!_disposed) {
        errorMessage = 'Das Tagebuch konnte nicht geladen werden.';
      }
    } finally {
      if (!_disposed) {
        isLoading = false;
        _notify();
      }
    }
    await refreshToday();
  }

  /// Liest die Rhythmus-Vorschau neu, etwa nach dem Zurückkehren in die App
  /// oder um Mitternacht. Ein Fehler blendet nur die Karte aus; das Tagebuch
  /// bleibt.
  Future<void> refreshToday() async {
    try {
      final loaded = await repository.schedule.readProjection();
      final loadedExercises = await readExercisesForToday(repository);
      if (_disposed) return;
      projection = loaded;
      exercises = loadedExercises;
    } catch (_) {
      if (_disposed) return;
      projection = null;
    }
    _notify();
  }

  /// Startet ein leeres Training und liefert die ID des Trainings, das
  /// geöffnet werden soll. Existiert schon ein aktives Training, wird dessen
  /// ID geliefert. Bei Fehlern liefert die Methode null und setzt [errorMessage].
  Future<String?> startEmptyWorkout() async {
    try {
      final workout = await repository.startEmpty();
      await activeWorkout.load();
      await loadDiary();
      return workout.workoutId;
    } on ActiveWorkoutExistsException catch (error) {
      return error.workoutId;
    } catch (_) {
      errorMessage = 'Das Training konnte nicht gestartet werden. Es wurde nichts gespeichert.';
      _notify();
      return null;
    }
  }

  /// Entfernt das Training sofort aus der Liste und speichert die Löschung.
  /// Schlägt das Speichern fehl, wird das Tagebuch neu geladen.
  Future<void> deleteWorkout(String workoutId) async {
    diary = [
      for (final workout in diary)
        if (workout.workoutId != workoutId) workout,
    ];
    _notify();
    try {
      await repository.deleteWorkout(workoutId);
    } catch (_) {
      await loadDiary();
      await activeWorkout.load();
      // Nach dem Neuladen setzen, sonst löscht loadDiary die Meldung wieder.
      errorMessage = 'Das Training konnte nicht gelöscht werden.';
      _notify();
      return;
    }
    await activeWorkout.endRestTimer(workoutId);
    await activeWorkout.load();
  }

  /// Entfernt die Cardio-Einheit sofort aus der Liste und speichert die
  /// Löschung. Schlägt das Speichern fehl, wird das Tagebuch neu geladen.
  Future<void> deleteCardio(String sessionId) async {
    final repository = cardio;
    if (repository == null) return;
    cardioSessions = [
      for (final session in cardioSessions)
        if (session.sessionId != sessionId) session,
    ];
    _notify();
    try {
      await repository.deleteSession(sessionId);
    } catch (_) {
      await loadDiary();
      errorMessage = 'Die Cardio-Einheit konnte nicht gelöscht werden.';
      _notify();
    }
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    activeWorkout.removeListener(_onActiveWorkoutChanged);
    super.dispose();
  }
}
