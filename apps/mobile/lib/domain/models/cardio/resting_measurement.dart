import 'cardio_analysis.dart';
import 'cardio_draft.dart';

/// Herkunft der HRV einer Ruhemessung.
enum RestingHrvMethod {
  /// RMSSD aus den RR-Intervallen des Gurts.
  rmssd,

  /// SDNN aus Apple Health, gemessen von der Apple Watch. Mit RMSSD nicht
  /// direkt vergleichbar.
  sdnn,
}

/// Auswertung einer geführten Ruhemessung (Ruhepuls und HRV).
class RestingMeasurement {
  const RestingMeasurement({
    required this.restingHeartRateBpm,
    required this.rmssdMs,
    required this.validRrCount,
    required this.rrCount,
    required this.artifactRatio,
    this.method = RestingHrvMethod.rmssd,
    this.sdnnMs,
  });

  /// Obergrenze des Artefaktanteils, ab der die App nachfragt.
  static const maxArtifactRatio = 0.2;

  /// Gültige Bereiche laut Check-in-Vertrag.
  static const minRestingHeartRate = 25;
  static const maxRestingHeartRate = 150;
  static const minHrv = 1;
  static const maxHrv = 300;

  /// Median der Pulswerte; null ohne Signal.
  final int? restingHeartRateBpm;

  /// RMSSD nach `CardioAnalysis.rmssd`, auf 1–300 ms begrenzt; null bei zu
  /// wenigen gültigen Differenzen.
  final int? rmssdMs;

  /// RR-Werte im Wertebereich 300–2000 ms und gesamt.
  final int validRrCount;
  final int rrCount;

  /// Anteil verworfener RR-Differenzen (0 bis 1).
  final double artifactRatio;

  /// Herkunft der HRV: RMSSD vom Gurt oder SDNN der Apple Watch.
  final RestingHrvMethod method;

  /// SDNN der Apple Watch in ms (1–300); null ohne Wert der letzten 24 h.
  final int? sdnnMs;

  /// HRV für den Check-in nach [method]; null ohne Wert.
  int? get hrvMs => method == RestingHrvMethod.sdnn ? sdnnMs : rmssdMs;

  /// Mehr als 20 % verworfen: die Messung war unruhig. Ohne RR-Werte (Apple
  /// Watch) nie.
  bool get isNoisy =>
      method == RestingHrvMethod.rmssd && artifactRatio > maxArtifactRatio;

  bool get _validRestingHeartRate =>
      restingHeartRateBpm != null &&
      restingHeartRateBpm! >= minRestingHeartRate &&
      restingHeartRateBpm! <= maxRestingHeartRate;

  /// Ruhepuls und HRV liegen in den Bereichen des Check-ins und können
  /// gespeichert werden. Mit der Apple Watch reicht der Ruhepuls; ohne
  /// SDNN-Wert bleibt die HRV des Check-ins dann unverändert.
  bool get isStorable => switch (method) {
    RestingHrvMethod.rmssd => _validRestingHeartRate && rmssdMs != null,
    RestingHrvMethod.sdnn => _validRestingHeartRate,
  };

  /// Messung mit der Apple Watch: Ruhepuls als Median der Live-Werte, HRV
  /// als jüngster SDNN-Wert aus Apple Health ([sdnnMs], auf 1–300 begrenzt).
  factory RestingMeasurement.withSdnn(
    List<CardioSample> samples, {
    required int? sdnnMs,
  }) => RestingMeasurement(
    restingHeartRateBpm: median([
      for (final sample in samples)
        if (sample.bpm >= 25 && sample.bpm <= 250) sample.bpm,
    ]),
    rmssdMs: null,
    validRrCount: 0,
    rrCount: 0,
    artifactRatio: 0,
    method: RestingHrvMethod.sdnn,
    sdnnMs: sdnnMs?.clamp(minHrv, maxHrv),
  );

  /// Wertet die Messwerte des Messfensters aus.
  factory RestingMeasurement.of(List<CardioSample> samples) {
    final bpm = [
      for (final sample in samples)
        if (sample.bpm >= 25 && sample.bpm <= 250) sample.bpm,
    ];
    final rr = [for (final sample in samples) ...sample.rrIntervalsMs];
    final rmssd = CardioAnalysis.rmssd(rr);
    return RestingMeasurement(
      restingHeartRateBpm: median(bpm),
      rmssdMs: rmssd?.clamp(minHrv, maxHrv),
      validRrCount: rr
          .where(
            (value) =>
                value >= CardioAnalysis.minValidRrMs &&
                value <= CardioAnalysis.maxValidRrMs,
          )
          .length,
      rrCount: rr.length,
      artifactRatio: rrArtifactRatio(rr),
    );
  }

  /// Anteil der RR-Differenzen, die der RMSSD-Filter verwirft (ungültiger
  /// Nachbar oder Sprung über 20 %). 0 bei weniger als zwei Werten.
  static double rrArtifactRatio(List<int> rrIntervalsMs) {
    if (rrIntervalsMs.length < 2) return 0;
    bool valid(int rr) =>
        rr >= CardioAnalysis.minValidRrMs && rr <= CardioAnalysis.maxValidRrMs;
    var rejected = 0;
    for (var i = 1; i < rrIntervalsMs.length; i++) {
      final previous = rrIntervalsMs[i - 1];
      final current = rrIntervalsMs[i];
      if (!valid(previous) ||
          !valid(current) ||
          (current - previous).abs() > previous * CardioAnalysis.maxRrJump) {
        rejected++;
      }
    }
    return rejected / (rrIntervalsMs.length - 1);
  }

  /// Median ganzer Zahlen; bei gerader Anzahl der gerundete Mittelwert der
  /// beiden mittleren Werte. Null bei leerer Liste.
  static int? median(List<int> values) {
    if (values.isEmpty) return null;
    final sorted = [...values]..sort();
    final middle = sorted.length ~/ 2;
    return sorted.length.isOdd
        ? sorted[middle]
        : ((sorted[middle - 1] + sorted[middle]) / 2).round();
  }
}
