import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../data/repositories/body/body_repository.dart';
import '../../../data/repositories/insights/observed_expenditure_source.dart';
import '../../../data/repositories/nutrition/nutrition_repository.dart';
import '../../../data/repositories/profile/personal_data.dart';
import '../../../domain/models/body/body_tracking.dart';
import '../../../domain/models/body/user_profile.dart';
import '../../../domain/models/nutrition/activity_suggestions.dart';
import '../../../domain/models/nutrition/energy_calculator.dart';
import '../../../domain/models/nutrition/energy_derivation_record.dart';
import '../../../domain/models/nutrition/nutrition.dart';
import '../../../domain/models/nutrition/observed_expenditure.dart';
import '../../../domain/models/nutrition/recalculation_hint.dart';
import '../../../domain/models/training/training_schedule.dart' show LocalDay;
import '../../../domain/models/training/workout_input.dart' show WeightUnit;
import 'energy_calculator_labels.dart';
import 'nutrition_number_input.dart';

/// Was der Bedarfsrechner einer Kontositzung braucht: Körperziel und
/// Check-ins, persönliche Daten sowie Zielphasen und Aktivitätsvorschläge.
class EnergyCalculatorFeature {
  const EnergyCalculatorFeature({
    required this.nutrition,
    required this.body,
    required this.personalData,
    this.observed,
  });

  final NutritionRepository nutrition;
  final BodyRepository body;
  final PersonalData personalData;

  /// Beobachteter Gesamtumsatz vom Server; null ohne Online-Sitzung.
  final ObservedExpenditureSource? observed;

  /// Null offline, bei Fehlern oder ohne Online-Sitzung.
  Future<ObservedExpenditure?> readObservedExpenditure() async =>
      await observed?.read();

  /// Ohne aktives Körperziel bietet die App den Rechner nicht an. Ein nicht
  /// lesbarer Stand zählt wie keines, damit der Ziel-Editor trotzdem öffnet.
  Future<bool> hasActiveGoal() async {
    try {
      return (await body.read()).activeGoal != null;
    } on Object catch (error) {
      if (kDebugMode) debugPrint('Körperziel: ${error.runtimeType}');
      return false;
    }
  }

  LocalDay get _today => LocalDay.of(nutrition.clock().toLocal());

  /// Der Vorschlag, das heutige Kalorienziel neu zu berechnen; null ohne
  /// Anlass, wenn er ausgeblendet ist oder etwas nicht lesbar ist.
  Future<RecalculationHint?> readRecalculationHint() async {
    try {
      await personalData.ensureLoaded();
      final snapshot = await body.read();
      final target = await nutrition.currentTargets();
      final goal = snapshot.activeGoal;
      // Die Vorschläge lesen alle Trainings, also erst, wenn es einen Anlass
      // geben kann.
      if (target == null || !target.isCalculated || goal == null) return null;
      final calculatedSince = await nutrition.calculatedTargetSince();
      final weights = [
        for (final item in snapshot.checkIns)
          RecalculationWeight(
            localDate: item.value.localDate,
            weightKg: item.value.weightKg,
          ),
      ];
      final suggestion = await _suggestion();
      final person = energyPersonOf(personalData.state.value.values);
      RecalculationState stateWith(ObservedExpenditure? observed) =>
          RecalculationState(
            today: _today,
            target: target,
            activeGoal: RecalculationHints.goalSnapshot(goal.id, goal.value),
            weights: weights,
            suggestion: suggestion,
            person: person,
            observed: observed,
            calculatedSince: calculatedSince,
          );
      // Erst lokal prüfen; nur wenn „Rate verfehlt“ noch an die Reihe kommt,
      // auf den Server warten. So halten Netzprobleme die übrigen Gründe
      // nicht auf.
      var state = stateWith(null);
      final local = RecalculationHints.evaluate(state);
      if (local == null || local.reason == RecalculationReason.age) {
        state = stateWith(await readObservedExpenditure());
      }
      return RecalculationHints.visible(
        state,
        accountId: nutrition.store.accountId,
        snooze: await nutrition.preferences.readRecalculationSnooze(),
      );
    } on Object catch (error) {
      if (kDebugMode) debugPrint('Neuberechnung: ${error.runtimeType}');
      return null;
    }
  }

  /// „Anpassen“ eines Hinweises „Rate verfehlt“: dieselbe Herleitung mit
  /// einem weiteren Schritt nach dem Verlauf als neue berechnete Zielphase ab
  /// heute. Liefert die neuen Ziele. Wirft [StateError], wenn die heutige
  /// Zielphase nicht mehr die des Hinweises ist, und die Fehler des
  /// Speicherns.
  Future<EnergyAdoptedTargets> applyRateMiss(RecalculationHint hint) async {
    final miss = hint.rateMiss;
    final target = await nutrition.currentTargets();
    final record = target == null || !target.isCalculated
        ? null
        : EnergyDerivationRecord.tryParse(target.derivation);
    if (miss == null ||
        record == null ||
        target!.targetVersionId != hint.targetVersionId) {
      throw StateError('Das Ziel hat sich inzwischen geändert.');
    }
    final next = record.withObservedAdjustment(
      miss.adjustmentOn(_today.toIso()),
    );
    final targets = next.targets;
    await nutrition.saveCalculatedTargets(
      training: energyDayTarget(targets.trainingDay),
      restDay: switch (targets.restDay) {
        final rest? => energyDayTarget(rest),
        null => null,
      },
      saltGrams: target.saltGrams,
      fiberGrams: target.fiberGrams,
      calculation: NutritionTargetCalculation(
        algorithmVersion: next.formula.algorithmVersion,
        reason: next.reason,
        derivation: next.toJson(),
        bodyGoalId: target.bodyGoalId,
        category: target.category,
      ),
    );
    return targets;
  }

  /// „Ausblenden“: 14 Tage für dieses Konto und diese Zielphase.
  Future<void> snoozeRecalculation(RecalculationHint hint) =>
      nutrition.preferences.saveRecalculationSnooze(
        RecalculationHints.snooze(
          hint,
          accountId: nutrition.store.accountId,
          today: _today,
        ),
      );

  /// Ohne lesbare Vorschläge bleiben die gespeicherten Werte.
  Future<ActivitySuggestion?> _suggestion() async {
    try {
      return await nutrition.readActivitySuggestion();
    } on Object catch (error) {
      if (kDebugMode) debugPrint('Vorschläge: ${error.runtimeType}');
      return null;
    }
  }
}

/// Tagesziel in Gramm aus übernommenen Werten.
NutritionDayTarget energyDayTarget(EnergyDayValues values) =>
    NutritionDayTarget(
      inputMode: NutritionTargetInputMode.grams,
      kilocalories: values.kilocalories,
      proteinGrams: values.proteinG,
      carbohydrateGrams: values.carbsG,
      fatGrams: values.fatG,
    );

/// Persönliche Daten für den Rechner.
RecalculationPerson energyPersonOf(UserProfile profile) {
  final birthDate = profile.birthDate;
  return RecalculationPerson(
    sex: switch (profile.sex) {
      ProfileSex.male => EnergySex.male,
      ProfileSex.female => EnergySex.female,
      null => null,
    },
    birthDate: birthDate == null ? null : DateTime.parse(birthDate),
    heightCm: profile.heightCm,
  );
}

/// Gleiche Art, Häufigkeit, Dauer und Intensität.
bool sameEnergySession(EnergySession a, EnergySession b) =>
    a.kind == b.kind &&
    a.perWeek == b.perWeek &&
    a.minutes == b.minutes &&
    a.intensity == b.intensity;

/// Eine Einheit des Genau-Modus mit ihrer Herkunft.
@immutable
class EnergySessionChoice {
  const EnergySessionChoice(this.session, this.origin);

  final EnergySession session;
  final EnergyValueOrigin origin;
}

/// Aktivität und Rate, wie der Nutzer sie gewählt hat, samt Herkunft.
@immutable
class EnergyCalculatorChoices {
  const EnergyCalculatorChoices({
    this.mode = EnergyMode.detailed,
    this.dailyActivityLevel,
    this.dailyActivityOrigin,
    this.palLevel,
    this.sessions = const [],
    this.rate = EnergyRate.moderate,
  });

  final EnergyMode mode;
  final EnergyDailyActivityLevel? dailyActivityLevel;
  final EnergyValueOrigin? dailyActivityOrigin;
  final EnergyPalLevel? palLevel;
  final List<EnergySessionChoice> sessions;
  final EnergyRate rate;

  /// Startwerte beim Öffnen: die Eingaben der aktuellen berechneten
  /// Zielphase, ohne sie die Vorschläge.
  static EnergyCalculatorChoices initial({
    required EnergyDerivationRecord? saved,
    required ActivitySuggestion? suggestion,
  }) => saved == null ? suggested(suggestion) : restore(saved, suggestion);

  /// Genau-Modus mit vorgeschlagener Alltagsstufe und Einheiten. Ohne
  /// Vorschlag bleibt die Alltagsstufe offen und die Liste leer.
  static EnergyCalculatorChoices suggested(ActivitySuggestion? suggestion) {
    final level = suggestion?.dailyActivityLevel;
    return EnergyCalculatorChoices(
      dailyActivityLevel: level,
      dailyActivityOrigin: level == null ? null : EnergyValueOrigin.suggested,
      sessions: List.unmodifiable([
        for (final session in suggestion?.sessions ?? const <EnergySession>[])
          EnergySessionChoice(session, EnergyValueOrigin.suggested),
      ]),
    );
  }

  /// Startwerte einer Neuberechnung: eigene Angaben wie gespeichert, zuvor
  /// übernommene Vorschläge durch die aktuellen ersetzt (wie der Hinweis
  /// rechnet).
  static EnergyCalculatorChoices refreshed(
    EnergyDerivationRecord saved,
    ActivitySuggestion? suggestion,
  ) {
    final activity = RecalculationHints.activity(saved, suggestion);
    final rate = activity.rate ?? EnergyRate.moderate;
    if (activity.mode == EnergyMode.quick) {
      return suggested(suggestion).copyWith(
        mode: EnergyMode.quick,
        palLevel: activity.palLevel,
        rate: rate,
      );
    }
    return EnergyCalculatorChoices(
      dailyActivityLevel: activity.dailyActivityLevel,
      dailyActivityOrigin: activity.dailyActivityOrigin,
      sessions: List.unmodifiable([
        for (final item in activity.sessions)
          EnergySessionChoice(item.session, item.origin),
      ]),
      rate: rate,
    );
  }

  /// Übernimmt Modus, Stufen, Rate und Einheiten unverändert mit ihrer
  /// Herkunft aus der gespeicherten Herleitung. Nach dem Schnell-Modus gibt es
  /// keine gespeicherten Genau-Werte, dafür gelten die Vorschläge.
  static EnergyCalculatorChoices restore(
    EnergyDerivationRecord saved,
    ActivitySuggestion? suggestion,
  ) {
    final activity = saved.formula.inputs.activity;
    final rate = saved.formula.inputs.target.rate ?? EnergyRate.moderate;
    if (activity.mode == EnergyMode.quick) {
      return suggested(suggestion).copyWith(
        mode: EnergyMode.quick,
        palLevel: activity.palLevel,
        rate: rate,
      );
    }
    final origins = saved.inputOrigins;
    return EnergyCalculatorChoices(
      dailyActivityLevel: activity.dailyActivityLevel,
      dailyActivityOrigin: origins.dailyActivityLevel,
      sessions: List.unmodifiable([
        for (var index = 0; index < activity.sessions.length; index++)
          EnergySessionChoice(
            activity.sessions[index],
            origins.sessions[index],
          ),
      ]),
      rate: rate,
    );
  }

  EnergyCalculatorChoices copyWith({
    EnergyMode? mode,
    EnergyDailyActivityLevel? dailyActivityLevel,
    EnergyValueOrigin? dailyActivityOrigin,
    EnergyPalLevel? palLevel,
    List<EnergySessionChoice>? sessions,
    EnergyRate? rate,
  }) => EnergyCalculatorChoices(
    mode: mode ?? this.mode,
    dailyActivityLevel: dailyActivityLevel ?? this.dailyActivityLevel,
    dailyActivityOrigin: dailyActivityOrigin ?? this.dailyActivityOrigin,
    palLevel: palLevel ?? this.palLevel,
    sessions: sessions == null ? this.sessions : List.unmodifiable(sessions),
    rate: rate ?? this.rate,
  );
}

/// Tag eines Ziels im Übernahme-Teil.
enum EnergyReviewDay { trainingDay, restDay }

/// Wert eines Tagesziels im Übernahme-Teil.
enum EnergyReviewValue { kilocalories, proteinG, carbsG, fatG }

/// Bedarfsrechner: liest Profil, Körperziel, Gewicht und Vorschläge, rechnet
/// bei jeder Änderung neu und übernimmt das Ergebnis als Zielphase.
///
/// Mit [recalculation] ist es eine Neuberechnung aus dem Hinweis: Eigene
/// Angaben bleiben, zuvor übernommene Vorschläge folgen den aktuellen, und
/// jede Rechnung in derselben Richtung wird auf ±200 kcal um das heutige
/// Hauptziel begrenzt.
class EnergyCalculatorViewModel extends ChangeNotifier {
  EnergyCalculatorViewModel(this.feature, {this.recalculation}) {
    feature.personalData.state.addListener(_onProfile);
  }

  final EnergyCalculatorFeature feature;
  final RecalculationHint? recalculation;
  bool _disposed = false;

  /// Begrenzung jeder Rechnung; nur bei einer Neuberechnung.
  EnergyRecalculationLimit? _limit;

  bool isLoading = true;
  String? loadError;

  /// Aktives Körperziel mit seiner ID (Aggregat-ID im lokalen Speicher).
  ({String id, BodyGoal value})? goal;

  /// Neuester Check-in; sein Gewicht gilt, solange der Nutzer keines einträgt.
  DailyCheckIn? checkIn;
  ActivitySuggestion? suggestion;

  /// Herleitung der aktuellen berechneten Zielphase, falls lesbar.
  EnergyDerivationRecord? saved;
  EnergyCalculatorChoices choices = const EnergyCalculatorChoices();

  double? _weightKg;
  bool _weightEdited = false;
  double? _bodyFatPercent;
  bool _bodyFatEdited = false;

  /// Neuester Check-in mit Körperfett der letzten [bodyFatDays] Tage (heute
  /// eingeschlossen); sein Wert gilt, solange der Nutzer keinen einträgt.
  DailyCheckIn? bodyFatCheckIn;

  /// Wie `CalculatedTargetPlanner.BodyFatDays` auf dem Server.
  static const bodyFatDays = 90;

  /// Profilangaben, mit denen zuletzt gerechnet wurde.
  (ProfileSex?, String?, double?)? _calculatedProfile;

  /// Beobachteter Gesamtumsatz vom Server; kommt nach dem Laden, null
  /// offline oder bei Fehlern.
  ObservedExpenditure? observed;

  EnergyDerivation? derivation;
  EnergyCalculationException? calculationError;

  /// Was übernommen würde; null, solange etwas fehlt oder ungültig ist.
  EnergyDerivationRecord? record;
  EnergyCalculationException? reviewError;
  final Map<(EnergyReviewDay, EnergyReviewValue), double> _edits = {};

  bool isSaving = false;
  String? saveError;

  PersonalDataState get _personal => feature.personalData.state.value;

  UserProfile get profile => _personal.values;

  WeightUnit get weightUnit => _personal.weightUnit;

  /// Fehlende Pflichtangaben des Profils, auch solange der Server den Stand
  /// noch nicht bestätigt hat: Ohne sie gibt es kein Ergebnis.
  List<UserProfileField> get missingProfile => profile.missingRequired;

  DateTime get today {
    final now = feature.nutrition.clock().toLocal();
    return DateTime(now.year, now.month, now.day);
  }

  int? get age => profile.ageOn(today);

  /// Gewicht der Rechnung in kg.
  double? get weightKg => _weightEdited ? _weightKg : checkIn?.weightKg;

  bool get weightFromCheckIn => !_weightEdited && checkIn != null;

  /// Körperfett der Rechnung in Prozent.
  double? get bodyFatPercent =>
      _bodyFatEdited ? _bodyFatPercent : bodyFatCheckIn?.bodyFatPercent;

  bool get bodyFatFromCheckIn => !_bodyFatEdited && bodyFatCheckIn != null;

  /// Körperfett als Eingabetext; leer ohne Wert.
  String get bodyFatText => switch (bodyFatPercent) {
    final value? when !value.isNaN => _plain(value),
    _ => '',
  };

  /// Gewicht der Rechnung als Eingabetext in der Kontoeinheit; leer ohne
  /// Gewicht, null bei einer Eingabe, die keine Zahl ist.
  String? get weightText {
    final kilograms = weightKg;
    if (kilograms == null) return '';
    return kilograms.isNaN ? null : _plain(weightUnit.fromKg(kilograms));
  }

  Future<void> load() async {
    isLoading = true;
    loadError = null;
    _notify();
    try {
      await feature.personalData.ensureLoaded();
      final body = await feature.body.read();
      final loadedSuggestion = await feature.nutrition.readActivitySuggestion();
      final current = await feature.nutrition.currentTargets();
      if (_disposed) return;
      goal = body.activeGoal;
      checkIn = body.checkIns.firstOrNull?.value;
      bodyFatCheckIn = _recentBodyFat(body.checkIns.map((item) => item.value));
      suggestion = loadedSuggestion;
      saved = (current?.isCalculated ?? false)
          ? EnergyDerivationRecord.tryParse(current!.derivation)
          : null;
      choices = _initialChoices(saved, loadedSuggestion);
      _limit = recalculation == null || current == null
          ? null
          : EnergyRecalculationLimit(previousKcal: current.kilocalories);
      _recalculate();
      unawaited(_loadObserved());
    } on Object catch (error) {
      if (kDebugMode) debugPrint('Bedarfsrechner: ${error.runtimeType}');
      loadError = 'Die Angaben für den Rechner konnten nicht geladen werden.';
    } finally {
      isLoading = false;
      _notify();
    }
  }

  /// Lädt den beobachteten Gesamtumsatz nach und rechnet damit neu; eigene
  /// Werte im Übernahme-Teil bleiben. Ohne Ergebnis bleibt die Formel.
  Future<void> _loadObserved() async {
    final value = await feature.readObservedExpenditure();
    if (_disposed || value == null) return;
    observed = value;
    _recalculate();
    _notify();
  }

  /// Die aktuelle Schätzung des Servers für die Anzeige.
  ObservedExpenditureWindow? get observedWindow => observed?.current;

  EnergyCalculatorChoices _initialChoices(
    EnergyDerivationRecord? saved,
    ActivitySuggestion? suggestion,
  ) {
    if (recalculation != null && saved != null) {
      return EnergyCalculatorChoices.refreshed(saved, suggestion);
    }
    return EnergyCalculatorChoices.initial(
      saved: saved,
      suggestion: suggestion,
    );
  }

  /// Statt der Begrenzung die berechneten kcal beider Tage; Fett und
  /// Kohlenhydrate folgen ihnen. Die Herleitung vermerkt die Begrenzung und
  /// die volle Übernahme als Anpassung.
  void adoptFullValue() {
    final limit = record?.limit;
    if (limit == null) return;
    final original = limit.original;
    _edits[(EnergyReviewDay.trainingDay, EnergyReviewValue.kilocalories)] =
        original.trainingDay.kilocalories;
    if (original.restDay case final rest?) {
      _edits[(EnergyReviewDay.restDay, EnergyReviewValue.kilocalories)] =
          rest.kilocalories;
    }
    saveError = null;
    _buildRecord();
    _notify();
  }

  /// Ist die Begrenzung aktiv und das Hauptziel noch nicht das berechnete?
  bool get canAdoptFullValue {
    final current = record;
    final limit = current?.limit;
    return limit != null &&
        current!.targets.trainingDay.kilocalories !=
            limit.original.trainingDay.kilocalories;
  }

  /// Eingegebenes Gewicht in der Kontoeinheit; gilt nur für diese Rechnung.
  void setWeightText(String text) {
    _weightEdited = true;
    _weightKg = switch (_parse(text)) {
      final value? => weightUnit.toKg(value),
      null => text.trim().isEmpty ? null : double.nan,
    };
    _changeInput();
  }

  /// Körperfett in Prozent; leer heißt ohne. Gilt nur für diese Rechnung.
  void setBodyFatText(String text) {
    _bodyFatEdited = true;
    _bodyFatPercent = text.trim().isEmpty ? null : (_parse(text) ?? double.nan);
    _changeInput();
  }

  /// Der neueste Check-in mit Körperfett von heute und den
  /// [bodyFatDays] − 1 Tagen davor; [checkIns] ist neuester zuerst sortiert.
  /// Gespeichertes Körperfett liegt immer in den Grenzen des Rechners.
  DailyCheckIn? _recentBodyFat(Iterable<DailyCheckIn> checkIns) {
    final day = LocalDay.of(today);
    final first = day.addDays(1 - bodyFatDays).toIso();
    final last = day.toIso();
    for (final item in checkIns) {
      if (item.bodyFatPercent == null) continue;
      if (item.localDate.compareTo(last) > 0) continue;
      return item.localDate.compareTo(first) < 0 ? null : item;
    }
    return null;
  }

  void setMode(EnergyMode mode) => _changeChoices(choices.copyWith(mode: mode));

  /// Die vorgeschlagene Stufe bleibt ein Vorschlag, jede andere ist eigene
  /// Angabe.
  void setDailyActivityLevel(EnergyDailyActivityLevel level) => _changeChoices(
    choices.copyWith(
      dailyActivityLevel: level,
      dailyActivityOrigin: level == suggestion?.dailyActivityLevel
          ? EnergyValueOrigin.suggested
          : EnergyValueOrigin.manual,
    ),
  );

  void setPalLevel(EnergyPalLevel level) =>
      _changeChoices(choices.copyWith(palLevel: level));

  void setRate(EnergyRate rate) => _changeChoices(choices.copyWith(rate: rate));

  /// Geänderte und neue Einheiten sind eigene Angaben. Unverändert gesichert
  /// bleibt eine Einheit, wie sie ist.
  void saveSession(int? index, EnergySession session) {
    final sessions = [...choices.sessions];
    if (index != null && sameEnergySession(sessions[index].session, session)) {
      return;
    }
    final choice = EnergySessionChoice(session, EnergyValueOrigin.manual);
    if (index == null) {
      sessions.add(choice);
    } else {
      sessions[index] = choice;
    }
    _changeChoices(choices.copyWith(sessions: sessions));
  }

  void removeSession(int index) => _changeChoices(
    choices.copyWith(sessions: [...choices.sessions]..removeAt(index)),
  );

  /// Höchstzahl der Einheiten des Rechners.
  bool get canAddSession => choices.sessions.length < 16;

  bool isEdited(EnergyReviewDay day, EnergyReviewValue value) =>
      _edits.containsKey((day, value));

  /// Ein Wert im Übernahme-Teil; leer oder keine Zahl ist ungültig.
  void setReviewText(
    EnergyReviewDay day,
    EnergyReviewValue value,
    String text,
  ) {
    _edits[(day, value)] = _parse(text) ?? double.nan;
    saveError = null;
    _buildRecord();
    _notify();
  }

  /// Speichert das Ergebnis als Zielphase ab heute und liefert den Text der
  /// Bestätigung; null, wenn nichts gespeichert wurde ([saveError]).
  Future<String?> adopt() async {
    final adopted = record;
    final active = goal;
    if (adopted == null || active == null || isSaving) return null;
    isSaving = true;
    saveError = null;
    _notify();
    try {
      final targets = adopted.targets;
      await feature.nutrition.saveCalculatedTargets(
        training: energyDayTarget(targets.trainingDay),
        restDay: switch (targets.restDay) {
          final rest? => energyDayTarget(rest),
          null => null,
        },
        saltGrams: null,
        fiberGrams: null,
        calculation: NutritionTargetCalculation(
          algorithmVersion: adopted.formula.algorithmVersion,
          reason: adopted.reason,
          derivation: adopted.toJson(),
          bodyGoalId: active.id,
        ),
      );
      return EnergyLabels.adopted(targets);
    } on Object catch (error) {
      saveError = _saveMessage(error);
      return null;
    } finally {
      isSaving = false;
      _notify();
    }
  }

  static String _saveMessage(Object error) => switch (error) {
    NutritionSaveException(:final message) => message,
    NutritionValidationException() =>
      'Die Werte passen nicht zu den Regeln einer Zielphase.',
    _ => 'Die Zielphase konnte nicht gesichert werden.',
  };

  (ProfileSex?, String?, double?) get _profileInputs =>
      (profile.sex, profile.birthDate, profile.heightCm);

  /// Nur geänderte Angaben der Rechnung verwerfen Anpassungen; Einheit oder
  /// Sync-Stand tun das nicht.
  void _onProfile() {
    if (_disposed || isLoading) return;
    if (_profileInputs != _calculatedProfile) _discardAdjustments();
    _recalculate();
    _notify();
  }

  void _changeChoices(EnergyCalculatorChoices next) {
    choices = next;
    _changeInput();
  }

  /// Jede geänderte Eingabe ergibt eine neue Rechnung; angepasste Werte der
  /// alten gelten nicht mehr, die Begrenzung gilt für die neue.
  void _changeInput() {
    _discardAdjustments();
    _recalculate();
    _notify();
  }

  void _discardAdjustments() {
    saveError = null;
    _edits.clear();
  }

  void _recalculate() {
    _calculatedProfile = _profileInputs;
    try {
      derivation = _calculate();
      calculationError = null;
    } on EnergyCalculationException catch (error) {
      derivation = null;
      calculationError = error;
    }
    _buildRecord();
  }

  /// Mit beobachtetem Wert gemischt; ist er für die Rechnung ungültig, gilt
  /// die reine Formel.
  EnergyDerivation _calculate() {
    final blend = switch (observed) {
      final value? => ObservedExpenditures.blendInput(value.current),
      null => null,
    };
    if (blend == null) return EnergyCalculator.calculate(_input);
    try {
      return EnergyCalculator.calculate(_input, observed: blend);
    } on EnergyCalculationException catch (error) {
      if (!error.fields.contains('observed')) rethrow;
      return EnergyCalculator.calculate(_input);
    }
  }

  EnergyCalculatorInput get _input {
    final person = energyPersonOf(profile);
    final kind = goal?.value.kind;
    return EnergyCalculatorInput(
      person: EnergyPersonInput(
        sex: person.sex,
        birthDate: person.birthDate,
        onDate: today,
        heightCm: profile.heightCm,
        weightKg: weightKg,
        bodyFatPercent: bodyFatPercent,
      ),
      activity: EnergyActivityInput(
        mode: choices.mode,
        palLevel: choices.palLevel,
        dailyActivityLevel: choices.dailyActivityLevel,
        sessions: [for (final choice in choices.sessions) choice.session],
      ),
      target: EnergyTargetInput(
        goal: kind == null ? null : EnergyDerivationRecord.goalFor(kind),
        rate: choices.rate,
      ),
    );
  }

  void _buildRecord() {
    final result = derivation;
    final active = goal;
    if (result == null || active == null) {
      record = null;
      reviewError = null;
      return;
    }
    try {
      record = EnergyDerivationRecord.create(
        derivation: result,
        bodyGoal: RecalculationHints.goalSnapshot(active.id, active.value),
        origins: _origins(),
        adjustment: _adjustment(),
        limit: _limitFor(result),
      );
      reviewError = null;
    } on EnergyCalculationException catch (error) {
      record = null;
      reviewError = error;
    }
  }

  /// Die Begrenzung gilt nur bei gleicher Richtung: Wechselt das Körperziel
  /// etwa von Aufbau zu Diät, ist das neue Ziel kein großer Sprung, sondern
  /// ein anderes Ziel, und begrenzt bliebe ein Überschuss trotz Diät.
  EnergyRecalculationLimit? _limitFor(EnergyDerivation result) {
    final previous = saved?.formula.inputs.target.goal;
    return previous == null || previous == result.inputs.target.goal
        ? _limit
        : null;
  }

  /// Herkunft passend zu den Eingaben, die der Rechner nutzt: Einheiten ohne
  /// Häufigkeit und Werte des anderen Modus fallen weg.
  EnergyInputOrigins _origins() {
    final detailed = choices.mode == EnergyMode.detailed;
    return EnergyInputOrigins(
      weightKg: _weightEdited
          ? EnergyValueOrigin.manual
          : EnergyValueOrigin.checkIn,
      bodyFatPercent: switch (bodyFatPercent) {
        null => null,
        _ when bodyFatFromCheckIn => EnergyValueOrigin.checkIn,
        _ => EnergyValueOrigin.manual,
      },
      dailyActivityLevel: detailed ? choices.dailyActivityOrigin : null,
      palLevel: detailed ? null : EnergyValueOrigin.manual,
      sessions: [
        if (detailed)
          for (final choice in choices.sessions)
            if (choice.session.perWeek > 0) choice.origin,
      ],
    );
  }

  /// Nur geänderte Werte; nicht geänderte folgen den Regeln der Herleitung.
  EnergyTargetAdjustment? _adjustment() {
    if (_edits.isEmpty) return null;
    return EnergyTargetAdjustment(
      trainingDay: _dayAdjustment(EnergyReviewDay.trainingDay),
      restDay: _dayAdjustment(EnergyReviewDay.restDay),
    );
  }

  EnergyDayAdjustment? _dayAdjustment(EnergyReviewDay day) {
    double? edited(EnergyReviewValue value) => _edits[(day, value)];
    if (EnergyReviewValue.values.every((value) => edited(value) == null)) {
      return null;
    }
    return EnergyDayAdjustment(
      kilocalories: edited(EnergyReviewValue.kilocalories),
      proteinG: edited(EnergyReviewValue.proteinG),
      carbsG: edited(EnergyReviewValue.carbsG),
      fatG: edited(EnergyReviewValue.fatG),
    );
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    feature.personalData.state.removeListener(_onProfile);
    super.dispose();
  }
}

/// Zahl mit Komma oder Punkt, wie im Ziel-Editor.
double? _parse(String text) => parseNutritionInput(text);

/// Eingabewert mit Komma, Tausenderpunkt und höchstens zwei Nachkommastellen.
String _plain(double value) => formatNutritionInput(value);
