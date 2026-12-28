import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/domain/models/insights/year_review.dart';
import 'package:gainer_mobile/domain/models/training/muscles.dart';
import 'package:gainer_mobile/domain/models/training/training_schedule.dart';
import 'package:gainer_mobile/domain/models/training/workout_input.dart';
import 'package:gainer_mobile/ui/features/year_review/year_review_texts.dart';
import 'package:gainer_mobile/ui/features/year_review/year_review_view_model.dart';

YearCardTexts _texts(
  YearReviewCard card, {
  YearGuess? guess,
  WeightUnit unit = WeightUnit.kg,
}) => yearCardTexts(card, year: 2026, unit: unit, guess: guess ?? YearGuess(0));

YearTimeCard _time(double hours, {double cardioMinutes = 0}) => YearTimeCard(
  totalSeconds: hours * 3600,
  cardioSeconds: cardioMinutes * 60,
  typicalStrengthMinutes: null,
);

YearSpecialDay _day(int month, int day) => (
  day: LocalDay(2026, month, day),
  title: 'Push',
  sets: 1,
  cardioMinutes: null,
);

void main() {
  test('Abweichung entsteht aus den angezeigten Werten', () {
    const card = YearVolumeCard(volumeKg: 310400);
    String note(int tenths) =>
        _texts(card, guess: YearGuess(tenths)..revealed = true).note!;

    expect(note(2500), endsWith('Du hast 250 t getippt, also 60 t zu wenig.'));
    expect(note(3500), endsWith('Du hast 350 t getippt, also 40 t zu viel.'));
    expect(note(3100), endsWith('Genau getroffen.'));
  });

  test('fehlendes Körpergewicht steht erst nach dem Auflösen dabei', () {
    const card = YearVolumeCard(volumeKg: 310000, bodyweightMissing: true);
    const hint = 'Ohne Check-in fehlt dein Körpergewicht in der Summe.';

    expect(_texts(card).spoken, isNot(contains(hint)));
    expect(
      _texts(card, guess: YearGuess(3100)..revealed = true).note,
      endsWith('Genau getroffen. $hint'),
    );
  });

  test('vor dem Auflösen verrät kein Text das Volumen', () {
    final texts = _texts(const YearVolumeCard(volumeKg: 310000));

    expect(texts.spoken, isNot(contains('310')));
  });

  test(
    'Vergleich wechselt an 1,25 und 1,75 und nennt danach das Vielfache',
    () {
      String note(double tonnes) => _texts(
        YearVolumeCard(volumeKg: tonnes * 1000),
        guess: YearGuess(0)..revealed = true,
      ).note!;

      expect(
        note(7.4),
        startsWith('Das ist ungefähr so viel wie ein Elefant.'),
      );
      expect(note(7.5), startsWith('Das ist etwa anderthalbmal so viel wie'));
      expect(note(10.5), startsWith('Das ist etwa zweimal so viel wie'));
      expect(note(120), startsWith('Das ist etwa 20-mal so viel wie'));
    },
  );

  test('Zeit: Stunden, ein voller Tag und mehrere', () {
    expect(_texts(_time(23.9)).headline, '23 Stunden im Training.');
    expect(_texts(_time(24)).headline, 'Ein voller Tag im Training.');
    expect(_texts(_time(24)).note, 'Insgesamt 24 Stunden.');
    expect(_texts(_time(73)).headline, 'Drei volle Tage im Training.');
    expect(
      _texts(_time(73, cardioMinutes: 40)).note,
      'Dazu 1 Stunde. Insgesamt 73 Stunden, davon 40 Minuten Cardio.',
    );
  });

  test('besondere Tage: Weihnachten, einzelner Tag und Feiertag', () {
    String headline(bool christmas, List<YearSpecialDay> days) =>
        _texts(YearSpecialDaysCard(christmas: christmas, days: days)).headline;

    expect(headline(true, [_day(12, 25)]), startsWith('Der 25. Dezember?'));
    expect(
      headline(true, [_day(12, 24), _day(12, 26)]),
      startsWith('Weihnachten?'),
    );
    expect(headline(false, [_day(5, 1)]), startsWith('Feiertag?'));
  });

  test('Gewichte folgen der Einheit, Tonnen bleiben metrisch', () {
    final change = _texts(
      YearBodyweightCard(
        changeKg: -1,
        points: [(day: LocalDay(2026, 3, 1), weightKg: 80)],
      ),
      unit: WeightUnit.lbs,
    );
    expect(change.headline, 'Du bist 2,2 lbs leichter als im März.');
    expect(
      yearFigureValue((kind: YearFigureKind.tonnes, value: 123, total: null)),
      '12,3 t',
    );
  });

  test('Muskeln in der Mehrzahl', () {
    final texts = _texts(
      const YearMusclesCard(top: [(muscle: Muscle.calves, sets: 12.5)]),
    );

    expect(texts.headline, 'Am meisten haben deine Waden gearbeitet.');
  });
}
