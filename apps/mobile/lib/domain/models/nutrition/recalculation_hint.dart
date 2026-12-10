/// Ob und warum die App vorschlägt, ein berechnetes Kalorienziel neu zu
/// berechnen, als reine Funktion. Der Server prüft dasselbe
/// (`RecalculationHints.cs`); beide prüft
/// `contracts/fixtures/recalculation-hint.json`. Das Aufschieben gilt nur auf
/// dem Gerät.
library;

import '../body/body_tracking.dart';
import '../training/training_schedule.dart' show LocalDay;
import 'activity_suggestions.dart';
import 'energy_calculator.dart';
import 'energy_derivation_record.dart';
import 'nutrition.dart';
import 'observed_expenditure.dart';
import 'rate_miss_hint.dart';

/// Warum eine Neuberechnung vorgeschlagen wird, in der Reihenfolge der
/// Prüfung; genannt wird der erste zutreffende Grund. [step]: Die Zielphase
/// wurde auf ±200 kcal begrenzt, der nächste Schritt steht an. [rateMiss]:
/// Der Gewichtstrend verfehlt das Zieltempo (nur in der App, siehe
/// `rate_miss_hint.dart`).
enum RecalculationReason {
  bodyGoal,
  weight,
  expenditure,
  dailyActivity,
  step,
  rateMiss,
  age,
}

/// Das Gewicht des Check-ins eines Kalendertags (`yyyy-MM-dd`).
class RecalculationWeight {
  const RecalculationWeight({required this.localDate, required this.weightKg});

  final String localDate;
  final double weightKg;
}

/// Persönliche Daten aus dem Profil; fehlt etwas, entfällt der Vergleich des
/// Gesamtumsatzes.
class RecalculationPerson {
  const RecalculationPerson({this.sex, this.birthDate, this.heightCm});

  final EnergySex? sex;
  final DateTime? birthDate;
  final double? heightCm;
}

/// Alles, was die Prüfung braucht, als einfache Werte.
class RecalculationState {
  const RecalculationState({
    required this.today,
    required this.target,
    required this.activeGoal,
    this.weights = const [],
    this.suggestion,
    this.person = const RecalculationPerson(),
    this.observed,
    this.phaseStart,
  });

  final LocalDay today;

  /// Die heute gültige Zielphase.
  final NutritionTargetVersion? target;

  /// Erste Version der berechneten Zielphase von [target]
  /// ([RecalculationHints.phaseStart]): Ab ihrem Beginn zählt das Alter, und
  /// das Ausblenden gilt für sie. Ohne gilt [target] selbst.
  final NutritionTargetVersion? phaseStart;

  /// Das aktive Körperziel; ohne gibt es keinen Hinweis.
  final EnergyBodyGoalSnapshot? activeGoal;

  /// Gewichte aus Check-ins; je Tag zählt der erste Eintrag.
  final List<RecalculationWeight> weights;

  /// Aktuelle Vorschläge aus Schritten, Training und Cardio; null, wenn sie
  /// nicht lesbar sind.
  final ActivitySuggestion? suggestion;
  final RecalculationPerson person;

  /// Beobachteter Gesamtumsatz vom Server; null offline oder bei Fehlern,
  /// dann entfällt der Grund [RecalculationReason.rateMiss].
  final ObservedExpenditure? observed;
}

/// Eine Einheit der Neuberechnung mit ihrer Herkunft.
class RecalculationSession {
  const RecalculationSession(this.session, this.origin);

  final EnergySession session;
  final EnergyValueOrigin origin;
}

/// Aktivität einer Neuberechnung: die gespeicherten Werte, nur zuvor
/// übernommene Vorschläge durch die aktuellen ersetzt.
class RecalculationActivity {
  const RecalculationActivity({
    required this.mode,
    this.palLevel,
    this.dailyActivityLevel,
    this.dailyActivityOrigin,
    this.sessions = const [],
    this.rate,
  });

  final EnergyMode mode;
  final EnergyPalLevel? palLevel;
  final EnergyDailyActivityLevel? dailyActivityLevel;
  final EnergyValueOrigin? dailyActivityOrigin;
  final List<RecalculationSession> sessions;
  final EnergyRate? rate;
}

/// Der Vorschlag, das Kalorienziel neu zu berechnen.
class RecalculationHint {
  const RecalculationHint({
    required this.reason,
    required this.targetVersionId,
    required this.phaseVersionId,
    required this.previousKcal,
    required this.ageDays,
    required this.goalKey,
    this.weightChangeKg,
    this.expenditureChangeKcal,
    this.dailyActivityLevel,
    this.rateMiss,
  });

  final RecalculationReason reason;
  final String targetVersionId;

  /// Erste Version der Zielphase; das Ausblenden gilt für sie, damit
  /// Umschalten des Aktivitätsausgleichs den Hinweis nicht zurückholt.
  final String phaseVersionId;

  /// Hauptziel der Zielphase; Bezug der Begrenzung im Rechner.
  final double previousKcal;

  /// Tage seit Beginn der Zielphase.
  final int ageDays;

  /// Fingerabdruck des aktiven Körperziels (siehe [RecalculationHints.goalKey]).
  final String goalKey;

  /// Ø-Gewicht minus Gewicht der Berechnung, auf Hundertstel; nur beim Grund
  /// [RecalculationReason.weight].
  final double? weightChangeKg;

  /// Neuer minus gespeicherter Gesamtumsatz; nur beim Grund
  /// [RecalculationReason.expenditure].
  final int? expenditureChangeKcal;

  /// Die vorgeschlagene Alltagsstufe; nur beim Grund
  /// [RecalculationReason.dailyActivity].
  final EnergyDailyActivityLevel? dailyActivityLevel;

  /// Der Vorschlag nach dem Verlauf; nur beim Grund
  /// [RecalculationReason.rateMiss].
  final RateMissHint? rateMiss;
}

/// Ein ausgeblendeter Hinweis: gilt für ein Konto und eine Zielphase bis
/// vor [until] (`yyyy-MM-dd`), solange das Körperziel gleich bleibt.
/// [targetVersionId] ist die erste Version der Zielphase
/// ([RecalculationHint.phaseVersionId]).
class RecalculationSnooze {
  const RecalculationSnooze({
    required this.accountId,
    required this.targetVersionId,
    required this.until,
    required this.goalKey,
  });

  final String accountId, targetVersionId, until, goalKey;

  Map<String, Object?> toJson() => {
    'accountId': accountId,
    'targetVersionId': targetVersionId,
    'until': until,
    'goalKey': goalKey,
  };

  /// Null bei fehlenden oder fremden Werten.
  static RecalculationSnooze? fromJson(Object? json) {
    if (json is! Map) return null;
    final values = [
      json['accountId'],
      json['targetVersionId'],
      json['until'],
      json['goalKey'],
    ];
    if (values.any((value) => value is! String)) return null;
    return RecalculationSnooze(
      accountId: values[0]! as String,
      targetVersionId: values[1]! as String,
      until: values[2]! as String,
      goalKey: values[3]! as String,
    );
  }
}

abstract final class RecalculationHints {
  /// In den ersten Tagen einer Zielphase zählt nur ein geändertes Körperziel.
  static const quietDays = 14;

  /// So lange schiebt „Ausblenden“ den Hinweis auf.
  static const snoozeDays = 14;

  /// Ab diesem Alter schlägt die Routine-Prüfung eine Neuberechnung vor.
  static const routineDays = 28;

  /// Tage bis einschließlich heute, deren Check-ins das Ø-Gewicht bilden.
  static const weightWindowDays = 7;

  /// Gewichtsänderung, ab der eine Neuberechnung vorgeschlagen wird: absolut
  /// oder relativ zum Gewicht der Berechnung, was zuerst erreicht ist.
  static const minWeightChangeKg = 2.0;
  static const minWeightChangePercent = 2.5;

  /// Änderung des Gesamtumsatzes, ab der eine Neuberechnung vorgeschlagen
  /// wird: absolut oder relativ, was zuerst erreicht ist.
  static const minExpenditureChangeKcal = 75;
  static const minExpenditureChangePercent = 3;

  /// Erste Version der berechneten Zielphase, die an [today] gilt; null ohne
  /// berechnetes Ziel. Ihr Beginn ist der erste Tag der Zielphase, ab dem das
  /// Alter zählt. Eine berechnete Version, die gegenüber der berechneten
  /// Version am Vortag mit derselben Herleitung nur den Aktivitätsausgleich
  /// umschaltet, setzt deren Zielphase fort: Umschalten beginnt das Alter
  /// nicht neu. Eine Neuberechnung behält den Schalter und beginnt eine neue
  /// Zielphase. Der Server rechnet gleich
  /// (`contracts/fixtures/calculated-since.json`).
  static NutritionTargetVersion? phaseStart(
    NutritionTargetSchedule schedule,
    LocalDay today,
  ) {
    final target = schedule.targetOn(today.toIso());
    if (target == null || !target.isCalculated) return null;
    var start = target;
    for (var step = 0; step < schedule.versions.length; step++) {
      final from = _tryParseDay(start.effectiveFrom);
      final previous = from == null
          ? null
          : schedule.targetOn(from.addDays(-1).toIso());
      if (previous == null || !_continuesPhase(previous, start)) break;
      start = previous;
    }
    return start;
  }

  static bool _continuesPhase(
    NutritionTargetVersion previous,
    NutritionTargetVersion next,
  ) =>
      previous.isCalculated &&
      previous.activityAdjustment != next.activityAdjustment &&
      previous.derivation != null &&
      _sameDerivationValue(previous.derivation, next.derivation);

  /// JSON-Gleichheit ohne Schlüsselreihenfolge; Zahlen nach Wert (80 == 80.0).
  static bool _sameDerivationValue(Object? a, Object? b) => switch ((a, b)) {
    (final Map<Object?, Object?> x, final Map<Object?, Object?> y) =>
      x.length == y.length &&
          x.entries.every(
            (entry) =>
                y.containsKey(entry.key) &&
                _sameDerivationValue(entry.value, y[entry.key]),
          ),
    (final List<Object?> x, final List<Object?> y) =>
      x.length == y.length &&
          Iterable<int>.generate(x.length)
              .every((i) => _sameDerivationValue(x[i], y[i])),
    _ => a == b,
  };

  /// Der Hinweis ohne Aufschieben, wie der Server ihn prüft. Null bei einem
  /// manuellen Ziel, ohne aktives Körperziel oder ohne lesbare Herleitung.
  static RecalculationHint? evaluate(RecalculationState state) {
    final target = state.target;
    final goal = state.activeGoal;
    if (target == null || !target.isCalculated || goal == null) return null;
    final record = EnergyDerivationRecord.tryParse(target.derivation);
    final phase = state.phaseStart ?? target;
    final start = _tryParseDay(phase.effectiveFrom);
    if (record == null || start == null) return null;
    final context = _Context(
      state: state,
      target: target,
      record: record,
      goalKey: goalKey(goal),
      ageDays: start.daysUntil(state.today),
    );
    if (context.goalKey != goalKey(record.bodyGoal)) {
      return context.hint(RecalculationReason.bodyGoal);
    }
    if (context.ageDays < quietDays) return null;
    return _weightHint(context) ??
        _activityHint(context) ??
        _stepHint(context) ??
        _rateMissHint(context) ??
        _ageHint(context);
  }

  /// Wie [evaluate], aber null, solange der Hinweis für dieses Konto und
  /// diese Zielphase ausgeblendet ist. Ein neues oder geändertes Körperziel
  /// hebt das Ausblenden auf.
  static RecalculationHint? visible(
    RecalculationState state, {
    required String accountId,
    RecalculationSnooze? snooze,
  }) {
    final hint = evaluate(state);
    if (hint == null) return null;
    return isSnoozed(hint, snooze, accountId: accountId, today: state.today)
        ? null
        : hint;
  }

  static bool isSnoozed(
    RecalculationHint hint,
    RecalculationSnooze? snooze, {
    required String accountId,
    required LocalDay today,
  }) {
    if (snooze == null) return false;
    final until = _tryParseDay(snooze.until);
    return snooze.accountId == accountId &&
        snooze.targetVersionId == hint.phaseVersionId &&
        snooze.goalKey == hint.goalKey &&
        until != null &&
        today.isBefore(until);
  }

  /// „Ausblenden“: [snoozeDays] Tage für dieses Konto und diese Zielphase.
  static RecalculationSnooze snooze(
    RecalculationHint hint, {
    required String accountId,
    required LocalDay today,
  }) => RecalculationSnooze(
    accountId: accountId,
    targetVersionId: hint.phaseVersionId,
    until: today.addDays(snoozeDays).toIso(),
    goalKey: hint.goalKey,
  );

  /// Art und Zielparameter eines Körperziels; Gewicht auf Hundertstel. ID,
  /// Startgewicht und Startdatum zählen nicht: Ein gleich neu angelegtes Ziel
  /// ist keine Änderung.
  static String goalKey(EnergyBodyGoalSnapshot goal) => [
    goal.kind.name,
    _hundredths(goal.targetWeightKg),
    goal.targetDate ?? '',
  ].join('|');

  /// Snapshot eines Körperziels, wie die Herleitung ihn speichert.
  static EnergyBodyGoalSnapshot goalSnapshot(String id, BodyGoal goal) =>
      EnergyBodyGoalSnapshot(
        id: id,
        kind: goal.kind,
        startWeightKg: goal.startWeightKg,
        targetWeightKg: goal.targetWeightKg,
        startDate: goal.startDate,
        targetDate: goal.targetDate,
      );

  /// Ist die Gewichtsänderung groß genug? Ganze Hundertstel, damit die
  /// Grenzen exakt gelten.
  static bool weightChanged(double calculatedKg, double averageKg) {
    final change = _hundredths(averageKg - calculatedKg).abs();
    final calculated = _hundredths(calculatedKg);
    final absolute = _hundredths(minWeightChangeKg);
    final permille = (minWeightChangePercent * 10).round();
    return change >= absolute || change * 1000 >= calculated * permille;
  }

  /// Ist die Änderung des Gesamtumsatzes groß genug?
  static bool expenditureChanged(int calculatedKcal, int currentKcal) {
    final change = (currentKcal - calculatedKcal).abs();
    return change >= minExpenditureChangeKcal ||
        change * 100 >= calculatedKcal * minExpenditureChangePercent;
  }

  /// Ø der Check-in-Gewichte der letzten [weightWindowDays] Tage bis
  /// einschließlich [today], je Tag ein Wert; null ohne Werte.
  static double? averageWeight(
    List<RecalculationWeight> weights,
    LocalDay today,
  ) {
    final from = today.addDays(1 - weightWindowDays);
    final byDay = <String, double>{};
    for (final weight in weights) {
      final day = _tryParseDay(weight.localDate);
      if (day == null || day.isBefore(from) || day.isAfter(today)) continue;
      byDay.putIfAbsent(weight.localDate, () => weight.weightKg);
    }
    if (byDay.isEmpty) return null;
    return byDay.values.reduce((a, b) => a + b) / byDay.length;
  }

  /// Gewicht der Neuberechnung: der neueste Check-in bis heute, wie im
  /// Rechner; ohne Check-in das gespeicherte.
  static double currentWeight(
    List<RecalculationWeight> weights,
    LocalDay today,
    double savedKg,
  ) {
    String? newest;
    var weightKg = savedKg;
    for (final weight in weights) {
      final day = _tryParseDay(weight.localDate);
      if (day == null || day.isAfter(today)) continue;
      if (newest == null || weight.localDate.compareTo(newest) > 0) {
        newest = weight.localDate;
        weightKg = weight.weightKg;
      }
    }
    return weightKg;
  }

  /// Die gespeicherte Aktivität mit aktuellen Vorschlägen: Eine
  /// vorgeschlagene Alltagsstufe folgt dem aktuellen Vorschlag, eine
  /// vorgeschlagene Einheit dem aktuellen Vorschlag ihrer Art. Eigene Angaben
  /// bleiben, neue Arten kommen nicht hinzu. Ohne lesbaren Vorschlag bleibt
  /// alles.
  static RecalculationActivity activity(
    EnergyDerivationRecord saved,
    ActivitySuggestion? suggestion,
  ) {
    final stored = saved.formula.inputs.activity;
    final origins = saved.inputOrigins;
    final rate = saved.formula.inputs.target.rate;
    if (stored.mode == EnergyMode.quick) {
      return RecalculationActivity(
        mode: EnergyMode.quick,
        palLevel: stored.palLevel,
        rate: rate,
      );
    }
    final suggestedLevel = suggestion?.dailyActivityLevel;
    final followsSuggestion =
        origins.dailyActivityLevel == EnergyValueOrigin.suggested &&
        suggestedLevel != null;
    return RecalculationActivity(
      mode: EnergyMode.detailed,
      dailyActivityLevel: followsSuggestion
          ? suggestedLevel
          : stored.dailyActivityLevel,
      dailyActivityOrigin: origins.dailyActivityLevel,
      sessions: List.unmodifiable(_sessions(saved, suggestion)),
      rate: rate,
    );
  }

  /// Eingabe des Rechners für eine Neuberechnung: aktuelle persönliche Daten
  /// und [weightKg], ohne Körperfett (gilt im Rechner nur für eine Rechnung),
  /// Aktivität nach [activity], Richtung und Eiweiß wie gespeichert.
  static EnergyCalculatorInput input(
    EnergyDerivationRecord saved, {
    required RecalculationPerson person,
    required double weightKg,
    required RecalculationActivity activity,
    required LocalDay today,
  }) {
    final target = saved.formula.inputs.target;
    return EnergyCalculatorInput(
      person: EnergyPersonInput(
        sex: person.sex,
        birthDate: person.birthDate,
        onDate: today.toDateTime(),
        heightCm: person.heightCm,
        weightKg: weightKg,
      ),
      activity: EnergyActivityInput(
        mode: activity.mode,
        palLevel: activity.palLevel,
        dailyActivityLevel: activity.dailyActivityLevel,
        sessions: [for (final item in activity.sessions) item.session],
      ),
      target: EnergyTargetInput(
        goal: target.goal,
        rate: activity.rate,
        customRatePercent: target.customRatePercent,
        proteinGPerKg: target.proteinGPerKg,
      ),
    );
  }

  /// Eigene Einheiten bleiben. Eine übernommene Einheit folgt dem aktuellen
  /// Vorschlag ihrer Art und entfällt ohne ihn. Arten, die die Herleitung
  /// nicht als Vorschlag enthält, kommen nicht hinzu: Eine gelöschte Einheit
  /// bleibt gelöscht.
  static List<RecalculationSession> _sessions(
    EnergyDerivationRecord saved,
    ActivitySuggestion? suggestion,
  ) {
    final stored = saved.formula.inputs.activity.sessions;
    final origins = saved.inputOrigins.sessions;
    final all = [
      for (var index = 0; index < stored.length; index++)
        RecalculationSession(stored[index], origins[index]),
    ];
    if (suggestion == null) return all;
    final current = <String, EnergySession>{};
    for (final session in suggestion.sessions) {
      current.putIfAbsent(session.kind, () => session);
    }
    return [for (final item in all) ?_refreshed(item, current)];
  }

  static RecalculationSession? _refreshed(
    RecalculationSession item,
    Map<String, EnergySession> current,
  ) {
    if (item.origin == EnergyValueOrigin.manual) return item;
    final session = current[item.session.kind];
    return session == null
        ? null
        : RecalculationSession(session, EnergyValueOrigin.suggested);
  }

  static RecalculationHint? _weightHint(_Context context) {
    final state = context.state;
    final average = averageWeight(state.weights, state.today);
    final calculated = context.record.formula.inputs.person.weightKg;
    if (average == null || !weightChanged(calculated, average)) return null;
    return context.hint(
      RecalculationReason.weight,
      weightChangeKg: _hundredths(average - calculated) / 100,
    );
  }

  /// Gesamtumsatz und Alltagsstufe aus derselben Neuberechnung.
  static RecalculationHint? _activityHint(_Context context) {
    final state = context.state;
    final record = context.record;
    final activity = RecalculationHints.activity(record, state.suggestion);
    // Die Formelbasis, auch wenn die Zielphase gemischt wurde.
    final saved = record.formula.results.total.formulaTdeeKcal;
    final current = _expenditure(context, activity);
    if (current != null && expenditureChanged(saved, current)) {
      return context.hint(
        RecalculationReason.expenditure,
        expenditureChangeKcal: current - saved,
      );
    }
    final level = activity.dailyActivityLevel;
    if (level == record.formula.inputs.activity.dailyActivityLevel) {
      return null;
    }
    return context.hint(
      RecalculationReason.dailyActivity,
      dailyActivityLevel: level,
    );
  }

  /// Der neu berechnete Gesamtumsatz; null, wenn die Rechnung nicht geht.
  static int? _expenditure(_Context context, RecalculationActivity activity) {
    final state = context.state;
    final record = context.record;
    try {
      final derivation = EnergyCalculator.calculate(
        input(
          record,
          person: state.person,
          weightKg: currentWeight(
            state.weights,
            state.today,
            record.formula.inputs.person.weightKg,
          ),
          activity: activity,
          today: state.today,
        ),
      );
      return derivation.results.total.tdeeKcal;
    } on EnergyCalculationException {
      return null;
    }
  }

  /// Eine begrenzte Zielphase, deren Hauptziel noch nicht das berechnete ist:
  /// „Große Sprünge schrittweise, nächste Prüfung in 2 Wochen“.
  static RecalculationHint? _stepHint(_Context context) {
    final record = context.record;
    final limit = record.limit;
    if (limit == null) return null;
    final adopted = _hundredths(record.targets.trainingDay.kilocalories);
    final calculated = _hundredths(limit.original.trainingDay.kilocalories);
    return adopted == calculated
        ? null
        : context.hint(RecalculationReason.step);
  }

  /// Trend und Vorwoche verfehlen das Zieltempo; nur mit Daten vom Server.
  static RecalculationHint? _rateMissHint(_Context context) {
    final observed = context.state.observed;
    if (observed == null) return null;
    final miss = RateMissHints.evaluate(
      record: context.record,
      observed: observed,
    );
    return miss == null
        ? null
        : context.hint(RecalculationReason.rateMiss, rateMiss: miss);
  }

  static RecalculationHint? _ageHint(_Context context) =>
      context.ageDays >= routineDays
      ? context.hint(RecalculationReason.age)
      : null;

  static int _hundredths(double value) => (value * 100).round();

  static LocalDay? _tryParseDay(String value) {
    try {
      return LocalDay.parse(value);
    } on FormatException {
      return null;
    }
  }
}

/// Was alle Auslöser einer Prüfung teilen.
class _Context {
  const _Context({
    required this.state,
    required this.target,
    required this.record,
    required this.goalKey,
    required this.ageDays,
  });

  final RecalculationState state;
  final NutritionTargetVersion target;
  final EnergyDerivationRecord record;
  final String goalKey;
  final int ageDays;

  RecalculationHint hint(
    RecalculationReason reason, {
    double? weightChangeKg,
    int? expenditureChangeKcal,
    EnergyDailyActivityLevel? dailyActivityLevel,
    RateMissHint? rateMiss,
  }) => RecalculationHint(
    reason: reason,
    targetVersionId: target.targetVersionId,
    phaseVersionId: (state.phaseStart ?? target).targetVersionId,
    previousKcal: target.kilocalories,
    ageDays: ageDays,
    goalKey: goalKey,
    weightChangeKg: weightChangeKg,
    expenditureChangeKcal: expenditureChangeKcal,
    dailyActivityLevel: dailyActivityLevel,
    rateMiss: rateMiss,
  );
}
