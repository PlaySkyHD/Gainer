import 'cardio_draft.dart';

/// Verdichtet Pulsmesswerte zu Intervallwerten ab einem Start: Mittel je
/// Intervall, 0 ohne Signal. Gemeinsamer Kern von Cardio-Einheit und
/// Krafttraining (#804); Cardio führt RR-Werte und Pausen darüber.
class HeartRateBuckets {
  HeartRateBuckets({
    required this.startedAtUtc,
    required this.sampleIntervalSeconds,
    List<int> buckets = const [],
    this.lastSequence = 0,
    this.openSum = 0,
    this.openCount = 0,
  }) : buckets = List.unmodifiable(buckets);

  final DateTime startedAtUtc;
  final int sampleIntervalSeconds;

  /// Abgeschlossene Intervalle ab Start.
  final List<int> buckets;

  /// Zuletzt verarbeitete Sequenz der nativen Überwachung.
  final int lastSequence;

  /// Summe und Anzahl der Messwerte im offenen Intervall `buckets.length`.
  final int openSum;
  final int openCount;

  /// Nimmt [samples] (aufsteigend nach Sequenz) auf und schließt alle
  /// Intervalle, die vor [nowUtc] enden. Bereits verarbeitete Sequenzen und
  /// Messwerte vor dem Start werden ignoriert, Messwerte für schon
  /// abgeschlossene Intervalle ebenso. [onSample] sieht jeden neuen Messwert
  /// ab Start, auch einen verworfenen (Cardio sammelt daraus RR-Werte).
  HeartRateBuckets fold(
    List<CardioSample> samples, {
    required DateTime nowUtc,
    void Function(CardioSample sample)? onSample,
  }) {
    final intervalMs = sampleIntervalSeconds * 1000;
    final closed = [...buckets];
    var sum = openSum;
    var count = openCount;
    var sequence = lastSequence;

    void closeThrough(int index) {
      // Schließt alle Intervalle mit Index < [index].
      while (closed.length < index) {
        closed.add(_mean(sum, count));
        sum = 0;
        count = 0;
      }
    }

    for (final sample in samples) {
      if (sample.sequence <= sequence) continue;
      sequence = sample.sequence;
      final offset = sample.atUtc.difference(startedAtUtc);
      if (offset.isNegative) continue;
      onSample?.call(sample);
      final index = offset.inMilliseconds ~/ intervalMs;
      closeThrough(index);
      if (index == closed.length && sample.bpm > 0) {
        sum += sample.bpm;
        count++;
      }
    }
    final nowOffset = nowUtc.difference(startedAtUtc);
    if (!nowOffset.isNegative) {
      closeThrough(nowOffset.inMilliseconds ~/ intervalMs);
    }
    return HeartRateBuckets(
      startedAtUtc: startedAtUtc,
      sampleIntervalSeconds: sampleIntervalSeconds,
      buckets: closed,
      lastSequence: sequence,
      openSum: sum,
      openCount: count,
    );
  }

  /// Reihe bis [endedAtUtc]: alle Intervalle davor und das angebrochene, falls
  /// es Messwerte enthält. Liegen schon mehr Intervalle vor, als bis
  /// [endedAtUtc] reichen, wird die Reihe gekürzt.
  List<int> finish(DateTime endedAtUtc) {
    final closed = fold(const [], nowUtc: endedAtUtc);
    final series = [
      ...closed.buckets,
      if (closed.openCount > 0) _mean(closed.openSum, closed.openCount),
    ];
    final intervalMs = sampleIntervalSeconds * 1000;
    final wallMs = endedAtUtc.difference(startedAtUtc).inMilliseconds;
    final limit = wallMs <= 0 ? 0 : (wallMs + intervalMs - 1) ~/ intervalMs;
    return series.length > limit ? series.sublist(0, limit) : series;
  }

  /// Mittel des offenen Intervalls für die Live-Auswertung; null ohne Werte.
  int? get openMean => openCount == 0 ? null : (openSum / openCount).round();

  /// Gleicher Stand mit neuem Cursor, etwa wenn die native Überwachung
  /// wechselt und ihre Sequenzen wieder bei 1 beginnen.
  HeartRateBuckets withCursor(int sequence) => HeartRateBuckets(
    startedAtUtc: startedAtUtc,
    sampleIntervalSeconds: sampleIntervalSeconds,
    buckets: buckets,
    lastSequence: sequence,
    openSum: openSum,
    openCount: openCount,
  );
}

/// Mittel eines Intervalls; Werte außerhalb 25–250 gelten als kein Signal (0),
/// weil der Server sie ablehnt.
int _mean(int sum, int count) {
  if (count == 0) return 0;
  final mean = (sum / count).round();
  return mean >= 25 && mean <= 250 ? mean : 0;
}
