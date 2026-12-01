import 'package:flutter/foundation.dart';

import '../../../data/repositories/body/body_repository.dart';
import '../../../data/repositories/nutrition/nutrition_repository.dart';
import '../../../data/repositories/profile/personal_data.dart';
import '../../../domain/models/body/body_tracking.dart';
import '../../../domain/models/body/user_profile.dart';
import '../../../domain/models/nutrition/activity_suggestions.dart';
import '../../../domain/models/nutrition/energy_calculator.dart';
import '../../../domain/models/nutrition/energy_derivation_record.dart';
import '../../../domain/models/nutrition/nutrition.dart';
import '../../../domain/models/training/workout_input.dart' show WeightUnit;
import 'energy_calculator_labels.dart';

/// Was der Bedarfsrechner einer Kontositzung braucht: Körperziel und
/// Check-ins, persönliche Daten sowie Zielphasen und Aktivitätsvorschläge.
class EnergyCalculatorFeature {
  const EnergyCalculatorFeature({
    required this.nutrition,
    required this.body,
    required this.personalData,
  });

  final NutritionRepository nutrition;
  final BodyRepository body;
  final PersonalData personalData;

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
/// [initialAdjustment] belegt den Übernahme-Teil der ersten vollständigen
/// Rechnung vor, etwa mit einem Vorschlag zur Neuberechnung; ändert der
/// Nutzer vorher eine Eingabe, entfällt sie.
class EnergyCalculatorViewModel extends ChangeNotifier {
  EnergyCalculatorViewModel(
    this.feature, {
    EnergyTargetAdjustment? initialAdjustment,
  }) : _pendingAdjustment = initialAdjustment {
    feature.personalData.state.addListener(_onProfile);
  }

  final EnergyCalculatorFeature feature;
  EnergyTargetAdjustment? _pendingAdjustment;
  bool _disposed = false;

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

  /// Profilangaben, mit denen zuletzt gerechnet wurde.
  (ProfileSex?, String?, double?)? _calculatedProfile;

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
      suggestion = loadedSuggestion;
      saved = (current?.isCalculated ?? false)
          ? EnergyDerivationRecord.tryParse(current!.derivation)
          : null;
      choices = EnergyCalculatorChoices.initial(
        saved: saved,
        suggestion: loadedSuggestion,
      );
      _recalculate();
    } on Object catch (error) {
      if (kDebugMode) debugPrint('Bedarfsrechner: ${error.runtimeType}');
      loadError = 'Die Angaben für den Rechner konnten nicht geladen werden.';
    } finally {
      isLoading = false;
      _notify();
    }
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
    _bodyFatPercent = text.trim().isEmpty ? null : (_parse(text) ?? double.nan);
    _changeInput();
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
        training: _dayTarget(targets.trainingDay),
        restDay: switch (targets.restDay) {
          final rest? => _dayTarget(rest),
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

  static NutritionDayTarget _dayTarget(EnergyDayValues values) =>
      NutritionDayTarget(
        inputMode: NutritionTargetInputMode.grams,
        kilocalories: values.kilocalories,
        proteinGrams: values.proteinG,
        carbohydrateGrams: values.carbsG,
        fatGrams: values.fatG,
      );

  static String _saveMessage(Object error) => switch (error) {
    NutritionSaveException(:final message) => message,
    NutritionValidationException() =>
      'Die Werte passen nicht zu den Regeln einer Zielphase.',
    _ => 'Die Zielphase konnte nicht gesichert werden.',
  };

  (ProfileSex?, String?, double?) get _profileInputs =>
      (profile.sex, profile.birthDate, profile.heightCm);

  /// Nur geänderte Angaben der Rechnung verwerfen Anpassungen; Einheit oder
  /// Sync-Stand tun das nicht. Eine wartende Vorbelegung bleibt.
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
  /// alten gelten nicht mehr.
  void _changeInput() {
    _pendingAdjustment = null;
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
      derivation = EnergyCalculator.calculate(_input);
      calculationError = null;
    } on EnergyCalculationException catch (error) {
      derivation = null;
      calculationError = error;
    }
    _applyPendingAdjustment();
    _buildRecord();
  }

  EnergyCalculatorInput get _input {
    final birthDate = profile.birthDate;
    final kind = goal?.value.kind;
    return EnergyCalculatorInput(
      person: EnergyPersonInput(
        sex: switch (profile.sex) {
          ProfileSex.male => EnergySex.male,
          ProfileSex.female => EnergySex.female,
          null => null,
        },
        birthDate: birthDate == null ? null : DateTime.parse(birthDate),
        onDate: today,
        heightCm: profile.heightCm,
        weightKg: weightKg,
        bodyFatPercent: _bodyFatPercent,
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

  void _applyPendingAdjustment() {
    final pending = _pendingAdjustment;
    if (pending == null || derivation == null) return;
    _pendingAdjustment = null;
    for (final (day, values) in [
      (EnergyReviewDay.trainingDay, pending.trainingDay),
      (EnergyReviewDay.restDay, pending.restDay),
    ]) {
      if (values == null) continue;
      for (final (value, number) in [
        (EnergyReviewValue.kilocalories, values.kilocalories),
        (EnergyReviewValue.proteinG, values.proteinG),
        (EnergyReviewValue.carbsG, values.carbsG),
        (EnergyReviewValue.fatG, values.fatG),
      ]) {
        if (number != null) _edits[(day, value)] = number;
      }
    }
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
        bodyGoal: _snapshot(active),
        origins: _origins(),
        adjustment: _adjustment(),
      );
      reviewError = null;
    } on EnergyCalculationException catch (error) {
      record = null;
      reviewError = error;
    }
  }

  static EnergyBodyGoalSnapshot _snapshot(
    ({String id, BodyGoal value}) active,
  ) => EnergyBodyGoalSnapshot(
    id: active.id,
    kind: active.value.kind,
    startWeightKg: active.value.startWeightKg,
    targetWeightKg: active.value.targetWeightKg,
    startDate: active.value.startDate,
    targetDate: active.value.targetDate,
  );

  /// Herkunft passend zu den Eingaben, die der Rechner nutzt: Einheiten ohne
  /// Häufigkeit und Werte des anderen Modus fallen weg.
  EnergyInputOrigins _origins() {
    final detailed = choices.mode == EnergyMode.detailed;
    return EnergyInputOrigins(
      weightKg: _weightEdited
          ? EnergyValueOrigin.manual
          : EnergyValueOrigin.checkIn,
      bodyFatPercent: _bodyFatPercent == null ? null : EnergyValueOrigin.manual,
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
double? _parse(String text) =>
    double.tryParse(text.trim().replaceAll(',', '.'));

/// Eingabewert mit Komma und höchstens zwei Nachkommastellen.
String _plain(double value) => value
    .toStringAsFixed(2)
    .replaceFirst(RegExp(r'\.?0+$'), '')
    .replaceAll('.', ',');
