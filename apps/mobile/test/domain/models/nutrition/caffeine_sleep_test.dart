import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/domain/models/nutrition/caffeine_sleep.dart';

void main() {
  CaffeineBedtimeSentence sentence(
    int mg,
    int tolerance, {
    bool past = false,
  }) => caffeineBedtimeSentence(
    milligrams: mg,
    toleranceMilligrams: tolerance,
    past: past,
  );

  test(
    'erst über der Toleranz gilt als zu viel, Gleichstand zählt als unter',
    () {
      expect(sentence(31, 30).exceeds, isTrue);
      expect(sentence(30, 30).exceeds, isFalse);
      expect(sentence(29, 30).exceeds, isFalse);
      expect(sentence(60, 30, past: true).exceeds, isTrue);
      expect(sentence(20, 30, past: true).exceeds, isFalse);
    },
  );
}
