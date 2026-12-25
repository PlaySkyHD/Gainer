import '../training/unit_energy.dart';
import 'cardio_pause.dart';
import 'cardio_split.dart';
import 'cardio_template.dart';

export '../training/unit_energy.dart'
    show UnitEnergyMethod, UnitEnergyPerson, UnitEnergyValue;
export 'cardio_pause.dart';
export 'cardio_split.dart';

/// Sportart einer Cardio-Einheit. [wireName] ist der Wert im Sync-Vertrag.
///
/// [hasPower]: das Gerät zeigt eine Leistung, nur dann gibt es „Ø Leistung“
/// (der Server lehnt sie sonst ab). [isIndoor]: stationäres Gerät, in Apple
/// Health als Indoor-Workout. [supportsGps]: draußen, mit Strecke
/// aufzeichenbar (#823). [isCycling]: Rad draußen; Grenzwerte, Tempo in km/h
/// und Bestzeiten des Rads statt „zu Fuß“. [hasIncline]: Laufband, nur dann
/// gibt es „Ø-Steigung“ (#937).
enum CardioActivityType {
  indoorCycling(
    'IndoorCycling',
    'Rad-Ergometer',
    hasPower: true,
    isIndoor: true,
  ),
  running(
    'Running',
    'Laufen',
    hasPower: false,
    isIndoor: false,
    supportsGps: true,
  ),
  walking(
    'Walking',
    'Gehen',
    hasPower: false,
    isIndoor: false,
    supportsGps: true,
  ),
  hiking(
    'Hiking',
    'Wandern',
    hasPower: false,
    isIndoor: false,
    supportsGps: true,
  ),
  outdoorCycling(
    'OutdoorCycling',
    'Rad draußen',
    hasPower: false,
    isIndoor: false,
    supportsGps: true,
    isCycling: true,
  ),
  rowing('Rowing', 'Rudergerät', hasPower: true, isIndoor: true),
  elliptical('Elliptical', 'Crosstrainer', hasPower: false, isIndoor: true),
  skiErgometer('SkiErgometer', 'Ski-Ergometer', hasPower: true, isIndoor: true),
  stairStepper('StairStepper', 'Stepper', hasPower: false, isIndoor: true),
  treadmill('Treadmill', 'Laufband', hasPower: false, isIndoor: true);

  const CardioActivityType(
    this.wireName,
    this.label, {
    required this.hasPower,
    required this.isIndoor,
    this.supportsGps = false,
    this.isCycling = false,
  });

  final String wireName;

  /// Anzeigename in der Oberfläche.
  final String label;

  final bool hasPower;
  final bool isIndoor;
  final bool supportsGps;
  final bool isCycling;

  /// Nur das Laufband trägt eine Ø-Steigung (der Server lehnt sie sonst ab).
  bool get hasIncline => this == treadmill;

  static CardioActivityType fromWireName(Object? value) => values.firstWhere(
    (type) => type.wireName == value,
    orElse: () => throw FormatException('Unbekannte Sportart: $value.'),
  );

  /// Wie [fromWireName], aber null statt Fehler (lokale Einstellungen).
  static CardioActivityType? tryFromWireName(Object? value) {
    for (final type in values) {
      if (type.wireName == value) return type;
    }
    return null;
  }
}

/// Ø-Steigung des Laufbands (#937): 0 bis 30 % mit höchstens einer
/// Nachkommastelle wie auf dem Server; null zählt als gültig (keine Angabe).
bool isValidInclinePercent(double? value) {
  if (value == null) return true;
  if (!value.isFinite ||
      value < CardioSession.minInclinePercent ||
      value > CardioSession.maxInclinePercent) {
    return false;
  }
  final tenths = value * 10;
  return (tenths - tenths.roundToDouble()).abs() < 1e-9;
}

/// Gültige Ø-Steigung auf ganze Zehntel gebracht, damit der Server genau
/// eine Nachkommastelle erhält (eine Abweichung unter 1e-9 besteht
/// [isValidInclinePercent], der Server lehnt sie ab).
double? normalizedInclinePercent(double? value) =>
    value == null ? null : (value * 10).roundToDouble() / 10;

/// Puls beim Beenden und 60 s später (Erholung); beide oder keiner.
typedef CardioRecovery = ({int startBpm, int endBpm});

/// Zielbereich in bpm: 40 <= [lowBpm] < [highBpm] <= 230.
class CardioTargetZone {
  const CardioTargetZone({required this.lowBpm, required this.highBpm});

  static const minBpm = 40;
  static const maxBpm = 230;

  factory CardioTargetZone.fromJson(Map<String, dynamic> json) =>
      CardioTargetZone(
        lowBpm: (json['lowBpm'] as num).toInt(),
        highBpm: (json['highBpm'] as num).toInt(),
      );

  final int lowBpm;
  final int highBpm;

  bool get isValid => lowBpm >= minBpm && lowBpm < highBpm && highBpm <= maxBpm;

  bool contains(int bpm) => bpm >= lowBpm && bpm <= highBpm;

  Map<String, Object?> toJson() => {'lowBpm': lowBpm, 'highBpm': highBpm};

  @override
  bool operator ==(Object other) =>
      other is CardioTargetZone &&
      other.lowBpm == lowBpm &&
      other.highBpm == highBpm;

  @override
  int get hashCode => Object.hash(lowBpm, highBpm);

  @override
  String toString() => '$lowBpm–$highBpm';
}

/// Herkunft einer Cardio-Einheit ([CardioSession.source]); null heißt „in
/// Gainer aufgezeichnet“.
abstract final class CardioSessionSource {
  /// Aus Apple Health importiert. Solche Einheiten gehen nie zurück nach
  /// Apple Health oder an Strava.
  static const healthKit = 'healthKit';

  /// Von einem verbundenen Assistenten nachgetragen (MCP-Tool
  /// `log_cardio_session`); [CardioSession.sourceName] ist die verbundene App.
  /// Geht nicht automatisch nach Apple Health oder an Strava.
  static const manual = 'manual';

  /// Höchstlänge von [CardioSession.sourceName] laut Server.
  static const maxNameLength = 100;
}

/// Woher eine Einheit kommt: Quelle und der Cardio-Block, aus dem sie
/// gestartet wurde (#1186).
class CardioSessionOrigin {
  const CardioSessionOrigin({
    this.source,
    this.sourceName,
    this.cardioBlockId,
    this.completedPlanId,
  });

  /// In Gainer aufgezeichnet, ohne Block.
  static const recorded = CardioSessionOrigin();

  /// Siehe [CardioSession.source].
  final String? source;

  /// Siehe [CardioSession.sourceName].
  final String? sourceName;

  /// Siehe [CardioSession.cardioBlockId].
  final String? cardioBlockId;

  /// Siehe [CardioSession.completedPlanId].
  final String? completedPlanId;
}

/// Beendete Cardio-Einheit. Pulsreihe und RR-Intervalle sind Rohdaten; alle
/// Kennzahlen berechnet `CardioAnalysis` daraus.
class CardioSession {
  CardioSession({
    required this.sessionId,
    this.activityType = CardioActivityType.indoorCycling,
    required this.startedAtUtc,
    required this.endedAtUtc,
    this.targetZone,
    this.sampleIntervalSeconds = defaultSampleIntervalSeconds,
    required List<int> heartRateBpm,
    required List<int> rrIntervalsMs,
    this.sensorName,
    this.distanceKm,
    this.averagePowerWatts,
    this.inclinePercent,
    this.energyKcal,
    this.energyMethod,
    this.energyAlgorithm,
    this.averageHeartRateBpm,
    this.notes,
    this.recovery,
    this.templateName,
    List<CardioPhase> phases = const [],
    List<CardioPause> pauses = const [],
    this.origin = CardioSessionOrigin.recorded,
    this.trackStats,
    required this.createdAtUtc,
    required this.updatedAtUtc,
    this.deletedAtUtc,
  }) : heartRateBpm = List.unmodifiable(heartRateBpm),
       rrIntervalsMs = List.unmodifiable(rrIntervalsMs),
       phases = List.unmodifiable(phases),
       pauses = List.unmodifiable(pauses);

  static const defaultSampleIntervalSeconds = 5;

  /// Grenzen der Ø-Steigung in Prozent laut Server (#937).
  static const minInclinePercent = 0.0;
  static const maxInclinePercent = 30.0;

  factory CardioSession.fromJson(Map<String, dynamic> json) {
    // Energie aus einem Stand vor #820 hat keine Methode: wie die Migration
    // importiert bei Apple Health, sonst von Hand.
    final energy = unitEnergyFromJson(
      json,
      json['source'] == CardioSessionSource.healthKit
          ? UnitEnergyMethod.imported
          : UnitEnergyMethod.manual,
    );
    return CardioSession(
      sessionId: json['sessionId'] as String,
      activityType: CardioActivityType.fromWireName(json['activityType']),
      startedAtUtc: DateTime.parse(json['startedAtUtc'] as String).toUtc(),
      endedAtUtc: DateTime.parse(json['endedAtUtc'] as String).toUtc(),
      targetZone: json['targetZone'] is Map<String, dynamic>
          ? CardioTargetZone.fromJson(
              json['targetZone'] as Map<String, dynamic>,
            )
          : null,
      sampleIntervalSeconds: (json['sampleIntervalSeconds'] as num).toInt(),
      heartRateBpm: [
        for (final value in json['heartRateBpm'] as List)
          (value as num).toInt(),
      ],
      rrIntervalsMs: [
        for (final value in (json['rrIntervalsMs'] as List?) ?? const [])
          (value as num).toInt(),
      ],
      sensorName: json['sensorName'] as String?,
      distanceKm: (json['distanceKm'] as num?)?.toDouble(),
      averagePowerWatts: (json['averagePowerWatts'] as num?)?.toDouble(),
      inclinePercent: (json['inclinePercent'] as num?)?.toDouble(),
      energyKcal: energy.energyKcal,
      energyMethod: energy.method,
      energyAlgorithm: energy.algorithm,
      averageHeartRateBpm: (json['averageHeartRateBpm'] as num?)?.toInt(),
      notes: json['notes'] as String?,
      recovery: switch ((json['recoveryStartBpm'], json['recoveryEndBpm'])) {
        (final num start, final num end) => (
          startBpm: start.toInt(),
          endBpm: end.toInt(),
        ),
        _ => null,
      },
      templateName: json['templateName'] as String?,
      phases: [
        for (final phase in (json['phases'] as List?) ?? const [])
          CardioPhase.fromJson(phase as Map<String, dynamic>),
      ],
      pauses: [
        for (final pause in (json['pauses'] as List?) ?? const [])
          CardioPause.fromJson(pause as Map<String, dynamic>),
      ],
      origin: CardioSessionOrigin(
        source: json['source'] as String?,
        sourceName: json['sourceName'] as String?,
        cardioBlockId: json['cardioBlockId'] as String?,
        completedPlanId: json['completedPlanId'] as String?,
      ),
      // Ein Stand vor #823 hat kein `trackRecorded`: ohne Strecke.
      trackStats: json['trackRecorded'] == true
          ? CardioTrackStats.fromJson(json)
          : null,
      createdAtUtc: DateTime.parse(json['createdAtUtc'] as String).toUtc(),
      updatedAtUtc: DateTime.parse(json['updatedAtUtc'] as String).toUtc(),
      deletedAtUtc: json['deletedAtUtc'] == null
          ? null
          : DateTime.parse(json['deletedAtUtc'] as String).toUtc(),
    );
  }

  final String sessionId;
  final CardioActivityType activityType;
  final DateTime startedAtUtc;
  final DateTime endedAtUtc;
  final CardioTargetZone? targetZone;
  final int sampleIntervalSeconds;

  /// Ein Wert je Intervall ab Start; 0 = kein Signal.
  final List<int> heartRateBpm;
  final List<int> rrIntervalsMs;
  final String? sensorName;
  final double? distanceKm;
  final double? averagePowerWatts;

  /// Ø-Steigung in Prozent (0–30, eine Nachkommastelle), nur beim Laufband.
  final double? inclinePercent;

  /// Aktive Energie über dem Grundumsatz mit Herkunft (#820): von Hand, von
  /// der Uhr, importiert oder geschätzt; beide null ohne Energie.
  final double? energyKcal;
  final UnitEnergyMethod? energyMethod;

  /// Version der Schätzregel, nur bei geschätzter Energie.
  final String? energyAlgorithm;

  /// Ø-Puls ohne Pulsreihe, etwa bei einer nachgetragenen Einheit (#834).
  /// Anzeigen nutzen ihn nur, wenn die Reihe kein Signal hat.
  final int? averageHeartRateBpm;
  final String? notes;

  /// Puls beim Beenden und 60 s später (Erholung); beide oder keiner.
  final CardioRecovery? recovery;
  int? get recoveryStartBpm => recovery?.startBpm;
  int? get recoveryEndBpm => recovery?.endBpm;

  /// Name der genutzten Vorlage und deren aufgelöste Phasen; leer bei freier
  /// Einheit.
  final String? templateName;
  final List<CardioPhase> phases;

  /// Abgeschlossene Pausen in Sekunden ab Start; Phasen-Offsets gelten in
  /// aktiver Zeit. Leer ohne Pause.
  final List<CardioPause> pauses;

  /// Herkunft mit Quelle und Block.
  final CardioSessionOrigin origin;

  /// Quelle: null = in Gainer aufgezeichnet, [CardioSessionSource.healthKit]
  /// = aus Apple Health importiert, [CardioSessionSource.manual] = von einem
  /// Assistenten nachgetragen. Unbekannte Werte bleiben erhalten.
  String? get source => origin.source;

  /// Name der Quelle in Apple Health (z. B. die Uhr oder App) bzw. der
  /// verbundenen App, die nachgetragen hat; höchstens
  /// [CardioSessionSource.maxNameLength] Zeichen.
  String? get sourceName => origin.sourceName;

  /// Höhe, Splits und Bestzeiten aus der Strecke (#823); null ohne Strecke.
  /// Nach dem ersten Speichern unveränderlich, deshalb nicht in [copyWith].
  final CardioTrackStats? trackStats;

  /// Block eines Trainings oder Plans, aus dem die Einheit gestartet wurde
  /// (#1186); wie [completedPlanId] fest nach dem ersten Speichern.
  String? get cardioBlockId => origin.cardioBlockId;

  /// Plan ohne Übungen, den diese Einheit erledigt hat; der Rhythmus zählt ihn
  /// am Tag des Starts als erledigt.
  String? get completedPlanId => origin.completedPlanId;
  final DateTime createdAtUtc;
  final DateTime updatedAtUtc;

  /// Nur lokal: gelöscht, bis der Server die Löschung bestätigt.
  final DateTime? deletedAtUtc;

  /// Uhrzeit von Start bis Ende, einschließlich Pausen.
  Duration get wallDuration => endedAtUtc.difference(startedAtUtc);

  /// Summe der Pausen.
  Duration get pausedDuration =>
      Duration(seconds: CardioPause.totalSeconds(pauses));

  /// Aktive Dauer: Ende minus Start abzüglich der Pausen.
  Duration get duration => wallDuration - pausedDuration;

  /// Aus Apple Health importiert; geht nie zurück nach Apple Health oder an
  /// Strava.
  bool get isImportedFromHealth => source == CardioSessionSource.healthKit;

  /// Mit GPS aufgezeichnet (#823): Die Distanz kommt aus der Strecke und ist
  /// nicht änderbar; die Punkte liegen in `cardio_tracks` bzw. auf dem
  /// Server, nicht in der Einheit.
  bool get trackRecorded => trackStats != null;

  /// Anstieg und Abstieg in ganzen Metern; null ohne Strecke oder Höhe.
  int? get elevationGainM => trackStats?.elevationGainM;
  int? get elevationLossM => trackStats?.elevationLossM;

  /// Ein Split je vollem Kilometer plus Rest; leer ohne Strecke.
  List<CardioSplit> get splits => trackStats?.splits ?? const [];

  /// Bestzeiten der Strecke (Laufen, Rad draußen); leer ohne Strecke.
  List<CardioBestEffort> get bestEfforts => trackStats?.bestEfforts ?? const [];

  /// Von einem Assistenten nachgetragen; geht nicht automatisch nach Apple
  /// Health oder an Strava, nur einzeln auf Wunsch.
  bool get isLoggedByAssistant => source == CardioSessionSource.manual;

  UnitEnergyValue get energy => UnitEnergyValue(
    energyKcal: energyKcal,
    method: energyMethod,
    algorithm: energyAlgorithm,
  );

  /// Energie nach [UnitEnergy.resolve] mit aktiver Zeit, Leistung, Distanz,
  /// Pulsreihe und Pausen: gemessene, eingegebene oder importierte bleibt,
  /// eine Schätzung oder fehlende Energie wird neu gerechnet.
  UnitEnergyValue resolvedEnergy(UnitEnergyPerson person) => UnitEnergy.resolve(
    kind: activityType.wireName,
    activeSeconds: duration.inMilliseconds / 1000,
    person: person,
    cardio: UnitEnergyCardio(
      averagePowerWatts: averagePowerWatts,
      distanceKm: distanceKm,
      inclinePercent: inclinePercent,
      sampleIntervalSeconds: sampleIntervalSeconds,
      heartRateBpm: heartRateBpm,
      pauses: pauses,
    ),
    current: energy,
  );

  /// Pulsabfall in der Erholung (negativ bei Abfall); null ohne Erholungswerte.
  int? get recoveryDropBpm => switch (recovery) {
    final recovery? => recovery.endBpm - recovery.startBpm,
    null => null,
  };

  /// Nullable Felder werden über Funktionen gesetzt, damit `null` übergeben
  /// werden kann (`notes: () => null`).
  CardioSession copyWith({
    CardioActivityType? activityType,
    DateTime? startedAtUtc,
    DateTime? endedAtUtc,
    CardioTargetZone? Function()? targetZone,
    List<int>? heartRateBpm,
    List<int>? rrIntervalsMs,
    String? Function()? sensorName,
    double? Function()? distanceKm,
    double? Function()? averagePowerWatts,
    double? Function()? inclinePercent,
    UnitEnergyValue? energy,
    String? Function()? notes,
    CardioRecovery? Function()? recovery,
    String? Function()? templateName,
    List<CardioPhase>? phases,
    List<CardioPause>? pauses,
    DateTime? updatedAtUtc,
    DateTime? Function()? deletedAtUtc,
  }) => CardioSession(
    sessionId: sessionId,
    activityType: activityType ?? this.activityType,
    startedAtUtc: startedAtUtc ?? this.startedAtUtc,
    endedAtUtc: endedAtUtc ?? this.endedAtUtc,
    targetZone: targetZone == null ? this.targetZone : targetZone(),
    sampleIntervalSeconds: sampleIntervalSeconds,
    heartRateBpm: heartRateBpm ?? this.heartRateBpm,
    rrIntervalsMs: rrIntervalsMs ?? this.rrIntervalsMs,
    sensorName: sensorName == null ? this.sensorName : sensorName(),
    distanceKm: distanceKm == null ? this.distanceKm : distanceKm(),
    averagePowerWatts: averagePowerWatts == null
        ? this.averagePowerWatts
        : averagePowerWatts(),
    inclinePercent: inclinePercent == null
        ? this.inclinePercent
        : inclinePercent(),
    energyKcal: energy == null ? energyKcal : energy.energyKcal,
    energyMethod: energy == null ? energyMethod : energy.method,
    energyAlgorithm: energy == null ? energyAlgorithm : energy.algorithm,
    averageHeartRateBpm: averageHeartRateBpm,
    notes: notes == null ? this.notes : notes(),
    recovery: recovery == null ? this.recovery : recovery(),
    templateName: templateName == null ? this.templateName : templateName(),
    phases: phases ?? this.phases,
    pauses: pauses ?? this.pauses,
    origin: origin,
    trackStats: trackStats,
    createdAtUtc: createdAtUtc,
    updatedAtUtc: updatedAtUtc ?? this.updatedAtUtc,
    deletedAtUtc: deletedAtUtc == null ? this.deletedAtUtc : deletedAtUtc(),
  );

  /// Arbeitskopie im Sync-Format (camelCase); fehlende optionale Werte entfallen.
  Map<String, Object?> toJson() => {
    'sessionId': sessionId,
    'activityType': activityType.wireName,
    'startedAtUtc': startedAtUtc.toUtc().toIso8601String(),
    'endedAtUtc': endedAtUtc.toUtc().toIso8601String(),
    'targetZone': targetZone?.toJson(),
    'sampleIntervalSeconds': sampleIntervalSeconds,
    'heartRateBpm': heartRateBpm,
    'rrIntervalsMs': rrIntervalsMs,
    'sensorName': ?sensorName,
    'distanceKm': ?distanceKm,
    'averagePowerWatts': ?averagePowerWatts,
    'inclinePercent': ?inclinePercent,
    'energyKcal': ?energyKcal,
    'energyMethod': ?energyMethod?.wireName,
    'energyAlgorithm': ?energyAlgorithm,
    'averageHeartRateBpm': ?averageHeartRateBpm,
    'notes': ?notes,
    'recoveryStartBpm': ?recoveryStartBpm,
    'recoveryEndBpm': ?recoveryEndBpm,
    'templateName': ?templateName,
    if (phases.isNotEmpty) 'phases': [for (final p in phases) p.toJson()],
    if (pauses.isNotEmpty) 'pauses': [for (final p in pauses) p.toJson()],
    'source': ?source,
    'sourceName': ?sourceName,
    // Ohne Strecke entfällt `trackRecorded` ganz: Der Server behält dann,
    // was er hat (#823).
    if (trackStats case final stats?) ...{
      'trackRecorded': true,
      ...stats.toJson(),
    },
    'cardioBlockId': ?cardioBlockId,
    'completedPlanId': ?completedPlanId,
    'createdAtUtc': createdAtUtc.toUtc().toIso8601String(),
    'updatedAtUtc': updatedAtUtc.toUtc().toIso8601String(),
    if (deletedAtUtc != null)
      'deletedAtUtc': deletedAtUtc!.toUtc().toIso8601String(),
  };
}
