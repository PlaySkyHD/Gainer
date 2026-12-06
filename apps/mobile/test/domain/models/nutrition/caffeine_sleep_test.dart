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

  test('über der Toleranz heute', () {
    final result = sentence(60, 30);
    expect(result.exceeds, isTrue);
    expect(
      result.text,
      'Zur Schlafenszeit sind voraussichtlich noch etwa 60 mg aktiv, über '
      'deiner Toleranz von 30 mg. Das kann Einschlafen und Tiefschlaf '
      'beeinträchtigen.',
    );
  });

  test('Gleichstand zählt als unter', () {
    final result = sentence(30, 30);
    expect(result.exceeds, isFalse);
    expect(
      result.text,
      'Zur Schlafenszeit voraussichtlich etwa 30 mg, unter deiner Toleranz '
      'von 30 mg.',
    );
  });

  test('vergangene Tage: rechnerisch und in der Vergangenheit', () {
    expect(
      sentence(60, 30, past: true).text,
      'Zur Schlafenszeit waren rechnerisch noch etwa 60 mg aktiv, über '
      'deiner Toleranz von 30 mg. Das konnte Einschlafen und Tiefschlaf '
      'beeinträchtigen.',
    );
    final under = sentence(20, 30, past: true);
    expect(under.exceeds, isFalse);
    expect(
      under.text,
      'Zur Schlafenszeit rechnerisch etwa 20 mg, unter deiner Toleranz von '
      '30 mg.',
    );
  });

  test('große Mengen mit Tausenderpunkt', () {
    expect(sentence(1200, 30).text, contains('etwa 1.200 mg aktiv'));
  });

  test('keine persönliche Minutenangabe in den Sätzen', () {
    for (final past in [false, true]) {
      for (final mg in [0, 30, 60]) {
        expect(sentence(mg, 30, past: past).text, isNot(contains('min')));
      }
    }
  });
}
