import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../../../../data/repositories/health/health_review_coordinator.dart';
import '../../../../data/repositories/training/training_preferences.dart';
import '../../../../data/services/platform/platform_ports.dart';
import '../../../../domain/models/training/workout_input.dart';

class HealthReviewViewModel extends ChangeNotifier {
  HealthReviewViewModel(this.coordinator, {required this.trainingPreferences});
  final HealthReviewCoordinator coordinator;

  /// Kontoeinstellungen; liefern die Gewichtseinheit der Health-Werte.
  final TrainingPreferences trainingPreferences;

  /// Gewichtseinheit des Kontos für die Anzeige der Health-Werte. Erst nach
  /// [load] bzw. [prepareReview] sicher gelesen, vorher gilt kg.
  ValueListenable<WeightUnit> get weightUnit => trainingPreferences.weightUnit;

  Future<void>? _weightUnitRead;

  /// Liest die Kontoeinheit einmal, bevor Gewichte erscheinen. Scheitert das,
  /// bleibt kg: Anzeige in kg ist besser als keine Anzeige.
  Future<void> _ensureWeightUnit() => _weightUnitRead ??= trainingPreferences
      .read()
      .then<void>((_) {}, onError: (Object _) {});
  HealthWeightReview? review;
  Set<String> selectedProbeIds = {};
  Set<String> replaceCheckInProbeIds = {};
  List<HealthImportReviewResult> lastResults = const [];
  List<CompletedWorkoutCandidate> completedWorkouts = const [];
  String? errorMessage;
  bool isLoading = false;
  bool serverSyncNoticeAccepted = false;
  bool _disposed = false;

  Future<void> load() => _run(() async {
    await _ensureWeightUnit();
    completedWorkouts = await coordinator.completedWorkoutsForExport();
  });

  Future<void> prepareReview({
    required String fromLocalDate,
    required String toLocalDate,
  }) => _run(() async {
    await _ensureWeightUnit();
    review = await coordinator.prepareWeightReview(
      fromLocalDate: fromLocalDate,
      toLocalDate: toLocalDate,
    );
    selectedProbeIds = review!.samples.map((sample) => sample.uuid).toSet();
    replaceCheckInProbeIds = {};
    lastResults = const [];
    serverSyncNoticeAccepted = false;
  });

  void selectSample(String uuid, bool selected) {
    selectedProbeIds = {...selectedProbeIds};
    if (selected) {
      selectedProbeIds.add(uuid);
    } else {
      selectedProbeIds.remove(uuid);
    }
    _notify();
  }

  void acceptServerSyncNotice(bool accepted) {
    serverSyncNoticeAccepted = accepted;
    _notify();
  }

  Future<List<HealthImportReviewResult>> confirmImport({
    Set<String> replaceExistingFor = const {},
    Set<String> skipFor = const {},
  }) async {
    final current = review;
    if (current == null) {
      throw StateError('Es gibt keine Health-Proben zur Prüfung.');
    }
    var result = const <HealthImportReviewResult>[];
    await _run(() async {
      result = await coordinator.confirmWeightReview(
        review: current,
        selectedProbeIds: selectedProbeIds,
        acceptedServerSyncNotice: serverSyncNoticeAccepted,
        replaceCheckInProbeIds: replaceExistingFor,
        skipCheckInProbeIds: skipFor,
      );
      lastResults = result;
      if (!result.any(
        (item) => item.status == HealthImportReviewStatus.dayConflict,
      )) {
        review = null;
        selectedProbeIds = {};
      }
    });
    return result;
  }

  Future<WorkoutExportReceipt?> exportWorkout(
    String workoutId, {
    required bool confirmed,
  }) async {
    WorkoutExportReceipt? receipt;
    await _run(() async {
      receipt = await coordinator.exportWorkout(
        workoutId: workoutId,
        userConfirmed: confirmed,
      );
    });
    return receipt;
  }

  void cancelReview() {
    review = null;
    selectedProbeIds = {};
    replaceCheckInProbeIds = {};
    serverSyncNoticeAccepted = false;
    lastResults = const [];
    _notify();
  }

  Future<void> _run(Future<void> Function() action) async {
    if (_disposed) return;
    errorMessage = null;
    isLoading = true;
    _notify();
    try {
      await action();
    } catch (error) {
      if (!_disposed) errorMessage = healthErrorMessage(error);
    } finally {
      isLoading = false;
      _notify();
    }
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

/// Verständliche Meldung statt technischer Fehlertexte der Plattform.
String healthErrorMessage(Object error) => switch (error) {
  PlatformException(code: 'health_invalid_range') => 'Dieser Zeitraum kann nicht abgefragt werden. Wähle höchstens fünf Jahre bis heute.',
  PlatformException(code: 'health_unavailable') =>
    'Apple Health ist auf diesem Gerät nicht verfügbar.',
  PlatformException(code: 'health_write_permission_not_granted') => 'Gainer darf keine Trainings in Apple Health speichern. Erlaube es in den Health-Einstellungen.',
  PlatformException() =>
    'Apple Health hat die Anfrage nicht beantwortet. Versuche es erneut.',
  StateError(:final message) => message,
  _ => error.toString(),
};
