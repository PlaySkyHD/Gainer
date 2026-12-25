import 'package:flutter/cupertino.dart';

import '../../../../domain/models/body/body_measurement.dart';
import '../../../../domain/models/german_number_format.dart';
import '../../../../domain/models/training/training_schedule.dart'
    show LocalDay;
import '../../../core/components/components.dart';
import '../../../core/theme.dart';
import '../../cardio/cardio_progress_charts.dart';
import 'body_measurement_format.dart';
import 'body_measurements_view_model.dart';

Future<void> openBodyMeasureHistory(
  BuildContext context, {
  required BodyMeasurementsViewModel measurements,
  required BodyMeasure measure,
  required DateTime Function() clock,
}) => Navigator.of(context).push<void>(
  CupertinoPageRoute<void>(
    builder: (_) => BodyMeasureHistoryScreen(
      measurements: measurements,
      measure: measure,
      clock: clock,
    ),
  ),
);

/// Zeitraum des Verlaufs in Monaten bis heute; null zeigt alles.
enum MeasureHistoryPeriod {
  threeMonths('3 Monate', 3),
  year('1 Jahr', 12),
  all('Alles', null);

  const MeasureHistoryPeriod(this.label, this.months);

  final String label;
  final int? months;

  /// Erster Tag des Zeitraums als „JJJJ-MM-TT“. Fehlt der Tag im Zielmonat,
  /// zählt er in den Folgemonat weiter (31. Mai − 3 Monate = 3. März).
  String? from(DateTime today) => switch (months) {
    final months? => LocalDay(
      today.year,
      today.month - months,
      today.day,
    ).toIso(),
    null => null,
  };
}

/// Verlauf eines Maßes: Linie, Veränderung im Zeitraum und die Werte.
class BodyMeasureHistoryScreen extends StatefulWidget {
  const BodyMeasureHistoryScreen({
    required this.measurements,
    required this.measure,
    required this.clock,
    super.key,
  });

  final BodyMeasurementsViewModel measurements;
  final BodyMeasure measure;
  final DateTime Function() clock;

  @override
  State<BodyMeasureHistoryScreen> createState() =>
      _BodyMeasureHistoryScreenState();
}

class _BodyMeasureHistoryScreenState extends State<BodyMeasureHistoryScreen> {
  MeasureHistoryPeriod _period = MeasureHistoryPeriod.year;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.measurements,
    builder: (context, _) {
      final today = widget.clock();
      final series = widget.measurements.seriesOf(
        widget.measure,
        from: _period.from(today),
      );
      return GainerScaffold(
        title: widget.measure.label,
        children: [
          GainerSegmentedControl<MeasureHistoryPeriod>(
            key: const ValueKey('measure-period'),
            semanticsGroupLabel: 'Zeitraum',
            value: _period,
            options: {
              for (final period in MeasureHistoryPeriod.values)
                period: period.label,
            },
            onChanged: (value) => setState(() => _period = value),
          ),
          const SizedBox(height: GainerSpacing.m),
          if (series == null)
            const GainerGroupedSection(
              children: [
                GainerListRow(title: 'Keine Messung in diesem Zeitraum.'),
              ],
            )
          else ...[
            GainerCard(
              child: _MeasureChart(series: series, today: today),
            ),
            const SizedBox(height: GainerSpacing.l),
            GainerGroupedSection(
              header: 'Messungen',
              children: [
                for (final value in series.values.reversed)
                  GainerListRow(
                    title: formatMeasureDate(value.localDate, today),
                    value: formatCentimeters(value.centimeters),
                  ),
              ],
            ),
          ],
        ],
      );
    },
  );
}

class _MeasureChart extends StatelessWidget {
  const _MeasureChart({required this.series, required this.today});

  final BodyMeasureSeries series;
  final DateTime today;

  /// Punkte im Abstand ihrer Tage; ein einzelner steht in der Mitte.
  List<ChartPoint> _points() {
    final first = _day(series.first);
    final span = _day(series.latest).difference(first).inDays;
    return [
      for (final value in series.values)
        ChartPoint(
          span == 0 ? 0.5 : _day(value).difference(first).inDays / span,
          value.centimeters,
        ),
    ];
  }

  /// In UTC, damit die Zeitumstellung keinen Tag verkürzt.
  static DateTime _day(MeasuredValue value) =>
      DateTime.parse('${value.localDate}T00:00:00Z');

  String _semanticLabel() {
    final first = series.first;
    final latest = series.latest;
    return [
      'Verlauf ${series.measure.label}',
      if (series.values.length == 1)
        '1 Messung'
      else ...[
        '${series.values.length} Messungen',
        'zuerst ${formatCentimeters(first.centimeters)} am '
            '${formatMeasureDate(first.localDate, today)}',
      ],
      'zuletzt ${formatCentimeters(latest.centimeters)} am '
          '${formatMeasureDate(latest.localDate, today)}',
    ].join(', ');
  }

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final caption = GainerTypography.label.copyWith(
      color: colors.secondaryText,
    );
    final change = series.tenthsSinceFirst;
    final latest = formatMeasureDate(series.latest.localDate, today);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        CardioLineChart(
          key: const ValueKey('measure-chart'),
          series: [ChartSeries(points: _points(), color: colors.primaryText)],
          gridColor: colors.separator,
          labelStyle: GainerTypography.caption.copyWith(
            color: colors.secondaryText,
          ),
          axisFormat: formatGermanNumber,
          height: 180,
          semanticLabel: _semanticLabel(),
        ),
        const SizedBox(height: GainerSpacing.xs),
        // Bei großer Schrift rutscht die Veränderung unter den Zeitraum.
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          spacing: GainerSpacing.s,
          runSpacing: GainerSpacing.xxs,
          children: [
            Text(
              change == null
                  ? latest
                  : '${formatMeasureDate(series.first.localDate, today)} – '
                        '$latest',
              style: caption,
            ),
            if (change != null)
              Text(
                '${formatMeasureChange(change)} im Zeitraum',
                key: const ValueKey('measure-change'),
                style: caption.copyWith(color: colors.primaryText),
              ),
          ],
        ),
      ],
    );
  }
}
