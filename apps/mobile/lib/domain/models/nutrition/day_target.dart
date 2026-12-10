import '../health/daily_activity.dart';
import '../training/training_schedule.dart';
import 'activity_adjustment.dart';
import 'nutrition.dart';

/// Ziel eines Tages mit der Tagesart, aus der es stammt.
class NutritionDayTargetResult {
  const NutritionDayTargetResult({
    required this.version,
    required this.target,
    required this.kind,
    required this.manual,
    NutritionDayTarget? baseTarget,
    this.activityAdjustment = ActivityAdjustment.off,
  }) : baseTarget = baseTarget ?? target;

  /// Zielversion, die an dem Tag gilt (liefert z. B. die Salzgrenze).
  final NutritionTargetVersion version;

  /// kcal und Makros, die an dem Tag gelten, mit Aktivitätsausgleich.
  final NutritionDayTarget target;

  /// Ziel der Tagesart ohne Aktivitätsausgleich.
  final NutritionDayTarget baseTarget;

  /// Aktivitätsausgleich des Tages; [ActivityAdjustment.off], wenn die
  /// Version ihn nicht eingeschaltet hat.
  final ActivityAdjustment activityAdjustment;

  /// Tagesart; null, wenn die Version kein Ruhetag-Ziel hat und die Tagesart
  /// deshalb keine Rolle spielt.
  final NutritionDayKind? kind;

  /// Hat der Nutzer die Tagesart für den Tag festgelegt?
  final bool manual;

  double get effectiveSaltGrams => version.effectiveSaltGrams;
  double get effectiveFiberGrams => version.effectiveFiberGrams;
}

/// Aktive Energie und vom Nutzer gewählte Tagesarten je lokalem Tag: die
/// Eingaben des Aktivitätsausgleichs für die Vortage eines Ziels.
class ActivityHistory {
  const ActivityHistory({
    this.activeEnergyKcal = const {},
    this.chosenKinds = const {},
  });

  /// Aus den Tagen der Tagesaktivität und den Ernährungstagen (gewählte
  /// Tagesart); Tage ohne aktive Energie fehlen.
  factory ActivityHistory.from({
    required Iterable<DailyActivityDay> activity,
    required Iterable<NutritionDay> days,
  }) => ActivityHistory(
    activeEnergyKcal: {
      for (final day in activity)
        if (day.activeEnergyKcal case final int kcal) day.localDate: kcal,
    },
    chosenKinds: {
      for (final day in days)
        if (day.dayKind case final NutritionDayKind kind) day.localDate: kind,
    },
  );

  /// Ohne Aktivität: ein eingeschalteter Ausgleich findet keine Daten.
  static const empty = ActivityHistory();

  final Map<String, int> activeEnergyKcal;
  final Map<String, NutritionDayKind> chosenKinds;
}

/// Tagesart ohne Festlegung: Trainingstag, wenn ein Krafttraining beendet
/// wurde oder laut Rhythmus eines ansteht (auch erledigt, verpasst oder
/// hierher verschoben). Sonst Ruhetag, auch ohne Rhythmus.
NutritionDayKind automaticDayKind(
  LocalDay date,
  TrainingScheduleProjection projection,
) {
  if (projection.hasFinishedOn(date)) return NutritionDayKind.training;
  if (projection.day(date).effective.isNotEmpty) {
    return NutritionDayKind.training;
  }
  return NutritionDayKind.rest;
}

/// Ziel an [localDate]: das Ruhetag-Ziel, wenn die Version eines hat und der
/// Tag als Ruhetag zählt, sonst das Ziel der Version; dazu der
/// Aktivitätsausgleich aus [activity], wenn die Version ihn eingeschaltet
/// hat. Null ohne Ziele.
NutritionDayTargetResult? dayTarget({
  required String localDate,
  required NutritionTargetSchedule? targets,
  required NutritionDayKind? manualKind,
  required TrainingScheduleProjection projection,
  required ActivityHistory activity,
}) {
  final version = targets?.targetOn(localDate);
  if (version == null) return null;
  final kind = _effectiveKind(version, localDate, manualKind, projection);
  final base = kind == NutritionDayKind.rest
      ? version.restDay!
      : version.trainingDay;
  final adjustment = computeActivityAdjustment(
    enabled: version.activityAdjustment,
    localDate: localDate,
    activeEnergyKcal: (date) => activity.activeEnergyKcal[date],
    dayKind: (date) => switch (targets!.targetOn(date)) {
      final at? => _effectiveKind(
        at,
        date,
        activity.chosenKinds[date],
        projection,
      ),
      null => null,
    },
  );
  return NutritionDayTargetResult(
    version: version,
    target: adjustment.applyTo(base),
    baseTarget: base,
    activityAdjustment: adjustment,
    kind: kind,
    manual: kind != null && manualKind != null,
  );
}

/// Tagesart, die das Ziel von [localDate] wählt: null ohne Ruhetag-Ziel,
/// sonst die gewählte oder die automatische.
NutritionDayKind? _effectiveKind(
  NutritionTargetVersion version,
  String localDate,
  NutritionDayKind? chosen,
  TrainingScheduleProjection projection,
) {
  if (version.restDay == null) return null;
  return chosen ?? automaticDayKind(LocalDay.parse(localDate), projection);
}
