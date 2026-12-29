import '../../../domain/models/german_number_format.dart';
import '../../../domain/models/insights/year_review.dart';
import '../../../domain/models/training/muscles.dart';
import '../../../domain/models/training/training_schedule.dart';
import '../../../domain/models/training/workout_input.dart';
import '../../core/german_date_time.dart';
import 'year_review_view_model.dart';

const _sets = 'Sätze';

const _numberWords = [
  'null',
  'ein',
  'zwei',
  'drei',
  'vier',
  'fünf',
  'sechs',
  'sieben',
  'acht',
  'neun',
  'zehn',
  'elf',
  'zwölf',
];

/// Zahlwort bis zwölf, darüber Ziffern.
String yearNumberWord(int value) =>
    value < _numberWords.length ? _numberWords[value] : _count(value);

String _count(int value) => formatGermanNumber(value);

/// Zahl und Substantiv: „1 Stunde“, „4 Stunden“.
String _counted(int value, String one, String many) =>
    '${_count(value)} ${value == 1 ? one : many}';

String _hours(int value) => _counted(value, 'Stunde', 'Stunden');

String _capitalized(String text) => text[0].toUpperCase() + text.substring(1);

String _date(LocalDay day) => '${day.day}. ${germanMonthName(day.month)}';

/// Untertitel der Karte in der Übersicht.
String yearReviewEntrySubtitle(YearReview review) =>
    '${_counted(review.trainingDays, 'Trainingstag', 'Trainingstage')}, '
    '${yearNumberWord(review.cards.length)} Karten.';

/// Tonnen aus ganzen Zehnteln, etwa „12,3“ oder „1.310“.
String formatTonnes(int tenths) => formatGermanNumber(tenths / 10);

String formatReviewWeight(double kg, WeightUnit unit) =>
    formatGermanNumber(unit.fromKg(kg), maxDecimals: 2);

/// Überschrift, Werte und Zusatz einer Karte. [values] steht für VoiceOver,
/// was sonst nur die Grafik zeigt.
class YearCardTexts {
  const YearCardTexts({required this.headline, this.values, this.note});

  final String headline;
  final String? values;
  final String? note;

  /// Ein Element für VoiceOver.
  String get spoken => [headline, ?values, ?note].join(' ');
}

/// Texte einer Karte. [guess] gilt für die Schätzfrage.
YearCardTexts yearCardTexts(
  YearReviewCard card, {
  required int year,
  required WeightUnit unit,
  required YearGuess guess,
}) => switch (card) {
  YearDaysCard() => _daysTexts(card, year),
  YearVolumeCard() => _volumeTexts(card, guess),
  YearTimeCard() => _timeTexts(card),
  YearOrderCard() => YearCardTexts(
    headline:
        '${_count(card.matching)} von ${_count(card.pairs)} Mal kam genau '
        'das, was dran war.',
    note: 'Eine Spalte je Plan. Gestrichelt heißt übersprungen.',
  ),
  YearMusclesCard() => _musclesTexts(card),
  YearWeightsCard() => _weightsTexts(card, unit),
  YearExerciseCard() => _exerciseTexts(card, unit),
  YearSpecialDaysCard() => _specialDaysTexts(card),
  YearBodyweightCard() => _bodyweightTexts(card, unit),
  YearClosingCard() => YearCardTexts(
    headline: 'Bis nächstes Jahr.',
    values: [
      for (final figure in card.figures)
        '${yearFigureValue(figure)} ${yearFigureLabel(figure)}.',
    ].join(' '),
  ),
};

YearCardTexts _daysTexts(YearDaysCard card, int year) => YearCardTexts(
  headline: 'Dein $year begann am ${_date(card.firstDay)}.',
  note:
      '${_counted(card.rays.length, 'Trainingstag', 'Trainingstage')}. '
      'Je länger der Strahl, desto länger das Training.',
);

YearCardTexts _volumeTexts(YearVolumeCard card, YearGuess guess) {
  const question = 'Wie viel hast du bewegt?';
  if (!guess.revealed) {
    return const YearCardTexts(
      headline: question,
      note: 'Alle Gewichte des Jahres zusammen. Was schätzt du?',
    );
  }
  return YearCardTexts(
    headline: question,
    values: '${formatTonnes(card.shownTenths)} Tonnen.',
    note: [
      _comparison(card),
      _deviation(card, guess.tenths),
      if (card.bodyweightMissing)
        'Ohne Check-in fehlt dein Körpergewicht in der Summe.',
    ].join(' '),
  );
}

String _comparison(YearVolumeCard card) {
  final object = switch (card.object) {
    YearVolumeObject.elephant => 'ein Elefant',
    YearVolumeObject.blueWhale => 'ein Blauwal',
    YearVolumeObject.spaceStation => 'die Raumstation ISS',
    YearVolumeObject.eiffelTower => 'der Eiffelturm',
  };
  final ratio = card.ratio;
  final times = ratio.round();
  final amount = switch (ratio) {
    < 1.25 => 'ungefähr so viel wie',
    < 1.75 => 'etwa anderthalbmal so viel wie',
    _ when times < _numberWords.length =>
      'etwa ${yearNumberWord(times)}mal so viel wie',
    _ => 'etwa ${_count(times)}-mal so viel wie',
  };
  return 'Das ist $amount $object.';
}

String _deviation(YearVolumeCard card, int guessTenths) {
  final difference = guessTenths - card.shownTenths;
  if (difference == 0) return 'Genau getroffen.';
  return 'Du hast ${formatTonnes(guessTenths)} t getippt, also '
      '${formatTonnes(difference.abs())} t zu '
      '${difference < 0 ? 'wenig' : 'viel'}.';
}

YearCardTexts _timeTexts(YearTimeCard card) {
  final days = card.fullDays;
  final rest = card.remainingHours;
  final cardioHours = card.cardioSeconds ~/ 3600;
  final cardioMinutes = card.cardioSeconds ~/ 60;
  final cardio = switch (cardioHours) {
    > 0 => ', davon ${_hours(cardioHours)} Cardio',
    _ when cardioMinutes > 0 =>
      ', davon ${_counted(cardioMinutes, 'Minute', 'Minuten')} Cardio',
    _ => '',
  };
  final headline = switch (days) {
    0 => _hours(card.hours),
    1 => 'Ein voller Tag',
    _ => '${_capitalized(yearNumberWord(days))} volle Tage',
  };
  return YearCardTexts(
    headline: '$headline im Training.',
    note: [
      if (days > 0 && rest > 0) 'Dazu ${_hours(rest)}.',
      'Insgesamt ${_hours(card.hours)}$cardio.',
      if (card.typicalStrengthMinutes case final minutes?)
        'Ein Krafttraining dauerte meist '
            '${_counted(minutes, 'Minute', 'Minuten')}.',
    ].join(' '),
  );
}

YearCardTexts _musclesTexts(YearMusclesCard card) => YearCardTexts(
  headline: 'Am meisten ${_muscleSubject(card.top.first.muscle)} gearbeitet.',
  values:
      '${[for (final (:muscle, :sets) in card.top) '${muscle.label} ${formatMuscleSets(sets)}'].join(', ')}.',
  note: 'Hilfsmuskeln zählen je Satz halb.',
);

/// Gewichtete Sätze, etwa „40,5 Sätze“.
String formatMuscleSets(double sets) =>
    '${formatGermanNumber(sets)} ${sets == 1 ? 'Satz' : _sets}';

String _muscleSubject(Muscle muscle) => switch (muscle) {
  Muscle.chest => 'hat deine Brust',
  Muscle.frontDelts => 'hat deine vordere Schulter',
  Muscle.sideDelts => 'hat deine seitliche Schulter',
  Muscle.rearDelts => 'hat deine hintere Schulter',
  Muscle.rotatorCuff => 'hat deine Rotatorenmanschette',
  Muscle.biceps => 'hat dein Bizeps',
  Muscle.triceps => 'hat dein Trizeps',
  Muscle.forearms => 'haben deine Unterarme',
  Muscle.abs => 'hat dein Bauch',
  Muscle.obliques => 'haben deine seitlichen Bauchmuskeln',
  Muscle.lats => 'hat dein Latissimus',
  Muscle.traps => 'hat dein oberer Rücken',
  Muscle.lowerBack => 'hat dein unterer Rücken',
  Muscle.glutes => 'hat dein Gesäß',
  Muscle.quads => 'hat dein Quadrizeps',
  Muscle.hamstrings => 'hat dein Beinbeuger',
  Muscle.adductors => 'haben deine Adduktoren',
  Muscle.calves => 'haben deine Waden',
};

YearCardTexts _weightsTexts(YearWeightsCard card, WeightUnit unit) =>
    YearCardTexts(
      headline:
          'Bei ${_count(card.exerciseCount)} Übungen liegt jetzt mehr drauf.',
      values: [
        for (final row in card.rows)
          '${row.name} von ${formatReviewWeight(row.fromKg, unit)} auf '
              '${formatReviewWeight(row.toKg, unit)} ${unit.label}.',
      ].join(' '),
      note: 'Gewicht im schwersten Satz, erstes gegen letztes Training.',
    );

YearCardTexts _exerciseTexts(YearExerciseCard card, WeightUnit unit) =>
    YearCardTexts(
      headline:
          '${card.name} mit ${formatReviewWeight(card.weightKg, unit)} '
          '${unit.label}. Erst ${_count(card.repetitions.first)} Mal, '
          'jetzt ${_count(card.repetitions.last)}.',
      values: 'Je Training ${card.repetitions.map(_count).join(', ')}.',
      note: 'Ein Stapel je Training, eine Scheibe je Wiederholung.',
    );

YearCardTexts _specialDaysTexts(YearSpecialDaysCard card) {
  final occasion = switch (card) {
    YearSpecialDaysCard(christmas: true, days: [final only]) =>
      'Der ${_date(only.day)}',
    YearSpecialDaysCard(christmas: true) => 'Weihnachten',
    _ => 'Feiertag',
  };
  return YearCardTexts(
    headline: '$occasion? Du warst da.',
    values: [
      for (final day in card.days)
        '${_date(day.day)}: ${day.title}, ${specialDayAmount(day)}.',
    ].join(' '),
  );
}

/// „18 Sätze“ oder „40 Minuten Cardio“.
String specialDayAmount(YearSpecialDay day) => switch (day.sets) {
  final sets? => _counted(sets, 'Satz', _sets),
  null => '${_counted(day.cardioMinutes ?? 0, 'Minute', 'Minuten')} Cardio',
};

YearCardTexts _bodyweightTexts(YearBodyweightCard card, WeightUnit unit) {
  final change = formatGermanNumber(unit.fromKg(card.changeKg.abs()));
  final direction = card.changeKg < 0 ? 'leichter' : 'schwerer';
  return YearCardTexts(
    headline:
        'Du bist $change ${unit.label} $direction als im '
        '${germanMonthName(card.points.first.day.month)}.',
    note: 'Diese Karte siehst nur du, sie kommt nie aufs geteilte Bild.',
  );
}

/// Zahl der Abschlusskarte.
String yearFigureValue(YearFigure figure) => switch (figure.kind) {
  YearFigureKind.tonnes => '${formatTonnes(figure.value)} t',
  YearFigureKind.order =>
    '${_count(figure.value)} von ${_count(figure.total ?? 0)}',
  _ => _count(figure.value),
};

/// Beschriftung unter [yearFigureValue].
String yearFigureLabel(YearFigure figure) => switch (figure.kind) {
  YearFigureKind.tonnes => 'bewegt',
  YearFigureKind.hours => 'Stunden trainiert',
  YearFigureKind.weeksInARow => 'Wochen am Stück',
  YearFigureKind.order => 'in Reihenfolge',
  YearFigureKind.trainingDays => 'Trainingstage',
  YearFigureKind.sets => figure.value == 1 ? 'Satz' : _sets,
  YearFigureKind.cardioHours =>
    figure.value == 1 ? 'Stunde Cardio' : 'Stunden Cardio',
};
