import 'dart:math' as math;

import '../training/watch_metrics.dart';
import 'cardio_session.dart';
import 'cardio_template.dart';
import 'heart_rate_buckets.dart';

/// Ein Messwert des Pulsgurts (Domänentyp, unabhängig von der Plattform).
class CardioSample {
  const CardioSample({
    required this.sequence,
    required this.atUtc,
    required this.bpm,
    this.rrIntervalsMs = const [],
  });

  final int sequence;
  final DateTime atUtc;

  /// 0 = kein gültiger Messwert.
  final int bpm;
  final List<int> rrIntervalsMs;
}

/// GPS-Zustand einer laufenden Einheit (#823). Die Punkte liegen im nativen
/// Puffer, nicht im Entwurf.
class CardioDraftTrack {
  const CardioDraftTrack({
    this.recording = false,
    this.autoPaused = false,
    this.announcedKilometers = 0,
  });

  /// Ohne Strecke.
  static const none = CardioDraftTrack();

  /// Die Einheit zeichnet ihre Strecke auf.
  final bool recording;

  /// Die offene Pause hat die Auto-Pause ausgelöst; nur sie setzt die Einheit
  /// selbst fort.
  final bool autoPaused;

  /// Höchster schon angesagter Kilometer; jeder Kilometer wird höchstens
  /// einmal angesagt, auch nach einem Neustart der App.
  final int announcedKilometers;

  CardioDraftTrack copyWith({bool? autoPaused, int? announcedKilometers}) =>
      CardioDraftTrack(
        recording: recording,
        autoPaused: autoPaused ?? this.autoPaused,
        announcedKilometers: announcedKilometers ?? this.announcedKilometers,
      );

  @override
  bool operator ==(Object other) =>
      other is CardioDraftTrack &&
      other.recording == recording &&
      other.autoPaused == autoPaused &&
      other.announcedKilometers == announcedKilometers;

  @override
  int get hashCode => Object.hash(recording, autoPaused, announcedKilometers);
}

/// Bezug einer Einheit zu dem Cardio-Block, aus dem sie gestartet wurde.
class CardioBlockLink {
  const CardioBlockLink({required this.cardioBlockId, required this.minutes});

  static CardioBlockLink? fromJson(Object? json) => json is Map<String, dynamic>
      ? CardioBlockLink(
          cardioBlockId: json['cardioBlockId'] as String,
          minutes: (json['minutes'] as num).toInt(),
        )
      : null;

  final String cardioBlockId;

  /// Zieldauer beim Start in Minuten.
  final int minutes;

  int get targetSeconds => minutes * 60;

  Map<String, Object?> toJson() => {
    'cardioBlockId': cardioBlockId,
    'minutes': minutes,
  };

  @override
  bool operator ==(Object other) =>
      other is CardioBlockLink &&
      other.cardioBlockId == cardioBlockId &&
      other.minutes == minutes;

  @override
  int get hashCode => Object.hash(cardioBlockId, minutes);
}

/// Laufende Cardio-Einheit, nur lokal als Sync-Metadatum gesichert. Enthält die
/// schon zu Intervall-Werten verdichteten Pulswerte, die RR-Werte, die letzte
/// gelesene Sequenz und den Zwischenstand des noch offenen Intervalls.
class CardioDraft {
  CardioDraft({
    required this.sessionId,
    this.activityType = CardioActivityType.indoorCycling,
    required this.startedAtUtc,
    this.targetZone,
    required this.warmupSeconds,
    this.sensorId,
    this.sensorName,
    this.templateName,
    List<CardioPhase> phases = const [],
    this.sampleIntervalSeconds = CardioSession.defaultSampleIntervalSeconds,
    List<int> buckets = const [],
    List<int> rrIntervalsMs = const [],
    this.lastSequence = 0,
    this.open = (sum: 0, count: 0),
    List<CardioPause> pauses = const [],
    this.pausedAtUtc,
    this.watchMetrics,
    this.track = CardioDraftTrack.none,
    this.block,
  }) : buckets = List.unmodifiable(buckets),
       rrIntervalsMs = List.unmodifiable(rrIntervalsMs),
       phases = List.unmodifiable(phases),
       pauses = List.unmodifiable(pauses);

  factory CardioDraft.fromJson(Map<String, dynamic> json) => CardioDraft(
    sessionId: json['sessionId'] as String,
    activityType: CardioActivityType.fromWireName(json['activityType']),
    startedAtUtc: DateTime.parse(json['startedAtUtc'] as String).toUtc(),
    targetZone: json['targetZone'] is Map<String, dynamic>
        ? CardioTargetZone.fromJson(json['targetZone'] as Map<String, dynamic>)
        : null,
    warmupSeconds: (json['warmupSeconds'] as num).toInt(),
    sensorId: json['sensorId'] as String?,
    sensorName: json['sensorName'] as String?,
    templateName: json['templateName'] as String?,
    phases: [
      for (final phase in (json['phases'] as List?) ?? const [])
        CardioPhase.fromJson(phase as Map<String, dynamic>),
    ],
    sampleIntervalSeconds: (json['sampleIntervalSeconds'] as num).toInt(),
    buckets: [for (final v in json['buckets'] as List) (v as num).toInt()],
    rrIntervalsMs: [
      for (final v in json['rrIntervalsMs'] as List) (v as num).toInt(),
    ],
    lastSequence: (json['lastSequence'] as num).toInt(),
    open: (
      sum: (json['openSum'] as num).toInt(),
      count: (json['openCount'] as num).toInt(),
    ),
    pauses: [
      for (final pause in (json['pauses'] as List?) ?? const [])
        CardioPause.fromJson(pause as Map<String, dynamic>),
    ],
    pausedAtUtc: json['pausedAtUtc'] == null
        ? null
        : DateTime.parse(json['pausedAtUtc'] as String).toUtc(),
    watchMetrics: WatchMetrics.fromJson(json['watchMetrics']),
    // Ein Entwurf vor #823 hat keine Strecke.
    track: json['trackRecording'] == true
        ? CardioDraftTrack(
            recording: true,
            autoPaused: json['autoPaused'] == true,
            announcedKilometers:
                (json['announcedKilometers'] as num?)?.toInt() ?? 0,
          )
        : CardioDraftTrack.none,
    block: CardioBlockLink.fromJson(json['cardioBlock']),
  );

  final String sessionId;
  final CardioActivityType activityType;
  final DateTime startedAtUtc;
  final CardioTargetZone? targetZone;
  final int warmupSeconds;
  final String? sensorId;
  final String? sensorName;

  /// Vorlage der Einheit und deren aufgelöste Phasen (leer: freie Einheit).
  final String? templateName;
  final List<CardioPhase> phases;
  final int sampleIntervalSeconds;

  /// Abgeschlossene Intervalle ab Start (0 = kein Signal).
  final List<int> buckets;
  final List<int> rrIntervalsMs;

  /// Höchste verarbeitete Sequenz der nativen Überwachung.
  final int lastSequence;

  /// Summe und Anzahl der Messwerte im offenen Intervall `buckets.length`.
  final ({int sum, int count}) open;
  int get openSum => open.sum;
  int get openCount => open.count;

  /// Abgeschlossene Pausen in Sekunden ab Start.
  final List<CardioPause> pauses;

  /// Beginn der offenen Pause; null, solange die Einheit läuft.
  final DateTime? pausedAtUtc;

  /// Gezählte Energie und Distanz der Apple Watch (#831); null ohne Uhrstand.
  final WatchMetrics? watchMetrics;

  /// Strecke, Auto-Pause und Kilometeransage (#823).
  final CardioDraftTrack track;

  /// Block eines Trainings oder Plans, aus dem die Einheit gestartet wurde
  /// (#1186); null bei einer freien Einheit.
  final CardioBlockLink? block;

  /// Zieldauer in aktiven Sekunden; null ohne Block und mit Vorlage, dort
  /// zählt das Ende der Vorlage.
  int? get targetSeconds => phases.isEmpty ? block?.targetSeconds : null;

  bool get isPaused => pausedAtUtc != null;

  /// Die Einheit zeichnet ihre Strecke auf (#823).
  bool get trackRecording => track.recording;

  /// Die offene Pause kam von der Auto-Pause.
  bool get autoPaused => track.autoPaused;

  /// Höchster schon angesagter Kilometer.
  int get announcedKilometers => track.announcedKilometers;

  /// Summe der abgeschlossenen Pausen.
  int get pausedSeconds => CardioPause.totalSeconds(pauses);

  /// Liegt [atUtc] in einer abgeschlossenen oder der offenen Pause?
  bool isPausedAt(DateTime atUtc) {
    final open = pausedAtUtc;
    if (open != null && !atUtc.isBefore(open)) return true;
    final offset = atUtc.difference(startedAtUtc);
    if (offset.isNegative) return false;
    final ms = offset.inMilliseconds;
    return pauses.any(
      (pause) =>
          ms >= pause.startOffsetSeconds * 1000 &&
          ms < pause.endOffsetSeconds * 1000,
    );
  }

  /// Aktive Zeit bis [nowUtc]: in der Pause bis zu ihrem Beginn, abzüglich
  /// der abgeschlossenen Pausen; nie negativ.
  Duration activeDurationAt(DateTime nowUtc) {
    final until = pausedAtUtc ?? nowUtc;
    final value =
        until.difference(startedAtUtc) - Duration(seconds: pausedSeconds);
    return value.isNegative ? Duration.zero : value;
  }

  /// Anteil aktiver Zeit zwischen [fromUtc] und [toUtc] (abgeschlossene und
  /// offene Pause abgezogen), zwischen 0 und 1. Ohne Zeitraum zählt der
  /// Pausenzustand bei [toUtc].
  double activeShare(DateTime fromUtc, DateTime toUtc) {
    final total = toUtc.difference(fromUtc).inMilliseconds;
    if (total <= 0) return isPausedAt(toUtc) ? 0 : 1;
    final active =
        _activeMillisecondsUntil(toUtc) - _activeMillisecondsUntil(fromUtc);
    return (active / total).clamp(0.0, 1.0);
  }

  /// Aktive Millisekunden vom Start bis [atUtc].
  int _activeMillisecondsUntil(DateTime atUtc) {
    final elapsed = atUtc.difference(startedAtUtc).inMilliseconds;
    if (elapsed <= 0) return 0;
    var paused = 0;
    for (final pause in pauses) {
      final start = pause.startOffsetSeconds * 1000;
      final end = math.min(pause.endOffsetSeconds * 1000, elapsed);
      if (end > start) paused += end - start;
    }
    final open = pausedAtUtc;
    if (open != null) {
      final start = open.difference(startedAtUtc).inMilliseconds;
      if (elapsed > start) paused += elapsed - math.max(start, 0);
    }
    return math.max(elapsed - paused, 0);
  }

  CardioDraft copyWith({
    CardioTargetZone? Function()? targetZone,
    String? Function()? sensorId,
    String? Function()? sensorName,
    List<int>? buckets,
    List<int>? rrIntervalsMs,
    int? lastSequence,
    int? openSum,
    int? openCount,
    List<CardioPause>? pauses,
    DateTime? Function()? pausedAtUtc,
    WatchMetrics? watchMetrics,
    CardioDraftTrack? track,
  }) => CardioDraft(
    sessionId: sessionId,
    activityType: activityType,
    startedAtUtc: startedAtUtc,
    targetZone: targetZone == null ? this.targetZone : targetZone(),
    warmupSeconds: warmupSeconds,
    sensorId: sensorId == null ? this.sensorId : sensorId(),
    sensorName: sensorName == null ? this.sensorName : sensorName(),
    templateName: templateName,
    phases: phases,
    sampleIntervalSeconds: sampleIntervalSeconds,
    buckets: buckets ?? this.buckets,
    rrIntervalsMs: rrIntervalsMs ?? this.rrIntervalsMs,
    lastSequence: lastSequence ?? this.lastSequence,
    open: (sum: openSum ?? this.openSum, count: openCount ?? this.openCount),
    pauses: pauses ?? this.pauses,
    pausedAtUtc: pausedAtUtc == null ? this.pausedAtUtc : pausedAtUtc(),
    watchMetrics: watchMetrics ?? this.watchMetrics,
    track: track ?? this.track,
    block: block,
  );

  Map<String, Object?> toJson() => {
    'sessionId': sessionId,
    'activityType': activityType.wireName,
    'startedAtUtc': startedAtUtc.toUtc().toIso8601String(),
    'targetZone': targetZone?.toJson(),
    'warmupSeconds': warmupSeconds,
    'sensorId': sensorId,
    'sensorName': sensorName,
    'templateName': templateName,
    if (phases.isNotEmpty) 'phases': [for (final p in phases) p.toJson()],
    'sampleIntervalSeconds': sampleIntervalSeconds,
    'buckets': buckets,
    'rrIntervalsMs': rrIntervalsMs,
    'lastSequence': lastSequence,
    'openSum': openSum,
    'openCount': openCount,
    if (pauses.isNotEmpty) 'pauses': [for (final p in pauses) p.toJson()],
    if (pausedAtUtc != null)
      'pausedAtUtc': pausedAtUtc!.toUtc().toIso8601String(),
    if (watchMetrics != null) 'watchMetrics': watchMetrics!.toJson(),
    if (track.recording) ...{
      'trackRecording': true,
      if (track.autoPaused) 'autoPaused': true,
      'announcedKilometers': track.announcedKilometers,
    },
    'cardioBlock': ?block?.toJson(),
  };
}

/// Reine Verdichtung von Messwerten zu Intervall-Werten relativ zum Start.
/// Ein Intervall wird erst abgeschlossen, wenn die Zeit darüber hinaus ist;
/// Intervalle ohne Messwert ergeben 0.
abstract final class CardioBucketer {
  /// Nimmt [samples] (aufsteigend nach Sequenz) und den Zeitpunkt [nowUtc] in
  /// den Entwurf auf. Bereits verarbeitete Sequenzen und Messwerte vor dem
  /// Start werden ignoriert, Messwerte für schon abgeschlossene Intervalle
  /// ebenso (RR-Werte bleiben erhalten). RR-Werte aus einer Pause entfallen,
  /// weil die RR-Liste keine Zeitstempel hat; der Puls läuft weiter.
  static CardioDraft fold(
    CardioDraft draft,
    List<CardioSample> samples, {
    required DateTime nowUtc,
  }) {
    final rr = [...draft.rrIntervalsMs];
    final next = _buckets(draft).fold(
      samples,
      nowUtc: nowUtc,
      onSample: (sample) {
        if (!draft.isPausedAt(sample.atUtc)) rr.addAll(sample.rrIntervalsMs);
      },
    );
    return draft.copyWith(
      buckets: next.buckets,
      rrIntervalsMs: rr,
      lastSequence: next.lastSequence,
      openSum: next.openSum,
      openCount: next.openCount,
    );
  }

  /// Pulsreihe für die fertige Einheit: alle Intervalle vor [endedAtUtc] und das
  /// angebrochene Intervall, falls es Messwerte enthält. Endet die Einheit in
  /// einer Pause früher als die schon geschlossenen Intervalle, wird die Reihe
  /// auf die Intervalle bis [endedAtUtc] gekürzt.
  static List<int> finish(CardioDraft draft, DateTime endedAtUtc) =>
      _buckets(draft).finish(endedAtUtc);

  /// Mittel des offenen Intervalls für die Live-Auswertung; null ohne Werte.
  static int? openBucketMean(CardioDraft draft) => _buckets(draft).openMean;

  static HeartRateBuckets _buckets(CardioDraft draft) => HeartRateBuckets(
    startedAtUtc: draft.startedAtUtc,
    sampleIntervalSeconds: draft.sampleIntervalSeconds,
    buckets: draft.buckets,
    lastSequence: draft.lastSequence,
    openSum: draft.openSum,
    openCount: draft.openCount,
  );
}
