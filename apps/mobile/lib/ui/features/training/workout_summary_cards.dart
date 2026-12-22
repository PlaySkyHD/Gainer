import 'package:flutter/cupertino.dart';

import '../../../domain/models/training/training_analysis.dart';
import '../../../domain/models/training/training_statistics.dart';
import '../../../domain/models/training/workout_input.dart';
import '../../core/components/components.dart';
import '../../core/german_date_time.dart';
import '../../core/theme.dart';
import 'training_analysis_screen.dart' show recommendationLabel;
import 'training_format.dart';

/// Name einer Übung im Training zu ihrer `sourceExerciseId`.
typedef ExerciseNameOf = String Function(String sourceExerciseId);

/// Empfehlung für das nächste Training einer Übung.
typedef ExerciseOutlook = ({
  String sourceExerciseId,
  TrainingRecommendation recommendation,
});

String _spokenUnit(WeightUnit unit) =>
    unit == WeightUnit.kg ? 'Kilogramm' : 'Pfund';

String _spokenRepetitions(int count) =>
    '${formatCount(count)} ${count == 1 ? 'Wiederholung' : 'Wiederholungen'}';

/// Gewicht in der Kontoeinheit, wie es auf dem Bildschirm steht. Die
/// Änderung rechnet mit diesen Zahlen, damit sie zur Anzeige passt.
double _shownWeight(ComparedSet set, WeightUnit unit) => unit == WeightUnit.kg
    ? set.weightKg
    : roundToTwoDecimals(unit.fromKg(set.set.effectiveWeightKg));

/// Zahl ohne Umrechnung, höchstens zwei Nachkommastellen.
String _formatShown(double value) => formatWeight(value, WeightUnit.kg);

/// „130 kg × 6“; ohne effektives Gewicht „6 Wdh.“.
({String text, String spoken}) _setValues(ComparedSet set, WeightUnit unit) {
  final weight = _shownWeight(set, unit);
  if (weight <= 0) {
    return (
      text: '${formatCount(set.repetitions)} Wdh.',
      spoken: _spokenRepetitions(set.repetitions),
    );
  }
  return _weightTimes(_formatShown(weight), unit, set.repetitions);
}

({String text, String spoken}) _weightTimes(
  String weight,
  WeightUnit unit,
  int repetitions,
) => (
  text: '$weight ${unit.label} × $repetitions',
  spoken: '$weight ${_spokenUnit(unit)} mal $repetitions',
);

/// „↑ +5 kg“, „↓ +5 kg · −4 Wdh.“ oder „= gleich“; `null`, wenn die beiden
/// Trainings nicht vergleichbar sind.
({String text, String spoken})? _changeValues(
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
    return (text: '= gleich', spoken: 'gleich');
  }
  String sign(num value) => value < 0 ? '−' : '+';
  String more(num value) => value < 0 ? 'weniger' : 'mehr';
  final weightText = _formatShown(weight.abs());
  final arrow = switch (trend) {
    ComparisonTrend.up => '↑ ',
    ComparisonTrend.down => '↓ ',
    ComparisonTrend.same => '',
  };
  return (
    text:
        arrow +
        [
          if (weight != 0) '${sign(weight)}$weightText ${unit.label}',
          if (repetitions != 0)
            '${sign(repetitions)}${formatCount(repetitions.abs())} Wdh.',
        ].join(' · '),
    spoken: [
      if (weight != 0) '$weightText ${_spokenUnit(unit)} ${more(weight)}',
      if (repetitions != 0)
        '${_spokenRepetitions(repetitions.abs())} ${more(repetitions)}',
    ].join(', '),
  );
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
    required this.comparisons,
    required this.nameOf,
    required this.unit,
    required this.startedAtUtc,
    super.key,
  });

  final List<ExerciseComparison> comparisons;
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
        for (final comparison in comparisons) ...[
          const SizedBox(height: GainerSpacing.s),
          _row(comparison),
        ],
      ],
    ),
  );

  Widget _row(ExerciseComparison comparison) {
    final id = comparison.sourceExerciseId;
    final now = _setValues(comparison.best, unit);
    final previous = comparison.previous;
    if (previous == null) {
      return _SummaryRow(
        key: ValueKey('summary-comparison-$id'),
        name: nameOf(id),
        value: now,
        detailValue: (text: 'erstes Mal', spoken: 'erstes Mal'),
      );
    }
    final before = _setValues(previous.best, unit);
    final date = formatGermanDate(previous.startedAtUtc, today: startedAtUtc);
    final spokenDate = _spokenDate(previous.startedAtUtc, startedAtUtc);
    return _SummaryRow(
      key: ValueKey('summary-comparison-$id'),
      name: nameOf(id),
      value: now,
      detail: (
        text: 'zuletzt ${before.text} · $date',
        spoken: 'zuletzt ${before.spoken} am $spokenDate',
      ),
      detailValue: _changeValues(comparison, previous, unit),
      // Ein Rückgang bleibt neutral; Pfeil und Vorzeichen nennen ihn.
      emphasizeDetailValue: comparison.trend == ComparisonTrend.up,
    );
  }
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
  final ({String text, String spoken})? value;
  final ({String text, String spoken})? detail;
  final ({String text, String spoken})? detailValue;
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
/// darunter die Arten in der Reihenfolge Gewicht, 1RM, Volumen, Wdh.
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
          for (final record in records) _spoken(record),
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
                    records.map(_text).join(' · '),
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

  String _text(NewRecord record) {
    // Gerundet wie im Vergleich darüber: 13,325 kg liegen als double darunter.
    final shown = roundToTwoDecimals(unit.fromKg(record.value));
    final weight = '${_formatShown(shown)} ${unit.label}';
    return switch (record.kind) {
      RecordKind.maxWeight => 'Gewicht $weight',
      RecordKind.estimatedOneRepMax => '1RM $weight',
      RecordKind.volume =>
        'Volumen ${formatStatisticsVolume(record.value, unit)}',
      RecordKind.maxRepetitions => 'Wdh. ${formatCount(record.value.round())}',
    };
  }

  String _spoken(NewRecord record) => record.kind == RecordKind.maxRepetitions
      ? _spokenRepetitions(record.value.round())
      : _text(record)
            .replaceFirst(RegExp('${unit.label}\$'), _spokenUnit(unit));
}
