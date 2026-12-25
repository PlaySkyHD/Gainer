import '../nutrition/nutrition.dart';
import '../training/training_schedule.dart';
import '../training/workout_model.dart';

/// Ein Tag des Widgets „Heute“: lokales Datum (`JJJJ-MM-TT`) und fertiger
/// Plan-Text.
typedef TodayWidgetDay = ({String localDate, String planText});

/// Stand des Widgets „Heute“, wie er in der App Group liegt. Er enthält nie
/// Konto, Token, Übungen, Gewichte oder Mahlzeiten. Die Zahlen sind einzeln
/// auf ganze Werte gerundet wie auf der Ernährungskarte der Übersicht und
/// gelten nur für den ersten Tag; das Widget bildet nur noch Differenzen.
class TodayWidgetSnapshot {
  const TodayWidgetSnapshot._({
    required this.days,
    required this.energyEatenKcal,
    this.energyTargetKcal,
    this.proteinEatenGrams,
    this.proteinTargetGrams,
    this.proteinComplete,
    this.week,
  });

  /// Werte ausgeblendet: weder Plan noch Zahlen werden abgelegt.
  static const hidden = TodayWidgetSnapshot._(days: [], energyEatenKcal: null);

  /// Baut den Stand für `projection.today` und die sechs Tage danach.
  /// [running] ist das laufende Training, [day] der Ernährungstag von heute
  /// (null ohne Einträge) und [target] das Ziel mit Tagesart und
  /// Aktivitätsausgleich.
  factory TodayWidgetSnapshot.of({
    required TrainingScheduleProjection projection,
    required Workout? running,
    required NutritionDay? day,
    required NutritionDayTarget? target,
  }) {
    final today = projection.today;
    final entries = day?.entries ?? const <NutritionEntry>[];
    final totals = entries.isEmpty ? null : day!.totals;
    // Ohne Einträge ist alles 0 und bekannt, wie in der Übersicht.
    final protein = totals == null ? 0.0 : totals.proteinGrams;
    final proteinTarget = target?.proteinGrams ?? 0;
    final week = projection.weekProgress();
    return TodayWidgetSnapshot._(
      days: [
        (localDate: today.toIso(), planText: _todayText(projection, running)),
        for (var offset = 1; offset < dayCount; offset++)
          (
            localDate: today.addDays(offset).toIso(),
            planText: _plannedText(projection, today.addDays(offset)),
          ),
      ],
      energyEatenKcal: (totals?.kilocalories ?? 0).round(),
      energyTargetKcal: target?.kilocalories.round(),
      proteinEatenGrams: protein?.round(),
      proteinTargetGrams: proteinTarget > 0 ? proteinTarget.round() : null,
      proteinComplete: entries.every(
        (entry) => entry.per100Grams.proteinGrams != null,
      ),
      week: week == null ? null : (done: week.done, goal: week.goal),
    );
  }

  /// Heute und die nächsten sechs Tage.
  static const dayCount = 7;

  final List<TodayWidgetDay> days;
  final int? energyEatenKcal;
  final int? energyTargetKcal;

  /// Null, wenn kein Eintrag des Tages sein Protein kennt.
  final int? proteinEatenGrams;
  final int? proteinTargetGrams;

  /// Kennen alle Einträge ihr Protein? Sonst ist die Summe nur eine
  /// Teilsumme, und weder Übersicht noch Widget nennen einen Rest.
  final bool? proteinComplete;

  /// Fortschritt zum Wochenziel; null ohne Ziel.
  final ({int done, int goal})? week;

  bool get valuesVisible => days.isNotEmpty;

  /// Heute: laufendes Training, erster offener Plan, zuletzt beendetes
  /// Training (oder nur durch Cardio erledigter Plan), sonst wie an jedem
  /// anderen Tag.
  static String _todayText(
    TrainingScheduleProjection projection,
    Workout? running,
  ) {
    if (running != null) return _nameOf(projection, running);
    final open = _firstOpen(projection, projection.today);
    if (open != null) return open;
    final done = projection.lastCompletedOn(projection.today);
    if (done == null) return _plannedText(projection, projection.today);
    return '$done · erledigt';
  }

  static String _plannedText(
    TrainingScheduleProjection projection,
    LocalDay date,
  ) {
    if (projection.breakOn(date) != null) return 'Pause';
    if (projection.schedule?.isSequence ?? false) {
      final next = projection.nextInSequence();
      return next == null
          ? _noPlan
          : 'Als Nächstes: ${projection.planName(next)}';
    }
    final open = _firstOpen(projection, date);
    if (open != null) return open;
    return switch (projection.day(date).baseKind) {
      ScheduleBaseKind.none => _noPlan,
      // Auch ein durch Verschieben freier Tag und ein Trainingstag, dessen
      // Training verschoben oder ausgelassen ist.
      ScheduleBaseKind.rest ||
      ScheduleBaseKind.paused ||
      ScheduleBaseKind.training => 'Ruhetag',
    };
  }

  static const _noPlan = 'Kein Plan';

  static String? _firstOpen(
    TrainingScheduleProjection projection,
    LocalDay date,
  ) => projection
      .day(date)
      .trainings
      .where((training) => training.isOpen)
      .firstOrNull
      ?.planName;

  static String _nameOf(
    TrainingScheduleProjection projection,
    Workout workout,
  ) {
    final planId = workout.sourcePlanId;
    final plan = planId == null ? null : projection.plan(planId);
    return plan?.name ?? workout.title;
  }

  @override
  bool operator ==(Object other) =>
      other is TodayWidgetSnapshot &&
      other.energyEatenKcal == energyEatenKcal &&
      other.energyTargetKcal == energyTargetKcal &&
      other.proteinEatenGrams == proteinEatenGrams &&
      other.proteinTargetGrams == proteinTargetGrams &&
      other.proteinComplete == proteinComplete &&
      other.week == week &&
      other.days.length == days.length &&
      days.indexed.every((entry) => other.days[entry.$1] == entry.$2);

  @override
  int get hashCode => Object.hash(
    Object.hashAll(days),
    energyEatenKcal,
    energyTargetKcal,
    proteinEatenGrams,
    proteinTargetGrams,
    proteinComplete,
    week,
  );
}
