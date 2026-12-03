import 'package:flutter/foundation.dart';

import '../../../data/repositories/training/training_log_repository.dart';
import '../../../domain/models/training/exercise_catalog_model.dart';
import '../../../domain/models/training/training_plan_model.dart';
import '../../../domain/models/training/training_schedule.dart';
import '../../../domain/models/training/workout_validation.dart';

/// Hält Pläne und die Rhythmus-Vorschau für den Pläne-Tab.
class TrainingPlansViewModel extends ChangeNotifier {
  TrainingPlansViewModel({required this.repository});

  final TrainingLogRepository repository;

  /// Aktive Pläne in Nutzerreihenfolge.
  List<TrainingPlanModel> plans = const [];

  /// Vorschau des Rhythmus für heute; `schedule` ist null ohne Rhythmus.
  TrainingScheduleProjection? projection;

  /// Übungen des Katalogs für die Übungszeile der Karte „Heute“; leer, bis
  /// sie geladen sind oder wenn das Laden scheitert.
  List<CatalogExercise> exercises = const [];

  /// Übungen eines Plans für die Karte „Heute“ (R5 E #8), nach derselben
  /// Regel wie in der Übersicht ([planExerciseNames]).
  List<String> exerciseNamesOf(String planId) =>
      planExerciseNames(projection?.plan(planId), exercises);

  /// Plan, der als Nächstes dran ist, wie `get_training_today` ihn nennt:
  /// das erste offene Training von heute, sonst das nächste geplante nach
  /// heute. Ohne Rhythmus null.
  String? get nextPlanId {
    final current = projection;
    if (current == null || current.schedule == null) return null;
    final today = current.day(current.today).trainings;
    for (final training in today) {
      if (training.isOpen) return training.planId;
    }
    return current.nextPlannedAfter(current.today)?.planId;
  }

  /// Pläne, die im Rhythmus vorkommen.
  Set<String> get scheduledPlanIds => {
    for (final slot
        in projection?.schedule?.slots ?? const <TrainingScheduleSlot>[])
      ?slot.planId,
  };

  bool isLoading = false;
  String? errorMessage;
  bool _disposed = false;

  Future<void> load() async {
    if (_disposed) return;
    isLoading = true;
    errorMessage = null;
    _notify();
    try {
      final loadedPlans = await repository.readPlans();
      final loadedProjection = await repository.schedule.readProjection();
      final loadedExercises = await readExercisesForToday(repository);
      if (_disposed) return;
      plans = loadedPlans;
      projection = loadedProjection;
      exercises = loadedExercises;
    } catch (_) {
      if (!_disposed) {
        errorMessage = 'Die Pläne konnten nicht geladen werden.';
      }
    } finally {
      if (!_disposed) {
        isLoading = false;
        _notify();
      }
    }
  }

  /// Ordnet die Pläne neu. Liefert eine Fehlermeldung oder null bei Erfolg.
  Future<String?> reorder(List<String> planIdsInOrder) async {
    try {
      await repository.reorderPlans(planIdsInOrder);
    } catch (error) {
      await load();
      return planErrorMessage(
        error,
        'Die Reihenfolge konnte nicht gespeichert werden.',
      );
    }
    await load();
    return null;
  }

  /// Kopiert einen Plan. Liefert die Kopie oder eine Fehlermeldung.
  Future<({TrainingPlanModel? plan, String? error})> duplicate(
    String planId,
  ) async {
    try {
      final copy = await repository.duplicatePlan(planId);
      await load();
      return (plan: copy, error: null);
    } catch (error) {
      await load();
      return (
        plan: null,
        error: planErrorMessage(error, 'Der Plan konnte nicht kopiert werden.'),
      );
    }
  }

  /// Archiviert einen Plan. Liefert eine Fehlermeldung oder null bei Erfolg.
  Future<String?> archive(String planId) async {
    // Sofort aus der Liste nehmen: Wischen zum Archivieren erwartet, dass die
    // Zeile im selben Frame verschwindet.
    plans = [
      for (final plan in plans)
        if (plan.planId != planId) plan,
    ];
    _notify();
    try {
      await repository.archivePlan(planId);
    } catch (error) {
      await load();
      return planErrorMessage(
        error,
        'Der Plan konnte nicht archiviert werden.',
      );
    }
    await load();
    return null;
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}

/// Übungsnamen eines Plans in Planreihenfolge, ohne Doppelte, für die Zeile
/// unter dem Plannamen der Karte „Heute“ (R5 E #8). Übungen, die der
/// Katalog nicht kennt, fehlen; ohne Plan eine leere Liste. Dieselbe Regel
/// wie `CalendarViewModel.exerciseNamesOf` in der Übersicht.
List<String> planExerciseNames(
  TrainingPlanModel? plan,
  Iterable<CatalogExercise> exercises,
) {
  if (plan == null) return const [];
  final names = {for (final exercise in exercises) exercise.id: exercise.name};
  return {for (final entry in plan.entries) ?names[entry.exerciseId]}.toList();
}

/// Katalog für die Übungszeile der Karte „Heute“. Ein Fehler lässt die
/// Zeile nur weg; Pläne und Tagebuch laden trotzdem.
Future<List<CatalogExercise>> readExercisesForToday(
  TrainingLogRepository repository,
) async {
  try {
    return await repository.readExercisesOffline();
  } catch (_) {
    return const [];
  }
}

/// Nutzertext zu einem Fehler aus dem Repository. Unbekannte Fehler erhalten [fallback].
String planErrorMessage(Object error, String fallback) => switch (error) {
  StateError(:final message) => message,
  WorkoutValidationException(:final fields) when fields.isNotEmpty =>
    fields.values.first,
  _ => fallback,
};
