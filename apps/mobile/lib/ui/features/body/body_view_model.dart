import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../data/repositories/body/body_measurement_repository.dart';
import '../../../data/repositories/body/body_repository.dart';
import '../../../data/repositories/health/check_in_health_coordinator.dart';
import '../../../data/repositories/health/health_body_composition_sync.dart';
import '../../../data/repositories/health/health_measurement_imports.dart';
import '../../../data/repositories/training/training_preferences.dart';
import '../../../domain/models/body/body_tracking.dart';
import '../../../domain/models/nutrition/recalculation_hint.dart';
import '../../../domain/models/training/workout_input.dart';
import '../nutrition/energy_calculator_view_model.dart';
import 'measurements/body_measurements_view_model.dart';
import 'photos/progress_photos_view_model.dart';

class BodyViewModel extends ChangeNotifier {
  BodyViewModel(
    this.repository, {
    this.health,
    this.measurementImports,
    this.recoveryChanges,
    this.trainingPreferences,
    this.energyCalculator,
    this.photos,
  }) {
    measurementImports?.weight?.changes.addListener(_onWeightImported);
    measurementImports?.waist?.changes.addListener(_onWaistImported);
    recoveryChanges?.addListener(_onRecoveryImported);
  }

  /// Meldet neu übernommene Erholungswerte; die Werte werden dann neu gelesen.
  final Listenable? recoveryChanges;

  /// Automatische Übernahme von Gewicht und Taille aus Apple Health; läuft
  /// beim Laden mit. Jede Übernahme (auch beim Öffnen der App) lädt Check-ins
  /// oder Körpermaße neu.
  final HealthMeasurementImports? measurementImports;

  final BodyRepository repository;

  /// Körpermaße; laden mit dem Tab und nach jedem Sync mit.
  late final measurements = BodyMeasurementsViewModel(
    measurementImports?.waist?.measurements ??
        BodyMeasurementRepository(
          store: repository.store,
          ids: repository.ids,
          clock: repository.clock,
        ),
    waistHealth: measurementImports?.waistHealth,
  );

  /// Fortschrittsfotos auf diesem Gerät; ohne sie entfällt ihr Einstieg.
  final ProgressPhotosViewModel? photos;

  /// Bedarfsrechner am Körperziel; ohne ihn entfallen seine Einstiege.
  final EnergyCalculatorFeature? energyCalculator;

  /// Kontoeinstellungen mit der Gewichtseinheit; ohne sie gilt kg.
  final TrainingPreferences? trainingPreferences;

  static final _kilograms = ValueNotifier(WeightUnit.kg);

  /// Gewichtseinheit des Kontos für Anzeige und Eingabe.
  ValueListenable<WeightUnit> get weightUnit =>
      trainingPreferences?.weightUnit ?? _kilograms;

  /// Apple-Health-Anbindung des Check-ins; ohne sie bleibt der Check-in manuell.
  final CheckInHealthCoordinator? health;

  /// Übernimmt Körperfett und fettfreie Masse aus Apple Health in die Check-ins.
  late final HealthBodyCompositionSync? _bodyComposition = switch (health) {
    final coordinator? => HealthBodyCompositionSync(
      health: coordinator,
      body: repository,
      clock: repository.clock,
    ),
    null => null,
  };

  /// Health-Werte des gerade geöffneten Check-in-Tags.
  CheckInHealthSnapshot? checkInHealth;
  String? _checkInHealthDate;
  int _healthRequest = 0;
  BodyTrackingSnapshot? snapshot;
  bool isLoading = false;
  bool isSaving = false;
  String? errorMessage;

  /// Feldfehler der letzten Validierung, z. B. `weightKg` → Meldung.
  Map<String, String> fieldErrors = const {};
  bool _disposed = false;

  /// Check-in-Tag `JJJJ-MM-TT`, den ein anderer Bereich (der Kalender) öffnen
  /// möchte; der Check-in-Screen holt ihn mit [takeCheckInRequest] ab.
  String? requestedCheckInDate;

  void requestCheckIn(String localDate) {
    requestedCheckInDate = localDate;
    _notify();
  }

  String? takeCheckInRequest() {
    final date = requestedCheckInDate;
    requestedCheckInDate = null;
    return date;
  }

  /// Widget oder Kurzbefehl „Check-in öffnen“: Der Check-in-Screen öffnet
  /// das Formular von heute, falls es noch keinen heutigen Check-in gibt.
  /// „Heute“ bestimmt der Screen mit seiner Uhr.
  bool todayCheckInRequested = false;

  void requestTodayCheckIn() {
    todayCheckInRequested = true;
    _notify();
  }

  /// Liefert die Anfrage einmal und löscht sie danach.
  bool takeTodayCheckInRequest() {
    final requested = todayCheckInRequested;
    todayCheckInRequested = false;
    return requested;
  }

  /// „Erste Schritte“ ohne Körperziel: Der Check-in-Screen öffnet einmal den
  /// Zieleditor, der nach dem Sichern den Rechner anbietet.
  bool goalEditorRequested = false;

  void requestGoalEditor() {
    goalEditorRequested = true;
    _notify();
  }

  Future<void> load() => _run(() async {
    // Veröffentlicht die Kontoeinheit; ohne lesbare Einstellungen bleibt kg.
    try {
      await trainingPreferences?.read();
    } on Object {
      // Anzeige in kg ist besser als keine Anzeige.
    }
    unawaited(measurements.load());
    unawaited(photos?.load());
    await repository.flushPendingResting();
    final loaded = await repository.read();
    if (_disposed) return;
    snapshot = loaded;
    unawaited(refreshRecalculationHint());
    unawaited(refreshObservedExpenditure());
    // Waagenwerte, die seit dem letzten Öffnen in Apple Health ankamen. Läuft
    // nach dem Laden, damit ein langsames Apple Health den Tab nicht aufhält.
    bodyCompositionSync = _syncBodyComposition();
    weightImport = measurementImports?.weight?.runIfDue();
    unawaited(measurementImports?.waist?.runIfDue());
  });

  /// Der zuletzt beim Laden gestartete Gewichtsabgleich; Tests warten darauf.
  @visibleForTesting
  Future<int>? weightImport;

  /// Neue Check-ins oder Gewichte aus Apple Health: nur die Check-ins neu
  /// lesen, ohne erneuten Abgleich.
  void _onWeightImported() => unawaited(_reloadSnapshot());

  void _onWaistImported() => unawaited(measurements.load());

  void _onRecoveryImported() => unawaited(_reloadSnapshot());

  Future<void> _reloadSnapshot() async {
    if (_disposed) return;
    try {
      final loaded = await repository.read();
      if (_disposed) return;
      snapshot = loaded;
      _notify();
    } on Object {
      // Das nächste Laden zeigt den Stand; der Tab bleibt nutzbar.
    }
  }

  /// Beobachteter Gesamtumsatz für die Körperziel-Karte; null offline, bei
  /// Fehlern oder ohne beobachteten Wert.
  int? observedExpenditureKcal;

  Future<void> refreshObservedExpenditure() async {
    final calculator = energyCalculator;
    if (calculator == null) return;
    final observed = await calculator.readObservedExpenditure();
    if (_disposed) return;
    final kilocalories = observed?.current.observedTdeeKcal;
    if (kilocalories == observedExpenditureKcal) return;
    observedExpenditureKcal = kilocalories;
    _notify();
  }

  /// Der zuletzt gestartete Abgleich der Waagenwerte; Tests warten darauf.
  @visibleForTesting
  Future<void>? bodyCompositionSync;

  Future<void> _syncBodyComposition() async {
    final sync = _bodyComposition;
    if (sync == null || await sync.syncRecent() == 0 || _disposed) return;
    final loaded = await repository.read();
    if (_disposed) return;
    snapshot = loaded;
    _notify();
  }

  /// Vorschlag, das Kalorienziel neu zu berechnen; derselbe wie unter Essen.
  RecalculationHint? recalculationHint;
  int _hintGeneration = 0;

  /// Prüft beim Öffnen des Tabs, ob das Kalorienziel neu berechnet werden
  /// sollte, etwa nach einem geänderten Körperziel.
  Future<void> refreshRecalculationHint() async {
    final calculator = energyCalculator;
    if (calculator == null) return;
    final generation = ++_hintGeneration;
    final hint = await calculator.readRecalculationHint();
    if (_disposed || generation != _hintGeneration) return;
    recalculationHint = hint;
    _notify();
  }

  Future<void> saveGoal({
    required BodyGoalKind kind,
    required double startWeightKg,
    required double targetWeightKg,
    required String startDate,
    required String? targetDate,
  }) => _run(() async {
    await repository.activateGoal(
      kind: kind,
      startWeightKg: startWeightKg,
      targetWeightKg: targetWeightKg,
      startDate: startDate,
      targetDate: targetDate,
    );
    if (_disposed) return;
    final loaded = await repository.read();
    if (_disposed) return;
    snapshot = loaded;
    // Ein neues Körperziel kann eine Neuberechnung nahelegen.
    unawaited(refreshRecalculationHint());
  }, saving: true);

  /// Liest die Health-Werte des Tages; null ohne Anbindung oder wenn eine
  /// neuere Anfrage die Antwort überholt hat. Wirft nie.
  Future<CheckInHealthSnapshot?> loadCheckInHealth(String localDate) async {
    final coordinator = health;
    if (coordinator == null) return null;
    final request = ++_healthRequest;
    checkInHealth = null;
    _checkInHealthDate = null;
    final loaded = await coordinator.load(localDate);
    if (_disposed || request != _healthRequest) return null;
    checkInHealth = loaded;
    _checkInHealthDate = localDate;
    _notify();
    return loaded;
  }

  /// Speichert den Check-in. Übergeben werden nur Gewicht, Schlaf, Körperfett,
  /// fettfreie Masse und die Health-Schritte; alles andere (Kalorien, Makros, bisherige Schritte)
  /// übernimmt das Repository aus dem gespeicherten Check-in, nicht aus dem
  /// möglicherweise veralteten `snapshot`.
  /// Schreiben nach Health ist best effort und blockiert das Speichern nie.
  Future<void> saveCheckIn({
    required String localDate,
    required double weightKg,
    int? sleepMinutes,
    DateTime? bedtime,
    DateTime? wake,
    BodyCompositionInput composition = BodyCompositionInput.none,
  }) => _run(() async {
    final healthSnapshot = _checkInHealthDate == localDate
        ? checkInHealth
        : null;
    await repository.saveCheckIn(
      DailyCheckInInput(
        localDate: localDate,
        weightKg: weightKg,
        steps: healthSnapshot?.steps,
        sleepMinutes: sleepMinutes,
        bodyFatPercent: composition.bodyFatPercent,
        leanBodyMassKg: composition.leanBodyMassKg,
        clearBodyFat: composition.clearBodyFat,
        clearLeanBodyMass: composition.clearLeanBodyMass,
      ),
    );
    if (_disposed) return;
    final loaded = await repository.read();
    if (_disposed) return;
    snapshot = loaded;
    if (health != null && healthSnapshot != null) {
      // Gespeicherter, gemessener oder eingegebener Wert; nie ein berechneter.
      final stored = loaded.checkIns
          .where((item) => item.value.localDate == localDate)
          .firstOrNull
          ?.value;
      await health!.writeBack(
        localDate: localDate,
        snapshot: healthSnapshot,
        weightKg: weightKg,
        bodyFatPercent: stored?.bodyFatPercent,
        leanBodyMassKg: stored?.leanBodyMassKg,
        bedtime: bedtime,
        wake: wake,
      );
    }
    if (_disposed) return;
    await _syncBodyCompositionDay(localDate);
  }, saving: true);

  /// Eine Waagenmessung des Tages kommt mit dem Check-in an, auch wenn das
  /// Formular sie nicht vorbelegt hatte (Messung erst danach).
  Future<void> _syncBodyCompositionDay(String localDate) async {
    if (!(await _bodyComposition?.syncDay(localDate) ?? false)) return;
    final updated = await repository.read();
    if (!_disposed) snapshot = updated;
  }

  Future<void> _run(
    Future<void> Function() action, {
    bool saving = false,
  }) async {
    if (_disposed) return;
    isLoading = !saving;
    isSaving = saving;
    errorMessage = null;
    fieldErrors = const {};
    _notify();
    try {
      await action();
    } on BodyTrackingValidationException catch (error) {
      if (!_disposed) fieldErrors = Map.unmodifiable(error.fields);
    } catch (error) {
      if (!_disposed) errorMessage = error.toString();
    } finally {
      if (!_disposed) {
        isLoading = false;
        isSaving = false;
        _notify();
      }
    }
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    measurementImports?.weight?.changes.removeListener(_onWeightImported);
    measurementImports?.waist?.changes.removeListener(_onWaistImported);
    recoveryChanges?.removeListener(_onRecoveryImported);
    measurements.dispose();
    photos?.dispose();
    super.dispose();
  }
}
