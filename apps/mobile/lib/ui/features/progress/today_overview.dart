import 'package:flutter/cupertino.dart';

import '../../../data/models/api/api_models.dart';
import '../../../domain/models/body/body_weight_format.dart';
import '../../../domain/models/german_number_format.dart';
import '../../../domain/models/training/workout_input.dart';
import '../../core/components/components.dart';
import '../../core/german_date_time.dart' show formatGermanMediumDate;
import '../../core/theme.dart';
import '../training/training_format.dart';
import 'bodyweight_missing_hint.dart';
import 'progress_view_model.dart';
import 'weight_age.dart';

/// Inhalte des früheren Tabs „Heute“ für die Tagesansicht von heute im
/// Kalender: Gewichtsverlauf und Trainingsübersicht aus dem Dashboard
/// ([ProgressViewModel]). Die Ernährung von heute zeigt der Kalender selbst.
class TodayWeightOverview extends StatelessWidget {
  const TodayWeightOverview({
    required this.viewModel,
    required this.today,
    this.todayWeightKg,
    this.todayBodyFatPercent,
    this.todayLeanBodyMassKg,
    required this.weightUnit,
    this.onTap,
    super.key,
  });

  final ProgressViewModel viewModel;
  final DateTime today;

  /// Gewichtseinheit des Kontos; gespeichert wird in kg.
  final WeightUnit weightUnit;

  /// Lokal erfasstes Gewicht von heute. Es ersetzt den Dashboard-Wert, der
  /// erst nach dem nächsten Abruf aktuell wäre.
  final double? todayWeightKg;

  /// Lokal gespeicherte Waagenwerte von heute; ersetzen wie [todayWeightKg]
  /// die Dashboard-Werte.
  final double? todayBodyFatPercent;
  final double? todayLeanBodyMassKg;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final data = viewModel.dashboard;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (viewModel.isLoading && data == null)
          const Center(child: CupertinoActivityIndicator()),
        if (viewModel.errorMessage case final error?) ...[
          _Notice(text: error, action: viewModel.load),
          if (data != null) const SizedBox(height: GainerSpacing.m),
        ],
        if (data != null)
          _WeightCard(
            data: data,
            today: today,
            todayWeightKg: todayWeightKg,
            todayBodyFatPercent: todayBodyFatPercent,
            todayLeanBodyMassKg: todayLeanBodyMassKg,
            unit: weightUnit,
            onTap: onTap,
          ),
      ],
    );
  }
}

/// Trainingsübersicht der letzten Tage mit Hinweisen zum Dashboard-Stand.
/// Ohne Dashboard-Daten bleibt sie leer.
class TodayTrainingOverview extends StatelessWidget {
  const TodayTrainingOverview({
    required this.viewModel,
    required this.weightUnit,
    this.onTap,
    super.key,
  });

  final ProgressViewModel viewModel;

  /// Gewichtseinheit des Kontos für das Trainingsvolumen.
  final WeightUnit weightUnit;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final data = viewModel.dashboard;
    if (data == null) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _TrainingCard(data: data, unit: weightUnit, onTap: onTap),
        if (data.training.bodyweightMissing) ...[
          const SizedBox(height: GainerSpacing.m),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: GainerSpacing.xs),
            child: BodyweightMissingHint(),
          ),
        ],
        if (viewModel.dashboardIsStale) ...[
          const SizedBox(height: GainerSpacing.m),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: GainerSpacing.xs),
            child: Text(
              'Gespeicherte Fortschrittsdaten · möglicherweise veraltet',
              style: GainerTypography.label.copyWith(color: colors.warning),
            ),
          ),
        ],
      ],
    );
  }
}

String _isoDate(DateTime day) =>
    '${day.year.toString().padLeft(4, '0')}-'
    '${day.month.toString().padLeft(2, '0')}-'
    '${day.day.toString().padLeft(2, '0')}';

/// Antippbare Karte mit Titel und Chevron oben rechts.
class _OverviewCard extends StatelessWidget {
  const _OverviewCard({
    required this.title,
    required this.onTap,
    required this.children,
  });

  final String title;

  /// Ohne Ziel ist die Karte reine Anzeige: kein Pfeil, kein Button.
  final VoidCallback? onTap;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final card = SizedBox(
      width: double.infinity,
      child: GainerCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    title,
                    style: GainerTypography.cardTitle.copyWith(
                      color: colors.primaryText,
                    ),
                  ),
                ),
                if (onTap != null)
                  Icon(
                    CupertinoIcons.chevron_forward,
                    size: 16,
                    color: colors.placeholderText,
                  ),
              ],
            ),
            const SizedBox(height: GainerSpacing.xs),
            ...children,
          ],
        ),
      ),
    );
    final tap = onTap;
    if (tap == null) return card;
    return CupertinoButton(
      padding: EdgeInsets.zero,
      minimumSize: Size.zero,
      pressedOpacity: .7,
      alignment: Alignment.topLeft,
      onPressed: tap,
      child: card,
    );
  }
}

/// Große Kennzahl mit kleiner Einheit daneben.
class _BigFigure extends StatelessWidget {
  const _BigFigure({required this.value, this.unit});

  final String value;
  final String? unit;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    return Text.rich(
      TextSpan(
        text: value,
        style: GainerTypography.largeTitle.copyWith(color: colors.primaryText),
        children: [
          if (unit != null)
            TextSpan(
              text: ' $unit',
              style: GainerTypography.body.copyWith(
                color: colors.secondaryText,
              ),
            ),
        ],
      ),
    );
  }
}

class _SecondaryText extends StatelessWidget {
  const _SecondaryText(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Text(
    text,
    style: GainerTypography.body.copyWith(
      color: GainerDesign.colorsOf(context).secondaryText,
    ),
  );
}

class _WeightCard extends StatelessWidget {
  const _WeightCard({
    required this.data,
    required this.today,
    required this.unit,
    required this.onTap,
    this.todayWeightKg,
    this.todayBodyFatPercent,
    this.todayLeanBodyMassKg,
  });

  final ApiDashboardInsights data;
  final DateTime today;
  final double? todayWeightKg;
  final double? todayBodyFatPercent;
  final double? todayLeanBodyMassKg;
  final WeightUnit unit;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final local = todayWeightKg;
    final latest = local == null
        ? data.latestWeight
        : ApiWeightPoint(date: _isoDate(today), weightKg: local);
    final trend = data.weight.trendKgPerWeek;
    final goal = data.activeGoal;
    return _OverviewCard(
      title: 'Gewicht',
      onTap: onTap,
      children: [
        if (latest == null) ...[
          const _SecondaryText('Noch kein Gewicht'),
          if (onTap != null) ...[
            const SizedBox(height: GainerSpacing.xxs),
            Text(
              'Check-in eintragen',
              style: GainerTypography.body.copyWith(color: colors.accent),
            ),
          ],
        ] else ...[
          // Bei großer Schrift rutscht der Trend unter die Zahl, statt sie
          // umzubrechen.
          SizedBox(
            width: double.infinity,
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.end,
              spacing: GainerSpacing.xs,
              children: [
                _BigFigure(
                  value: formatGermanNumber(unit.fromKg(latest.weightKg)),
                  unit: unit.label,
                ),
                if (trend != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: GainerSpacing.xxs),
                    child: Text(
                      formatBodyWeightTrend(trend, unit),
                      style: GainerTypography.label.copyWith(
                        color: colors.secondaryText,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: GainerSpacing.xxs),
          _WeightAgeLabel(age: WeightAge.fromDate(latest.date, today)),
          // Das Gewicht ist nicht von heute: Die Karte führt zum Check-in.
          if (onTap != null &&
              local == null &&
              latest.date != _isoDate(today)) ...[
            const SizedBox(height: GainerSpacing.xxs),
            Text(
              'Check-in eintragen',
              style: GainerTypography.body.copyWith(color: colors.accent),
            ),
          ],
          if (data.weightSeries.length > 1) ...[
            const SizedBox(height: GainerSpacing.s),
            _WeightChart(
              points: data.weightSeries,
              unit: unit,
              goalKg: goal?.targetWeightKg,
              today: today,
            ),
          ],
          _BodyCompositionLines(
            data: data.bodyComposition,
            todayIso: _isoDate(today),
            todayBodyFatPercent: todayBodyFatPercent,
            todayLeanBodyMassKg: todayLeanBodyMassKg,
            unit: unit,
          ),
          // Mit Verlauf steht das Ziel an der Grafik.
          if (goal != null && data.weightSeries.length <= 1) ...[
            const SizedBox(height: GainerSpacing.xs),
            Text(
              'Ziel ${formatBodyWeight(goal.targetWeightKg, unit)}',
              style: GainerTypography.label.copyWith(
                color: colors.secondaryText,
              ),
            ),
          ],
        ],
      ],
    );
  }
}

/// Körperfett und fettfreie Masse unter dem Gewichtsverlauf; ohne Werte
/// leer.
class _BodyCompositionLines extends StatelessWidget {
  const _BodyCompositionLines({
    required this.data,
    required this.todayIso,
    required this.todayBodyFatPercent,
    required this.todayLeanBodyMassKg,
    required this.unit,
  });

  final ApiBodyCompositionInsights? data;
  final String todayIso;
  final double? todayBodyFatPercent;
  final double? todayLeanBodyMassKg;
  final WeightUnit unit;

  @override
  Widget build(BuildContext context) {
    final bodyFat = shownBodyCompositionValue(
      data?.bodyFatPercent,
      todayBodyFatPercent,
      todayIso,
    );
    final leanMass = shownBodyCompositionValue(
      data?.leanBodyMassKg,
      todayLeanBodyMassKg,
      todayIso,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (bodyFat != null) ...[
          const SizedBox(height: GainerSpacing.xs),
          _BodyCompositionLine(
            key: const ValueKey('overview-body-fat'),
            value: 'Körperfett ${formatBodyFatPercent(bodyFat.value)}',
            change: switch (bodyFat.change) {
              final change? => '${_signed(change)} %-Punkte',
              null => null,
            },
          ),
        ],
        if (leanMass != null) ...[
          const SizedBox(height: GainerSpacing.xxs),
          _BodyCompositionLine(
            key: const ValueKey('overview-lean-mass'),
            value: 'Fettfreie Masse ${formatBodyWeight(leanMass.value, unit)}',
            change: switch (leanMass.change) {
              final change? => '${_signed(unit.fromKg(change))} ${unit.label}',
              null => null,
            },
          ),
        ],
      ],
    );
  }
}

/// Angezeigter Wert einer Messgröße der Körperzusammensetzung mit der
/// Veränderung im Zeitraum. Ein lokal gespeicherter Wert von heute ([local])
/// ersetzt den Dashboard-Wert; die Veränderung bezieht sich dann weiter auf
/// die erste Messung im Zeitraum. Null ohne Wert.
({double value, double? change})? shownBodyCompositionValue(
  ApiBodyCompositionValue? server,
  double? local,
  String todayIso,
) {
  if (local == null) {
    return server == null
        ? null
        : (value: server.latest, change: server.changeInPeriod);
  }
  if (server == null) return (value: local, change: null);
  final onlyToday = server.date == todayIso && server.changeInPeriod == null;
  final first = server.latest - (server.changeInPeriod ?? 0);
  return (value: local, change: onlyToday ? null : local - first);
}

/// „+0,4“, „−0,8“ oder „0“.
String _signed(double value) {
  final text = formatGermanNumber(value);
  return value > 0 && text != '0' ? '+$text' : text;
}

/// „Körperfett 23 %“ mit der Veränderung im Zeitraum daneben; bei großer
/// Schrift rutscht die Veränderung darunter.
class _BodyCompositionLine extends StatelessWidget {
  const _BodyCompositionLine({required this.value, this.change, super.key});

  final String value;
  final String? change;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    return SizedBox(
      width: double.infinity,
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        spacing: GainerSpacing.xs,
        children: [
          Text(value, style: GainerTypography.body),
          if (change case final text?)
            Text(
              text,
              style: GainerTypography.label.copyWith(
                color: colors.secondaryText,
              ),
            ),
        ],
      ),
    );
  }
}

class _WeightAgeLabel extends StatelessWidget {
  const _WeightAgeLabel({required this.age});

  final WeightAge age;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final color = switch (age.severity) {
      WeightAgeSeverity.fresh => colors.secondaryText,
      WeightAgeSeverity.aging => colors.warning,
      WeightAgeSeverity.stale => colors.destructive,
    };
    return Semantics(
      label: 'Letztes Gewicht: ${age.label}',
      excludeSemantics: true,
      child: Text(
        age.label,
        style: GainerTypography.body.copyWith(color: color),
      ),
    );
  }
}

class _TrainingCard extends StatelessWidget {
  const _TrainingCard({
    required this.data,
    required this.unit,
    required this.onTap,
  });

  final ApiDashboardInsights data;
  final WeightUnit unit;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final count = data.workoutsLast7Days;
    return _OverviewCard(
      title: 'Trainingsübersicht',
      onTap: onTap,
      children: [
        if (count == 0)
          const _SecondaryText('Noch kein Training diese Woche')
        else ...[
          _BigFigure(
            value: '$count',
            unit: count == 1 ? 'Training in 7 Tagen' : 'Trainings in 7 Tagen',
          ),
          const SizedBox(height: GainerSpacing.xxs),
          _SecondaryText(
            'Volumen ${formatStatisticsVolume(data.training.volumeKgRepetitions, unit)} · 30 Tage',
          ),
        ],
      ],
    );
  }
}

class _Notice extends StatelessWidget {
  const _Notice({required this.text, required this.action});
  final String text;
  final VoidCallback action;
  @override
  Widget build(BuildContext context) => Column(
    children: [
      Text(text, textAlign: TextAlign.center),
      GainerPillButton(
        label: 'Erneut versuchen',
        variant: GainerPillVariant.tonal,
        expand: true,
        onPressed: action,
      ),
    ],
  );
}

/// Sprechbarer Text je Messpunkt, z. B. „20.10.2026: 80,5 kg“.
String weightPointLabel(ApiWeightPoint point, WeightUnit unit) {
  final day = _calendarDay(point.date);
  final date = day == null ? point.date : formatGermanDate(day);
  return '$date: ${formatBodyWeight(point.weightKg, unit)}';
}

/// Kurze Textalternative zum Gewichtsverlauf: Zeitraum mit erstem und
/// letztem Wert, dazu Minimum und Maximum, statt jeden Punkt vorzulesen.
String weightChartLabel(
  List<ApiWeightPoint> points,
  WeightUnit unit, {
  double? goalKg,
}) {
  final goal = goalKg == null ? '' : ' Ziel ${formatBodyWeight(goalKg, unit)}.';
  if (points.isEmpty) {
    return goal.isEmpty
        ? 'Gewichtsverlauf ohne Messungen'
        : 'Gewichtsverlauf ohne Messungen.$goal';
  }
  if (points.length == 1) {
    final single =
        'Gewichtsverlauf, eine Messung: '
        '${weightPointLabel(points.single, unit)}';
    return goal.isEmpty ? single : '$single.$goal';
  }
  var min = points.first.weightKg;
  var max = min;
  for (final point in points) {
    if (point.weightKg < min) min = point.weightKg;
    if (point.weightKg > max) max = point.weightKg;
  }
  return 'Gewichtsverlauf, ${points.length} Messungen, von '
      '${weightPointLabel(points.first, unit)} bis '
      '${weightPointLabel(points.last, unit)}. Niedrigster Wert '
      '${formatBodyWeight(min, unit)}, höchster Wert '
      '${formatBodyWeight(max, unit)}.$goal';
}

/// Lage des Zielgewichts zum gezeigten Verlauf.
enum WeightGoalPosition { inRange, below, above }

/// Liegt [goalKg] zwischen dem niedrigsten und höchsten Messwert, zeichnet
/// die Grafik eine Ziellinie; sonst zeigt die Beschriftung die Richtung.
WeightGoalPosition weightGoalPosition(
  List<ApiWeightPoint> points,
  double goalKg,
) {
  final (min, max) = _weightRange(points);
  if (goalKg < min) return WeightGoalPosition.below;
  if (goalKg > max) return WeightGoalPosition.above;
  return WeightGoalPosition.inRange;
}

(double, double) _weightRange(List<ApiWeightPoint> points) {
  var min = points.first.weightKg;
  var max = min;
  for (final point in points) {
    if (point.weightKg < min) min = point.weightKg;
    if (point.weightKg > max) max = point.weightKg;
  }
  return (min, max);
}

/// Zeitraum des Verlaufs aus erstem und letztem Messtag: „28. Nov. – 1. Dez.“.
/// Ohne lesbare Daten `null`.
String? weightChartPeriod(List<ApiWeightPoint> points, DateTime today) {
  if (points.length < 2) return null;
  final first = _localDay(points.first.date);
  final last = _localDay(points.last.date);
  if (first == null || last == null) return null;
  return '${formatGermanMediumDate(first, today: today)} – '
      '${formatGermanMediumDate(last, today: today)}';
}

/// Lokaler Kalendertag aus `yyyy-MM-dd`, damit das Datum in jeder Zeitzone
/// derselbe Tag bleibt.
DateTime? _localDay(String date) {
  final match = _datePart.firstMatch(date);
  if (match == null) return null;
  return DateTime(
    int.parse(match[1]!),
    int.parse(match[2]!),
    int.parse(match[3]!),
  );
}

final _datePart = RegExp(r'^(\d{4})-(\d{2})-(\d{2})');

/// Kalendertag aus dem Datumsteil `yyyy-MM-dd`, ohne Uhrzeit und Offset.
DateTime? _calendarDay(String date) {
  final match = _datePart.firstMatch(date);
  if (match == null) return null;
  return DateTime.utc(
    int.parse(match[1]!),
    int.parse(match[2]!),
    int.parse(match[3]!),
  );
}

/// Abstand der Marker vom Rand: Radius plus halbe Strichbreite.
const _markerInset = 5.0;

/// Bildschirmposition je Messpunkt. x folgt dem Datum, y dem Gewicht.
/// Fehlen gültige oder verschiedene Daten, verteilt x nach Index.
List<Offset> weightChartPositions(List<ApiWeightPoint> points, Size size) {
  if (points.isEmpty) return const [];
  final xAt = _weightChartX(points, size.width);
  final yAt = _weightChartY(points, size.height);
  return [for (var i = 0; i < points.length; i++) Offset(xAt(i), yAt(i))];
}

/// x-Position je Messpunkt: nach Datum, sonst gleichmäßig nach Index.
double Function(int index) _weightChartX(
  List<ApiWeightPoint> points,
  double width,
) {
  final days = _leadingCalendarDays(points);
  final byDate = days.length == points.length && points.length > 1;
  final (firstDay, dateSpan) = byDate ? _dayRange(days) : (0, 0);
  final inset = width < 2 * _markerInset ? width / 2 : _markerInset;
  final usable = width - 2 * inset;
  return (index) => points.length == 1
      ? width / 2
      : inset +
            usable * _xShare(index, points.length, days, firstDay, dateSpan);
}

/// Tagesnummern der Messpunkte bis zum ersten ungültigen Datum.
List<int> _leadingCalendarDays(List<ApiWeightPoint> points) {
  final days = <int>[];
  for (final point in points) {
    final day = _calendarDay(point.date);
    if (day == null) break;
    days.add(day.millisecondsSinceEpoch ~/ Duration.millisecondsPerDay);
  }
  return days;
}

/// Erster Tag und Spannweite in Tagen.
(int, int) _dayRange(List<int> days) {
  final first = days.reduce((a, b) => a < b ? a : b);
  final last = days.reduce((a, b) => a > b ? a : b);
  return (first, last - first);
}

/// Anteil (0 bis 1) der Achse: nach Datum, ohne Datumsspanne nach Index.
double _xShare(int index, int count, List<int> days, int firstDay, int span) =>
    span > 0 ? (days[index] - firstDay) / span : index / (count - 1);

/// y-Position je Messpunkt: höheres Gewicht weiter oben.
double Function(int index) _weightChartY(
  List<ApiWeightPoint> points,
  double height,
) {
  var minValue = points.first.weightKg;
  var maxValue = minValue;
  for (final point in points) {
    if (point.weightKg < minValue) minValue = point.weightKg;
    if (point.weightKg > maxValue) maxValue = point.weightKg;
  }
  final range = maxValue - minValue;
  return (index) {
    if (range == 0) return height / 2;
    return height -
        12 -
        ((points[index].weightKg - minValue) / range) * (height - 24);
  };
}

/// Verlauf mit Ziellinie (wenn das Ziel im gezeigten Bereich liegt) und
/// darunter Zeitraum und Zielgewicht.
class _WeightChart extends StatelessWidget {
  const _WeightChart({
    required this.points,
    required this.unit,
    required this.today,
    this.goalKg,
  });
  final List<ApiWeightPoint> points;
  final WeightUnit unit;
  final DateTime today;
  final double? goalKg;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final goal = goalKg;
    final position = goal == null ? null : weightGoalPosition(points, goal);
    final period = weightChartPeriod(points, today);
    final caption = GainerTypography.label.copyWith(
      color: colors.secondaryText,
    );
    return Semantics(
      label: weightChartLabel(points, unit, goalKg: goal),
      excludeSemantics: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: 80,
            child: CustomPaint(
              key: const ValueKey('today-weight-chart'),
              painter: _WeightChartPainter(
                points,
                colors.accent,
                goalKg: position == WeightGoalPosition.inRange ? goal : null,
                goalColor: colors.secondaryText,
              ),
              child: const SizedBox.expand(),
            ),
          ),
          if (period != null || goal != null) ...[
            const SizedBox(height: GainerSpacing.xxs),
            // Bei großer Schrift rutscht das Ziel unter den Zeitraum.
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: GainerSpacing.s,
              runSpacing: GainerSpacing.xxs,
              children: [
                if (period != null)
                  Text(
                    period,
                    key: const ValueKey('today-weight-period'),
                    style: caption,
                  ),
                if (goal != null)
                  Row(
                    key: const ValueKey('today-weight-goal'),
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (position == WeightGoalPosition.inRange) ...[
                        CustomPaint(
                          size: const Size(16, 2),
                          painter: _DashPainter(colors.secondaryText),
                        ),
                        const SizedBox(width: GainerSpacing.xxs),
                      ],
                      Text(
                        'Ziel ${formatBodyWeight(goal, unit)}'
                        '${switch (position) {
                          WeightGoalPosition.below => ' ↓',
                          WeightGoalPosition.above => ' ↑',
                          _ => '',
                        }}',
                        style: caption,
                      ),
                    ],
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// Kurzes gestricheltes Stück als Legende der Ziellinie.
class _DashPainter extends CustomPainter {
  const _DashPainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    _drawDashedLine(
      canvas,
      Offset(0, size.height / 2),
      Offset(size.width, size.height / 2),
      Paint()
        ..color = color
        ..strokeWidth = 1.5,
    );
  }

  @override
  bool shouldRepaint(_DashPainter old) => old.color != color;
}

void _drawDashedLine(Canvas canvas, Offset from, Offset to, Paint paint) {
  const dash = 4.0;
  const gap = 3.0;
  final length = (to - from).distance;
  final direction = (to - from) / length;
  for (var start = 0.0; start < length; start += dash + gap) {
    final end = (start + dash).clamp(0, length).toDouble();
    canvas.drawLine(from + direction * start, from + direction * end, paint);
  }
}

class _WeightChartPainter extends CustomPainter {
  _WeightChartPainter(
    this.points,
    this.color, {
    this.goalKg,
    required this.goalColor,
  });
  final List<ApiWeightPoint> points;
  final Color color;

  /// Ziel im gezeigten Bereich; sonst `null` und keine Linie.
  final double? goalKg;
  final Color goalColor;

  @override
  void paint(Canvas canvas, Size size) {
    if (points.isEmpty) {
      return;
    }
    final positions = weightChartPositions(points, size);
    final paint = Paint()
      ..color = color
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    final gridPaint = Paint()
      ..color = color.withValues(alpha: .14)
      ..strokeWidth = 1;
    for (final fraction in [0.2, 0.5, 0.8]) {
      final y = size.height * fraction;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }
    if (goalKg case final goal?) {
      // Dieselbe Skala wie die Messpunkte (siehe _weightChartY).
      final (min, max) = _weightRange(points);
      final range = max - min;
      final y = range == 0
          ? size.height / 2
          : size.height - 12 - ((goal - min) / range) * (size.height - 24);
      _drawDashedLine(
        canvas,
        Offset(0, y),
        Offset(size.width, y),
        Paint()
          ..color = goalColor
          ..strokeWidth = 1.5,
      );
    }
    if (positions.length > 1) {
      final path = Path()..moveTo(positions.first.dx, positions.first.dy);
      for (final position in positions.skip(1)) {
        path.lineTo(position.dx, position.dy);
      }
      canvas.drawPath(path, paint);
    }
    final markerPaint = Paint()
      ..color = color
      ..style = PaintingStyle.fill;
    for (final position in positions) {
      canvas.drawCircle(position, positions.length == 1 ? 4 : 3.5, markerPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _WeightChartPainter oldDelegate) =>
      oldDelegate.points != points ||
      oldDelegate.color != color ||
      oldDelegate.goalKg != goalKg ||
      oldDelegate.goalColor != goalColor;
}
