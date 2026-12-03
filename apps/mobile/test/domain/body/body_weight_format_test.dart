import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/domain/models/body/body_weight_format.dart';
import 'package:gainer_mobile/domain/models/training/workout_input.dart';

void main() {
  group('formatBodyWeightTrend', () {
    test('rundet für den Trend-Chip auf eine Stelle', () {
      expect(formatBodyWeightTrend(-0.29, WeightUnit.kg), '−0,3 kg/Woche');
      expect(formatBodyWeightTrend(0.04, WeightUnit.kg), '0 kg/Woche');
    });

    test('zeigt Raten des Ziel-Fortschritts mit zwei Stellen', () {
      expect(
        formatBodyWeightTrend(-0.29, WeightUnit.kg, maxDecimals: 2),
        '−0,29 kg/Woche',
      );
      expect(
        formatBodyWeightTrend(0.04, WeightUnit.kg, maxDecimals: 2),
        '+0,04 kg/Woche',
      );
      expect(
        formatBodyWeightTrend(-0.51, WeightUnit.lbs, maxDecimals: 2),
        '−1,12 lbs/Woche',
      );
      expect(
        formatBodyWeightTrend(0, WeightUnit.kg, maxDecimals: 2),
        '0 kg/Woche',
      );
    });
  });
}
