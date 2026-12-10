import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/domain/models/cardio/cardio_draft.dart';
import 'package:gainer_mobile/domain/models/cardio/heart_rate_buckets.dart';

void main() {
  final start = DateTime.utc(2026, 12, 10, 18);
  DateTime at(int seconds) => start.add(Duration(seconds: seconds));
  var sequence = 0;
  CardioSample sample(int seconds, int bpm) =>
      CardioSample(sequence: ++sequence, atUtc: at(seconds), bpm: bpm);

  HeartRateBuckets empty() =>
      HeartRateBuckets(startedAtUtc: start, sampleIntervalSeconds: 5);

  setUp(() => sequence = 0);

  test('mittelt je Intervall und schließt nur Intervalle vor jetzt', () {
    final buckets = empty().fold([
      sample(1, 100),
      sample(3, 103),
      sample(6, 110),
    ], nowUtc: at(7));

    expect(buckets.buckets, [102]);
    expect(buckets.openMean, 110);
    expect(buckets.lastSequence, 3);
  });

  test('ignoriert Werte vor dem Start, schon verarbeitete Sequenzen und '
      'Werte für geschlossene Intervalle', () {
    final first = empty().fold([
      sample(-3, 90),
      sample(2, 100),
    ], nowUtc: at(12));
    final again = first.fold([
      CardioSample(sequence: 2, atUtc: at(3), bpm: 200),
      sample(4, 130),
      sample(13, 120),
    ], nowUtc: at(14));

    expect(again.buckets, [100, 0]);
    expect(again.openMean, 120);
  });

  test('Werte außerhalb 25 bis 250 und 0 gelten als kein Signal', () {
    final buckets = empty().fold([
      sample(1, 0),
      sample(6, 20),
      sample(11, 251),
    ], nowUtc: at(15));

    expect(buckets.buckets, [0, 0, 0]);
  });

  test(
    'finish schließt das angebrochene Intervall und kürzt auf die Dauer',
    () {
      final buckets = empty().fold([
        sample(1, 100),
        sample(6, 110),
      ], nowUtc: at(6));

      expect(buckets.finish(at(8)), [100, 110]);
      expect(buckets.finish(at(4)), [100]);
      expect(buckets.finish(at(0)), isEmpty);
    },
  );

  test('withCursor setzt nur die Sequenz zurück', () {
    final buckets = empty().fold([sample(1, 100)], nowUtc: at(1));
    final moved = buckets.withCursor(0);

    expect(moved.lastSequence, 0);
    expect(moved.openMean, 100);
    expect(
      moved.fold([
        CardioSample(sequence: 1, atUtc: at(2), bpm: 110),
      ], nowUtc: at(5)).buckets,
      [105],
    );
  });
}
