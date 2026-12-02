import 'dart:math' as math;

import 'package:flutter/cupertino.dart';

import '../../../data/models/api/api_models.dart';
import '../../../domain/models/body/body_weight_format.dart';
import '../../../domain/models/german_number_format.dart';
import '../../../domain/models/training/workout_input.dart';
import '../../core/components/components.dart';
import '../../core/german_date_time.dart'
    show formatGermanDate, formatGermanLongDate;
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
    this.goalWeightKg,
    required this.weightUnit,
    this.onTap,
    super.key,
  });

  final ProgressViewModel viewModel;
  final DateTime today;

  /// Zielgewicht des lokal gespeicherten aktiven Körperziels. Es ersetzt
  /// wie [todayWeightKg] den Dashboard-Wert, damit ein gerade geändertes
  /// Ziel sofort im Verlauf steht; ohne Wert gilt das Ziel des Dashboards.
  final double? goalWeightKg;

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
            goalWeightKg: goalWeightKg,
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
    this.goalWeightKg,
  });

  final ApiDashboardInsights data;
  final DateTime today;
  final double? todayWeightKg;

  /// Lokales Zielgewicht; ersetzt das des Dashboards.
  final double? goalWeightKg;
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
    final goal = goalWeightKg ?? data.activeGoal?.targetWeightKg;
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
              goalKg: goal,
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
              'Ziel ${formatBodyWeight(goal, unit)}',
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

/// Sprechbarer Text je Messpunkt mit ausgeschriebenem Datum, z. B.
/// „Dienstag, 20. Oktober: 80,5 kg“ (außerhalb des Jahres von [today] mit
/// Jahr).
String weightPointLabel(
  ApiWeightPoint point,
  WeightUnit unit, {
  DateTime? today,
}) {
  final day = _calendarDay(point.date);
  final date = day == null
      ? point.date
      : formatGermanLongDate(day, today: today);
  return '$date: ${formatBodyWeight(point.weightKg, unit)}';
}

/// Kurze Textalternative zum Gewichtsverlauf: Zeitraum mit erstem und
/// letztem Wert, dazu Minimum und Maximum, statt jeden Punkt vorzulesen.
String weightChartLabel(
  List<ApiWeightPoint> points,
  WeightUnit unit, {
  double? goalKg,
  DateTime? today,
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
        '${weightPointLabel(points.single, unit, today: today)}';
    return goal.isEmpty ? single : '$single.$goal';
  }
  var min = points.first.weightKg;
  var max = min;
  for (final point in points) {
    if (point.weightKg < min) min = point.weightKg;
    if (point.weightKg > max) max = point.weightKg;
  }
  return 'Gewichtsverlauf, ${points.length} Messungen, von '
      '${weightPointLabel(points.first, unit, today: today)} bis '
      '${weightPointLabel(points.last, unit, today: today)}. Niedrigster Wert '
      '${formatBodyWeight(min, unit)}, höchster Wert '
      '${formatBodyWeight(max, unit)}.$goal';
}

/// Lage des Zielgewichts zum gezeigten Verlauf: [inRange] heißt im oder
/// nahe am Bereich der Messwerte, die Grafik zeichnet dann die Ziellinie.
enum WeightGoalPosition { inRange, below, above }

/// So weit darf ein Ziel außerhalb der Messwerte liegen und wird noch als
/// Linie gezeichnet: die halbe Spanne der Messwerte, mindestens 1 kg. So
/// bleibt der Verlauf mindestens zwei Drittel so hoch wie ohne Ziel (bei
/// sehr ruhigem Gewicht weniger, dann zeigt die Linie gerade den Abstand).
const _goalNearMinKg = 1.0;

/// Liegt [goalKg] im oder nahe am Bereich der Messwerte, zeichnet die
/// Grafik eine Ziellinie; sonst zeigt die Beschriftung die Richtung.
WeightGoalPosition weightGoalPosition(
  List<ApiWeightPoint> points,
  double goalKg,
) {
  final (min, max) = _weightRange(points);
  final near = math.max((max - min) / 2, _goalNearMinKg);
  if (goalKg < min - near) return WeightGoalPosition.below;
  if (goalKg > max + near) return WeightGoalPosition.above;
  return WeightGoalPosition.inRange;
}

/// Niedrigster und höchster Wert der Skala: die Messwerte, mit einem nahen
/// Ziel ([weightGoalPosition]) auch dieses. Messpunkte, Ziellinie und ihre
/// Beschriftung nutzen alle diese eine Skala.
(double, double) _weightRange(List<ApiWeightPoint> points, {double? goalKg}) {
  var min = points.first.weightKg;
  var max = min;
  for (final point in points) {
    if (point.weightKg < min) min = point.weightKg;
    if (point.weightKg > max) max = point.weightKg;
  }
  if (goalKg != null &&
      weightGoalPosition(points, goalKg) == WeightGoalPosition.inRange) {
    min = math.min(min, goalKg);
    max = math.max(max, goalKg);
  }
  return (min, max);
}

/// Höhe eines Gewichts auf der Skala [range]: höheres Gewicht weiter oben,
/// 12 px Rand für die Marker.
double _weightChartYOf(double weightKg, (double, double) range, double height) {
  final (min, max) = range;
  final span = max - min;
  if (span == 0) return height / 2;
  return height - 12 - ((weightKg - min) / span) * (height - 24);
}

/// Höhe der Ziellinie in einer Grafik der Höhe [height]; null, wenn das
/// Ziel zu weit vom Verlauf entfernt liegt und nur beschriftet wird.
double? weightChartGoalY(
  List<ApiWeightPoint> points,
  double goalKg,
  double height,
) {
  if (points.isEmpty ||
      weightGoalPosition(points, goalKg) != WeightGoalPosition.inRange) {
    return null;
  }
  return _weightChartYOf(goalKg, _weightRange(points, goalKg: goalKg), height);
}

/// Zeitraum des Verlaufs aus erstem und letztem Messtag: „28. Nov. – 1. Dez.“.
/// Ohne lesbare Daten `null`.
String? weightChartPeriod(List<ApiWeightPoint> points, DateTime today) {
  if (points.length < 2) return null;
  final first = _localDay(points.first.date);
  final last = _localDay(points.last.date);
  if (first == null || last == null) return null;
  return '${formatGermanDate(first, today: today)} – '
      '${formatGermanDate(last, today: today)}';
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

/// Bildschirmposition je Messpunkt. x folgt dem Datum, y dem Gewicht auf
/// der Skala der Messwerte; ein nahes [goalKg] erweitert die Skala, damit
/// die Ziellinie im Bild liegt. Fehlen gültige oder verschiedene Daten,
/// verteilt x nach Index.
List<Offset> weightChartPositions(
  List<ApiWeightPoint> points,
  Size size, {
  double? goalKg,
}) {
  if (points.isEmpty) return const [];
  final xAt = _weightChartX(points, size.width);
  final range = _weightRange(points, goalKg: goalKg);
  return [
    for (var i = 0; i < points.length; i++)
      Offset(xAt(i), _weightChartYOf(points[i].weightKg, range, size.height)),
  ];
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

/// Höhe der Verlaufsgrafik.
const _weightChartHeight = 80.0;

/// Die Beschriftung der Ziellinie wächst nur begrenzt mit der Schrift, damit
/// sie den Verlauf nicht verdeckt; VoiceOver liest das Ziel ohnehin vor.
const _goalLabelMaxTextScale = 1.3;

/// Verlauf mit gestrichelter Ziellinie und kleiner Beschriftung daran, wenn
/// das Ziel im oder nahe am gezeigten Bereich liegt; darunter der Zeitraum
/// und bei fernem Ziel „Ziel 78 kg ↓“ mit Richtung.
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
    final lineGoal = position == WeightGoalPosition.inRange ? goal : null;
    final period = weightChartPeriod(points, today);
    final caption = GainerTypography.label.copyWith(
      color: colors.secondaryText,
    );
    return Semantics(
      label: weightChartLabel(points, unit, goalKg: goal, today: today),
      excludeSemantics: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            key: const ValueKey('today-weight-chart-area'),
            height: _weightChartHeight,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned.fill(
                  child: CustomPaint(
                    key: const ValueKey('today-weight-chart'),
                    painter: _WeightChartPainter(
                      points,
                      colors.accent,
                      goalKg: lineGoal,
                      goalColor: colors.secondaryText,
                    ),
                  ),
                ),
                if (lineGoal != null)
                  _GoalLineLabel(
                    text: 'Ziel ${formatBodyWeight(lineGoal, unit)}',
                    lineY: weightChartGoalY(
                      points,
                      lineGoal,
                      _weightChartHeight,
                    )!,
                    style: caption,
                    background: colors.surface,
                  ),
              ],
            ),
          ),
          if (period != null || (goal != null && lineGoal == null)) ...[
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
                // Ein fernes Ziel steht nicht in der Grafik: Beschriftung
                // mit der Richtung, in der es liegt.
                if (goal != null && lineGoal == null)
                  Text(
                    'Ziel ${formatBodyWeight(goal, unit)}'
                    '${position == WeightGoalPosition.below ? ' ↓' : ' ↑'}',
                    key: const ValueKey('today-weight-goal'),
                    style: caption,
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// Kleine Beschriftung der Ziellinie am linken Rand. Liegt die Linie in der
/// unteren Hälfte, steht sie darüber, sonst darunter; dort verläuft eine
/// Kurve, die sich dem Ziel nähert, selten. Eine Fläche in Kartenfarbe hält
/// sie über Gitter und Kurve lesbar.
class _GoalLineLabel extends StatelessWidget {
  const _GoalLineLabel({
    required this.text,
    required this.lineY,
    required this.style,
    required this.background,
  });

  final String text;
  final double lineY;
  final TextStyle style;
  final Color background;

  @override
  Widget build(BuildContext context) {
    const gap = 2.0;
    final below = lineY < _weightChartHeight / 2;
    final label = DecoratedBox(
      key: const ValueKey('today-weight-goal'),
      decoration: BoxDecoration(
        color: background.withValues(alpha: .85),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 3),
        child: MediaQuery.withClampedTextScaling(
          maxScaleFactor: _goalLabelMaxTextScale,
          child: Text(text, style: style, maxLines: 1),
        ),
      ),
    );
    return Positioned(
      left: 0,
      top: below ? lineY + gap : null,
      bottom: below ? null : _weightChartHeight - lineY + gap,
      child: label,
    );
  }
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

  /// Ziel im oder nahe am gezeigten Bereich; sonst `null` und keine Linie.
  final double? goalKg;
  final Color goalColor;

  @override
  void paint(Canvas canvas, Size size) {
    if (points.isEmpty) {
      return;
    }
    final positions = weightChartPositions(points, size, goalKg: goalKg);
    final paint = Paint()
      ..color = color
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    final gridPaint = Paint()
      ..color = color.withValues(alpha: .14)
      ..strokeWidth = 1;
    // Dieselbe Skala wie die Messpunkte und die Beschriftung.
    final goal = goalKg;
    final y = goal == null ? null : weightChartGoalY(points, goal, size.height);
    for (final fraction in [0.2, 0.5, 0.8]) {
      final gridY = size.height * fraction;
      // Eine Gitterlinie dicht an der Ziellinie sähe wie eine zweite aus.
      if (y != null && (gridY - y).abs() < 10) continue;
      canvas.drawLine(Offset(0, gridY), Offset(size.width, gridY), gridPaint);
    }
    if (y != null) {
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
