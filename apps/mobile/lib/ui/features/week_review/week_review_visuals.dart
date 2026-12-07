import 'dart:math' as math;

import '../../../domain/models/german_number_format.dart';
import '../../../domain/models/insights/week_review.dart';
import '../../../domain/models/training/training_schedule.dart';
import '../../../domain/models/training/workout_input.dart';
import '../../core/german_date_time.dart';
import '../training/training_statistics_view_model.dart'
    show formatStatisticsWeight;

/// Bereich einer Kachel, eines Abschnitts oder einer Streifenzeile; bestimmt
/// das Icon.
enum WeekReviewArea {
  training,
  volume,
  nutrition,
  calories,
  protein,
  weight,
  cardio,
  steps,
  water,
}

/// Form einer Zelle im Tagesstreifen. Die Form trägt die Information, die
/// Farbe nur die Stufe: [filled] in Akzent (Stufe 1–4), [outline] hohl
/// (Ziel verfehlt), [neutral] grau gefüllt (kein Ziel), [empty] blasser Rand
/// (nicht erfasst bzw. kein Training).
enum WeekReviewCellShape { filled, outline, neutral, empty }

/// Zelle des Tagesstreifens; [level] 1–4 nur bei [WeekReviewCellShape.filled].
typedef WeekReviewCell = ({WeekReviewCellShape shape, int level});

/// Zeile des Tagesstreifens mit sieben Zellen Montag bis Sonntag.
typedef WeekReviewStripRow = ({
  WeekReviewArea area,
  String label,
  List<WeekReviewCell> cells,
});

const _empty = (shape: WeekReviewCellShape.empty, level: 0);
const _full = (shape: WeekReviewCellShape.filled, level: 4);

/// Spaltenköpfe des Streifens, Montag zuerst.
const weekReviewWeekdayLetters = ['M', 'D', 'M', 'D', 'F', 'S', 'S'];

/// Heatmap-Stufe 1–4 relativ zum höchsten Wert [max] der Woche; null ohne
/// Wert (leere Zelle). Bei `max = 0` steht jeder Wert in Stufe 1.
int? weekReviewLevel(int? value, int max) {
  if (value == null) return null;
  if (max <= 0) return 1;
  return (4 * value / max).ceil().clamp(1, 4);
}

/// Zelle eines Zielstatus; null heißt nicht erfasst.
WeekReviewCell weekReviewTargetCell(WeekReviewTargetStatus? status) =>
    switch (status) {
      WeekReviewTargetStatus.hit => _full,
      WeekReviewTargetStatus.missed => (
        shape: WeekReviewCellShape.outline,
        level: 0,
      ),
      WeekReviewTargetStatus.noTarget => (
        shape: WeekReviewCellShape.neutral,
        level: 0,
      ),
      null => _empty,
    };

List<WeekReviewCell> _heatmap(List<int?> values) {
  final max = values.whereType<int>().fold(0, math.max);
  return [
    for (final value in values)
      switch (weekReviewLevel(value, max)) {
        final level? => (shape: WeekReviewCellShape.filled, level: level),
        null => _empty,
      },
  ];
}

/// Hat die Rückschau genau sieben Tage? Kann die App die Woche nicht lesen,
/// ist die Liste leer (#754); dann entfällt der Streifen.
bool weekReviewHasDays(WeekReview review) => review.days.length == 7;

/// Zeile Training: gefüllt an Tagen mit Training.
WeekReviewStripRow weekReviewTrainingRow(WeekReview review) => (
  area: WeekReviewArea.training,
  label: 'Training',
  cells: [for (final day in review.days) day.workouts > 0 ? _full : _empty],
);

/// Zeilen des Streifens in fester Reihenfolge; Zeilen eines Bereichs ohne
/// Daten in der Woche entfallen, ohne sieben Tage alle.
List<WeekReviewStripRow> weekReviewStripRows(WeekReview review) {
  if (!weekReviewHasDays(review)) return const [];
  final days = review.days;
  return [
    if (review.training != null) weekReviewTrainingRow(review),
    if (review.nutrition != null) ...[
      (
        area: WeekReviewArea.calories,
        label: 'Kalorien',
        cells: [for (final day in days) weekReviewTargetCell(day.calories)],
      ),
      (
        area: WeekReviewArea.protein,
        label: 'Protein',
        cells: [for (final day in days) weekReviewTargetCell(day.protein)],
      ),
    ],
    if (review.steps != null)
      (
        area: WeekReviewArea.steps,
        label: 'Schritte',
        cells: _heatmap([for (final day in days) day.steps]),
      ),
    if (review.cardio != null)
      (
        area: WeekReviewArea.cardio,
        label: 'Cardio',
        cells: _heatmap([for (final day in days) day.cardioMinutes]),
      ),
  ];
}

/// Kachel der Karte „Deine Woche“: Leitzahl [value], Beschriftung [label],
/// optional Skala [progress] (Anteil am Ziel) und Zusatz [detail].
typedef WeekReviewTile = ({
  WeekReviewArea area,
  String value,
  String label,
  double? progress,
  String? detail,
});

/// Kacheln in fester Reihenfolge Training, Volumen, Ernährung, Gewicht;
/// fehlende Bereiche entfallen.
List<WeekReviewTile> weekReviewTiles(WeekReview review, WeightUnit unit) => [
  if (review.training case final training?) ...[
    _trainingTile(training),
    _volumeTile(training, unit),
  ],
  if (review.nutrition case final nutrition?) _nutritionTile(nutrition),
  if (review.weight case final weight?) _weightTile(weight, unit),
];

/// „3/4“ bzw. ohne Nenner „3“.
String weekReviewRatio(int count, int? of) =>
    of == null ? '$count' : '$count/$of';

double? _ratio(int count, int? of) => of == null || of <= 0 ? null : count / of;

WeekReviewTile _trainingTile(WeekReviewTraining training) => (
  area: WeekReviewArea.training,
  value: weekReviewRatio(training.trainingDays, training.weeklyGoal),
  label: training.trainingDays == 1 ? 'Trainingstag' : 'Trainingstage',
  progress: _ratio(training.trainingDays, training.weeklyGoal),
  detail: null,
);

WeekReviewTile _volumeTile(WeekReviewTraining training, WeightUnit unit) {
  final records = training.records.length;
  final change = training.volumeChangePercent;
  return (
    area: WeekReviewArea.volume,
    value: change == null
        ? formatStatisticsWeight(training.volumeKg, unit)
        : weekReviewPercentChange(change),
    label: switch (change) {
      null => 'Volumen',
      0 => 'Volumen wie Vorwoche',
      _ => 'Volumen zur Vorwoche',
    },
    progress: null,
    detail: switch (records) {
      0 => null,
      1 => '1 neuer Rekord',
      _ => '$records neue Rekorde',
    },
  );
}

/// Änderung in Prozent mit Pfeil und Vorzeichen: „↑ +12 %“, „↓ −5 %“, „=“.
String weekReviewPercentChange(int change) => switch (change) {
  0 => '=',
  > 0 => '↑ +$change %',
  _ => '↓ −${-change} %',
};

WeekReviewTile _nutritionTile(WeekReviewNutrition nutrition) {
  final targetDays = nutrition.caloriesTargetDays;
  if (targetDays == 0) {
    return (
      area: WeekReviewArea.nutrition,
      value: weekReviewRatio(nutrition.loggedDays, 7),
      label: 'Tage erfasst',
      progress: null,
      detail: _proteinDetail(nutrition),
    );
  }
  return (
    area: WeekReviewArea.nutrition,
    value: weekReviewRatio(nutrition.caloriesHitDays, targetDays),
    label: 'Kalorienziel getroffen',
    progress: _ratio(nutrition.caloriesHitDays, targetDays),
    detail: _proteinDetail(nutrition),
  );
}

String? _proteinDetail(WeekReviewNutrition nutrition) =>
    nutrition.proteinTargetDays > 0
    ? 'Protein ${weekReviewRatio(nutrition.proteinHitDays, nutrition.proteinTargetDays)}'
    : null;

WeekReviewTile _weightTile(WeekReviewWeight weight, WeightUnit unit) => (
  area: WeekReviewArea.weight,
  value: formatStatisticsWeight(weight.averageWeightKg, unit),
  label: 'Ø Gewicht',
  progress: null,
  detail: switch (weight.changeKg) {
    final change? => weekReviewWeightTrend(change, unit),
    null => null,
  },
);

/// Gewichtsänderung mit Pfeil: „↓ −0,4 kg“, „↑ +0,2 kg“ oder „unverändert“.
String weekReviewWeightTrend(double changeKg, WeightUnit unit) {
  final shown = weekReviewWeightChange(changeKg, unit);
  if (shown == 0) return 'unverändert';
  final (arrow, sign) = changeKg > 0 ? ('↑', '+') : ('↓', '−');
  return '$arrow $sign${formatGermanNumber(shown)} ${unit.label}';
}

/// Wochentage mit Training für VoiceOver: „Training am Montag, Mittwoch und
/// Freitag.“; leer ohne Trainingstag oder ohne Tageswerte.
String weekReviewTrainingDaysSpoken(WeekReview review) {
  if (review.training == null || !weekReviewHasDays(review)) return '';
  final names = [
    for (final day in review.days)
      if (day.workouts > 0) germanWeekdayName(day.date.weekday),
  ];
  if (names.isEmpty) return '';
  final list = names.length == 1
      ? names.single
      : '${names.sublist(0, names.length - 1).join(', ')} und ${names.last}';
  return 'Training am $list.';
}

/// VoiceOver-Label der Karte: Titel, Zeitraum, Sätze (sonst [fallback]) und
/// Trainingstage.
String weekReviewCardLabel({
  required String spokenPeriod,
  required List<String> summary,
  required String fallback,
  required WeekReview review,
}) {
  final text = summary.isEmpty ? fallback : summary.join(' ');
  final days = weekReviewTrainingDaysSpoken(review);
  return [
    'Deine Woche, $spokenPeriod, $text',
    if (days.isNotEmpty) days,
  ].join(' ');
}

/// Text eines Tages ohne Daten.
const weekReviewNoEntries = 'Keine Einträge';

String _workouts(int count) => count == 1 ? '1 Training' : '$count Trainings';

String? _goalSuffix(WeekReviewTargetStatus? status) => switch (status) {
  WeekReviewTargetStatus.hit => 'Ziel getroffen',
  WeekReviewTargetStatus.missed => 'Ziel verfehlt',
  _ => null,
};

String _withGoal(String value, WeekReviewTargetStatus? status) =>
    switch (_goalSuffix(status)) {
      final suffix? => '$value ($suffix)',
      null => value,
    };

/// Sichtbare Werte eines Tages, ohne Datum; leer ohne Daten.
List<String> _dayParts(WeekReviewDay day) => [
  if (day.workouts > 0) _workouts(day.workouts),
  if (day.kilocalories case final kcal?)
    _withGoal('${formatGermanNumber(kcal)} kcal', day.calories),
  if (day.proteinGrams case final protein?)
    _withGoal('${formatGermanNumber(protein)} g Protein', day.protein)
  else if (day.protein == WeekReviewTargetStatus.missed)
    'Proteinziel verfehlt',
  if (day.steps case final steps?) '${formatGermanNumber(steps)} Schritte',
  if (day.cardioMinutes case final minutes?) '$minutes min Cardio',
];

/// Detailzeile eines gewählten Tages: „Mo., 23. Nov. · 1 Training ·
/// 2.310 kcal (Ziel getroffen)“, ohne Daten „Mo., 23. Nov. · Keine Einträge“.
String weekReviewDayText(WeekReviewDay day, {required LocalDay today}) {
  final parts = _dayParts(day);
  final date = formatGermanWeekdayDate(
    day.date.toDateTime(),
    today: today.toDateTime(),
  );
  return [
    date,
    if (parts.isEmpty) weekReviewNoEntries else ...parts,
  ].join(' · ');
}

String? _spokenGoal(String name, WeekReviewTargetStatus? status) =>
    switch (status) {
      WeekReviewTargetStatus.hit => '${name}ziel getroffen',
      WeekReviewTargetStatus.missed => '${name}ziel verfehlt',
      _ => null,
    };

/// VoiceOver-Text einer Tagesspalte: „Montag, 23. November: 1 Training,
/// 2.310 Kilokalorien, Kalorienziel getroffen, 8.432 Schritte“.
String weekReviewDaySpoken(WeekReviewDay day, {required LocalDay today}) {
  final parts = [
    if (day.workouts > 0) _workouts(day.workouts),
    if (day.kilocalories case final kcal?)
      '${formatGermanNumber(kcal)} Kilokalorien',
    ?_spokenGoal('Kalorien', day.calories),
    if (day.proteinGrams case final protein?)
      '${formatGermanNumber(protein)} Gramm Protein',
    ?_spokenGoal('Protein', day.protein),
    if (day.steps case final steps?) '${formatGermanNumber(steps)} Schritte',
    if (day.cardioMinutes case final minutes?)
      '$minutes ${minutes == 1 ? 'Minute' : 'Minuten'} Cardio',
  ];
  final date = formatGermanLongDate(
    day.date.toDateTime(),
    today: today.toDateTime(),
  );
  return '$date: ${parts.isEmpty ? 'keine Einträge' : parts.join(', ')}';
}
