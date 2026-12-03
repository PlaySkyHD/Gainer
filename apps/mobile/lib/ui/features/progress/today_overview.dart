import 'dart:math' as math;

import 'package:flutter/cupertino.dart';

import '../../../data/models/api/api_models.dart';
import '../../../domain/models/body/body_goal_progress.dart';
import '../../../domain/models/body/body_tracking.dart';
import '../../../domain/models/body/body_weight_format.dart';
import '../../../domain/models/german_number_format.dart';
import '../../../domain/models/training/workout_input.dart';
import '../../core/components/components.dart';
import '../../core/german_date_time.dart'
    show formatGermanDate, formatGermanLongDate;
import '../../core/theme.dart';
import '../body/body_goal_progress_view.dart';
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
    this.checkInIsMainAction = false,
    this.checkIn,
    super.key,
  });

  final ProgressViewModel viewModel;
  final DateTime today;

  /// Gewichtspanel im Check-in-Tab statt in der Übersicht: ohne
  /// Ziel-Fortschritt und, wenn heute gewogen, mit der Kopfzeile „Heute
  /// erfasst“ ([WeightPanelInCheckIn]).
  final WeightPanelInCheckIn? checkIn;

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

  /// Öffnet den Check-in; ohne Wert ist das Panel reine Anzeige ohne
  /// Chevron und ohne „Check-in eintragen“.
  final VoidCallback? onTap;

  /// „Check-in eintragen“ ist die Hauptaktion des Screens und steht als
  /// Signaltaste; sonst tonal. Die Übersicht setzt es nur, wenn heute kein
  /// Training offen ist, damit nie zwei Signaltasten zu sehen sind.
  final bool checkInIsMainAction;

  @override
  Widget build(BuildContext context) {
    final data = viewModel.dashboard;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (viewModel.isLoading && data == null)
          const Center(child: CupertinoActivityIndicator()),
        if (viewModel.errorMessage case final error?) ...[
          GainerLoadError(
            message: error,
            onRetry: viewModel.load,
            isLoading: viewModel.isLoading,
          ),
          if (data != null) const SizedBox(height: GainerSpacing.panelGap),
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
            checkInIsMainAction: checkInIsMainAction,
            checkIn: checkIn,
          ),
      ],
    );
  }
}

/// Gewichtspanel im Check-in-Tab ([TodayWeightOverview.checkIn]):
///
/// - Der Ziel-Fortschritt fehlt; er steht dort unter „Körperziel“.
/// - Ist heute gewogen, ersetzt [recordedHeader] („Heute erfasst“ mit
///   „Bearbeiten“) die Kennung „GEWICHT“, damit das Gewicht nicht in einem
///   eigenen Panel darüber noch einmal steht (Council R4 N4). Das Alter
///   „Heute“ unter der Anzeige entfällt, der Trend-Chip rückt an seine
///   Stelle. Die Kopfzeile liest das Gewicht vor, die Anzeige schweigt.
@immutable
final class WeightPanelInCheckIn {
  const WeightPanelInCheckIn({this.recordedHeader});

  /// Kopfzeile, wenn heute gewogen ist; ohne Eintrag null.
  final Widget? recordedHeader;
}

/// Ziel-Fortschritt des Gewichtspanels aus dem Ziel und dem Verlauf des
/// Dashboards. Ein lokal gesichertes Gewicht von heute ([todayWeightKg])
/// ersetzt den Tageswert des Dashboards, auch wenn es niedriger ist. Weicht
/// das lokal gesicherte Zielgewicht ([localGoalKg]) vom Dashboard ab, ist
/// dessen Ziel veraltet: dann null bis zum nächsten Abruf, statt eines
/// falschen Fortschritts.
({BodyGoalProgress progress, BodyGoalTarget goal})? overviewGoalProgress(
  ApiDashboardInsights data, {
  required DateTime today,
  double? todayWeightKg,
  double? localGoalKg,
}) {
  final active = data.activeGoal;
  final goal = active == null ? null : _dashboardGoal(active);
  if (goal == null || !_sameWeight(localGoalKg ?? goal.targetWeightKg, goal)) {
    return null;
  }
  final todayIso = _isoDate(today);
  final progress = BodyGoalProgress.evaluate(
    goal: goal,
    weights: [
      for (final point in data.weightSeries)
        if (_dayPart(point.date) case final day?
            when todayWeightKg == null || day != todayIso)
          (date: day, weightKg: point.weightKg),
      if (todayWeightKg case final kg?) (date: todayIso, weightKg: kg),
    ],
    today: todayIso,
  );
  return progress == null ? null : (progress: progress, goal: goal);
}

/// Ziel des Dashboards als Eingabe der Rechnung; die Art kommt je nach
/// Server groß oder klein geschrieben. Null bei unbekannter Art.
BodyGoalTarget? _dashboardGoal(ApiActiveGoalInsight active) {
  final kind = BodyGoalKind.values
      .where((value) => value.name == active.kind.toLowerCase())
      .firstOrNull;
  if (kind == null) return null;
  return (
    kind: kind,
    startWeightKg: active.startWeightKg,
    targetWeightKg: active.targetWeightKg,
    startDate: active.startDate,
    targetDate: active.targetDate,
  );
}

/// Gleiches Zielgewicht auf Hundertstel kg.
bool _sameWeight(double kg, BodyGoalTarget goal) =>
    (kg * 100).round() == (goal.targetWeightKg * 100).round();

/// Datumsteil `YYYY-MM-DD` eines Messpunkts, ohne Uhrzeit und Versatz wie
/// im Verlauf; null, wenn das Datum nicht lesbar ist.
String? _dayPart(String date) {
  if (date.length < 10) return null;
  final day = date.substring(0, 10);
  return DateTime.tryParse(day) == null ? null : day;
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
    final data = viewModel.dashboard;
    if (data == null) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _TrainingCard(data: data, unit: weightUnit, onTap: onTap),
        if (data.training.bodyweightMissing) ...[
          const SizedBox(height: GainerSpacing.s),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: GainerSpacing.xs),
            child: BodyweightMissingHint(),
          ),
        ],
        if (viewModel.dashboardIsStale) ...[
          const SizedBox(height: GainerSpacing.s),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: GainerSpacing.xs),
            child: _StaleHint(),
          ),
        ],
      ],
    );
  }
}

/// Warnung mit Dreieck und Wort: Die Werte stammen aus dem Speicher.
class _StaleHint extends StatelessWidget {
  const _StaleHint();

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final style = GainerTypography.footnote.copyWith(color: colors.warning);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 1),
          child: GainerGlyphIcon(
            GainerGlyph.warning,
            size: GainerDesign.glyph(context, 15),
            color: colors.warning,
          ),
        ),
        const SizedBox(width: GainerSpacing.xxs + 2),
        Flexible(
          child: Text(
            'Gespeicherte Fortschrittsdaten · möglicherweise veraltet',
            style: style,
          ),
        ),
      ],
    );
  }
}

String _isoDate(DateTime day) =>
    '${day.year.toString().padLeft(4, '0')}-'
    '${day.month.toString().padLeft(2, '0')}-'
    '${day.day.toString().padLeft(2, '0')}';

/// Ab dieser Textgröße oder unter dieser Breite steht der Chip im Kopf
/// eines Panels in eigener Zeile unter der Kennung.
const _chipStackScale = 1.2;
const _chipNarrowWidth = 360.0;

/// Panel mit Kennung, rechts ein Chip und ein Chevron, wenn es antippbar
/// ist. Gedrückt hebt sich die Fläche hervor (Spec 6.1).
class _OverviewPanel extends StatelessWidget {
  const _OverviewPanel({
    required this.kennung,
    required this.onTap,
    required this.children,
    this.chip,
    this.header,
  });

  final String kennung;
  final Widget? chip;

  /// Eigene Kopfzeile statt der Kennung (etwa „Heute erfasst“); der Chip
  /// steht dann nicht im Kopf.
  final Widget? header;

  /// Ohne Ziel ist das Panel reine Anzeige: kein Pfeil, kein Button.
  final VoidCallback? onTap;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final stacked =
        MediaQuery.textScalerOf(context).scale(1) > _chipStackScale ||
        MediaQuery.sizeOf(context).width < _chipNarrowWidth;
    final badge = chip;
    final chevron = onTap == null
        ? null
        : Icon(CupertinoIcons.chevron_forward, size: 16, color: colors.control);
    if (header case final head?) {
      // Kopfzeile zuerst: Der übrige Inhalt ist ein eigener Knoten, sonst
      // liest VoiceOver ihn vor der Kopfzeile.
      return GainerCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            head,
            const SizedBox(height: GainerSpacing.s),
            Semantics(
              container: true,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: children,
              ),
            ),
          ],
        ),
      );
    }
    final panel = GainerCard(
      header: GainerPanelHeader(
        kennung: kennung,
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (badge != null && !stacked) badge,
            if (badge != null && !stacked && chevron != null)
              const SizedBox(width: GainerSpacing.xs),
            ?chevron,
          ],
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (badge != null && stacked) ...[
            badge,
            const SizedBox(height: GainerSpacing.xs),
          ],
          ...children,
        ],
      ),
    );
    final tap = onTap;
    if (tap == null) return panel;
    return GainerPressable(
      onTap: tap,
      minSize: 0,
      borderRadius: BorderRadius.circular(GainerRadii.panel),
      child: panel,
    );
  }
}

/// Chip im Panelkopf, nur Anzeige: 1-px-Kante, Radius 8, Wert in Geist 600
/// mit fester Ziffernbreite, davor ein Pfeil für die Richtung.
class _PanelChip extends StatelessWidget {
  const _PanelChip({required this.label, this.icon, super.key});

  final String label;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final style = GainerTypography.footnote.copyWith(
      color: colors.primaryText,
      fontWeight: FontWeight.w600,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: GainerSpacing.xs,
        vertical: GainerSpacing.xxs,
      ),
      decoration: BoxDecoration(
        border: Border.all(color: colors.edge),
        borderRadius: BorderRadius.circular(GainerRadii.chip),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon case final arrow?) ...[
            Icon(
              arrow,
              size: GainerDesign.glyph(context, 12),
              color: colors.primaryText,
            ),
            const SizedBox(width: GainerSpacing.xxs),
          ],
          Flexible(child: Text(label, style: style)),
        ],
      ),
    );
  }
}

/// „Check-in eintragen“: tonal, als Signaltaste nur ohne offenes Training.
class _CheckInButton extends StatelessWidget {
  const _CheckInButton({required this.mainAction, required this.onPressed});

  final bool mainAction;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => GainerPillButton(
    key: const ValueKey('overview-checkin'),
    label: 'Check-in eintragen',
    variant: mainAction ? GainerPillVariant.filled : GainerPillVariant.tonal,
    expand: true,
    onPressed: onPressed,
  );
}

class _SecondaryText extends StatelessWidget {
  const _SecondaryText(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Text(
    text,
    style: GainerTypography.meta.copyWith(
      color: GainerDesign.colorsOf(context).secondaryText,
    ),
  );
}

/// Gewicht ausgeschrieben für VoiceOver: „82,4 Kilogramm“.
String _spokenWeight(String value, WeightUnit unit) =>
    '$value ${unit == WeightUnit.kg ? 'Kilogramm' : 'Pfund'}';

class _WeightCard extends StatelessWidget {
  const _WeightCard({
    required this.data,
    required this.today,
    required this.unit,
    required this.onTap,
    required this.checkInIsMainAction,
    required this.checkIn,
    this.todayWeightKg,
    this.todayBodyFatPercent,
    this.todayLeanBodyMassKg,
    this.goalWeightKg,
  });

  final ApiDashboardInsights data;
  final DateTime today;
  final WeightPanelInCheckIn? checkIn;
  final double? todayWeightKg;

  /// Lokales Zielgewicht; ersetzt das des Dashboards.
  final double? goalWeightKg;
  final double? todayBodyFatPercent;
  final double? todayLeanBodyMassKg;
  final WeightUnit unit;
  final VoidCallback? onTap;
  final bool checkInIsMainAction;

  @override
  Widget build(BuildContext context) {
    final local = todayWeightKg;
    final latest = local == null
        ? data.latestWeight
        : ApiWeightPoint(date: _isoDate(today), weightKg: local);
    final trend = data.weight.trendKgPerWeek;
    final tap = onTap;
    // Ohne Gewicht von heute führt eine Taste zum Check-in.
    final invite =
        tap != null && (latest == null || latest.date != _isoDate(today))
        ? _CheckInButton(mainAction: checkInIsMainAction, onPressed: tap)
        : null;
    final chip = latest == null || trend == null
        ? null
        : _TrendChip(trend, unit);
    // Im Check-in-Tab und heute gewogen: „Heute erfasst“ als Kopfzeile, der
    // Chip statt des Alters unter der Anzeige.
    final recorded = local == null ? null : checkIn?.recordedHeader;
    return _OverviewPanel(
      kennung: 'Gewicht',
      onTap: tap,
      header: recorded,
      chip: recorded == null ? chip : null,
      children: [
        if (latest == null)
          const _SecondaryText('Noch kein Gewicht')
        else
          _WeightValues(
            data: data,
            latest: latest,
            today: today,
            unit: unit,
            goal: (
              kg: goalWeightKg ?? data.activeGoal?.targetWeightKg,
              progress: checkIn == null ? _goalProgress() : null,
            ),
            todayComposition: (
              fatPercent: todayBodyFatPercent,
              leanKg: todayLeanBodyMassKg,
            ),
            recordedTrend: recorded == null ? null : (chip: chip),
          ),
        if (invite != null) ...[
          const SizedBox(height: GainerSpacing.s),
          SizedBox(width: double.infinity, child: invite),
        ],
      ],
    );
  }

  /// Ziel-Fortschritt unter Anzeige und Alter; null ohne Ziel.
  Widget? _goalProgress() {
    final result = overviewGoalProgress(
      data,
      today: today,
      todayWeightKg: todayWeightKg,
      localGoalKg: goalWeightKg,
    );
    if (result == null) return null;
    return BodyGoalProgressView(
      progress: result.progress,
      goal: result.goal,
      unit: unit,
    );
  }
}

/// Trend als Chip: „↓ −0,4 kg/Woche“.
class _TrendChip extends StatelessWidget {
  const _TrendChip(this.trend, this.unit);

  final double trend;
  final WeightUnit unit;

  @override
  Widget build(BuildContext context) {
    final text = formatBodyWeightTrend(trend, unit);
    final IconData? arrow = switch (trend) {
      _ when text.startsWith('0') => null,
      < 0 => CupertinoIcons.arrow_down,
      > 0 => CupertinoIcons.arrow_up,
      _ => null,
    };
    return _PanelChip(
      key: const ValueKey('overview-weight-trend'),
      label: text,
      icon: arrow,
    );
  }
}

/// Letztes Gewicht als Anzeige mit Alter, Verlauf und Waagenwerten.
class _WeightValues extends StatelessWidget {
  const _WeightValues({
    required this.data,
    required this.latest,
    required this.today,
    required this.unit,
    required this.goal,
    required this.todayComposition,
    required this.recordedTrend,
  });

  final ApiDashboardInsights data;
  final ApiWeightPoint latest;

  /// Zielgewicht für Verlauf und Ziellinie und der Ziel-Fortschritt
  /// zwischen Alter und Verlauf (R5 F.2).
  final ({double? kg, Widget? progress}) goal;
  final DateTime today;
  final WeightUnit unit;

  /// Lokal gespeicherte Waagenwerte von heute.
  final ({double? fatPercent, double? leanKg}) todayComposition;

  /// Heute gewogen unter der Kopfzeile „Heute erfasst“: Die Anzeige
  /// schweigt für VoiceOver (die Kopfzeile liest das Gewicht), und statt
  /// des Alters steht der Trend-Chip darunter. Sonst null.
  final ({Widget? chip})? recordedTrend;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final value = formatGermanNumber(unit.fromKg(latest.weightKg));
    final goalKg = goal.kg;
    final series = data.weightSeries.length > 1;
    final recorded = recordedTrend;
    final readout = GainerReadout(
      key: const ValueKey('overview-weight'),
      value: value,
      unit: unit.label,
      size: GainerReadoutSize.xl,
      semanticsLabel: _spokenWeight(value, unit),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (recorded == null) ...[
          readout,
          const SizedBox(height: GainerSpacing.xxs),
          _WeightAgeLabel(age: WeightAge.fromDate(latest.date, today)),
        ] else ...[
          ExcludeSemantics(child: readout),
          if (recorded.chip case final chip?) ...[
            const SizedBox(height: GainerSpacing.xs),
            Align(alignment: AlignmentDirectional.centerStart, child: chip),
          ],
        ],
        if (goal.progress case final progress?) ...[
          const SizedBox(height: GainerSpacing.m),
          progress,
        ],
        if (series) ...[
          const SizedBox(height: GainerSpacing.s),
          _WeightChart(
            points: data.weightSeries,
            unit: unit,
            goalKg: goalKg,
            today: today,
          ),
        ],
        _BodyCompositionLines(
          data: data.bodyComposition,
          todayIso: _isoDate(today),
          todayBodyFatPercent: todayComposition.fatPercent,
          todayLeanBodyMassKg: todayComposition.leanKg,
          unit: unit,
        ),
        // Mit Verlauf steht das Ziel an der Grafik.
        if (goalKg != null && !series) ...[
          const SizedBox(height: GainerSpacing.xs),
          Text(
            'Ziel ${formatBodyWeight(goalKg, unit)}',
            style: GainerTypography.footnote.copyWith(
              color: colors.secondaryText,
            ),
          ),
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
          Text(
            value,
            style: GainerTypography.meta.copyWith(color: colors.primaryText),
          ),
          if (change case final text?)
            Text(
              text,
              style: GainerTypography.meta.copyWith(
                color: colors.secondaryText,
              ),
            ),
        ],
      ),
    );
  }
}

/// Alter des letzten Gewichts: „Heute“ und „Gestern“ in Sekundärfarbe,
/// 2 bis 6 Tage mit Warndreieck in `warning`, ab 7 Tagen mit Fehler-Achteck
/// in `destructive` (Spec 3.4). Die Form trägt die Schwere.
class _WeightAgeLabel extends StatelessWidget {
  const _WeightAgeLabel({required this.age});

  final WeightAge age;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final (Color color, GainerGlyph? glyph) = switch (age.severity) {
      WeightAgeSeverity.fresh => (colors.secondaryText, null),
      WeightAgeSeverity.aging => (colors.warning, GainerGlyph.warning),
      WeightAgeSeverity.stale => (colors.destructive, GainerGlyph.error),
    };
    return Semantics(
      label: 'Letztes Gewicht: ${age.label}',
      excludeSemantics: true,
      child: Row(
        children: [
          if (glyph != null) ...[
            GainerGlyphIcon(
              glyph,
              key: ValueKey('overview-weight-age-${glyph.name}'),
              size: GainerDesign.glyph(context, 16),
              color: color,
            ),
            const SizedBox(width: GainerSpacing.xxs + 2),
          ],
          Flexible(
            child: Text(
              age.label,
              style: GainerTypography.meta.copyWith(color: color),
            ),
          ),
        ],
      ),
    );
  }
}

/// Trainingsübersicht: Zahl der Trainings in 7 Tagen als Anzeige, das Wort
/// daneben in Geist (Spec 4.3), darunter das Volumen.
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
    return _OverviewPanel(
      kennung: 'Trainingsübersicht',
      onTap: onTap,
      children: [
        if (count == 0)
          const _SecondaryText('Noch kein Training diese Woche')
        else ...[
          _TrainingCount(count: count),
          const SizedBox(height: GainerSpacing.xxs),
          _SecondaryText(
            'Volumen ${formatStatisticsVolume(data.training.volumeKgRepetitions, unit)} · 30 Tage',
          ),
        ],
      ],
    );
  }
}

/// „4“ als Anzeige mit „Trainings in 7 Tagen“ daneben; VoiceOver liest beides
/// als ein Element.
class _TrainingCount extends StatelessWidget {
  const _TrainingCount({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final words = count == 1 ? 'Training in 7 Tagen' : 'Trainings in 7 Tagen';
    return Semantics(
      label: '$count $words',
      excludeSemantics: true,
      child: Wrap(
        spacing: GainerSpacing.xs,
        crossAxisAlignment: WrapCrossAlignment.end,
        children: [
          GainerReadout(
            key: const ValueKey('overview-training-count'),
            value: '$count',
            size: GainerReadoutSize.xl,
            semanticsLabel: '$count',
          ),
          Padding(
            padding: const EdgeInsets.only(bottom: GainerSpacing.xs),
            child: Text(
              words,
              style: GainerTypography.meta.copyWith(
                color: colors.secondaryText,
              ),
            ),
          ),
        ],
      ),
    );
  }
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
                    // Linie in Textfarbe, Ziel gestrichelt in `control`
                    // (Spec 3.4); das Gitter ist dekorativ.
                    painter: _WeightChartPainter(
                      points,
                      colors.primaryText,
                      goalKg: lineGoal,
                      goalColor: colors.control,
                      gridColor: colors.separator,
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

/// Seitenlänge des Quadrats auf dem letzten Messpunkt (Spec 3.4).
const _lastPointSide = 6.0;

/// Gewichtsverlauf als Linie in Textfarbe mit 2 pt; der letzte Punkt ist ein
/// 6 × 6-Quadrat, das Ziel eine gestrichelte Linie.
class _WeightChartPainter extends CustomPainter {
  _WeightChartPainter(
    this.points,
    this.color, {
    this.goalKg,
    required this.goalColor,
    required this.gridColor,
  });
  final List<ApiWeightPoint> points;
  final Color color;

  /// Ziel im oder nahe am gezeigten Bereich; sonst `null` und keine Linie.
  final double? goalKg;
  final Color goalColor;
  final Color gridColor;

  @override
  void paint(Canvas canvas, Size size) {
    if (points.isEmpty) {
      return;
    }
    final positions = weightChartPositions(points, size, goalKg: goalKg);
    final paint = Paint()
      ..color = color
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;
    final gridPaint = Paint()
      ..color = gridColor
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
    canvas.drawRect(
      Rect.fromCenter(
        center: positions.last,
        width: _lastPointSide,
        height: _lastPointSide,
      ),
      Paint()..color = color,
    );
  }

  @override
  bool shouldRepaint(covariant _WeightChartPainter oldDelegate) =>
      oldDelegate.points != points ||
      oldDelegate.color != color ||
      oldDelegate.goalKg != goalKg ||
      oldDelegate.goalColor != goalColor ||
      oldDelegate.gridColor != gridColor;
}
