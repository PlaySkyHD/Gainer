import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/domain/models/nutrition/caffeine_half_life_estimate.dart';

void main() {
  double estimate({required bool smokes, required bool pill}) =>
      CaffeineHalfLifeEstimate.estimate(
        smokes: smokes,
        oralContraceptive: pill,
      );

  test('die vier Fälle', () {
    expect(estimate(smokes: false, pill: false), 5.0);
    // 3,25 h rundet auf 3,5 h.
    expect(estimate(smokes: true, pill: false), 3.5);
    expect(estimate(smokes: false, pill: true), 7.5);
    // 4,875 h rundet auf 5,0 h.
    expect(estimate(smokes: true, pill: true), 5.0);
  });

  test('jedes Ergebnis liegt im erlaubten Raster', () {
    for (final smokes in [true, false]) {
      for (final pill in [true, false]) {
        final hours = estimate(smokes: smokes, pill: pill);
        expect(hours, inInclusiveRange(1.5, 10));
        expect(hours * 2, (hours * 2).roundToDouble());
      }
    }
  });

  test('Rundung x,25/x,75 aufwärts und Begrenzung', () {
    expect(CaffeineHalfLifeEstimate.roundAndClamp(3.25), 3.5);
    expect(CaffeineHalfLifeEstimate.roundAndClamp(6.75), 7.0);
    expect(CaffeineHalfLifeEstimate.roundAndClamp(6.74), 6.5);
    expect(CaffeineHalfLifeEstimate.roundAndClamp(0.9), 1.5);
    expect(CaffeineHalfLifeEstimate.roundAndClamp(12.3), 10.0);
  });
}
