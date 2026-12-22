import 'package:flutter/foundation.dart';

import '../body/body_repository.dart';
import '../nutrition/nutrition_repository.dart';
import '../sync/local_sync_store.dart';
import '../training/training_log_repository.dart';

/// Merker je Gerät und Konto; nicht synchronisiert.
const firstStepsStateKey = 'firstSteps:state';

const _active = 'active';
const _done = 'done';

/// Stand der Karte „Erste Schritte“.
enum FirstStepsPhase {
  /// Der Merker ist noch nicht gelesen.
  loading,

  /// Noch kein vollständiger Pull; ob das Konto neu ist, steht nicht fest.
  undecided,

  /// Neues Konto, die Karte gilt.
  active,

  /// Bestehendes Konto, ausgeblendet oder alles erledigt; endgültig.
  done,
}

/// Welche Schritte die lokalen Daten schon erfüllen.
typedef FirstStepsProgress = ({bool hasPlan, bool hasWeight, bool hasTarget});

/// Entscheidet einmal nach dem ersten vollständigen Pull, ob ein Konto neu
/// ist, und hält fest, wann „Erste Schritte“ endgültig wegfällt (#1153).
class FirstSteps {
  FirstSteps({
    required this.store,
    required this.training,
    required this.body,
    required this.nutrition,
  });

  final LocalSyncStore store;
  final TrainingLogRepository training;
  final BodyRepository body;
  final NutritionRepository nutrition;

  final ValueNotifier<FirstStepsPhase> _phase = ValueNotifier(
    FirstStepsPhase.loading,
  );

  ValueListenable<FirstStepsPhase> get phase => _phase;

  Future<bool>? _loading;
  bool _disposed = false;

  /// Liest den Merker einmal. Ist er nicht lesbar, bleibt die Karte weg, und
  /// der nächste Aufruf versucht es erneut.
  Future<void> ensureLoaded() async => await _load();

  /// Ob der Merker gelesen ist; nur dann darf entschieden werden.
  Future<bool> _load() => _loading ??= _read();

  Future<bool> _read() async {
    try {
      final stored = await store.readSyncMetadata(firstStepsStateKey);
      _set(switch (stored) {
        null => FirstStepsPhase.undecided,
        _active => FirstStepsPhase.active,
        _ => FirstStepsPhase.done,
      });
      return true;
    } on Object catch (error) {
      _log(error);
      _loading = null;
      _set(FirstStepsPhase.undecided);
      return false;
    }
  }

  /// Nach einem Sync-Lauf. Nur ein vollständiger Pull zeigt, ob das Konto
  /// schon Daten hat. Ein Fehler lässt die Entscheidung offen und stört den
  /// Sync nicht.
  Future<void> onSyncFinished({required bool pulled}) async {
    if (!pulled || _disposed) return;
    if (!await _load() || _phase.value != FirstStepsPhase.undecided) return;
    try {
      final isNew = await _isNewAccount();
      if (_disposed || _phase.value != FirstStepsPhase.undecided) return;
      await store.writeSyncMetadata(
        firstStepsStateKey,
        isNew ? _active : _done,
      );
      _set(isNew ? FirstStepsPhase.active : FirstStepsPhase.done);
    } on Object catch (error) {
      _log(error);
    }
  }

  Future<bool> _isNewAccount() async {
    final progress = await _progress(includeArchivedPlans: true);
    if (progress.hasPlan || progress.hasWeight || progress.hasTarget) {
      return false;
    }
    return !(await training.readDiary()).any((workout) => !workout.isActive);
  }

  /// Erfüllte Schritte aus den lokalen Daten. Ein archivierter Plan zählt
  /// nicht.
  Future<FirstStepsProgress> readProgress() =>
      _progress(includeArchivedPlans: false);

  Future<FirstStepsProgress> _progress({
    required bool includeArchivedPlans,
  }) async {
    final plans = await training.readPlans(
      includeArchived: includeArchivedPlans,
    );
    return (
      hasPlan: plans.isNotEmpty,
      hasWeight: (await body.read()).checkIns.isNotEmpty,
      hasTarget: await nutrition.hasTargets(),
    );
  }

  /// Blendet die Karte endgültig aus. Scheitert das Speichern, gilt es bis
  /// zum Neustart.
  Future<void> finish() async {
    if (_disposed || _phase.value != FirstStepsPhase.active) return;
    _set(FirstStepsPhase.done);
    try {
      await store.writeSyncMetadata(firstStepsStateKey, _done);
    } on Object catch (error) {
      _log(error);
    }
  }

  void _set(FirstStepsPhase phase) {
    if (!_disposed) _phase.value = phase;
  }

  /// Nur die Art des Fehlers; nach dem Ende der Sitzung ist die Datenbank zu.
  void _log(Object error) {
    if (!_disposed && kDebugMode) {
      debugPrint('Erste Schritte: ${error.runtimeType}');
    }
  }

  /// Danach ändert sich der Stand nicht mehr.
  void dispose() => _disposed = true;
}
