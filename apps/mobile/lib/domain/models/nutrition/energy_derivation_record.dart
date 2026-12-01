/// Gespeicherte Herleitung einer berechneten Zielphase als reine Funktion:
/// Rechner-Ergebnis, Körperziel, Herkunft der Eingaben und optional vom Nutzer
/// geänderte Ziele. Der Server baut dasselbe (`EnergyDerivationRecords.cs`);
/// beide prüft `contracts/fixtures/energy-derivation-record.json`.
library;

import '../body/body_tracking.dart';
import '../german_number_format.dart';
import 'energy_calculator.dart';

/// Woher ein überschreibbarer Wert stammt; [checkIn] gilt nur bei Gewicht und
/// Körperfett.
/// [previousTarget]: aus der Herleitung des zuvor gültigen berechneten Ziels
/// übernommen, weil es keinen Vorschlag gab; nur bei Alltags- und PAL-Stufe.
enum EnergyValueOrigin { checkIn, suggested, manual, previousTarget }

/// Das Körperziel, wie es beim Berechnen war.
class EnergyBodyGoalSnapshot {
  const EnergyBodyGoalSnapshot({
    required this.id,
    required this.kind,
    required this.startWeightKg,
    required this.targetWeightKg,
    required this.startDate,
    required this.targetDate,
  });

  final String id;
  final BodyGoalKind kind;
  final double startWeightKg, targetWeightKg;

  /// Kalendertage als `yyyy-MM-dd`.
  final String startDate;
  final String? targetDate;

  Map<String, Object?> toJson() => {
    'id': id,
    'kind': kind.name,
    'startWeightKg': _number(startWeightKg),
    'targetWeightKg': _number(targetWeightKg),
    'startDate': startDate,
    'targetDate': targetDate,
  };
}

/// Herkunft der überschreibbaren Eingaben. [sessions] passt Eintrag für
/// Eintrag zu den Einheiten der Herleitung; der Rechner lässt Einheiten ohne
/// Häufigkeit weg, deren Herkunft gehört dann auch nicht dazu. Ein ungenutzter
/// Wert hat keine Herkunft.
class EnergyInputOrigins {
  const EnergyInputOrigins({
    required this.weightKg,
    this.bodyFatPercent,
    this.dailyActivityLevel,
    this.palLevel,
    this.sessions = const [],
  });

  final EnergyValueOrigin weightKg;
  final EnergyValueOrigin? bodyFatPercent, dailyActivityLevel, palLevel;
  final List<EnergyValueOrigin> sessions;

  Map<String, Object?> toJson() => {
    'weightKg': weightKg.name,
    'bodyFatPercent': bodyFatPercent?.name,
    'dailyActivityLevel': dailyActivityLevel?.name,
    'palLevel': palLevel?.name,
    'sessions': [for (final origin in sessions) origin.name],
  };
}

/// Vom Nutzer geänderte Werte eines Tages; null heißt nicht geändert.
class EnergyDayAdjustment {
  const EnergyDayAdjustment({
    this.kilocalories,
    this.proteinG,
    this.carbsG,
    this.fatG,
  });

  final double? kilocalories, proteinG, carbsG, fatG;
}

/// Änderungen an den berechneten Zielen. [trainingDay] ist das Hauptziel, im
/// Schnell-Modus das einzige; dort muss [restDay] null sein.
class EnergyTargetAdjustment {
  const EnergyTargetAdjustment({this.trainingDay, this.restDay});

  final EnergyDayAdjustment? trainingDay, restDay;
}

/// Begrenzt eine Neuberechnung: Weicht das neue Hauptziel um mehr als
/// [maxChangeKcal] vom bisherigen ab, gilt das bisherige Hauptziel ±
/// [maxChangeKcal]. Derselbe Korrekturbetrag gilt für das Ruhetag-Ziel, die
/// Makros folgen den kcal wie bei einer reinen kcal-Änderung.
class EnergyRecalculationLimit {
  const EnergyRecalculationLimit({required this.previousKcal});

  /// Größte Änderung des Hauptziels bei einer Neuberechnung.
  static const maxChangeKcal = 200;

  /// Hauptziel der bisherigen Zielphase: Trainingstag oder einziges Ziel.
  final double previousKcal;
}

/// Eine angewandte Begrenzung, wie die Herleitung sie speichert: berechnete
/// ([original]) und begrenzte Ziele ([limited]), bevor der Nutzer etwas
/// ändert.
class EnergyAppliedLimit {
  const EnergyAppliedLimit({
    required this.maxChangeKcal,
    required this.previousKcal,
    required this.correctionKcal,
    required this.original,
    required this.limited,
  });

  final double maxChangeKcal, previousKcal;

  /// Betrag, um den beide Tagesziele verschoben wurden.
  final double correctionKcal;
  final EnergyAdoptedTargets original, limited;

  Map<String, Object?> toJson() => {
    'maxChangeKcal': _number(maxChangeKcal),
    'previousKcal': _number(previousKcal),
    'correctionKcal': _number(correctionKcal),
    'original': original.toJson(),
    'final': limited.toJson(),
  };
}

/// kcal und Gramm eines Tages.
class EnergyDayValues {
  const EnergyDayValues({
    required this.kilocalories,
    required this.proteinG,
    required this.carbsG,
    required this.fatG,
  });

  final double kilocalories, proteinG, carbsG, fatG;

  Map<String, Object?> toJson() => {
    'kcal': _number(kilocalories),
    'proteinG': _number(proteinG),
    'carbsG': _number(carbsG),
    'fatG': _number(fatG),
  };

  @override
  bool operator ==(Object other) =>
      other is EnergyDayValues &&
      other.kilocalories == kilocalories &&
      other.proteinG == proteinG &&
      other.carbsG == carbsG &&
      other.fatG == fatG;

  @override
  int get hashCode => Object.hash(kilocalories, proteinG, carbsG, fatG);
}

/// Hauptziel und im Genau-Modus das Ruhetag-Ziel.
class EnergyAdoptedTargets {
  const EnergyAdoptedTargets({
    required this.trainingDay,
    required this.restDay,
  });

  final EnergyDayValues trainingDay;
  final EnergyDayValues? restDay;

  Map<String, Object?> toJson() => {
    'trainingDay': trainingDay.toJson(),
    'restDay': restDay?.toJson(),
  };

  @override
  bool operator ==(Object other) =>
      other is EnergyAdoptedTargets &&
      other.trainingDay == trainingDay &&
      other.restDay == restDay;

  @override
  int get hashCode => Object.hash(trainingDay, restDay);
}

/// Ein Schritt „Anpassen“ nach dem Gewichtsverlauf: Tag, Änderung beider
/// Tagesziele in kcal, beobachteter Trend und erwartetes Tempo in kg je Woche.
class EnergyObservedAdjustment {
  const EnergyObservedAdjustment({
    required this.date,
    required this.deltaKcal,
    required this.trendKgPerWeek,
    required this.expectedKgPerWeek,
  });

  /// Kalendertag als `yyyy-MM-dd`.
  final String date;
  final int deltaKcal;
  final double trendKgPerWeek, expectedKgPerWeek;

  Map<String, Object?> toJson() => {
    'date': date,
    'deltaKcal': deltaKcal,
    'trendKgPerWeek': _number(trendKgPerWeek),
    'expectedKgPerWeek': _number(expectedKgPerWeek),
  };
}

/// Ältere Schritte, nur mit Anzahl und Summe der Änderungen.
class EnergyEarlierObservedAdjustments {
  const EnergyEarlierObservedAdjustments({this.count = 0, this.deltaKcal = 0});

  final int count, deltaKcal;

  EnergyEarlierObservedAdjustments plus(EnergyObservedAdjustment step) =>
      EnergyEarlierObservedAdjustments(
        count: count + 1,
        deltaKcal: deltaKcal + step.deltaKcal,
      );

  Map<String, Object?> toJson() => {'count': count, 'deltaKcal': deltaKcal};
}

/// Was eine Zielphase übernimmt: die zu speichernde Herleitung ([toJson]),
/// dieselben übernommenen Ziele als Werte und die Begründung.
class EnergyDerivationRecord {
  const EnergyDerivationRecord._({
    required this.formula,
    required this.bodyGoal,
    required this.inputOrigins,
    required this.calculatedTargets,
    required this.baseTargets,
    EnergyAdoptedTargets? targets,
    this.limit,
    this.observedAdjustments = const [],
    this.earlierObservedAdjustments = const EnergyEarlierObservedAdjustments(),
  }) : targets = targets ?? baseTargets;

  /// Höchstzahl einzeln gespeicherter Anpassungen nach dem Verlauf.
  static const maxObservedAdjustments = 4;

  /// Das Ergebnis des Rechners; mit beobachtetem Gesamtumsatz gemischt, die
  /// reinen Werte stehen in [EnergyDerivation.formulaResults].
  final EnergyDerivation formula;
  final EnergyBodyGoalSnapshot bodyGoal;
  final EnergyInputOrigins inputOrigins;
  final EnergyAdoptedTargets calculatedTargets;

  /// Die Begrenzung einer Neuberechnung, falls sie gegriffen hat.
  final EnergyAppliedLimit? limit;

  /// Die beim Berechnen übernommenen Ziele, vor Anpassungen nach dem Verlauf.
  final EnergyAdoptedTargets baseTargets;

  /// Die geltenden Ziele: [baseTargets], verschoben um alle Anpassungen nach
  /// dem Verlauf.
  final EnergyAdoptedTargets targets;

  /// Die letzten [maxObservedAdjustments] Anpassungen nach dem Verlauf.
  final List<EnergyObservedAdjustment> observedAdjustments;

  /// Ältere Anpassungen, zusammengefasst.
  final EnergyEarlierObservedAdjustments earlierObservedAdjustments;

  /// Summe aller Anpassungen nach dem Verlauf in kcal.
  int get observedAdjustmentKcal =>
      earlierObservedAdjustments.deltaKcal +
      observedAdjustments.fold(0, (sum, step) => sum + step.deltaKcal);

  /// Was der Rechner vorschlägt, bevor der Nutzer etwas ändert: die
  /// begrenzten Ziele oder ohne Begrenzung die berechneten.
  EnergyAdoptedTargets get proposedTargets =>
      limit?.limited ?? calculatedTargets;

  static const _trainingDay = 'trainingDay';
  static const _restDay = 'restDay';
  static const _maxDailyKilocalories = 20000.0;
  static const _maxDailyMacroGrams = 2000.0;

  /// Das Rechner-Ziel zur Richtung eines Körperziels.
  static EnergyGoal goalFor(BodyGoalKind kind) => switch (kind) {
    BodyGoalKind.bulk => EnergyGoal.gain,
    BodyGoalKind.cut => EnergyGoal.lose,
    BodyGoalKind.maintain => EnergyGoal.maintain,
  };

  /// Mit [limit] gilt erst die Begrenzung einer Neuberechnung, Werte aus
  /// [adjustment] gehen ihr vor. Wirft [EnergyCalculationException]:
  /// `invalidInput` bei einem Körperziel anderer Richtung, falscher Herkunft,
  /// einem ungültigen bisherigen Ziel oder Werten außerhalb der Grenzen einer
  /// Zielphase, `macrosExceedEnergy`, wenn Protein und Fett keine
  /// Kohlenhydrate übrig lassen.
  static EnergyDerivationRecord create({
    required EnergyDerivation derivation,
    required EnergyBodyGoalSnapshot bodyGoal,
    required EnergyInputOrigins origins,
    EnergyTargetAdjustment? adjustment,
    EnergyRecalculationLimit? limit,
  }) {
    if (derivation.inputs.target.goal != goalFor(bodyGoal.kind)) {
      _requireValid(['bodyGoal']);
    }
    final checkedOrigins = _origins(derivation.inputs, origins);
    final calculated = _calculated(derivation.results.targets);
    final weightKg = derivation.inputs.person.weightKg;
    final limited = _limit(weightKg, calculated, limit);
    final combined = _combine(limited?.adjustment, adjustment);
    return EnergyDerivationRecord._(
      formula: derivation,
      bodyGoal: bodyGoal,
      inputOrigins: checkedOrigins,
      calculatedTargets: calculated,
      limit: limited?.applied,
      baseTargets: _adopt(
        calculated,
        combined,
        _followingFat(weightKg, calculated, combined),
      ),
    );
  }

  /// Dieselbe Herleitung mit einem weiteren Schritt nach dem Verlauf: Beide
  /// Tagesziele ändern sich gegenüber [baseTargets] um die Summe aller
  /// Schritte, Fett und Kohlenhydrate folgen den kcal wie im Rechner, das
  /// Eiweiß bleibt das berechnete. Formelbasis, Ergebnisse und Zieltempo
  /// bleiben. Ältere Schritte als die letzten [maxObservedAdjustments]
  /// zählen nur noch in [earlierObservedAdjustments]. Wirft
  /// [EnergyCalculationException] wie [create], wenn die Ziele die Regeln
  /// einer Zielphase verletzen.
  EnergyDerivationRecord withObservedAdjustment(EnergyObservedAdjustment step) {
    final steps = [...observedAdjustments, step];
    var earlier = earlierObservedAdjustments;
    while (steps.length > maxObservedAdjustments) {
      earlier = earlier.plus(steps.removeAt(0));
    }
    final next = EnergyDerivationRecord._(
      formula: formula,
      bodyGoal: bodyGoal,
      inputOrigins: inputOrigins,
      calculatedTargets: calculatedTargets,
      limit: limit,
      baseTargets: baseTargets,
      observedAdjustments: List.unmodifiable(steps),
      earlierObservedAdjustments: earlier,
    );
    return next._withTargets(next._observedTargets());
  }

  EnergyDerivationRecord _withTargets(EnergyAdoptedTargets adopted) =>
      EnergyDerivationRecord._(
        formula: formula,
        bodyGoal: bodyGoal,
        inputOrigins: inputOrigins,
        calculatedTargets: calculatedTargets,
        limit: limit,
        baseTargets: baseTargets,
        targets: adopted,
        observedAdjustments: observedAdjustments,
        earlierObservedAdjustments: earlierObservedAdjustments,
      );

  /// [baseTargets] um [observedAdjustmentKcal] verschoben, Makros wie im
  /// Rechner.
  EnergyAdoptedTargets _observedTargets() {
    final delta = observedAdjustmentKcal.toDouble();
    if (observedAdjustments.isEmpty && earlierObservedAdjustments.count == 0) {
      return baseTargets;
    }
    final rest = baseTargets.restDay;
    final adjustment = EnergyTargetAdjustment(
      trainingDay: EnergyDayAdjustment(
        kilocalories: baseTargets.trainingDay.kilocalories + delta,
      ),
      restDay: rest == null
          ? null
          : EnergyDayAdjustment(kilocalories: rest.kilocalories + delta),
    );
    return _adopt(
      calculatedTargets,
      adjustment,
      _followingFat(
        formula.inputs.person.weightKg,
        calculatedTargets,
        adjustment,
      ),
    );
  }

  /// Die Begrenzung als reine kcal-Änderung beider Tage; null, wenn das neue
  /// Hauptziel höchstens [EnergyRecalculationLimit.maxChangeKcal] vom
  /// bisherigen abweicht. Verglichen wird in ganzen Hundertsteln.
  static ({EnergyAppliedLimit applied, EnergyTargetAdjustment adjustment})?
  _limit(
    double weightKg,
    EnergyAdoptedTargets calculated,
    EnergyRecalculationLimit? limit,
  ) {
    if (limit == null) return null;
    final previous = limit.previousKcal;
    if (!_isWithin(previous, _maxDailyKilocalories)) {
      _requireValid(['recalculationLimit.previousKcal']);
    }
    const maxChange = EnergyRecalculationLimit.maxChangeKcal;
    final previousHundredths = _hundredths(previous);
    final calculatedHundredths = _hundredths(
      calculated.trainingDay.kilocalories,
    );
    final delta = calculatedHundredths - previousHundredths;
    if (delta.abs() <= maxChange * 100) return null;
    final capped = delta > 0
        ? previousHundredths + maxChange * 100
        : previousHundredths - maxChange * 100;
    final correction = (capped - calculatedHundredths) / 100;
    EnergyDayAdjustment shifted(EnergyDayValues day) =>
        EnergyDayAdjustment(kilocalories: day.kilocalories + correction);
    final adjustment = EnergyTargetAdjustment(
      trainingDay: shifted(calculated.trainingDay),
      restDay: switch (calculated.restDay) {
        final rest? => shifted(rest),
        null => null,
      },
    );
    return (
      applied: EnergyAppliedLimit(
        maxChangeKcal: maxChange.toDouble(),
        previousKcal: previous,
        correctionKcal: correction,
        original: calculated,
        limited: _adopt(
          calculated,
          adjustment,
          _followingFat(weightKg, calculated, adjustment),
        ),
      ),
      adjustment: adjustment,
    );
  }

  /// Werte des Nutzers gehen den begrenzten kcal vor.
  static EnergyTargetAdjustment? _combine(
    EnergyTargetAdjustment? limited,
    EnergyTargetAdjustment? user,
  ) {
    if (limited == null) return user;
    return EnergyTargetAdjustment(
      trainingDay: _combineDay(limited.trainingDay, user?.trainingDay),
      restDay: _combineDay(limited.restDay, user?.restDay),
    );
  }

  static EnergyDayAdjustment? _combineDay(
    EnergyDayAdjustment? limited,
    EnergyDayAdjustment? user,
  ) {
    if (limited == null || user == null) return user ?? limited;
    return EnergyDayAdjustment(
      kilocalories: user.kilocalories ?? limited.kilocalories,
      proteinG: user.proteinG,
      carbsG: user.carbsG,
      fatG: user.fatG,
    );
  }

  static int _hundredths(double value) => (value * 100).round();

  /// Liest eine gespeicherte Herleitung, wie [toJson] oder der Server sie
  /// schreibt. Rechnet nichts neu: Alle Werte kommen aus dem JSON;
  /// `adjustedByUser` und `userAdjustment` folgen aus den übernommenen und den
  /// vorgeschlagenen Zielen ([proposedTargets]). Wirft [FormatException],
  /// wenn ein Feld fehlt oder nicht passt.
  ///
  /// Eine gemischte Herleitung (`observed`) rechnet die gemischten Ergebnisse
  /// aus `inputs` und `observed` neu, wie beim Berechnen; die reinen kommen
  /// aus `formulaResults`.
  factory EnergyDerivationRecord.fromJson(Map<String, Object?> json) {
    final root = _JsonReader(json);
    final inputs = _inputsFrom(root.map('inputs'));
    final formulaResults = _resultsFrom(root.map('formulaResults'));
    final observed = switch (root.optionalMap('observed')) {
      final value? => _observedFrom(value),
      null => null,
    };
    final formula = EnergyDerivation(
      algorithmVersion: root.string('algorithmVersion'),
      inputs: inputs,
      results: observed == null
          ? formulaResults
          : _blendedResults(inputs, observed),
      formulaResults: observed == null ? null : formulaResults,
      observed: observed == null
          ? null
          : EnergyCalculator.derive(inputs, observed: observed).observed,
      warnings: root.strings('warnings'),
      sources: root.strings('sources'),
    );
    final origins = _originsFrom(root.map('inputOrigins'));
    if (origins.sessions.length != formula.inputs.activity.sessions.length) {
      throw const FormatException('Die Herkunft passt nicht zu den Einheiten.');
    }
    final limit = switch (root.optionalMap('recalculationLimit')) {
      final value? => _limitFrom(value),
      null => null,
    };
    final calculated = _calculated(formula.results.targets);
    final steps = [
      for (final step in root.optionalMaps('observedAdjustments'))
        _observedAdjustmentFrom(step),
    ];
    final earlier = switch (root.optionalMap('earlierObservedAdjustments')) {
      final value? => EnergyEarlierObservedAdjustments(
        count: value.integer('count'),
        deltaKcal: value.integer('deltaKcal'),
      ),
      null => const EnergyEarlierObservedAdjustments(),
    };
    if (steps.length > maxObservedAdjustments) {
      throw const FormatException('Zu viele Anpassungen nach dem Verlauf.');
    }
    final adopted = _adoptedFrom(root.map('results'));
    final corrected = steps.isNotEmpty || earlier.count > 0;
    // Mit Anpassungen nach dem Verlauf stehen die Ziele vor ihnen in
    // userAdjustment oder sind der Vorschlag.
    final base = !corrected
        ? adopted
        : switch (root.optionalMap('userAdjustment')) {
            final change? => _targetsFrom(change.map('final')),
            null => limit?.limited ?? calculated,
          };
    return EnergyDerivationRecord._(
      formula: formula,
      bodyGoal: _bodyGoalFrom(root.map('bodyGoal')),
      inputOrigins: origins,
      calculatedTargets: calculated,
      limit: limit,
      baseTargets: base,
      targets: adopted,
      observedAdjustments: List.unmodifiable(steps),
      earlierObservedAdjustments: earlier,
    );
  }

  static EnergyObservedInput _observedFrom(_JsonReader json) =>
      EnergyObservedInput(
        algorithmVersion: json.string('algorithmVersion'),
        windowFrom: json.string('windowFrom'),
        windowThrough: json.string('windowThrough'),
        completeDays: json.integer('completeDays'),
        weighIns: json.integer('weighIns'),
        observedTdeeKcal: json.number('observedTdeeKcal'),
        observedWeight: json.number('observedWeight'),
      );

  /// Die gemischten Ergebnisse, neu aus den gespeicherten Eingaben.
  static EnergyDerivationResults _blendedResults(
    EnergyDerivationInputs inputs,
    EnergyObservedInput observed,
  ) {
    try {
      return EnergyCalculator.derive(inputs, observed: observed).results;
    } on EnergyCalculationException {
      throw const FormatException('Die Mischung ergibt kein Ergebnis.');
    }
  }

  static EnergyObservedAdjustment _observedAdjustmentFrom(_JsonReader json) =>
      EnergyObservedAdjustment(
        date: json.string('date'),
        deltaKcal: json.integer('deltaKcal'),
        trendKgPerWeek: json.number('trendKgPerWeek'),
        expectedKgPerWeek: json.number('expectedKgPerWeek'),
      );

  /// Wie [EnergyDerivationRecord.fromJson], aber null statt eines Fehlers,
  /// etwa für die Herleitung einer manuellen Zielphase oder ein fremdes
  /// Format.
  static EnergyDerivationRecord? tryParse(Map<String, Object?>? json) {
    if (json == null) return null;
    try {
      return EnergyDerivationRecord.fromJson(json);
    } on FormatException {
      return null;
    }
  }

  /// Hat der Nutzer über den Vorschlag hinaus etwas geändert? Die Begrenzung
  /// und Anpassungen nach dem Verlauf zählen nicht.
  bool get adjustedByUser => baseTargets != proposedTargets;

  /// Zieltempo der berechneten Anpassung je Woche; mit Vorzeichen, 0 beim
  /// Halten.
  double get rateTargetKgPerWeek {
    final adjustment = formula.results.total.adjustmentKcal;
    return switch (formula.inputs.target.goal) {
      EnergyGoal.gain => adjustment * 7 / 5500,
      EnergyGoal.lose => adjustment * 7 / 7700,
      EnergyGoal.maintain => 0,
    };
  }

  /// Begründung der Zielphase; nennt Begrenzung und Anpassung knapp.
  String get reason {
    final text = EnergyCalculator.reasonText(formula);
    final limited = switch (limit) {
      final applied? => _limitText(applied),
      null => '',
    };
    final adjusted = adjustedByUser ? _adjustmentText() : '';
    final observed =
        observedAdjustments.isEmpty && earlierObservedAdjustments.count == 0
        ? ''
        : ' · angepasst nach Verlauf '
              '${signedKcal(observedAdjustmentKcal)}';
    return '$text$limited$adjusted$observed';
  }

  /// „+160“ oder „−200“, deutsch formatiert.
  static String signedKcal(int value) {
    final sign = value < 0 ? '−' : '+';
    return '$sign${formatGermanNumber(value.abs())}';
  }

  // Die Reihenfolge der Felder ist dieselbe wie auf dem Server.
  Map<String, Object?> toJson() => {
    'algorithmVersion': formula.algorithmVersion,
    'inputs': formula.inputs.toJson(),
    'formulaResults': formula.formulaResults.toJson(),
    'results': _adoptedResults(),
    'warnings': formula.warnings,
    'sources': formula.sources,
    'rateTargetKgPerWeek': _number(rateTargetKgPerWeek),
    if (formula.observed case final blend?) 'observed': blend.toJson(),
    'inputOrigins': inputOrigins.toJson(),
    'bodyGoal': bodyGoal.toJson(),
    if (limit case final applied?) 'recalculationLimit': applied.toJson(),
    'adjustedByUser': adjustedByUser,
    if (adjustedByUser)
      'userAdjustment': {
        'original': proposedTargets.toJson(),
        'final': baseTargets.toJson(),
      },
    if (observedAdjustments.isNotEmpty)
      'observedAdjustments': [
        for (final step in observedAdjustments) step.toJson(),
      ],
    if (earlierObservedAdjustments.count > 0)
      'earlierObservedAdjustments': earlierObservedAdjustments.toJson(),
  };

  /// Die Felder der Rechner-Ergebnisse mit den übernommenen Werten; ersetzte
  /// Felder behalten ihren Platz. `proteinG` und `fatG` gelten für das
  /// Hauptziel, die Werte des Ruhetags stehen am Ende.
  Map<String, Object?> _adoptedResults() {
    final training = targets.trainingDay;
    final rest = targets.restDay;
    Object? optional(double? value) => value == null ? null : _number(value);
    return {
      ...formula.results.toJson(),
      'restDayKcal': optional(rest?.kilocalories),
      'trainingDayKcal': _number(training.kilocalories),
      'proteinG': _number(training.proteinG),
      'fatG': _number(training.fatG),
      'restDayCarbsG': optional(rest?.carbsG),
      'trainingDayCarbsG': _number(training.carbsG),
      'restDayProteinG': optional(rest?.proteinG),
      'restDayFatG': optional(rest?.fatG),
    };
  }

  /// „· begrenzt auf ±200 kcal, berechnet: Trainingstag 3.138, Ruhetag
  /// 2.730 kcal“.
  static String _limitText(EnergyAppliedLimit limit) {
    final max = formatGermanNumber(limit.maxChangeKcal);
    return ' · begrenzt auf ±$max kcal, berechnet: '
        '${_kilocaloriesText(limit.original)}';
  }

  /// Änderungen gegenüber dem Vorschlag: begrenzt oder berechnet.
  String _adjustmentText() {
    final original = proposedTargets;
    final rest = original.restDay;
    final targets = baseTargets;
    // Die übernommenen kcal sind schon geprüft, es zählt keine Änderung mehr.
    final followingFatG = _followingFat(
      formula.inputs.person.weightKg,
      targets,
      null,
    );
    bool changed(EnergyDayValues before, EnergyDayValues after) =>
        _macrosChanged(before, after, followingFatG);
    final parts = [
      if (original.trainingDay.kilocalories !=
              targets.trainingDay.kilocalories ||
          rest?.kilocalories != targets.restDay?.kilocalories)
        _kilocaloriesText(targets),
      if (changed(original.trainingDay, targets.trainingDay) ||
          (rest != null && changed(rest, targets.restDay!)))
        'Makros',
    ];
    return ' · angepasst: ${parts.join(', ')}';
  }

  static String _kilocaloriesText(EnergyAdoptedTargets targets) {
    String german(double value) => formatGermanNumber(value, maxDecimals: 3);
    final training = german(targets.trainingDay.kilocalories);
    final rest = targets.restDay;
    return rest == null
        ? 'Ziel $training kcal'
        : 'Trainingstag $training, Ruhetag ${german(rest.kilocalories)} kcal';
  }

  /// Fett und Kohlenhydrate, die nur neuen kcal folgen, gelten nicht als
  /// geändert.
  static bool _macrosChanged(
    EnergyDayValues original,
    EnergyDayValues adopted,
    double followingFatG,
  ) =>
      original.proteinG != adopted.proteinG ||
      _changedOnItsOwn(original.fatG, adopted.fatG, followingFatG) ||
      _changedOnItsOwn(
        original.carbsG,
        adopted.carbsG,
        _remainingCarbs(adopted.kilocalories, adopted.proteinG, adopted.fatG),
      );

  static bool _changedOnItsOwn(
    double original,
    double adopted,
    double following,
  ) => adopted != original && adopted != following;

  static double _remainingCarbs(
    double kilocalories,
    double proteinG,
    double fatG,
  ) => ((kilocalories - (4 * proteinG) - (9 * fatG)) / 4.0).floorToDouble();

  static EnergyDerivationInputs _inputsFrom(_JsonReader json) =>
      EnergyDerivationInputs(
        person: EnergyPerson(
          sex: json.byName(EnergySex.values, 'sex'),
          ageYears: json.integer('ageYears'),
          heightCm: json.number('heightCm'),
          weightKg: json.number('weightKg'),
          bodyFatPercent: json.optionalNumber('bodyFatPercent'),
        ),
        activity: EnergyActivity(
          mode: json.byName(EnergyMode.values, 'mode'),
          dailyActivityLevel: json.optionalByName(
            EnergyDailyActivityLevel.values,
            'dailyActivityLevel',
          ),
          palLevel: json.optionalByName(EnergyPalLevel.values, 'palLevel'),
          sessions: List.unmodifiable([
            for (final session in json.maps('sessions'))
              EnergySession(
                kind: session.string('kind'),
                perWeek: session.number('perWeek'),
                minutes: session.integer('minutes'),
                intensity: session.byName(EnergyIntensity.values, 'intensity'),
              ),
          ]),
        ),
        target: EnergyTarget(
          goal: json.byName(EnergyGoal.values, 'goal'),
          rate: json.optionalByName(EnergyRate.values, 'rate'),
          customRatePercent: json.optionalInteger('customRatePercent'),
          proteinGPerKg: json.number('proteinGPerKg'),
        ),
      );

  static EnergyDerivationResults _resultsFrom(_JsonReader json) {
    final restKcal = json.optionalInteger('restDayKcal');
    final restCarbs = json.optionalInteger('restDayCarbsG');
    if ((restKcal == null) != (restCarbs == null)) {
      throw const FormatException('Das Ruhetag-Ziel ist unvollständig.');
    }
    final comparisons = json.map('comparisons');
    return EnergyDerivationResults(
      expenditure: EnergyExpenditure(
        bmrKcal: json.integer('bmrKcal'),
        comparisons: EnergyComparisons(
          harrisBenedictKcal: comparisons.integer('harrisBenedictKcal'),
          katchMcArdleKcal: comparisons.optionalInteger('katchMcArdleKcal'),
        ),
        factor: json.number('factor'),
        restTdeeKcal: json.optionalInteger('restTdeeKcal'),
        sportKcalPerDay: json.optionalInteger('sportKcalPerDay'),
        sessionNetKcal: json.optionalInteger('sessionNetKcal'),
      ),
      total: EnergyTotal(
        tdeeKcal: json.integer('tdeeKcal'),
        formulaTdeeKcal: json.integer('formulaTdeeKcal'),
        tdeeSource: json.string('tdeeSource'),
        ratePercent: json.integer('ratePercent'),
        adjustmentKcal: json.integer('adjustmentKcal'),
      ),
      targets: EnergyDayTargets(
        restDayKcal: restKcal,
        trainingDayKcal: json.integer('trainingDayKcal'),
        proteinG: json.integer('proteinG'),
        fatG: json.integer('fatG'),
        restDayCarbsG: restCarbs,
        trainingDayCarbsG: json.integer('trainingDayCarbsG'),
      ),
    );
  }

  /// Die übernommenen Ziele aus `results`; Protein und Fett ohne Präfix
  /// gehören zum Hauptziel.
  static EnergyAdoptedTargets _adoptedFrom(_JsonReader json) {
    final restKcal = json.optionalNumber('restDayKcal');
    return EnergyAdoptedTargets(
      trainingDay: EnergyDayValues(
        kilocalories: json.number('trainingDayKcal'),
        proteinG: json.number('proteinG'),
        carbsG: json.number('trainingDayCarbsG'),
        fatG: json.number('fatG'),
      ),
      restDay: restKcal == null
          ? null
          : EnergyDayValues(
              kilocalories: restKcal,
              proteinG: json.number('restDayProteinG'),
              carbsG: json.number('restDayCarbsG'),
              fatG: json.number('restDayFatG'),
            ),
    );
  }

  static EnergyAppliedLimit _limitFrom(_JsonReader json) => EnergyAppliedLimit(
    maxChangeKcal: json.number('maxChangeKcal'),
    previousKcal: json.number('previousKcal'),
    correctionKcal: json.number('correctionKcal'),
    original: _targetsFrom(json.map('original')),
    limited: _targetsFrom(json.map('final')),
  );

  /// Ziele in der Form von `userAdjustment` und `recalculationLimit`.
  static EnergyAdoptedTargets _targetsFrom(_JsonReader json) {
    EnergyDayValues day(_JsonReader values) => EnergyDayValues(
      kilocalories: values.number('kcal'),
      proteinG: values.number('proteinG'),
      carbsG: values.number('carbsG'),
      fatG: values.number('fatG'),
    );
    return EnergyAdoptedTargets(
      trainingDay: day(json.map('trainingDay')),
      restDay: switch (json.optionalMap('restDay')) {
        final rest? => day(rest),
        null => null,
      },
    );
  }

  static EnergyInputOrigins _originsFrom(_JsonReader json) =>
      EnergyInputOrigins(
        weightKg: json.byName(EnergyValueOrigin.values, 'weightKg'),
        bodyFatPercent: json.optionalByName(
          EnergyValueOrigin.values,
          'bodyFatPercent',
        ),
        dailyActivityLevel: json.optionalByName(
          EnergyValueOrigin.values,
          'dailyActivityLevel',
        ),
        palLevel: json.optionalByName(EnergyValueOrigin.values, 'palLevel'),
        sessions: List.unmodifiable([
          for (final name in json.strings('sessions'))
            _JsonReader.named(EnergyValueOrigin.values, name, 'sessions'),
        ]),
      );

  static EnergyBodyGoalSnapshot _bodyGoalFrom(_JsonReader json) =>
      EnergyBodyGoalSnapshot(
        id: json.string('id'),
        kind: json.byName(BodyGoalKind.values, 'kind'),
        startWeightKg: json.number('startWeightKg'),
        targetWeightKg: json.number('targetWeightKg'),
        startDate: json.string('startDate'),
        targetDate: json.optionalString('targetDate'),
      );

  /// Jeder genutzte Wert braucht eine Herkunft, jede Einheit eine eigene; die
  /// Herkunft ungenutzter Werte entfällt. Nur das Gewicht kommt aus einem
  /// Check-in.
  static EnergyInputOrigins _origins(
    EnergyDerivationInputs inputs,
    EnergyInputOrigins given,
  ) {
    final usesBodyFat = inputs.person.bodyFatPercent != null;
    final usesDaily = inputs.activity.dailyActivityLevel != null;
    final usesPal = inputs.activity.palLevel != null;
    _requireValid([
      if (!_weightOrigins.contains(given.weightKg)) 'inputOrigins.weightKg',
      if (!_fits(usesBodyFat, given.bodyFatPercent, _bodyFatOrigins))
        'inputOrigins.bodyFatPercent',
      if (!_fits(usesDaily, given.dailyActivityLevel, _levelOrigins))
        'inputOrigins.dailyActivityLevel',
      if (!_fits(usesPal, given.palLevel, _levelOrigins))
        'inputOrigins.palLevel',
      if (given.sessions.length != inputs.activity.sessions.length ||
          !given.sessions.every(_isSuggestedOrManual))
        'inputOrigins.sessions',
    ]);
    return EnergyInputOrigins(
      weightKg: given.weightKg,
      bodyFatPercent: usesBodyFat ? given.bodyFatPercent : null,
      dailyActivityLevel: usesDaily ? given.dailyActivityLevel : null,
      palLevel: usesPal ? given.palLevel : null,
      sessions: List.unmodifiable(given.sessions),
    );
  }

  /// Erlaubte Herkunft je Wert; ein ungenutzter Wert braucht keine.
  static const _weightOrigins = {
    EnergyValueOrigin.checkIn,
    EnergyValueOrigin.manual,
  };
  static const _bodyFatOrigins = {
    EnergyValueOrigin.checkIn,
    EnergyValueOrigin.suggested,
    EnergyValueOrigin.manual,
  };
  static const _levelOrigins = {
    EnergyValueOrigin.suggested,
    EnergyValueOrigin.manual,
    EnergyValueOrigin.previousTarget,
  };

  static bool _fits(
    bool used,
    EnergyValueOrigin? origin,
    Set<EnergyValueOrigin> allowed,
  ) => !used || allowed.contains(origin);

  static bool _isSuggestedOrManual(EnergyValueOrigin origin) =>
      origin == EnergyValueOrigin.suggested ||
      origin == EnergyValueOrigin.manual;

  static EnergyAdoptedTargets _calculated(EnergyDayTargets results) {
    EnergyDayValues day(int kilocalories, int carbsG) => EnergyDayValues(
      kilocalories: kilocalories.toDouble(),
      proteinG: results.proteinG.toDouble(),
      carbsG: carbsG.toDouble(),
      fatG: results.fatG.toDouble(),
    );
    final restKcal = results.restDayKcal;
    return EnergyAdoptedTargets(
      trainingDay: day(results.trainingDayKcal, results.trainingDayCarbsG),
      restDay: restKcal == null ? null : day(restKcal, results.restDayCarbsG!),
    );
  }

  /// Das Fett, das den übernommenen kcal folgt, an beiden Tagen gleich: wie im
  /// Rechner aus dem Ruhetag-Ziel, im Schnell-Modus aus dem einzigen Ziel.
  /// Unveränderte kcal ergeben das berechnete Fett. Liegt das Ziel außerhalb
  /// der Grenzen, bleibt das berechnete Fett, so werden nur die kcal als
  /// ungültig genannt.
  static double _followingFat(
    double weightKg,
    EnergyAdoptedTargets original,
    EnergyTargetAdjustment? adjustment,
  ) {
    final rest = original.restDay;
    final lower = rest ?? original.trainingDay;
    final kilocalories = _Day.adoptedKilocalories(
      lower,
      rest == null ? adjustment?.trainingDay : adjustment?.restDay,
    );
    return _isWithin(kilocalories, _maxDailyKilocalories)
        ? EnergyCalculator.fatFor(weightKg, kilocalories).toDouble()
        : lower.fatG;
  }

  /// Geänderte Werte bleiben erhalten. Nicht geändertes Protein bleibt wie
  /// berechnet, nicht geändertes Fett folgt den übernommenen kcal, nicht
  /// geänderte Kohlenhydrate tragen den Rest der kcal wie im Rechner.
  static EnergyAdoptedTargets _adopt(
    EnergyAdoptedTargets original,
    EnergyTargetAdjustment? adjustment,
    double followingFatG,
  ) {
    final rest = original.restDay;
    if (adjustment?.restDay != null && rest == null) {
      _requireValid([_restDay]);
    }
    final days = [
      _Day.from(
        _trainingDay,
        original.trainingDay,
        adjustment?.trainingDay,
        followingFatG,
      ),
      if (rest != null)
        _Day.from(_restDay, rest, adjustment?.restDay, followingFatG),
    ];
    _checkLimits(days);
    return EnergyAdoptedTargets(
      trainingDay: days.first.values,
      restDay: days.length > 1 ? days.last.values : null,
    );
  }

  /// Die Regeln einer Zielphase: jeder Wert über 0 und im Tageslimit.
  static void _checkLimits(List<_Day> days) {
    _requireValid([for (final day in days) ..._givenOutOfRange(day)]);
    if (days.any((day) => day.values.carbsG <= 0)) {
      throw const EnergyCalculationException(
        EnergyCalculationErrors.macrosExceedEnergy,
      );
    }
    _requireValid([
      for (final day in days)
        if (!_isWithin(day.values.carbsG, _maxDailyMacroGrams))
          '${day.name}.carbsG',
    ]);
  }

  static List<String> _givenOutOfRange(_Day day) {
    final values = day.values;
    return [
      if (!_isWithin(values.kilocalories, _maxDailyKilocalories))
        '${day.name}.kcal',
      if (!_isWithin(values.proteinG, _maxDailyMacroGrams))
        '${day.name}.proteinG',
      if (day.carbsGiven && !_isWithin(values.carbsG, _maxDailyMacroGrams))
        '${day.name}.carbsG',
      if (!_isWithin(values.fatG, _maxDailyMacroGrams)) '${day.name}.fatG',
    ];
  }

  // Für NaN falsch, so zählen nur endliche Zahlen.
  static bool _isWithin(double value, double max) => value > 0 && value <= max;

  static void _requireValid(List<String> invalidFields) {
    if (invalidFields.isNotEmpty) {
      throw EnergyCalculationException(
        EnergyCalculationErrors.invalidInput,
        invalidFields,
      );
    }
  }
}

/// Ein Tag mit den Werten des Nutzers.
class _Day {
  const _Day(this.name, this.values, this.carbsGiven);

  factory _Day.from(
    String name,
    EnergyDayValues original,
    EnergyDayAdjustment? change,
    double followingFatG,
  ) {
    final kilocalories = adoptedKilocalories(original, change);
    final protein = _entered(change?.proteinG) ?? original.proteinG;
    final fat = _entered(change?.fatG) ?? followingFatG;
    final carbs = _entered(change?.carbsG);
    return _Day(
      name,
      EnergyDayValues(
        kilocalories: kilocalories,
        proteinG: protein,
        carbsG:
            carbs ??
            EnergyDerivationRecord._remainingCarbs(kilocalories, protein, fat),
        fatG: fat,
      ),
      carbs != null,
    );
  }

  final String name;
  final EnergyDayValues values;
  final bool carbsGiven;

  static double adoptedKilocalories(
    EnergyDayValues original,
    EnergyDayAdjustment? change,
  ) => _entered(change?.kilocalories) ?? original.kilocalories;

  /// Zwei Nachkommastellen, wie eine Zielphase sie speichert. Nicht endliche
  /// Werte bleiben und fallen durch die Grenzen.
  static double? _entered(double? value) {
    if (value == null || !value.isFinite) return value;
    return (value * 100).roundToDouble() / 100;
  }
}

/// Liest die Felder eines JSON-Objekts der Herleitung. Zahlen dürfen als
/// ganze oder gebrochene Zahl kommen, müssen aber endlich sein; Werte für ganze
/// Zahlen dürfen keine Nachkommastellen haben.
class _JsonReader {
  const _JsonReader(this.json);

  final Map<String, Object?> json;

  T _typed<T>(String key) {
    final value = json[key];
    if (value is T) return value;
    throw FormatException('Das Feld $key fehlt oder passt nicht.');
  }

  String string(String key) => _typed<String>(key);

  String? optionalString(String key) => _typed<String?>(key);

  double number(String key) => _finite(key, _typed<num>(key));

  double? optionalNumber(String key) {
    final value = _typed<num?>(key);
    return value == null ? null : _finite(key, value);
  }

  int integer(String key) => _whole(key, _typed<num>(key));

  int? optionalInteger(String key) {
    final value = _typed<num?>(key);
    return value == null ? null : _whole(key, value);
  }

  _JsonReader map(String key) => _JsonReader(_typed<Map<String, Object?>>(key));

  _JsonReader? optionalMap(String key) {
    final value = _typed<Map<String, Object?>?>(key);
    return value == null ? null : _JsonReader(value);
  }

  /// Wie [maps], ein fehlendes Feld ergibt eine leere Liste.
  List<_JsonReader> optionalMaps(String key) =>
      json[key] == null ? const [] : maps(key);

  List<_JsonReader> maps(String key) => [
    for (final item in _typed<List<Object?>>(key))
      if (item is Map<String, Object?>)
        _JsonReader(item)
      else
        throw FormatException('Ein Eintrag in $key passt nicht.'),
  ];

  List<String> strings(String key) => List.unmodifiable([
    for (final item in _typed<List<Object?>>(key))
      if (item is String)
        item
      else
        throw FormatException('Ein Eintrag in $key passt nicht.'),
  ]);

  T byName<T extends Enum>(List<T> values, String key) =>
      named(values, string(key), key);

  T? optionalByName<T extends Enum>(List<T> values, String key) {
    final name = optionalString(key);
    return name == null ? null : named(values, name, key);
  }

  static T named<T extends Enum>(List<T> values, String name, String key) =>
      values.asNameMap()[name] ??
      (throw FormatException('Unbekannter Wert in $key.'));

  static double _finite(String key, num value) {
    final number = value.toDouble();
    if (number.isFinite) return number;
    throw FormatException('Das Feld $key ist keine endliche Zahl.');
  }

  static int _whole(String key, num value) {
    final number = _finite(key, value);
    if (number == number.truncateToDouble()) return number.toInt();
    throw FormatException('Das Feld $key ist keine ganze Zahl.');
  }
}

/// Ganze Zahlen ohne „.0“, wie der Server sie schreibt.
num _number(double value) =>
    value == value.truncateToDouble() ? value.toInt() : value;
