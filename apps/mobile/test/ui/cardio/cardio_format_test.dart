import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/domain/models/cardio/cardio_session.dart';
import 'package:gainer_mobile/domain/models/german_number_format.dart';
import 'package:gainer_mobile/ui/features/cardio/cardio_format.dart';
import 'package:gainer_mobile/ui/features/cardio/cardio_heart_rate_chart.dart';
import 'package:gainer_mobile/ui/features/training/training_format.dart';

void main() {
  test('Zahlen deutsch formatieren', () {
    expect(formatGermanNumber(14.2), '14,2');
    expect(formatGermanNumber(165.0), '165');
    expect(formatGermanNumber(128.5), '128,5');
    expect(formatGermanNumber(1234.56, maxDecimals: 0), '1.235');
    expect(formatGermanNumber(20000), '20.000');
    expect(formatGermanNumber(0.04), '0');
    expect(formatBpm(132), '132 bpm');
    expect(formatAverageBpm(128.5), '128,5 bpm');
    expect(formatPercent(0.78), '78 %');
    expect(
      formatCardioDuration(const Duration(minutes: 18, seconds: 20)),
      '18:20 min',
    );
    // Im Fließtext dieselbe Uhr-Dauer wie überall, die Einheit nur dahinter.
    expect(
      formatCardioDuration(const Duration(hours: 1, minutes: 5)),
      '1:05:00 h',
    );
    expect(formatCardioDuration(const Duration(seconds: 80)), '1:20 min');
    expect(formatCardioDuration(const Duration(seconds: 5)), '0:05 min');
    expect(
      formatCardioDuration(const Duration(hours: 1, minutes: 2, seconds: 40)),
      '1:02:40 h',
    );
  });

  test('Countdown und Phasendauer folgen der Uhr-Regel', () {
    expect(formatCountdown(const Duration(seconds: 42)), '0:42');
    expect(formatCountdown(const Duration(minutes: 2, seconds: 30)), '2:30');
    expect(formatPhaseDuration(300), '5:00');
    expect(formatPhaseDuration(3900), '1:05:00');
  });

  test('Tagebuchdauer rundet auf die nächste Minute', () {
    expect(formatDurationMinutes(const Duration(seconds: 80)), '1 min');
    expect(formatDurationMinutes(const Duration(seconds: 100)), '2 min');
    expect(formatDurationMinutes(const Duration(seconds: 29)), '0 min');
  });

  test('Diagrammbereich enthält Zielbereich und rundet auf 10 bpm', () {
    expect(
      cardioChartRange(const [
        118,
        0,
        141,
      ], const CardioTargetZone(lowBpm: 120, highBpm: 140)),
      (low: 110, high: 150),
    );
    expect(cardioChartRange(const [0, 0], null), (low: 60, high: 180));
    expect(cardioChartRange(const [100], null), (low: 90, high: 110));
  });
}
