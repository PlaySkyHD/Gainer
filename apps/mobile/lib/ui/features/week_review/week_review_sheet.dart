import 'dart:async';

import 'package:flutter/cupertino.dart';

import '../../../domain/models/german_number_format.dart';
import '../../../domain/models/insights/week_review.dart';
import '../../../domain/models/training/training_schedule.dart';
import '../../../domain/models/training/training_statistics.dart';
import '../../../domain/models/training/workout_input.dart';
import '../../core/components/components.dart';
import '../../core/german_date_time.dart' show formatGermanSpan;
import '../../core/theme.dart';
import '../training/training_statistics_view_model.dart'
    show formatStatisticsWeight;
import 'week_review_view_model.dart';

/// Hinweis unter den Abschnitten.
const weekReviewFootnote =
    'Berechnet aus deinen Einträgen. Fehlende Tage zählen nicht.';

/// Text einer Woche ohne Daten.
const weekReviewEmptyWeek = 'Keine Einträge in dieser Woche';

/// Text eines Bereichs ohne Daten.
const weekReviewNoData = 'Keine Daten';

/// Rekorde im Sheet; weitere stehen als „+ n weitere“.
const _shownRecords = 3;

/// Modelle, deren Sheet gerade geladen oder gezeigt wird; ein Doppeltipp
/// öffnet es nur einmal.
final _openModels = Expando<bool>('weekReviewSheetOpen');

/// Öffnet das Sheet „Wochenrückschau“ mit der Vorwoche. Es rechnet vorher
/// aus den lokalen Daten neu und merkt die Vorwoche als gesehen. Ein zweiter
/// Aufruf, solange das Sheet lädt oder offen ist, tut nichts.
Future<void> showWeekReviewSheet(
  BuildContext context,
  WeekReviewViewModel model,
) async {
  if (_openModels[model] ?? false) return;
  _openModels[model] = true;
  try {
    await _loadAndShow(context, model);
  } finally {
    _openModels[model] = null;
  }
}

Future<void> _loadAndShow(
  BuildContext context,
  WeekReviewViewModel model,
) async {
  await model.load();
  if (!context.mounted || !model.hasWeeks) return;
  unawaited(model.markSeen());
  await showGainerSheet<void>(
    context: context,
    heightFactor: 0.9,
    builder: (_) => WeekReviewSheet(model: model),
  );
}

/// Sheet „Wochenrückschau“: Kopf mit Zeitraum und ‹ ›, Zusammenfassung und
/// die Abschnitte Training, Ernährung, Gewicht, Cardio, Schritte, Wasser.
class WeekReviewSheet extends StatefulWidget {
  const WeekReviewSheet({required this.model, super.key});

  final WeekReviewViewModel model;

  @override
  State<WeekReviewSheet> createState() => _WeekReviewSheetState();
}

class _WeekReviewSheetState extends State<WeekReviewSheet> {
  late LocalDay _week = widget.model.previousWeekStart;

  WeekReviewViewModel get _model => widget.model;

  bool get _canGoBack {
    final first = _model.firstWeek;
    return first != null && _week.isAfter(first);
  }

  bool get _canGoForward => _week.isBefore(_model.previousWeekStart);

  void _page(int weeks) {
    GainerHaptics.selection();
    setState(() => _week = _week.addDays(7 * weeks));
  }

  @override
  Widget build(BuildContext context) {
    final review = _model.reviewOf(_week);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const GainerSheetHeader(title: 'Wochenrückschau'),
        _PeriodBar(
          period: formatWeekRange(_week, today: _model.today),
          spoken: spokenWeekRange(_week, today: _model.today),
          onPrevious: _canGoBack ? () => _page(-1) : null,
          onNext: _canGoForward ? () => _page(1) : null,
        ),
        Expanded(
          child: SingleChildScrollView(
            key: const ValueKey('week-review-scroll'),
            padding: const EdgeInsets.fromLTRB(
              GainerSpacing.m,
              GainerSpacing.s,
              GainerSpacing.m,
              GainerSpacing.l,
            ),
            child: _WeekContent(
              review: review,
              summary: _model.summaryOf(review),
              unit: _model.weightUnit,
              cardioTargetMinutes: _model.cardioWeeklyTargetMinutes,
            ),
          ),
        ),
      ],
    );
  }
}

/// Zeitraum mit ‹ und ›; eine deaktivierte Taste bleibt sichtbar.
class _PeriodBar extends StatelessWidget {
  const _PeriodBar({
    required this.period,
    required this.spoken,
    required this.onPrevious,
    required this.onNext,
  });

  final String period;
  final String spoken;
  final VoidCallback? onPrevious;
  final VoidCallback? onNext;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: GainerSpacing.m),
      child: Row(
        children: [
          GainerToolbarButton(
            key: const ValueKey('week-review-previous'),
            icon: CupertinoIcons.chevron_left,
            semanticLabel: 'Vorherige Woche',
            onPressed: onPrevious,
          ),
          Expanded(
            child: Semantics(
              label: spoken,
              excludeSemantics: true,
              child: Text(
                period,
                key: const ValueKey('week-review-period'),
                textAlign: TextAlign.center,
                style: GainerTypography.headline.copyWith(
                  color: colors.primaryText,
                ),
              ),
            ),
          ),
          GainerToolbarButton(
            key: const ValueKey('week-review-next'),
            icon: CupertinoIcons.chevron_right,
            semanticLabel: 'Nächste Woche',
            onPressed: onNext,
          ),
        ],
      ),
    );
  }
}

class _WeekContent extends StatelessWidget {
  const _WeekContent({
    required this.review,
    required this.summary,
    required this.unit,
    required this.cardioTargetMinutes,
  });

  final WeekReview review;
  final List<String> summary;
  final WeightUnit unit;
  final int cardioTargetMinutes;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final secondary = GainerTypography.footnote.copyWith(
      color: colors.secondaryText,
    );
    if (!review.hasData) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: GainerSpacing.l),
        child: Text(
          weekReviewEmptyWeek,
          textAlign: TextAlign.center,
          style: GainerTypography.body.copyWith(color: colors.secondaryText),
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (summary.isNotEmpty) ...[
          Text(
            summary.join(' '),
            key: const ValueKey('week-review-summary'),
            style: GainerTypography.body.copyWith(color: colors.primaryText),
          ),
          const SizedBox(height: GainerSpacing.l),
        ],
        for (final section in weekReviewSections(
          review,
          unit: unit,
          cardioTargetMinutes: cardioTargetMinutes,
        )) ...[
          _Section(section: section),
          const SizedBox(height: GainerSpacing.m),
        ],
        Text(weekReviewFootnote, style: secondary),
      ],
    );
  }
}

/// Ein Abschnitt als ein VoiceOver-Element: Titel, dann Zeilen.
class _Section extends StatelessWidget {
  const _Section({required this.section});

  final WeekReviewSection section;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final rows = section.rows;
    return MergeSemantics(
      child: Column(
        key: ValueKey('week-review-section-${section.title}'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          GainerSectionHeader(title: section.title),
          const SizedBox(height: GainerSpacing.xs),
          GainerCard(
            child: rows.isEmpty
                ? Text(
                    weekReviewNoData,
                    style: GainerTypography.body.copyWith(
                      color: colors.secondaryText,
                    ),
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final (index, row) in rows.indexed) ...[
                        if (index > 0) const SizedBox(height: GainerSpacing.xs),
                        _Row(row: row),
                      ],
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}

/// Beschriftung links, Wert rechts; beide brechen um statt abzuschneiden.
class _Row extends StatelessWidget {
  const _Row({required this.row});

  final WeekReviewRow row;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final value = row.value;
    final label = Text(
      row.label,
      style: GainerTypography.body.copyWith(color: colors.primaryText),
    );
    if (value == null) return label;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: label),
        const SizedBox(width: GainerSpacing.s),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: GainerTypography.body.copyWith(
              color: colors.primaryText,
              fontWeight: FontWeight.w600,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
      ],
    );
  }
}

/// Zeile eines Abschnitts; ohne [value] eine Textzeile.
typedef WeekReviewRow = ({String label, String? value});

/// Abschnitt des Sheets; ohne Zeilen zeigt er „Keine Daten“.
typedef WeekReviewSection = ({String title, List<WeekReviewRow> rows});

/// Abschnitte in fester Reihenfolge mit ihren beschrifteten Werten.
List<WeekReviewSection> weekReviewSections(
  WeekReview review, {
  required WeightUnit unit,
  required int cardioTargetMinutes,
}) => [
  (title: 'Training', rows: _trainingRows(review.training, unit)),
  (title: 'Ernährung', rows: _nutritionRows(review.nutrition)),
  (title: 'Gewicht', rows: _weightRows(review.weight, unit)),
  (title: 'Cardio', rows: _cardioRows(review.cardio, cardioTargetMinutes)),
  (title: 'Schritte', rows: _averageRows(review.steps, 'Ø Schritte', '')),
  (title: 'Wasser', rows: _averageRows(review.water, 'Ø Wasser', ' ml')),
];

String _number(num value) => formatGermanNumber(value);

String _days(int count) => '$count von 7 Tagen';

List<WeekReviewRow> _trainingRows(WeekReviewTraining? t, WeightUnit unit) {
  if (t == null) return const [];
  return [
    (
      label: 'Trainingstage',
      value: t.weeklyGoal == null
          ? '${t.trainingDays}'
          : '${t.trainingDays} von ${t.weeklyGoal}',
    ),
    (label: 'Trainings', value: '${t.workouts}'),
    (label: 'Sätze', value: _number(t.sets)),
    (label: 'Volumen', value: formatStatisticsWeight(t.volumeKg, unit)),
    if (t.volumeChangePercent case final change?)
      (label: 'Volumen zur Vorwoche', value: _percent(change)),
    ..._recordRows(t.records, unit),
  ];
}

String _percent(int change) => switch (change) {
  0 => 'wie Vorwoche',
  > 0 => '+$change %',
  _ => '−${-change} %',
};

List<WeekReviewRow> _recordRows(
  List<WeekReviewRecord> records,
  WeightUnit unit,
) => [
  for (final record in records.take(_shownRecords))
    (
      label: 'Neuer Rekord: ${record.exerciseName}',
      value: _recordValue(record, unit),
    ),
  if (records.length > _shownRecords)
    (label: '+ ${records.length - _shownRecords} weitere', value: null),
];

String _recordValue(
  WeekReviewRecord record,
  WeightUnit unit,
) => switch (record.kind) {
  RecordKind.maxWeight => 'Max. ${formatStatisticsWeight(record.value, unit)}',
  RecordKind.estimatedOneRepMax =>
    '1RM ${formatStatisticsWeight(record.value, unit)}',
  RecordKind.volume => 'Volumen ${formatStatisticsWeight(record.value, unit)}',
  RecordKind.maxRepetitions => '${_number(record.value)} Wdh.',
};

List<WeekReviewRow> _nutritionRows(WeekReviewNutrition? n) {
  if (n == null) return const [];
  return [
    (label: '${n.loggedDays} von 7 Tagen erfasst', value: null),
    (label: 'Ø Kalorien', value: '${_number(n.averageKilocalories)} kcal'),
    if (n.averageProteinGrams case final protein?)
      (label: 'Ø Protein', value: '${_number(protein)} g'),
    if (n.caloriesTargetDays > 0)
      (
        label: 'Kalorienziel getroffen',
        value: '${n.caloriesHitDays} von ${n.caloriesTargetDays} Tagen',
      ),
    if (n.proteinTargetDays > 0)
      (
        label: 'Proteinziel getroffen',
        value: '${n.proteinHitDays} von ${n.proteinTargetDays} Tagen',
      ),
  ];
}

List<WeekReviewRow> _weightRows(WeekReviewWeight? w, WeightUnit unit) {
  if (w == null) return const [];
  return [
    (
      label: 'Ø Gewicht',
      value: formatStatisticsWeight(w.averageWeightKg, unit),
    ),
    if (w.changeKg case final change?)
      (label: 'Zur Vorwoche', value: _weightChange(change, unit)),
    (label: 'Messtage', value: _days(w.weighInDays)),
    if (w.goal case final goal?)
      (label: 'Körperziel', value: weekReviewStatusWord(goal)),
  ];
}

String _weightChange(double changeKg, WeightUnit unit) {
  final shown = weekReviewWeightChange(changeKg, unit);
  if (shown == 0) return 'unverändert';
  final sign = changeKg > 0 ? '+' : '−';
  return '$sign${_number(shown)} ${unit.label}';
}

List<WeekReviewRow> _cardioRows(WeekReviewCardio? c, int targetMinutes) {
  if (c == null) return const [];
  return [
    (label: 'Einheiten', value: '${c.sessions}'),
    (
      label: 'Dauer',
      value: formatGermanSpan(Duration(minutes: c.totalMinutes)),
    ),
    (
      label: 'Im Zielbereich',
      value: '${_number(c.targetMinutes)} / ${_number(targetMinutes)} min',
    ),
  ];
}

List<WeekReviewRow> _averageRows(
  WeekReviewAverage? average,
  String label,
  String suffix,
) {
  if (average == null) return const [];
  return [
    (label: label, value: '${_number(average.average)}$suffix'),
    (label: 'Erfasst', value: _days(average.days)),
  ];
}
