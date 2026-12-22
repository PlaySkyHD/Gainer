import 'package:flutter/foundation.dart';

import '../../../data/repositories/onboarding/first_steps.dart';
import '../../../data/repositories/profile/personal_data.dart';
import '../nutrition/energy_calculator_view_model.dart';

/// Schritte der Karte „Erste Schritte“ in fester Reihenfolge.
enum FirstStep {
  personalData('Persönliche Daten'),
  plan('Trainingsplan wählen'),
  weight('Erstes Gewicht eintragen'),
  nutritionTarget('Ernährungsziel berechnen');

  const FirstStep(this.title);

  final String title;
}

/// Alles, was die Übersicht für fehlende persönliche Daten und „Erste
/// Schritte“ braucht.
class CalendarOnboarding {
  const CalendarOnboarding({
    required this.personalData,
    required this.openPersonalData,
    required this.firstSteps,
    required this.openGoalEditor,
    this.calculator,
  });

  final PersonalData personalData;
  final VoidCallback openPersonalData;
  final FirstSteps firstSteps;

  /// Wechselt zum Check-in und öffnet dort den Zieleditor, der nach dem
  /// Sichern den Rechner anbietet.
  final VoidCallback openGoalEditor;
  final EnergyCalculatorFeature? calculator;
}

/// Leitet die Haken aus den Daten ab und beendet „Erste Schritte“, sobald
/// alle vier gesetzt sind.
class FirstStepsViewModel extends ChangeNotifier {
  FirstStepsViewModel({required this.firstSteps, required this.personalData}) {
    firstSteps.phase.addListener(_onPhase);
    personalData.state.addListener(_onPersonalData);
  }

  final FirstSteps firstSteps;
  final PersonalData personalData;

  FirstStepsProgress? _progress;
  bool _failed = false;
  int _loads = 0;
  bool _disposed = false;

  bool get _active => firstSteps.phase.value == FirstStepsPhase.active;

  /// Ob die Karte gilt und ihre Haken bekannt sind.
  bool get visible => _active && _progress != null;

  /// Ob die einzeilige Karte „Persönliche Daten fehlen“ wegbleibt: solange
  /// „Erste Schritte“ sichtbar ist oder gleich erscheint.
  bool get replacesPersonalDataHint => switch (firstSteps.phase.value) {
    FirstStepsPhase.loading => true,
    FirstStepsPhase.active => visible || !_failed,
    FirstStepsPhase.undecided || FirstStepsPhase.done => false,
  };

  Set<FirstStep> get done {
    final personal = personalData.state.value;
    final progress = _progress;
    return {
      if (personal.loaded &&
          personal.serverKnown &&
          personal.values.missingRequired.isEmpty)
        FirstStep.personalData,
      if (progress != null) ...{
        if (progress.hasPlan) FirstStep.plan,
        if (progress.hasWeight) FirstStep.weight,
        if (progress.hasTarget) FirstStep.nutritionTarget,
      },
    };
  }

  /// Liest die Haken neu; ohne geltende Karte wird nichts gelesen. Ein
  /// älteres Lesen überschreibt kein neueres.
  Future<void> load() async {
    await firstSteps.ensureLoaded();
    if (_disposed || !_active) return;
    final load = ++_loads;
    FirstStepsProgress? progress;
    try {
      progress = await firstSteps.readProgress();
    } on Object catch (error) {
      if (kDebugMode) debugPrint('Erste Schritte: ${error.runtimeType}');
    }
    if (_disposed || load != _loads) return;
    // Nach einem Lesefehler bleibt der letzte bekannte Stand stehen.
    _failed = progress == null;
    _progress = progress ?? _progress;
    // Endgültig nur mit gerade gelesenen Haken.
    if (!_failed && _allDone) {
      // Meldet sich über [_onPhase].
      await firstSteps.finish();
      return;
    }
    notifyListeners();
  }

  bool get _allDone => visible && done.length == FirstStep.values.length;

  void _onPhase() {
    notifyListeners();
    // Gerade entschieden: Die Haken fehlen noch.
    if (_active) load();
  }

  /// Fehlten nur noch die persönlichen Daten, prüft [load] die übrigen Haken
  /// noch einmal: Während die Übersicht verdeckt war, können sich Daten
  /// geändert haben.
  void _onPersonalData() {
    if (_allDone) {
      load();
      return;
    }
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    firstSteps.phase.removeListener(_onPhase);
    personalData.state.removeListener(_onPersonalData);
    super.dispose();
  }
}
