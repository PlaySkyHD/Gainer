import 'package:flutter/cupertino.dart';

import '../../../domain/models/body/body_weight_format.dart';
import '../../../domain/models/cardio/cardio_analysis.dart';
import '../../../domain/models/cardio/cardio_session.dart';
import '../../../domain/models/training/training_schedule.dart';
import '../../../domain/models/training/workout_input.dart';
import '../../../domain/models/training/workout_model.dart';
import '../../core/components/components.dart';
import '../../core/theme.dart';
import '../body/check_in_format.dart';
import '../cardio/cardio_format.dart';
import '../progress/progress_view_model.dart';
import '../progress/today_overview.dart';
import '../training/active_workout_controller.dart';
import '../training/schedule_day_actions.dart';
import '../training/training_break_actions.dart';
import '../training/training_format.dart';
import '../training/training_schedule_format.dart';
import '../training/training_today_card.dart';
import 'calendar_check_in_tiles.dart';
import 'calendar_format.dart';
import 'calendar_nutrition_overview.dart';
import 'calendar_view_model.dart';

/// Tagesansicht unter dem Monatsraster: gruppierte Karten für Plan,
/// Training, Ernährung und Check-in, jede nur mit Inhalt. Für heute kommen
/// Gewichtsverlauf und Trainingsübersicht aus [overview] dazu.
class CalendarDayView extends StatelessWidget {
  const CalendarDayView({
    required this.day,
    required this.today,
    required this.projection,
    required this.onStart,
    required this.onSetup,
    required this.onActions,
    this.dayActions,
    required this.onOpenWorkout,
    required this.onOpenNutrition,
    required this.onOpenCheckIn,
    this.onDayKind,
    this.onOpenCardio,
    this.onOpenTraining,
    this.liveSteps,
    this.goalWeightKg,
    this.overview,
    this.running,
    this.dayHint,
    this.exerciseNamesOf,
    required this.weightUnit,
    super.key,
  });

  /// Aktives Training und wie es sich öffnen lässt: Die Karte „Heute“ nennt
  /// es dann als laufend.
  final ({ActiveWorkoutController controller, VoidCallback onResume})? running;

  /// Karte „Heute wichtig“ direkt unter dem Trainingspanel von heute; null
  /// ohne Hinweis.
  final Widget? dayHint;

  final CalendarDay day;
  final LocalDay today;
  final TrainingScheduleProjection projection;

  /// Startet ein Training aus dem Plan (nur heute).
  final ValueChanged<String> onStart;

  /// Öffnet den Rhythmus-Editor.
  final VoidCallback onSetup;

  /// Tagesaktionen für ein geplantes Training; `choice` kommt aus dem Menü
  /// „…“ der Karte „Heute“.
  final ScheduledTrainingActionsCallback onActions;

  /// Tagesaktionen der Reihenfolge und Pause auf der Karte von heute.
  final TodayCardActions? dayActions;
  final ValueChanged<Workout> onOpenWorkout;
  final ValueChanged<CardioSession>? onOpenCardio;
  final VoidCallback onOpenNutrition;

  /// Öffnet den Check-in des Tages; null ohne Ziel, dann zeigen Karte und
  /// Zeilen nur an und haben keinen Pfeil.
  final VoidCallback? onOpenCheckIn;

  /// Öffnet „Zählt als“ für die Tagesart des Tages.
  final VoidCallback? onDayKind;

  /// Öffnet den Trainings-Tab aus der Trainingsübersicht.
  final VoidCallback? onOpenTraining;

  /// Schritte von heute aus Apple Health. Sie ersetzen für heute den Wert des
  /// Check-ins, der meist morgens gespeichert wurde.
  final int? liveSteps;

  /// Zielgewicht des lokal gesicherten aktiven Körperziels. Es ersetzt im
  /// Gewichtsverlauf von heute das Ziel des Dashboards, wie im Check-in-Tab.
  final double? goalWeightKg;

  /// Dashboard-Daten des früheren Heute-Tabs; nur für heute gesetzt.
  final ProgressViewModel? overview;

  /// Gewichtseinheit des Kontos für das Trainingsvolumen.
  final WeightUnit weightUnit;

  /// Übungen eines Plans für die Karte „Heute“.
  final List<String> Function(String planId)? exerciseNamesOf;

  bool get _isToday => day.date == today;

  @override
  Widget build(BuildContext context) {
    final dashboard = overview;
    if (!_isToday) return _content(context, null);
    // Heute hängen Gewichtskarte und Signaltaste auch am laufenden Training.
    return ListenableBuilder(
      listenable: Listenable.merge([?dashboard, ?running?.controller]),
      builder: (context, _) => _content(context, dashboard),
    );
  }

  /// Ob die Karte „Heute“ eine Signaltaste zeigt; dann bleibt „Check-in
  /// eintragen“ tonal.
  bool get _todayHasMainAction => TrainingTodayCard.showsMainAction(
    projection,
    running: running?.controller.active != null,
  );

  Widget _content(BuildContext context, ProgressViewModel? dashboard) {
    final colors = GainerDesign.colorsOf(context);
    final sections = _isToday ? _todaySections(dashboard) : _daySections();
    final emptyText = _emptyText(sections);

    return Column(
      key: ValueKey('calendar-day-view-${day.date.toIso()}'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      // Kein eigener Datumskopf: Das Datum steht im Tagesnavigator oben.
      children: [
        for (var i = 0; i < sections.length; i++) ...[
          if (i > 0) const SizedBox(height: GainerSpacing.panelGap),
          sections[i],
        ],
        if (emptyText != null) ...[
          if (sections.isNotEmpty)
            const SizedBox(height: GainerSpacing.panelGap),
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: GainerSpacing.xxs,
              vertical: GainerSpacing.xs,
            ),
            child: Text(
              emptyText,
              key: const ValueKey('calendar-day-empty'),
              style: GainerTypography.body.copyWith(
                color: colors.secondaryText,
              ),
            ),
          ),
        ],
      ],
    );
  }

  /// Heute von oben nach unten (Spec 9.1): Training mit dem Tageshinweis,
  /// Ernährung, Gewicht, Kacheln, Trainingsübersicht. Ohne
  /// Signaltaste („Ruhetag“, „erledigt“) rückt die Ernährung an die erste
  /// Stelle.
  List<Widget> _todaySections(ProgressViewModel? dashboard) {
    final mainAction = _todayHasMainAction;
    final card = TrainingTodayCard(
      projection: projection,
      onStart: onStart,
      onSetup: onSetup,
      onActions: onActions,
      dayActions: dayActions,
      activeWorkout: running?.controller,
      onResume: running?.onResume,
      layout: TrainingTodayLayout.panel,
      exerciseNamesOf: exerciseNamesOf,
    );
    final compact = !mainAction && projection.schedule != null;
    final nutrition = _nutritionSection();
    final data = dashboard?.dashboard;
    return [
      if (compact) ?nutrition,
      card,
      ?dayHint,
      ?_trainingSection(),
      if (!compact) ?nutrition,
      if (dashboard != null &&
          (data != null ||
              dashboard.errorMessage != null ||
              dashboard.isLoading))
        TodayWeightOverview(
          viewModel: dashboard,
          today: today.toDateTime(),
          todayWeightKg: day.checkIn?.weightKg,
          todayBodyFatPercent: day.checkIn?.bodyFatPercent,
          todayLeanBodyMassKg: day.checkIn?.leanBodyMassKg,
          goalWeightKg: goalWeightKg,
          weightUnit: weightUnit,
          onTap: onOpenCheckIn,
          checkInIsMainAction: !mainAction,
        ),
      ?_checkInSection(dashboard),
      if (dashboard != null && data != null)
        TodayTrainingOverview(
          viewModel: dashboard,
          weightUnit: weightUnit,
          onTap: onOpenTraining,
        ),
    ];
  }

  /// Andere Tage: Plan, Training, Ernährung und Check-in, jeweils nur mit
  /// Inhalt.
  List<Widget> _daySections() => [
    ?_planSection(),
    ?_trainingSection(),
    ?_nutritionSection(),
    ?_checkInSection(null),
  ];

  String? _emptyText(List<Widget> sections) {
    final isPast = day.date.isBefore(today);
    if (isPast && !day.hasEntries) return 'Keine Einträge';
    if (!isPast && !_isToday && sections.isEmpty) return 'Nichts geplant';
    return null;
  }

  Widget? _planSection() {
    final schedule = day.schedule;
    final pause = schedule.trainingBreak;
    final rows = <Widget>[
      if (pause != null)
        GainerListRow(
          key: const ValueKey('calendar-break'),
          title: 'Pause',
          subtitle: trainingBreakUntil(pause, today),
          leadingIcon: CupertinoIcons.pause_circle,
        ),
      for (final training in schedule.trainings.where(
        (item) => item.status != ScheduledTrainingStatus.onBreak,
      ))
        _PlanRow(
          training: training,
          today: today,
          actionable: projection.actionsFor(training).isNotEmpty,
          onActions: () => onActions(training),
        ),
    ];
    if (rows.isEmpty) {
      switch (schedule.baseKind) {
        case ScheduleBaseKind.rest:
          rows.add(
            const GainerListRow(
              title: 'Ruhetag',
              leadingIcon: CupertinoIcons.moon,
            ),
          );
        case ScheduleBaseKind.paused:
          rows.add(
            const GainerListRow(
              title: scheduleShiftedLabel,
              leadingIcon: CupertinoIcons.calendar_badge_plus,
            ),
          );
        case ScheduleBaseKind.none:
        case ScheduleBaseKind.training:
          return null;
      }
    }
    return GainerGroupedSection(
      key: const ValueKey('calendar-plan-card'),
      header: 'Plan',
      children: rows,
    );
  }

  Widget? _trainingSection() {
    if (day.workouts.isEmpty && day.cardio.isEmpty) return null;
    return GainerGroupedSection(
      key: const ValueKey('calendar-training-card'),
      header: 'Training',
      children: [
        for (final item in day.workouts)
          GainerListRow(
            title: item.workout.title,
            subtitle: [
              formatDurationMinutes(item.duration),
              if (item.volumeKg > 0)
                'Volumen ${formatStatisticsVolume(item.volumeKg, weightUnit)}',
            ].join(' · '),
            leadingIcon: CupertinoIcons.sportscourt,
            showChevron: true,
            onTap: () => onOpenWorkout(item.workout),
          ),
        for (final session in day.cardio)
          GainerListRow(
            title: session.activityType.label,
            subtitle: _cardioSummary(session),
            leadingIcon: cardioActivityIcon(session.activityType),
            showChevron: onOpenCardio != null,
            onTap: onOpenCardio == null ? null : () => onOpenCardio!(session),
          ),
      ],
    );
  }

  String _cardioSummary(CardioSession session) {
    final analysis = CardioAnalysis.of(session);
    // Ohne Pulsreihe (nachgetragen) gilt der gespeicherte Ø-Puls.
    final average = analysis.averageBpm?.round() ?? session.averageHeartRateBpm;
    return [
      formatCardioDuration(session.duration),
      if (average != null) 'Ø ${formatBpm(average)}',
    ].join(' · ');
  }

  /// Heute immer (auch ohne Einträge), vergangene Tage nur mit erfasster
  /// Ernährung, künftige Tage nie.
  Widget? _nutritionSection() {
    if (day.date.isAfter(today)) return null;
    final nutrition =
        day.nutrition ??
        (_isToday ? CalendarNutrition.empty(day.nutritionTarget) : null);
    if (nutrition == null) return null;
    return CalendarNutritionOverview(
      nutrition: nutrition,
      onTap: onOpenNutrition,
      onDayKind: onDayKind,
    );
  }

  Widget? _checkInSection(ProgressViewModel? dashboard) {
    final checkIn = day.checkIn;
    final live = _isToday ? liveSteps : null;
    final steps = live ?? checkIn?.steps;
    // Heute zeigt die Gewichtskarte das lokal erfasste Gewicht samt
    // Waagenwerten; die übrigen Werte stehen als Kacheln darunter. Ohne
    // Check-in zeigen sie die Schritte aus Apple Health trotzdem.
    if (_isToday && (checkIn == null || dashboard?.dashboard != null)) {
      return _todayTiles(steps, fromHealth: live != null);
    }
    if (checkIn == null) return _recoverySection();
    final rows = <Widget>[
      _ValueRow(
        label: 'Gewicht',
        value: calendarWeight(checkIn.weightKg, weightUnit),
        onTap: onOpenCheckIn,
      ),
      for (final line in bodyCompositionLines(checkIn, weightUnit))
        _ValueRow(label: line.label, value: line.value, onTap: onOpenCheckIn),
      if (steps != null)
        _ValueRow(
          label: 'Schritte',
          value: formatStepCount(steps),
          onTap: onOpenCheckIn,
        ),
      ..._recoveryRows(),
    ];
    return GainerGroupedSection(
      key: const ValueKey('calendar-checkin-card'),
      header: 'Check-in',
      children: rows,
    );
  }

  /// Vergangener Tag ohne Check-in: nur die Werte aus Apple Health.
  Widget? _recoverySection() {
    final rows = _recoveryRows();
    if (rows.isEmpty) return null;
    return GainerGroupedSection(
      key: const ValueKey('calendar-recovery-card'),
      header: 'Erholung',
      children: rows,
    );
  }

  List<Widget> _recoveryRows() => [
    if (day.sleep case final sleep?)
      _ValueRow(
        label: 'Schlaf',
        value: formatSleepDuration(sleep.value),
        onTap: onOpenCheckIn,
      ),
    if (day.restingHeartRate case final rate?)
      _ValueRow(
        label: 'Ruhepuls',
        value: formatBpm(rate.value),
        onTap: onOpenCheckIn,
      ),
    if (day.hrv case final hrv?)
      _ValueRow(
        label: hrv.fromHealth ? 'HRV (SDNN)' : 'HRV',
        value: '${hrv.value} ms',
        onTap: onOpenCheckIn,
      ),
  ];

  /// Schritte, Schlaf, Ruhepuls und HRV von heute als Kacheln im 2er-Raster;
  /// null ohne Wert.
  Widget? _todayTiles(int? steps, {required bool fromHealth}) {
    final tiles = [
      if (steps != null)
        CalendarCheckInTile.steps(
          steps,
          fromHealth: fromHealth,
          onTap: onOpenCheckIn,
        ),
      if (day.sleep case final sleep?)
        CalendarCheckInTile.sleep(
          sleep.value,
          fromHealth: sleep.fromHealth,
          onTap: onOpenCheckIn,
        ),
      if (day.restingHeartRate case final rate?)
        CalendarCheckInTile.restingHeartRate(
          rate.value,
          fromHealth: rate.fromHealth,
          onTap: onOpenCheckIn,
        ),
      if (day.hrv case final hrv?)
        CalendarCheckInTile.hrv(
          hrv.value,
          fromHealth: hrv.fromHealth,
          onTap: onOpenCheckIn,
        ),
    ];
    if (tiles.isEmpty) return null;
    return CalendarCheckInTiles(
      key: const ValueKey('calendar-checkin-card'),
      tiles: tiles,
    );
  }
}

class _PlanRow extends StatelessWidget {
  const _PlanRow({
    required this.training,
    required this.today,
    required this.actionable,
    required this.onActions,
  });

  final ScheduledTraining training;
  final LocalDay today;
  final bool actionable;
  final VoidCallback onActions;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final status = scheduledStatusLabel(training, today);
    final subtitle = training.isMovedIn
        ? '$status · von ${scheduleDayShort(training.originDate, today)}'
        : status;
    // Der Stand steht auch im Untertitel; das Zeichen trägt ihn als Form:
    // Haken-Quadrat ohne Signal, Warndreieck, Pfeil.
    final Widget? mark = switch (training.status) {
      ScheduledTrainingStatus.done => const TrainingDoneMark(),
      ScheduledTrainingStatus.missed => GainerGlyphIcon(
        GainerGlyph.warning,
        size: 20,
        color: colors.warning,
      ),
      ScheduledTrainingStatus.skipped || ScheduledTrainingStatus.moved => Icon(
        CupertinoIcons.arrow_right_circle,
        size: 20,
        color: colors.secondaryText,
      ),
      ScheduledTrainingStatus.insteadOf => Icon(
        CupertinoIcons.arrow_2_squarepath,
        size: 20,
        color: colors.secondaryText,
      ),
      ScheduledTrainingStatus.planned ||
      ScheduledTrainingStatus.onBreak => null,
    };
    return Semantics(
      hint: actionable ? 'Tippen für Tagesaktionen' : null,
      child: GainerListRow(
        key: ValueKey('calendar-plan-${training.planId}'),
        title: training.planName,
        subtitle: subtitle,
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            ?mark,
            if (actionable) ...[
              if (mark != null) const SizedBox(width: GainerSpacing.s),
              Icon(CupertinoIcons.ellipsis, size: 22, color: colors.accent),
            ],
          ],
        ),
        onTap: actionable ? onActions : null,
      ),
    );
  }
}

/// Zeile mit Beschriftung und Wert. Bei großer Schrift steht der Wert unter
/// der Beschriftung, damit keine Wörter mitten im Wort umbrechen.
class _ValueRow extends StatelessWidget {
  const _ValueRow({
    required this.label,
    required this.value,
    required this.onTap,
  });

  final String label;
  final String value;

  /// Ohne Ziel reine Anzeige ohne Pfeil.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final stacked = MediaQuery.textScalerOf(context).scale(1) > 1.4;
    return stacked
        ? GainerListRow(
            title: label,
            subtitle: value,
            showChevron: onTap != null,
            onTap: onTap,
          )
        : GainerListRow(
            title: label,
            value: value,
            showChevron: onTap != null,
            onTap: onTap,
          );
  }
}
