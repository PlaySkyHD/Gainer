import 'package:flutter/cupertino.dart';

import '../../../data/repositories/training/training_log_repository.dart';
import '../../../domain/models/training/training_analysis.dart';
import '../../../domain/models/training/training_statistics.dart';
import '../../../domain/models/training/workout_input.dart';
import '../../../domain/models/training/workout_model.dart';
import '../../core/components/components.dart';
import '../../core/german_date_time.dart';
import '../../core/theme.dart';
import '../progress/bodyweight_missing_hint.dart';
import 'exercise_links_widgets.dart';
import 'exercise_statistics_view_model.dart';
import 'timed_values_format.dart';
import 'training_analysis_screen.dart'
    show analysisStatusLabel, recommendationLabel;
import 'training_format.dart' show formatStatisticsVolume;
import 'training_statistics_view_model.dart' show formatStatisticsWeight;
import 'warmup_sets_row.dart';

/// Tab der Übungsstatistik. Die Übungskarte öffnet den passenden Tab direkt.
enum ExerciseStatisticsTab { history, chart, records, context }

/// Öffnet die Statistik einer Übung. Der Aufruf ist stabil, weil die Übungskarten
/// im Training darüber auf Verlauf, Graph und Rekorde verweisen.
Future<void> openExerciseStatistics(
  BuildContext context, {
  required TrainingLogRepository repository,
  required String exerciseId,
  ExerciseStatisticsTab initialTab = ExerciseStatisticsTab.chart,
  bool replace = false,
}) {
  final route = CupertinoPageRoute<void>(
    builder: (_) => ExerciseStatisticsScreen(
      repository: repository,
      exerciseId: exerciseId,
      initialTab: initialTab,
    ),
  );
  final navigator = Navigator.of(context);
  // Von Alternative zu Alternative ersetzen, damit sich keine Seiten stapeln.
  return replace
      ? navigator.pushReplacement<void, void>(route)
      : navigator.push<void>(route);
}

const _maxWeightLabel = 'Max. Gewicht';
const _maxLoadLabel = 'Höchstes Gewicht';
const _maxDurationLabel = 'Längste Zeit';
const _maxDistanceLabel = 'Weiteste Strecke';

class ExerciseStatisticsScreen extends StatefulWidget {
  const ExerciseStatisticsScreen({
    required this.repository,
    required this.exerciseId,
    this.initialTab = ExerciseStatisticsTab.chart,
    super.key,
  });

  final TrainingLogRepository repository;
  final String exerciseId;
  final ExerciseStatisticsTab initialTab;

  @override
  State<ExerciseStatisticsScreen> createState() =>
      _ExerciseStatisticsScreenState();
}

class _ExerciseStatisticsScreenState extends State<ExerciseStatisticsScreen> {
  late final ExerciseStatisticsViewModel _viewModel;
  late ExerciseStatisticsTab _tab;

  @override
  void initState() {
    super.initState();
    _tab = widget.initialTab;
    _viewModel = ExerciseStatisticsViewModel(
      repository: widget.repository,
      exerciseId: widget.exerciseId,
    )..load();
    if (_tab == ExerciseStatisticsTab.context) _viewModel.loadContext();
  }

  void _selectTab(ExerciseStatisticsTab tab) {
    setState(() => _tab = tab);
    if (tab == ExerciseStatisticsTab.context) _viewModel.loadContext();
  }

  @override
  void dispose() {
    _viewModel.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _viewModel,
      builder: (context, _) {
        final model = _viewModel;
        return GainerScaffold(
          title: model.exerciseName ?? 'Statistik',
          children: [
            GainerSegmentedControl<ExerciseStatisticsTab>(
              options: const {
                ExerciseStatisticsTab.history: 'Verlauf',
                ExerciseStatisticsTab.chart: 'Graph',
                ExerciseStatisticsTab.records: 'Rekorde',
                ExerciseStatisticsTab.context: 'Kontext',
              },
              value: _tab,
              onChanged: _selectTab,
            ),
            const SizedBox(height: GainerSpacing.s),
            // Der Kontext zählt nie Aufwärmsätze; der Schalter wirkt dort nicht.
            if (_tab != ExerciseStatisticsTab.context) ...[
              WarmupSetsRow(
                value: model.includeWarmups,
                onChanged: model.setIncludeWarmups,
              ),
              const SizedBox(height: GainerSpacing.s),
            ],
            ..._body(context, model),
          ],
        );
      },
    );
  }

  List<Widget> _body(BuildContext context, ExerciseStatisticsViewModel model) {
    if (_tab == ExerciseStatisticsTab.context) {
      return [
        _ContextBody(
          model: model,
          onOpen: (exerciseId) => openExerciseStatistics(
            context,
            repository: widget.repository,
            exerciseId: exerciseId,
            initialTab: ExerciseStatisticsTab.context,
            replace: true,
          ),
        ),
      ];
    }
    final colors = GainerDesign.colorsOf(context);
    if (model.isLoading && !model.hasLoaded) {
      return const [
        SizedBox(
          height: 160,
          child: Center(child: CupertinoActivityIndicator()),
        ),
      ];
    }
    if (model.errorMessage case final message?) {
      return [
        GainerCard(
          child: Text(
            message,
            style: GainerTypography.body.copyWith(color: colors.destructive),
          ),
        ),
      ];
    }
    if (model.sessions.isEmpty) {
      return [
        GainerCard(
          padding: const EdgeInsets.all(GainerSpacing.l),
          child: Text(
            'Für diese Übung gibt es noch keine erfassten Sätze.',
            textAlign: TextAlign.center,
            style: GainerTypography.body.copyWith(color: colors.secondaryText),
          ),
        ),
      ];
    }
    return [
      if (model.bodyweightMissing) ...[
        const GainerCard(child: BodyweightMissingHint()),
        const SizedBox(height: GainerSpacing.s),
      ],
      switch (_tab) {
        ExerciseStatisticsTab.history => _HistoryBody(model: model),
        ExerciseStatisticsTab.chart => _ChartBody(model: model),
        ExerciseStatisticsTab.records => _RecordsBody(model: model),
        ExerciseStatisticsTab.context => const SizedBox.shrink(),
      },
    ];
  }
}

class _HistoryBody extends StatelessWidget {
  const _HistoryBody({required this.model});

  final ExerciseStatisticsViewModel model;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final sessions = model.sessions.reversed.toList(growable: false);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (model.hasRepetitionSets) ...[
          Text(
            'Gewichte sind effektiv, bei Körpergewichtsübungen inklusive Körpergewicht.',
            style: GainerTypography.label.copyWith(color: colors.secondaryText),
          ),
          const SizedBox(height: GainerSpacing.s),
        ],
        for (final session in sessions) ...[
          GainerCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _SessionHeader(
                  title: model.titleOf(session.workoutId),
                  date: formatGermanWeekdayDate(session.startedAtUtc),
                ),
                const SizedBox(height: GainerSpacing.xs),
                for (final (index, line) in _setLines(
                  session,
                  model.weightUnit,
                ).indexed)
                  _SetLine(
                    index: index + 1,
                    type: line.type,
                    value: line.value,
                  ),
                const SizedBox(height: GainerSpacing.xs),
                for (final line in _sessionTotals(session, model.weightUnit))
                  Text(
                    line,
                    style: GainerTypography.label.copyWith(
                      color: colors.secondaryText,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: GainerSpacing.s),
        ],
      ],
    );
  }
}

typedef _SetLineValue = ({SetType type, String value});

/// Sätze einer Einheit, erst in Wiederholungen, dann auf Zeit oder Strecke.
List<_SetLineValue> _setLines(
  ExerciseWorkoutTotals session,
  WeightUnit unit,
) => [
  for (final result in session.sets)
    (
      type: result.set.setType,
      value:
          '${formatStatisticsWeight(result.effectiveWeightKg, unit)} × ${result.repetitions}',
    ),
  for (final result in session.timedSets)
    (
      type: result.set.setType,
      value: timedValuesText(result.values, unit).text,
    ),
];

/// Fußzeilen einer Einheit, je Messart eine.
List<String> _sessionTotals(ExerciseWorkoutTotals session, WeightUnit unit) => [
  if (session.sets.isNotEmpty)
    'Volumen ${formatStatisticsVolume(session.volumeKg, unit)} · '
        'Max. ${formatStatisticsWeight(session.maxWeightKg, unit)}',
  if (session.timedSets.isNotEmpty)
    [
      if (session.maxLoadKg case final load?)
        '$_maxLoadLabel ${loadText(load, unit).text}',
      if (session.maxDistanceMeters case final meters?)
        '$_maxDistanceLabel ${distanceText(meters.round()).text}',
      if (session.maxDurationSeconds case final seconds?)
        '$_maxDurationLabel ${durationText(seconds.round()).text}',
    ].join(' · '),
];

/// Titel links, Datum rechts. Ab Textgröße 1,5 steht das Datum unter dem Titel.
class _SessionHeader extends StatelessWidget {
  const _SessionHeader({required this.title, required this.date});

  final String title;
  final String date;

  static const _stackScale = 1.5;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final stacked = MediaQuery.textScalerOf(context).scale(1) >= _stackScale;
    final titleText = Text(
      title,
      style: GainerTypography.cardTitle.copyWith(color: colors.primaryText),
    );
    final dateText = Text(
      date,
      style: GainerTypography.label.copyWith(color: colors.secondaryText),
    );
    if (stacked) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [titleText, dateText],
      );
    }
    return Row(
      children: [
        Expanded(child: titleText),
        const SizedBox(width: GainerSpacing.s),
        dateText,
      ],
    );
  }
}

class _SetLine extends StatelessWidget {
  const _SetLine({
    required this.index,
    required this.type,
    required this.value,
  });

  final int index;
  final SetType type;
  final String value;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final typeLabel = switch (type) {
      SetType.normal => null,
      SetType.warmup => 'Aufwärmen',
      SetType.dropset => 'Dropsatz',
    };
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      // Die Beschriftung nimmt nur so viel Platz, wie sie braucht (höchstens
      // ein Drittel der Zeile); der Wert bekommt den Rest und bricht erst dann um.
      child: LayoutBuilder(
        builder: (context, constraints) => Row(
          children: [
            SizedBox(
              width: 72,
              child: Text(
                'Satz $index',
                style: TextStyle(color: colors.secondaryText),
              ),
            ),
            ConstrainedBox(
              constraints: BoxConstraints(maxWidth: constraints.maxWidth / 3),
              child: Text(
                typeLabel ?? '',
                style: GainerTypography.label.copyWith(
                  color: colors.secondaryText,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                value,
                textAlign: TextAlign.right,
                style: GainerTypography.body.copyWith(
                  fontWeight: FontWeight.w600,
                  color: colors.primaryText,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ChartBody extends StatelessWidget {
  const _ChartBody({required this.model});

  final ExerciseStatisticsViewModel model;

  static const _metricLabels = <ChartMetric, String>{
    ChartMetric.estimatedOneRepMax: '1RM',
    ChartMetric.maxWeight: _maxWeightLabel,
    ChartMetric.volume: 'Volumen',
    ChartMetric.maxLoad: 'Gewicht',
    ChartMetric.maxDistance: 'Strecke',
    ChartMetric.maxDuration: 'Zeit',
  };

  static const _periodLabels = <ChartPeriod, String>{
    ChartPeriod.threeMonths: '3 Monate',
    ChartPeriod.oneYear: '1 Jahr',
    ChartPeriod.all: 'Alles',
  };

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final points = model.chartPoints;
    return GainerCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ..._metricControls(colors),
          GainerSegmentedControl<ChartPeriod>(
            options: _periodLabels,
            value: model.period,
            onChanged: model.selectPeriod,
          ),
          const SizedBox(height: GainerSpacing.m),
          if (points.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 24),
              child: Text(
                'Für diesen Zeitraum gibt es keine Werte.',
                textAlign: TextAlign.center,
                style: TextStyle(color: colors.secondaryText),
              ),
            )
          else ...[
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Min. ${_formatValue(model.metric, _minOf(points), model.weightUnit)}',
                    style: TextStyle(color: colors.secondaryText, fontSize: 12),
                  ),
                ),
                Expanded(
                  child: Text(
                    'Max. ${_formatValue(model.metric, _maxValueOf(points), model.weightUnit)}',
                    textAlign: TextAlign.right,
                    style: TextStyle(color: colors.secondaryText, fontSize: 12),
                  ),
                ),
              ],
            ),
            Semantics(
              label: _chartDescription(model.metric, points, model.weightUnit),
              child: SizedBox(
                height: 160,
                width: double.infinity,
                child: CustomPaint(
                  painter: _TrendChartPainter(
                    points: points,
                    color: colors.accent,
                    labelColor: colors.secondaryText,
                  ),
                ),
              ),
            ),
            Row(
              children: [
                Expanded(
                  child: Text(
                    _formatDate(points.first.startedAtUtc),
                    style: TextStyle(color: colors.secondaryText, fontSize: 12),
                  ),
                ),
                Expanded(
                  child: Text(
                    _formatDate(points.last.startedAtUtc),
                    textAlign: TextAlign.right,
                    style: TextStyle(color: colors.secondaryText, fontSize: 12),
                  ),
                ),
              ],
            ),
            const SizedBox(height: GainerSpacing.m),
            Row(
              children: [
                Expanded(
                  child: _Figure(
                    label: 'Aktuell',
                    value: _formatValue(
                      model.metric,
                      points.last.value,
                      model.weightUnit,
                    ),
                  ),
                ),
                Expanded(
                  child: _Figure(
                    label: 'Bestwert',
                    value: _formatValue(
                      model.metric,
                      _maxValueOf(points),
                      model.weightUnit,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  /// Kennzahl der gewählten Messart; hat die Übung beide, davor die Messart.
  List<Widget> _metricControls(GainerColors colors) {
    const gap = SizedBox(height: GainerSpacing.xs);
    final options = model.metricOptions;
    return [
      if (model.hasRepetitionSets && model.hasTimedSets) ...[
        GainerSegmentedControl<bool>(
          options: const {false: 'Wiederholungen', true: 'Zeit und Strecke'},
          value: model.metric.isTimed,
          onChanged: model.selectTimedMetrics,
        ),
        gap,
      ],
      if (options.length > 1) ...[
        GainerSegmentedControl<ChartMetric>(
          options: {
            for (final option in options) option: _metricLabels[option]!,
          },
          value: model.metric,
          onChanged: model.selectMetric,
        ),
        gap,
      ] else ...[
        Text(
          _metricName(model.metric),
          style: GainerTypography.cardTitle.copyWith(color: colors.primaryText),
        ),
        gap,
      ],
    ];
  }
}

/// Rekordarten mit Werten; ohne Sätze auf Zeit oder Strecke alle Arten in
/// Wiederholungen.
List<RecordKind> _recordKindsOf(ExerciseStatisticsViewModel model) => [
  for (final kind in RecordKind.values)
    if (switch (kind) {
      RecordKind.maxLoad || RecordKind.maxDuration || RecordKind.maxDistance =>
        model.records?.eventsOf(kind).isNotEmpty ?? false,
      _ => model.hasRepetitionSets,
    })
      kind,
];

class _RecordsBody extends StatelessWidget {
  const _RecordsBody({required this.model});

  final ExerciseStatisticsViewModel model;

  static const _kindLabels = <RecordKind, String>{
    RecordKind.maxWeight: _maxWeightLabel,
    RecordKind.estimatedOneRepMax: 'Geschätztes 1RM',
    RecordKind.volume: 'Volumen',
    RecordKind.maxRepetitions: 'Max. Wdh.',
    RecordKind.maxLoad: _maxLoadLabel,
    RecordKind.maxDuration: _maxDurationLabel,
    RecordKind.maxDistance: _maxDistanceLabel,
  };

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final records = model.records;
    final history = _historyNewestFirst(records);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        GainerCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Aktuelle Rekorde',
                style: GainerTypography.cardTitle.copyWith(
                  color: colors.primaryText,
                ),
              ),
              const SizedBox(height: GainerSpacing.xs),
              for (final kind in _recordKindsOf(model))
                _RecordRow(
                  label: _kindLabels[kind]!,
                  value: _current(records, kind),
                  date: _currentDate(records, kind),
                ),
            ],
          ),
        ),
        if (model.hasRepetitionSets) ...[
          const SizedBox(height: GainerSpacing.s),
          _RepetitionRecordsCard(records: records, unit: model.weightUnit),
        ],
        const SizedBox(height: GainerSpacing.s),
        GainerCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Rekordverlauf',
                style: GainerTypography.cardTitle.copyWith(
                  color: colors.primaryText,
                ),
              ),
              const SizedBox(height: GainerSpacing.xs),
              if (history.isEmpty)
                Text(
                  'Noch keine Rekorde.',
                  style: TextStyle(color: colors.secondaryText),
                )
              else
                for (final entry in history)
                  _RecordRow(
                    label: _kindLabels[entry.kind]!,
                    value: _recordValue(
                      entry.kind,
                      entry.event.value,
                      model.weightUnit,
                    ),
                    date: model.recordDate(entry.event.workoutId),
                  ),
            ],
          ),
        ),
      ],
    );
  }

  String _current(ExerciseRecords? records, RecordKind kind) {
    final events = records?.eventsOf(kind) ?? const <RecordEvent>[];
    return events.isEmpty
        ? '–'
        : _recordValue(kind, events.last.value, model.weightUnit);
  }

  DateTime? _currentDate(ExerciseRecords? records, RecordKind kind) {
    final events = records?.eventsOf(kind) ?? const <RecordEvent>[];
    return events.isEmpty ? null : model.recordDate(events.last.workoutId);
  }

  List<_HistoryRecord> _historyNewestFirst(ExerciseRecords? records) {
    if (records == null) return const [];
    final all = [
      for (final kind in RecordKind.values)
        for (final event in records.eventsOf(kind)) _HistoryRecord(kind, event),
    ];
    all.sort((a, b) {
      final dateA = model.recordDate(a.event.workoutId);
      final dateB = model.recordDate(b.event.workoutId);
      if (dateA == null || dateB == null) return 0;
      return dateB.compareTo(dateA);
    });
    return all;
  }
}

class _RepetitionRecordsCard extends StatelessWidget {
  const _RepetitionRecordsCard({required this.records, required this.unit});

  final ExerciseRecords? records;
  final WeightUnit unit;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    return GainerCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Wiederholungsrekorde',
            style: GainerTypography.cardTitle.copyWith(
              color: colors.primaryText,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            'Höchstes Gewicht für mindestens so viele Wiederholungen',
            style: GainerTypography.label.copyWith(color: colors.secondaryText),
          ),
          const SizedBox(height: GainerSpacing.xs),
          for (final threshold in repetitionRecordThresholds)
            _RecordRow(
              label: '$threshold Wdh.',
              value: formatStatisticsWeight(
                records?.repRecords[threshold],
                unit,
              ),
            ),
        ],
      ),
    );
  }
}

class _HistoryRecord {
  const _HistoryRecord(this.kind, this.event);

  final RecordKind kind;
  final RecordEvent event;
}

class _RecordRow extends StatelessWidget {
  const _RecordRow({required this.label, required this.value, this.date});

  final String label;
  final String value;
  final DateTime? date;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      // Die Beschriftung nimmt nur so viel Platz, wie sie braucht (höchstens
      // die halbe Zeile); der Wert bekommt den Rest und bricht erst dann um.
      child: LayoutBuilder(
        builder: (context, constraints) => Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ConstrainedBox(
              constraints: BoxConstraints(maxWidth: constraints.maxWidth / 2),
              child: Text(label, style: TextStyle(color: colors.secondaryText)),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    value,
                    textAlign: TextAlign.right,
                    style: GainerTypography.body.copyWith(
                      fontWeight: FontWeight.w600,
                      color: colors.primaryText,
                    ),
                  ),
                  if (date case final day?)
                    Text(
                      _formatDate(day),
                      style: GainerTypography.label.copyWith(
                        color: colors.secondaryText,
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
}

class _Figure extends StatelessWidget {
  const _Figure({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: GainerTypography.label.copyWith(color: colors.secondaryText),
        ),
        Text(
          value,
          style: GainerTypography.value.copyWith(color: colors.primaryText),
        ),
      ],
    );
  }
}

/// Zeichnet den Verlauf mit Gitterlinien ohne zusätzliche Chart-Abhängigkeit.
/// Die x-Achse ist nach Zeit skaliert, die y-Achse nach dem Wertebereich.
class _TrendChartPainter extends CustomPainter {
  const _TrendChartPainter({
    required this.points,
    required this.color,
    required this.labelColor,
  });

  final List<ChartPoint> points;
  final Color color;
  final Color labelColor;

  @override
  void paint(Canvas canvas, Size size) {
    if (points.isEmpty || size.isEmpty) return;
    final offsets = _offsetsFor(size);
    _paintGrid(canvas, size);
    final dot = Paint()..color = color;
    if (offsets.length == 1) {
      canvas.drawCircle(offsets.single, 4, dot);
      return;
    }
    _paintLine(canvas, offsets);
    for (final point in offsets) {
      canvas.drawCircle(point, 4, dot);
    }
  }

  List<Offset> _offsetsFor(Size size) {
    const inset = 12.0;
    final values = [for (final point in points) point.value];
    final minValue = values.reduce((a, b) => a < b ? a : b);
    final maxValue = values.reduce((a, b) => a > b ? a : b);
    final range = maxValue - minValue;
    final height = size.height - inset * 2;
    final firstTime = points.first.startedAtUtc.millisecondsSinceEpoch;
    final span = points.last.startedAtUtc.millisecondsSinceEpoch - firstTime;
    return <Offset>[
      for (final point in points)
        Offset(
          span == 0
              ? size.width / 2
              : size.width *
                    (point.startedAtUtc.millisecondsSinceEpoch - firstTime) /
                    span,
          inset +
              height * (range == 0 ? .5 : 1 - (point.value - minValue) / range),
        ),
    ];
  }

  void _paintGrid(Canvas canvas, Size size) {
    final grid = Paint()
      ..color = labelColor.withValues(alpha: .16)
      ..strokeWidth = 1;
    for (final fraction in [.25, .5, .75]) {
      final y = size.height * fraction;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), grid);
    }
  }

  void _paintLine(Canvas canvas, List<Offset> offsets) {
    final line = Paint()
      ..color = color
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;
    final path = Path()..moveTo(offsets.first.dx, offsets.first.dy);
    for (final point in offsets.skip(1)) {
      path.lineTo(point.dx, point.dy);
    }
    canvas.drawPath(path, line);
  }

  @override
  bool shouldRepaint(covariant _TrendChartPainter old) =>
      old.points != points ||
      old.color != color ||
      old.labelColor != labelColor;
}

String _metricName(ChartMetric metric) => switch (metric) {
  ChartMetric.estimatedOneRepMax => 'Geschätztes 1RM',
  ChartMetric.maxWeight => _maxWeightLabel,
  ChartMetric.volume => 'Volumen',
  ChartMetric.maxLoad => _maxLoadLabel,
  ChartMetric.maxDistance => _maxDistanceLabel,
  ChartMetric.maxDuration => _maxDurationLabel,
};

String _chartDescription(
  ChartMetric metric,
  List<ChartPoint> points,
  WeightUnit unit,
) {
  return '${_metricName(metric)} im Verlauf. ${points.map((point) => '${formatGermanLongDate(point.startedAtUtc)}: ${_formatValue(metric, point.value, unit)}').join(', ')}';
}

double _minOf(List<ChartPoint> points) =>
    points.map((point) => point.value).reduce((a, b) => a < b ? a : b);

double _maxValueOf(List<ChartPoint> points) =>
    points.map((point) => point.value).reduce((a, b) => a > b ? a : b);

String _formatValue(ChartMetric metric, double value, WeightUnit unit) =>
    switch (metric) {
      ChartMetric.volume => formatStatisticsVolume(value, unit),
      ChartMetric.maxDistance => distanceText(value.round()).text,
      ChartMetric.maxDuration => durationText(value.round()).text,
      ChartMetric.estimatedOneRepMax ||
      ChartMetric.maxWeight ||
      ChartMetric.maxLoad => formatStatisticsWeight(value, unit),
    };

String _recordValue(RecordKind kind, double value, WeightUnit unit) =>
    switch (kind) {
      RecordKind.maxRepetitions => '${value.toInt()} Wdh.',
      RecordKind.volume => formatStatisticsVolume(value, unit),
      _ =>
        timedRecordText(kind, value, unit)?.text ??
            formatStatisticsWeight(value, unit),
    };

String _formatDate(DateTime utc) => formatGermanDate(utc);

/// Kontext der Übung: Muskeln, Wochenanteile, Pläne, Analyse und Alternativen,
/// wie `get_exercise_context` und `get_exercise_alternatives`.
class _ContextBody extends StatelessWidget {
  const _ContextBody({required this.model, required this.onOpen});

  final ExerciseStatisticsViewModel model;
  final void Function(String exerciseId) onOpen;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final exerciseContext = model.exerciseContext;
    if (!model.hasLoadedContext) {
      return const SizedBox(
        height: 160,
        child: Center(child: CupertinoActivityIndicator()),
      );
    }
    if (model.contextErrorMessage case final message?) {
      return GainerCard(
        child: Text(
          message,
          style: GainerTypography.body.copyWith(color: colors.destructive),
        ),
      );
    }
    if (exerciseContext == null) {
      return GainerCard(
        padding: const EdgeInsets.all(GainerSpacing.l),
        child: Text(
          'Die Übung steht nicht mehr im Katalog.',
          textAlign: TextAlign.center,
          style: GainerTypography.body.copyWith(color: colors.secondaryText),
        ),
      );
    }
    final analysis = exerciseContext.analysis;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        GainerGroupedSection(
          key: const ValueKey('context-analysis'),
          header: 'Verlauf · 3 Monate',
          children: [
            if (analysis == null)
              GainerListRow(
                title: model.contextIsTimed
                    ? 'Für Übungen auf Zeit oder Strecke gibt es keine Empfehlung.'
                    : 'Keine Einheit im Zeitraum',
              )
            else ...[
              GainerListRow(
                title: 'Status',
                subtitle: recommendationLabel(analysis.recommendation.kind),
                value: analysisStatusLabel(analysis.status),
              ),
              for (final session in exerciseContext.recentSessions)
                GainerListRow(
                  title: formatGermanWeekdayDate(session.day.toDateTime()),
                  subtitle:
                      '${session.workingSets} Sätze · Volumen '
                      '${formatStatisticsVolume(session.volumeKg, model.weightUnit)}',
                  value:
                      '1RM ${formatStatisticsWeight(session.estimatedOneRepMaxKg, model.weightUnit)}',
                ),
            ],
          ],
        ),
        if (analysis != null &&
            (analysis.status == ExerciseProgressStatus.stagnating ||
                analysis.status == ExerciseProgressStatus.regressing)) ...[
          const SizedBox(height: GainerSpacing.m),
          AnalysisCausesSection(causes: analysis.causes),
        ],
        const SizedBox(height: GainerSpacing.m),
        ExerciseContextSections(context: exerciseContext),
        const SizedBox(height: GainerSpacing.m),
        ExerciseAlternativesSection(
          alternatives: model.alternatives,
          onOpen: (alternative) => onOpen(alternative.exerciseId),
        ),
      ],
    );
  }
}
