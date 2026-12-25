import 'package:flutter/cupertino.dart';

import '../../../domain/models/training/training_analysis.dart';
import '../../../domain/models/training/training_statistics.dart';
import '../../../domain/models/training/workout_input.dart';
import '../../../domain/models/training/workout_model.dart';
import '../../core/components/components.dart';
import '../../core/german_date_time.dart';
import '../../core/theme.dart';
import 'timed_values_format.dart';
import 'training_analysis_screen.dart' show recommendationLabel;
import 'training_format.dart';

/// Name einer Übung im Training zu ihrer `sourceExerciseId`.
typedef ExerciseNameOf = String Function(String sourceExerciseId);

/// Empfehlung für das nächste Training einer Übung.
typedef ExerciseOutlook = ({
  String sourceExerciseId,
  TrainingRecommendation recommendation,
});

String _spokenRepetitions(int count) =>
    '${formatCount(count)} ${count == 1 ? 'Wiederholung' : 'Wiederholungen'}';

/// Gewicht in der Kontoeinheit, wie es auf dem Bildschirm steht. Die
/// Änderung rechnet mit diesen Zahlen, damit sie zur Anzeige passt.
double _shownWeight(ComparedSet set, WeightUnit unit) => unit == WeightUnit.kg
    ? set.weightKg
    : shownLoad(set.set.effectiveWeightKg, unit);

/// „130 kg × 6“; ohne effektives Gewicht „6 Wdh.“.
SpokenText _setValues(ComparedSet set, WeightUnit unit) {
  final weight = _shownWeight(set, unit);
  if (weight <= 0) {
    return (
      text: '${formatCount(set.repetitions)} Wdh.',
      spoken: _spokenRepetitions(set.repetitions),
    );
  }
  return _weightTimes(formatShownNumber(weight), unit, set.repetitions);
}

SpokenText _weightTimes(String weight, WeightUnit unit, int repetitions) => (
  text: '$weight ${unit.label} × $repetitions',
  spoken: '$weight ${spokenWeightUnit(unit)} mal $repetitions',
);

/// „↑ +5 kg“, „↓ +5 kg · −4 Wdh.“ oder „= gleich“; `null`, wenn die beiden
/// Trainings nicht vergleichbar sind.
SpokenText? _changeValues(
  ExerciseComparison comparison,
  PreviousBest previous,
  WeightUnit unit,
) {
  final repetitions = comparison.repetitionsChange;
  final trend = comparison.trend;
  if (repetitions == null || trend == null) return null;
  final weight = roundToTwoDecimals(
    _shownWeight(comparison.best, unit) - _shownWeight(previous.best, unit),
  );
  if (weight == 0 && repetitions == 0) {
    return _unchanged;
  }
  return _withArrow(trend, [
    if (weight != 0) _signed(weight, _shownText(weight.abs(), unit)),
    if (repetitions != 0)
      _signed(repetitions, (
        text: '${formatCount(repetitions.abs())} Wdh.',
        spoken: _spokenRepetitions(repetitions.abs()),
      )),
  ]);
}

/// Wie [_changeValues] für Sätze auf Zeit oder Strecke: „↑ +10 s“.
SpokenText? _timedChangeValues(
  TimedComparison comparison,
  PreviousTimedBest previous,
  WeightUnit unit,
) {
  final trend = comparison.trend;
  if (trend == null) return null;
  final load = roundToTwoDecimals(
    shownLoad(comparison.best.values.loadKg ?? 0, unit) -
        shownLoad(previous.best.values.loadKg ?? 0, unit),
  );
  final distance = comparison.distanceChangeMeters ?? 0;
  final duration = comparison.durationChangeSeconds ?? 0;
  final parts = [
    if (load != 0) _signed(load, _shownText(load.abs(), unit)),
    if (distance != 0) _signed(distance, distanceText(distance.abs())),
    if (duration != 0) _signed(duration, durationText(duration.abs())),
  ];
  return parts.isEmpty ? _unchanged : _withArrow(trend, parts);
}

const SpokenText _unchanged = (text: '= gleich', spoken: 'gleich');

SpokenText _shownText(double value, WeightUnit unit) => (
  text: '${formatShownNumber(value)} ${unit.label}',
  spoken: '${formatShownNumber(value)} ${spokenWeightUnit(unit)}',
);

SpokenText _signed(num change, SpokenText amount) => (
  text: '${change < 0 ? '−' : '+'}${amount.text}',
  spoken: '${amount.spoken} ${change < 0 ? 'weniger' : 'mehr'}',
);

SpokenText _withArrow(ComparisonTrend trend, List<SpokenText> parts) {
  final joined = joinSpoken(parts);
  final arrow = switch (trend) {
    ComparisonTrend.up => '↑ ',
    ComparisonTrend.down => '↓ ',
    ComparisonTrend.same => '',
  };
  return (text: '$arrow${joined.text}', spoken: joined.spoken);
}

/// „10. Oktober“, in einem anderen Jahr als [reference] mit Jahr.
String _spokenDate(DateTime value, DateTime reference) {
  final local = value.toLocal();
  final year = local.year == reference.toLocal().year ? '' : ' ${local.year}';
  return '${local.day}. ${germanMonthName(local.month)}$year';
}

/// Karte „Im Vergleich zum letzten Mal“: je Übung der beste Satz, darunter
/// der des letzten Trainings mit dieser Übung und die Änderung (#1149).
class SummaryComparisonCard extends StatelessWidget {
  const SummaryComparisonCard({
    required this.summary,
    required this.exerciseIds,
    required this.nameOf,
    required this.unit,
    required this.startedAtUtc,
    super.key,
  });

  /// Vergleiche in Wiederholungen und auf Zeit oder Strecke (#1189).
  final TrainingSummary summary;

  /// Übungen in der Reihenfolge des Trainings.
  final Iterable<String> exerciseIds;
  final ExerciseNameOf nameOf;
  final WeightUnit unit;

  /// Start dieses Trainings; das Datum des Vorwerts nennt ein anderes Jahr.
  final DateTime startedAtUtc;

  @override
  Widget build(BuildContext context) => GainerCard(
    key: const ValueKey('summary-comparison'),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const GainerSectionTitle('Im Vergleich zum letzten Mal'),
        for (final row in _rows()) ...[
          const SizedBox(height: GainerSpacing.s),
          row,
        ],
      ],
    ),
  );

  /// Je Übung zuerst der Vergleich in Wiederholungen, dann auf Zeit oder
  /// Strecke.
  List<Widget> _rows() => [
    for (final id in {...exerciseIds}) ...[
      for (final comparison in summary.comparisons)
        if (comparison.sourceExerciseId == id) _row(comparison),
      for (final comparison in summary.timedComparisons)
        if (comparison.sourceExerciseId == id) _timedRow(comparison),
    ],
  ];

  Widget _row(ExerciseComparison comparison) {
    final id = comparison.sourceExerciseId;
    final previous = comparison.previous;
    return _SummaryRow(
      key: ValueKey('summary-comparison-$id'),
      name: nameOf(id),
      value: _setValues(comparison.best, unit),
      detail: previous == null
          ? null
          : _last(_setValues(previous.best, unit), previous.startedAtUtc),
      detailValue: previous == null
          ? _firstTime
          : _changeValues(comparison, previous, unit),
      // Ein Rückgang bleibt neutral; Pfeil und Vorzeichen nennen ihn.
      emphasizeDetailValue: comparison.trend == ComparisonTrend.up,
    );
  }

  Widget _timedRow(TimedComparison comparison) {
    final id = comparison.sourceExerciseId;
    final values = comparison.best.values;
    final previous = comparison.previous;
    return _SummaryRow(
      key: ValueKey(
        'summary-comparison-$id-'
        '${values.measure == SetMeasure.carry ? 'carry' : 'duration'}',
      ),
      name: nameOf(id),
      value: timedValuesText(values, unit),
      detail: previous == null
          ? null
          : _last(
              timedValuesText(previous.best.values, unit),
              previous.startedAtUtc,
            ),
      detailValue: previous == null
          ? _firstTime
          : _timedChangeValues(comparison, previous, unit),
      emphasizeDetailValue: comparison.trend == ComparisonTrend.up,
    );
  }

  static const SpokenText _firstTime = (
    text: 'erstes Mal',
    spoken: 'erstes Mal',
  );

  /// „zuletzt 125 kg × 6 · 10. Okt.“
  SpokenText _last(SpokenText before, DateTime at) => (
    text:
        'zuletzt ${before.text} · ${formatGermanDate(at, today: startedAtUtc)}',
    spoken: 'zuletzt ${before.spoken} am ${_spokenDate(at, startedAtUtc)}',
  );
}

/// Karte „NÄCHSTES MAL“ mit der Empfehlung der Trainingsanalyse je Übung.
class SummaryOutlookCard extends StatelessWidget {
  const SummaryOutlookCard({
    required this.outlook,
    required this.nameOf,
    required this.unit,
    super.key,
  });

  final List<ExerciseOutlook> outlook;
  final ExerciseNameOf nameOf;
  final WeightUnit unit;

  @override
  Widget build(BuildContext context) => GainerCard(
    key: const ValueKey('summary-outlook'),
    header: const GainerPanelHeader(kennung: 'Nächstes Mal'),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (index, item) in outlook.indexed) ...[
          if (index > 0) const SizedBox(height: GainerSpacing.s),
          _row(item),
        ],
      ],
    ),
  );

  Widget _row(ExerciseOutlook item) {
    final recommendation = item.recommendation;
    final weight = recommendation.suggestedWeightKg;
    final repetitions = recommendation.suggestedRepetitions;
    final label = recommendationLabel(recommendation.kind);
    return _SummaryRow(
      key: ValueKey('summary-outlook-${item.sourceExerciseId}'),
      name: nameOf(item.sourceExerciseId),
      value: weight == null || repetitions == null
          ? null
          : _weightTimes(formatWeight(weight, unit), unit, repetitions),
      detail: (text: label, spoken: label),
    );
  }
}

/// Übung mit Wert rechts, darunter Zusatz und dessen Wert; ab Textgröße 1,5
/// alles untereinander. VoiceOver liest die Zeile als ein Element.
class _SummaryRow extends StatelessWidget {
  const _SummaryRow({
    required this.name,
    this.value,
    this.detail,
    this.detailValue,
    this.emphasizeDetailValue = false,
    super.key,
  });

  /// Ab dieser Textgröße stehen Werte unter dem Übungsnamen.
  static const stackFrom = 1.5;

  final String name;
  final SpokenText? value;
  final SpokenText? detail;
  final SpokenText? detailValue;
  final bool emphasizeDetailValue;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final stacked = MediaQuery.textScalerOf(context).scale(1) >= stackFrom;
    const figures = [FontFeature.tabularFigures()];
    final title = GainerTypography.label.copyWith(color: colors.primaryText);
    final secondary = GainerTypography.footnote.copyWith(
      color: colors.secondaryText,
      fontFeatures: figures,
    );
    return Semantics(
      container: true,
      excludeSemantics: true,
      label: [
        name,
        ?value?.spoken,
        ?detail?.spoken,
        ?detailValue?.spoken,
      ].join(', '),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _Line(
            stacked: stacked,
            left: name,
            leftStyle: title,
            right: value?.text,
            rightStyle: title.copyWith(
              fontWeight: FontWeight.w600,
              fontFeatures: figures,
            ),
          ),
          const SizedBox(height: GainerSpacing.xxs),
          _Line(
            stacked: stacked,
            left: detail?.text,
            leftStyle: secondary,
            right: detailValue?.text,
            rightStyle: emphasizeDetailValue
                ? secondary.copyWith(
                    color: colors.primaryText,
                    fontWeight: FontWeight.w600,
                  )
                : secondary,
          ),
        ],
      ),
    );
  }
}

/// Text links und Wert rechts, [stacked] untereinander. Beide brechen um,
/// nichts wird gekürzt.
class _Line extends StatelessWidget {
  const _Line({
    required this.stacked,
    required this.left,
    required this.leftStyle,
    required this.right,
    required this.rightStyle,
  });

  final bool stacked;
  final String? left;
  final TextStyle leftStyle;
  final String? right;
  final TextStyle rightStyle;

  @override
  Widget build(BuildContext context) {
    final start = left;
    final end = right;
    if (stacked) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (start != null) Text(start, style: leftStyle),
          if (end != null) Text(end, style: rightStyle),
        ],
      );
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(flex: 3, child: Text(start ?? '', style: leftStyle)),
        if (end != null) ...[
          const SizedBox(width: GainerSpacing.xs),
          Expanded(
            flex: 2,
            child: Text(end, textAlign: TextAlign.end, style: rightStyle),
          ),
        ],
      ],
    );
  }
}

/// Neue Rekorde einer Übung in einer Karte: „Kniebeugen · neuer Rekord“,
/// darunter die Arten in der Reihenfolge von [RecordKind].
class SummaryRecordCard extends StatelessWidget {
  const SummaryRecordCard({
    required this.name,
    required this.records,
    required this.unit,
    super.key,
  });

  final String name;

  /// Rekorde dieser Übung in der Reihenfolge von [RecordKind].
  final List<NewRecord> records;
  final WeightUnit unit;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    return GainerCard(
      child: Semantics(
        container: true,
        excludeSemantics: true,
        label: [
          name,
          'neuer Rekord',
          for (final record in records) _recordText(record).spoken,
        ].join(', '),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(CupertinoIcons.star_fill, size: 20, color: colors.accent),
            const SizedBox(width: GainerSpacing.xs),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    '$name · neuer Rekord',
                    style: GainerTypography.label.copyWith(
                      color: colors.primaryText,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: GainerSpacing.xxs),
                  Text(
                    records
                        .map((record) => _recordText(record).text)
                        .join(' · '),
                    style: GainerTypography.footnote.copyWith(
                      color: colors.secondaryText,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  SpokenText _recordText(NewRecord record) {
    final value = record.value;
    return switch (record.kind) {
      // Gerundet wie im Vergleich darüber: 13,325 kg liegen als double darunter.
      RecordKind.maxWeight ||
      RecordKind.maxLoad => _labeled('Gewicht', loadText(value, unit)),
      RecordKind.estimatedOneRepMax => _labeled('1RM', loadText(value, unit)),
      RecordKind.volume => _labeled('Volumen', _volume(value)),
      RecordKind.maxRepetitions => (
        text: 'Wdh. ${formatCount(value.round())}',
        spoken: _spokenRepetitions(value.round()),
      ),
      RecordKind.maxDuration => _labeled('Zeit', durationText(value.round())),
      RecordKind.maxDistance => _labeled(
        'Strecke',
        distanceText(value.round()),
      ),
    };
  }

  SpokenText _volume(double kg) {
    final text = formatStatisticsVolume(kg, unit);
    return (
      text: text,
      spoken: text.replaceFirst(
        RegExp('${unit.label}\$'),
        spokenWeightUnit(unit),
      ),
    );
  }

  static SpokenText _labeled(String label, SpokenText value) =>
      (text: '$label ${value.text}', spoken: '$label ${value.spoken}');
}
