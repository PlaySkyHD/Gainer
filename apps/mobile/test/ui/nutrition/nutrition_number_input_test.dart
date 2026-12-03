import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/ui/features/nutrition/nutrition_number_input.dart';

void main() {
  group('parseNutritionInput', () {
    for (final (input, expected) in [
      ('2.400', 2400.0),
      ('12.345.678', 12345678.0),
      ('1.234,5', 1234.5),
      ('2,5', 2.5),
      ('82,4', 82.4),
      ('82.4', 82.4),
      ('1.5', 1.5),
      ('100', 100.0),
      (' 2 400 ', 2400.0),
      // Eine führende Null ist kein Tausenderblock: „0.250“ sind 0,25.
      ('0.250', 0.25),
      ('1.250', 1250.0),
    ]) {
      test('reads "$input" as $expected', () {
        expect(parseNutritionInput(input), expected);
      });
    }

    for (final input in ['', '  ', 'abc', '2,4,0']) {
      test('rejects "$input"', () {
        expect(parseNutritionInput(input), isNull);
      });
    }
  });

  test('formatNutritionInput groups thousands and keeps the comma', () {
    expect(formatNutritionInput(2400), '2.400');
    expect(formatNutritionInput(2610), '2.610');
    expect(formatNutritionInput(82.4), '82,4');
    expect(formatNutritionInput(100), '100');
    expect(formatNutritionInput(1234.56), '1.234,56');
  });

  test('formatted input reads back to the same value', () {
    for (final value in [0.5, 60.0, 999.0, 2400.0, 2610.0, 1234.5, 12000.0]) {
      expect(parseNutritionInput(formatNutritionInput(value)), value);
    }
  });
}
