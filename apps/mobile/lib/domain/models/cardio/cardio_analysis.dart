import 'dart:math' as math;

import 'cardio_session.dart';
import 'cardio_template.dart';

/// Kennzahlen einer Einheit, deterministisch aus Pulsreihe und RR-Intervallen.
/// Werte ohne Signal (0) zählen bei Ø, Max und Zone nicht mit.
class CardioAnalysis {
  const CardioAnalysis({
    required this.activeDuration,
    required this.averageBpm,
    required this.maxBpm,
    required this.timeInZone,
    required this.zoneShare,
    required this.rmssdMs,
  });

  /// RR-Werte außerhalb dieses Bereichs sind Artefakte.
  static const minValidRrMs = 300;
  static const maxValidRrMs = 2000;
  static const maxRrJump = 0.2;
  static const minRmssdDifferences = 30;

  /// Analyse einer beendeten Einheit.
  factory CardioAnalysis.of(CardioSession session) => CardioAnalysis.fromSeries(
    heartRateBpm: session.heartRateBpm,
    rrIntervalsMs: session.rrIntervalsMs,
    sampleIntervalSeconds: session.sampleIntervalSeconds,
    zone: session.targetZone,
    phases: session.phases,
    pauses: session.pauses,
    activeDuration: session.duration,
  );

  /// Analyse beliebiger Reihen, z. B. der laufenden Einheit.
  factory CardioAnalysis.fromSeries({
    required List<int> heartRateBpm,
    List<int> rrIntervalsMs = const [],
    required int sampleIntervalSeconds,
    required CardioTargetZone? zone,
    List<CardioPhase> phases = const [],
    List<CardioPause> pauses = const [],
    required Duration activeDuration,
  }) {
    final active = _activeSamples(heartRateBpm, sampleIntervalSeconds, pauses);
    final withSignal = [
      for (final sample in active)
        if (sample.bpm > 0) sample.bpm,
    ];
    final (:inZone, :targeted) = _zoneCounts(
      active: active,
      withSignal: withSignal,
      zone: zone,
      phases: phases,
    );
    return CardioAnalysis(
      activeDuration: activeDuration.isNegative
          ? Duration.zero
          : activeDuration,
      averageBpm: withSignal.isEmpty
          ? null
          : withSignal.reduce((a, b) => a + b) / withSignal.length,
      maxBpm: withSignal.isEmpty ? null : withSignal.reduce(math.max),
      timeInZone: Duration(seconds: inZone * sampleIntervalSeconds),
      zoneShare: targeted == 0 ? null : inZone / targeted,
      rmssdMs: rmssd(rrIntervalsMs),
    );
  }

  /// Nicht pausierte Intervalle mit ihrer aktiven Startsekunde. Ein Intervall
  /// ist pausiert, wenn sein Beginn in einer Pause liegt.
  static List<({int bpm, int activeSecond})> _activeSamples(
    List<int> heartRateBpm,
    int sampleIntervalSeconds,
    List<CardioPause> pauses,
  ) => [
    for (var i = 0; i < heartRateBpm.length; i++)
      if (!CardioPause.isPaused(pauses, i * sampleIntervalSeconds))
        (
          bpm: heartRateBpm[i],
          activeSecond: CardioPause.activeSecond(
            pauses,
            i * sampleIntervalSeconds,
          ),
        ),
  ];

  /// Mit Phasen zählt je Intervall die Phase zu dessen aktiver Startzeit; ohne
  /// Phasen der feste Zielbereich. Intervalle ohne Ziel zählen nicht.
  static ({int inZone, int targeted}) _zoneCounts({
    required List<({int bpm, int activeSecond})> active,
    required List<int> withSignal,
    required CardioTargetZone? zone,
    required List<CardioPhase> phases,
  }) {
    if (phases.isEmpty) {
      if (zone == null) return (inZone: 0, targeted: 0);
      return (
        inZone: withSignal.where((bpm) => zone.contains(bpm)).length,
        targeted: withSignal.length,
      );
    }
    var inZone = 0;
    var targeted = 0;
    for (final (:bpm, :activeSecond) in active) {
      if (bpm <= 0) continue;
      final target = CardioPhase.at(phases, activeSecond)?.zone;
      if (target == null) continue;
      targeted++;
      if (target.contains(bpm)) inZone++;
    }
    return (inZone: inZone, targeted: targeted);
  }

  final Duration activeDuration;

  /// Mittel über alle nicht pausierten Werte > 0; null ohne Signal.
  final double? averageBpm;
  final int? maxBpm;

  /// Werte im Zielbereich mal Intervall; ohne Zone [Duration.zero].
  final Duration timeInZone;

  /// Anteil der Werte mit Signal im Zielbereich (0 bis 1); null ohne Zone oder
  /// ohne Signal.
  final double? zoneShare;

  /// HRV in ms, auf ganze ms gerundet; null bei weniger als 30 gültigen
  /// Differenzen.
  final int? rmssdMs;

  /// RMSSD mit Artefaktfilter: Werte außerhalb 300–2000 ms sind ungültig; eine
  /// Differenz zählt nur, wenn beide Nachbarn gültig sind und sich um höchstens
  /// 20 % des Vorgängers unterscheiden.
  static int? rmssd(List<int> rrIntervalsMs) {
    bool valid(int rr) => rr >= minValidRrMs && rr <= maxValidRrMs;
    var count = 0;
    var sum = 0.0;
    for (var i = 1; i < rrIntervalsMs.length; i++) {
      final previous = rrIntervalsMs[i - 1];
      final current = rrIntervalsMs[i];
      if (!valid(previous) || !valid(current)) continue;
      final diff = current - previous;
      if (diff.abs() > previous * maxRrJump) continue;
      sum += diff * diff;
      count++;
    }
    if (count < minRmssdDifferences) return null;
    return math.sqrt(sum / count).round();
  }
}
