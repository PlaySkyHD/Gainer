import 'dart:async';

import 'package:flutter/cupertino.dart';

import '../../../domain/models/german_number_format.dart';
import '../../../domain/models/insights/week_review.dart';
import '../../../domain/models/training/training_schedule.dart';
import '../../../domain/models/training/training_statistics.dart';
import '../../../domain/models/training/week_streak.dart';
import '../../../domain/models/training/workout_input.dart';
import '../../core/components/components.dart';
import '../../core/german_date_time.dart' show formatGermanSpan;
import '../../core/theme.dart';
import '../sharing/share_link_feature.dart';
import '../sharing/share_link_sheet.dart' show showWeekShareLinkSheet;
import '../training/timed_values_format.dart' show timedRecordText;
import '../training/training_statistics_view_model.dart'
    show formatStatisticsWeight;
import 'week_review_strip.dart';
import 'week_review_tiles.dart';
import 'week_review_view_model.dart';
import 'week_review_visuals.dart';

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
/// Aufruf, solange das Sheet lädt oder offen ist, tut nichts. Mit
/// [shareLinks] endet jede Woche mit Daten mit „Woche als Link teilen“.
Future<void> showWeekReviewSheet(
  BuildContext context,
  WeekReviewViewModel model, {
  ShareLinkFeature? shareLinks,
}) async {
  if (_openModels[model] ?? false) return;
  _openModels[model] = true;
  try {
    await _loadAndShow(context, model, shareLinks);
  } finally {
    _openModels[model] = null;
  }
}

Future<void> _loadAndShow(
  BuildContext context,
  WeekReviewViewModel model,
  ShareLinkFeature? shareLinks,
) async {
  await model.load();
  if (!context.mounted || !model.hasWeeks) return;
  unawaited(model.markSeen());
  await showGainerSheet<void>(
    context: context,
    heightFactor: 0.9,
    builder: (_) => WeekReviewSheet(model: model, shareLinks: shareLinks),
  );
}

/// Sheet „Wochenrückschau“: Kopf mit Zeitraum und ‹ ›, Tagesstreifen mit
/// Tagesauswahl und die Abschnitte Training, Ernährung, Gewicht, Cardio,
/// Schritte, Wasser mit Icon, Leitzahl und Skala. Die Rückschau zeigt nur
/// abgeschlossene Wochen; mit [shareLinks] lässt sich jede davon teilen.
class WeekReviewSheet extends StatefulWidget {
  const WeekReviewSheet({required this.model, this.shareLinks, super.key});

  final WeekReviewViewModel model;

  /// Teilen-Links des Kontos; ohne Wert fehlt „Woche als Link teilen“.
  final ShareLinkFeature? shareLinks;

  @override
  State<WeekReviewSheet> createState() => _WeekReviewSheetState();
}

class _WeekReviewSheetState extends State<WeekReviewSheet> {
  late LocalDay _week = widget.model.previousWeekStart;

  /// Gewählter Tag (0 = Montag); null ohne Auswahl.
  int? _selectedDay;

  /// Nach dem ersten Wochenwechsel füllen neu erscheinende Skalen nicht mehr
  /// von 0; vorhandene laufen per Feder zum neuen Wert.
  bool _paged = false;

  WeekReviewViewModel get _model => widget.model;

  bool get _canGoBack {
    final first = _model.firstWeek;
    return first != null && _week.isAfter(first);
  }

  bool get _canGoForward => _week.isBefore(_model.previousWeekStart);

  void _page(int weeks) {
    GainerHaptics.selection();
    setState(() {
      _week = _week.addDays(7 * weeks);
      _selectedDay = null;
      _paged = true;
    });
  }

  /// Wählt einen Tag; erneutes Tippen hebt die Auswahl auf.
  void _selectDay(int index) {
    GainerHaptics.selection();
    setState(() => _selectedDay = _selectedDay == index ? null : index);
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
            // Seitenränder setzt der Inhalt: Der Streifen reicht rechts fast
            // bis zum Rand, damit seine Spalten 44 pt breit bleiben.
            padding: const EdgeInsets.only(
              top: GainerSpacing.s,
              bottom: GainerSpacing.l,
            ),
            child: _WeekContent(
              review: review,
              today: _model.today,
              sections: weekReviewSections(
                review,
                unit: _model.weightUnit,
                cardioTargetMinutes: _model.cardioWeeklyTargetMinutes,
                streak: _model.streakOf(_week),
              ),
              selectedDay: _selectedDay,
              onSelectDay: _selectDay,
              fillFromZero: !_paged,
              onShare: _shareAction(),
            ),
          ),
        ),
      ],
    );
  }

  /// Teilt die gezeigte Woche; ohne Teilen-Links null.
  VoidCallback? _shareAction() => switch (widget.shareLinks) {
    final feature? => () => unawaited(
      showWeekShareLinkSheet(context, feature: feature, monday: _week),
    ),
    null => null,
  };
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
    required this.today,
    required this.sections,
    required this.selectedDay,
    required this.onSelectDay,
    required this.fillFromZero,
    this.onShare,
  });

  final WeekReview review;
  final LocalDay today;
  final List<WeekReviewSection> sections;
  final int? selectedDay;
  final ValueChanged<int> onSelectDay;
  final bool fillFromZero;

  /// „Woche als Link teilen“ als letzte Gruppe; ohne Wert oder in einer
  /// Woche nur mit Wasser fehlt sie.
  final VoidCallback? onShare;

  static const _margin = EdgeInsets.symmetric(horizontal: GainerSpacing.m);

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final secondary = GainerTypography.footnote.copyWith(
      color: colors.secondaryText,
    );
    if (!review.hasData) {
      return Padding(
        padding: const EdgeInsets.all(GainerSpacing.l),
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
        ..._days(),
        for (final section in sections) ...[
          Padding(
            padding: _margin,
            child: _Section(section: section, fillFromZero: fillFromZero),
          ),
          const SizedBox(height: GainerSpacing.m),
        ],
        Padding(
          padding: _margin,
          child: Text(weekReviewFootnote, style: secondary),
        ),
        ..._share(),
      ],
    );
  }

  List<Widget> _share() => switch (onShare) {
    final share? when review.hasShareableData => [
      const SizedBox(height: GainerSpacing.l),
      Padding(
        padding: _margin,
        child: GainerGroupedSection(
          children: [
            GainerListRow(
              key: const ValueKey('week-review-share-link'),
              title: 'Woche als Link teilen',
              leadingIcon: CupertinoIcons.link,
              onTap: share,
            ),
          ],
        ),
      ),
    ],
    _ => const [],
  };

  /// Streifen und Detailzeile; ohne Tageswerte nichts.
  List<Widget> _days() {
    final rows = weekReviewStripRows(review);
    if (rows.isEmpty) return const [];
    final index = selectedDay;
    return [
      Padding(
        // Schmaler Rand, damit die Spalten neben der Beschriftung 44 pt
        // breit bleiben (Bildschirm ab 390 pt).
        padding: const EdgeInsets.only(left: 14, right: 2),
        child: WeekReviewStrip(
          key: const ValueKey('week-review-strip'),
          rows: rows,
          selected: index,
          onSelect: onSelectDay,
          spokenDays: [
            for (final day in review.days)
              weekReviewDaySpoken(day, today: today),
          ],
        ),
      ),
      if (index != null)
        Padding(
          padding: _margin,
          child: _DayDetail(review.days[index], today: today),
        ),
      const SizedBox(height: GainerSpacing.l),
    ];
  }
}

/// Werte des gewählten Tages unter dem Streifen; VoiceOver liest sie schon
/// an der Spalte.
class _DayDetail extends StatelessWidget {
  const _DayDetail(this.day, {required this.today});

  final WeekReviewDay day;
  final LocalDay today;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    return Padding(
      padding: const EdgeInsets.only(top: GainerSpacing.xs),
      child: ExcludeSemantics(
        child: Text(
          weekReviewDayText(day, today: today),
          key: const ValueKey('week-review-day-detail'),
          style: GainerTypography.footnote.copyWith(color: colors.primaryText),
        ),
      ),
    );
  }
}

/// Ein Abschnitt als ein VoiceOver-Element: Icon und Titel, Leitzahlen mit
/// Skala, dann Zeilen.
class _Section extends StatelessWidget {
  const _Section({required this.section, required this.fillFromZero});

  final WeekReviewSection section;
  final bool fillFromZero;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final empty = section.leads.isEmpty && section.rows.isEmpty;
    return MergeSemantics(
      child: Column(
        key: ValueKey('week-review-section-${section.title}'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              WeekReviewAreaIcon(section.area, size: 18),
              const SizedBox(width: GainerSpacing.xs),
              Flexible(child: GainerSectionHeader(title: section.title)),
            ],
          ),
          const SizedBox(height: GainerSpacing.xs),
          GainerCard(
            child: empty
                ? Text(
                    weekReviewNoData,
                    style: GainerTypography.body.copyWith(
                      color: colors.secondaryText,
                    ),
                  )
                : _SectionBody(section: section, fillFromZero: fillFromZero),
          ),
        ],
      ),
    );
  }
}

class _SectionBody extends StatelessWidget {
  const _SectionBody({required this.section, required this.fillFromZero});

  final WeekReviewSection section;
  final bool fillFromZero;

  @override
  Widget build(BuildContext context) {
    final children = <Widget>[
      for (final lead in section.leads)
        // Schlüssel je Kennzahl, nicht je Woche und nicht je Beschriftung:
        // Fehlt eine Leitzahl, übernimmt keine andere ihre Skala; „1
        // Trainingstag“ und „3 Trainingstage“ behalten dieselbe.
        _Lead(
          key: ValueKey('week-review-lead-${lead.id}'),
          lead: lead,
          fillFromZero: fillFromZero,
        ),
      for (final row in section.rows) _Row(row: row),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (index, child) in children.indexed) ...[
          if (index > 0) const SizedBox(height: GainerSpacing.xs),
          child,
        ],
      ],
    );
  }
}

/// Leitzahl mit Beschriftung, Zusatz und optional Skala zum Ziel. Die Skala
/// behält ihren Zustand beim Wochenwechsel und läuft per Feder zum neuen
/// Wert.
class _Lead extends StatelessWidget {
  const _Lead({required this.lead, required this.fillFromZero, super.key});

  final WeekReviewLead lead;
  final bool fillFromZero;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final progress = lead.progress;
    final detail = lead.detail;
    return Padding(
      padding: const EdgeInsets.only(bottom: GainerSpacing.xxs),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: GainerSpacing.xs,
            crossAxisAlignment: WrapCrossAlignment.end,
            children: [
              GainerReadout(
                value: lead.value,
                size: GainerReadoutSize.m,
                semanticsLabel: lead.value,
              ),
              Text(
                lead.label,
                style: GainerTypography.footnote.copyWith(
                  color: colors.secondaryText,
                ),
              ),
            ],
          ),
          if (detail != null)
            Text(
              detail,
              style: GainerTypography.footnote.copyWith(
                color: colors.primaryText,
              ),
            ),
          if (progress != null) ...[
            const SizedBox(height: GainerSpacing.xs),
            GainerProgressBar(
              consumed: progress,
              target: 1,
              warnWhenExceeded: false,
              animateFromZero: fillFromZero,
            ),
          ],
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

/// Leitzahl eines Abschnitts; [id] bleibt über Wochen gleich (Schlüssel der
/// Skala), [progress] ist der Anteil am Ziel, ohne Ziel null (keine Skala).
typedef WeekReviewLead = ({
  String id,
  String value,
  String label,
  String? detail,
  double? progress,
});

/// Abschnitt des Sheets; ohne Leitzahl und Zeilen zeigt er „Keine Daten“.
typedef WeekReviewSection = ({
  WeekReviewArea area,
  String title,
  List<WeekReviewLead> leads,
  List<WeekReviewRow> rows,
});

/// Abschnitte in fester Reihenfolge mit Leitzahlen und beschrifteten Werten.
List<WeekReviewSection> weekReviewSections(
  WeekReview review, {
  required WeightUnit unit,
  required int cardioTargetMinutes,
  WeekStreak? streak,
}) => [
  (
    area: WeekReviewArea.training,
    title: 'Training',
    leads: _trainingLeads(review.training),
    rows: [..._trainingRows(review.training, unit), ?_streakRow(streak)],
  ),
  (
    area: WeekReviewArea.nutrition,
    title: 'Ernährung',
    leads: _nutritionLeads(review.nutrition),
    rows: _nutritionRows(review.nutrition),
  ),
  (
    area: WeekReviewArea.weight,
    title: 'Gewicht',
    leads: _weightLeads(review.weight, unit),
    rows: _weightRows(review.weight),
  ),
  (
    area: WeekReviewArea.cardio,
    title: 'Cardio',
    leads: _cardioLeads(review.cardio, cardioTargetMinutes),
    rows: _cardioRows(review.cardio),
  ),
  (
    area: WeekReviewArea.steps,
    title: 'Schritte',
    leads: _averageLeads(review.steps, 'Ø Schritte', ''),
    rows: _averageRows(review.steps),
  ),
  (
    area: WeekReviewArea.water,
    title: 'Wasser',
    leads: _averageLeads(review.water, 'Ø Wasser', ' ml'),
    rows: _averageRows(review.water),
  ),
];

String _number(num value) => formatGermanNumber(value);

String _days(int count) => '$count von 7 Tagen';

double? _share(int count, int? of) => of == null || of <= 0 ? null : count / of;

List<WeekReviewLead> _trainingLeads(WeekReviewTraining? t) {
  if (t == null) return const [];
  return [
    (
      id: 'training-days',
      value: weekReviewRatio(t.trainingDays, t.weeklyGoal),
      label: t.trainingDays == 1 ? 'Trainingstag' : 'Trainingstage',
      detail: null,
      progress: _share(t.trainingDays, t.weeklyGoal),
    ),
  ];
}

List<WeekReviewRow> _trainingRows(WeekReviewTraining? t, WeightUnit unit) {
  if (t == null) return const [];
  return [
    (label: 'Trainings', value: '${t.workouts}'),
    (label: 'Sätze', value: _number(t.sets)),
    (label: 'Volumen', value: formatStatisticsWeight(t.volumeKg, unit)),
    if (t.volumeChangePercent case final change?)
      (label: 'Volumen zur Vorwoche', value: _percent(change)),
    ..._recordRows(t.records, unit),
  ];
}

/// Letzte Zeile des Trainings (Spec „Wochenserie in der Rückschau“): ab zwei
/// Wochen die Serie bis zu dieser Woche; eine pausierte Woche nennt die Pause.
WeekReviewRow? _streakRow(WeekStreak? streak) {
  // Eine Woche ohne Wochenziel nennt keine Serie, wie `get_week_review`.
  if (streak == null || streak.goal == null) return null;
  if (streak.weeks < minShownWeekStreak) {
    return streak.paused ? (label: 'Wochenziel', value: 'Pause') : null;
  }
  final weeks = '${streak.weeks} Wochen';
  return (
    label: 'Wochenziel in Folge',
    value: streak.paused ? 'Pause · $weeks' : weeks,
  );
}

String _percent(int change) =>
    change == 0 ? '= wie Vorwoche' : weekReviewPercentChange(change);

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
  _ => timedRecordText(record.kind, record.value, unit)?.text ?? '',
};

List<WeekReviewLead> _nutritionLeads(WeekReviewNutrition? n) {
  if (n == null) return const [];
  return [
    if (n.caloriesTargetDays > 0)
      (
        id: 'calories',
        value: weekReviewRatio(n.caloriesHitDays, n.caloriesTargetDays),
        label: 'Kalorienziel getroffen',
        detail: null,
        progress: _share(n.caloriesHitDays, n.caloriesTargetDays),
      ),
    if (n.proteinTargetDays > 0)
      (
        id: 'protein',
        value: weekReviewRatio(n.proteinHitDays, n.proteinTargetDays),
        label: 'Proteinziel getroffen',
        detail: null,
        progress: _share(n.proteinHitDays, n.proteinTargetDays),
      ),
  ];
}

List<WeekReviewRow> _nutritionRows(WeekReviewNutrition? n) {
  if (n == null) return const [];
  return [
    (label: '${n.loggedDays} von 7 Tagen erfasst', value: null),
    (label: 'Ø Kalorien', value: '${_number(n.averageKilocalories)} kcal'),
    if (n.averageProteinGrams case final protein?)
      (label: 'Ø Protein', value: '${_number(protein)} g'),
  ];
}

List<WeekReviewLead> _weightLeads(WeekReviewWeight? w, WeightUnit unit) {
  if (w == null) return const [];
  return [
    (
      id: 'weight',
      value: formatStatisticsWeight(w.averageWeightKg, unit),
      label: 'Ø Gewicht',
      detail: switch (w.changeKg) {
        final change? => '${weekReviewWeightTrend(change, unit)} zur Vorwoche',
        null => null,
      },
      progress: null,
    ),
  ];
}

List<WeekReviewRow> _weightRows(WeekReviewWeight? w) {
  if (w == null) return const [];
  return [
    (label: 'Messtage', value: _days(w.weighInDays)),
    if (w.goal case final goal?)
      (label: 'Körperziel', value: weekReviewStatusWord(goal)),
  ];
}

List<WeekReviewLead> _cardioLeads(WeekReviewCardio? c, int targetMinutes) {
  if (c == null) return const [];
  return [
    (
      id: 'cardio',
      value: '${_number(c.targetMinutes)} / ${_number(targetMinutes)} min',
      label: 'im Zielbereich',
      detail: null,
      progress: _share(c.targetMinutes, targetMinutes),
    ),
  ];
}

List<WeekReviewRow> _cardioRows(WeekReviewCardio? c) {
  if (c == null) return const [];
  return [
    (label: 'Einheiten', value: '${c.sessions}'),
    (
      label: 'Dauer',
      value: formatGermanSpan(Duration(minutes: c.totalMinutes)),
    ),
  ];
}

List<WeekReviewLead> _averageLeads(
  WeekReviewAverage? average,
  String label,
  String suffix,
) {
  if (average == null) return const [];
  return [
    (
      id: label,
      value: '${_number(average.average)}$suffix',
      label: label,
      detail: null,
      progress: null,
    ),
  ];
}

List<WeekReviewRow> _averageRows(WeekReviewAverage? average) {
  if (average == null) return const [];
  return [(label: 'Erfasst', value: _days(average.days))];
}
