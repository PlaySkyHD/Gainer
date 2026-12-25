import '../../../domain/models/cardio/cardio_session.dart';
import '../../../domain/models/cardio/cardio_template.dart';
import '../../../domain/models/training/cardio_block.dart';

/// Cardio-Block, aus dem das Start-Sheet vorbelegt wird (#1186).
class CardioBlockPreset {
  const CardioBlockPreset._({
    required this.cardioBlockId,
    required this.activityType,
    required this.minutes,
    required this.kind,
    required this.planName,
    required this.target,
  });

  /// Block eines gespeicherten Plans, ohne ein Krafttraining zu beginnen.
  factory CardioBlockPreset.plan(PlanCardioBlock block, String planName) =>
      CardioBlockPreset._(
        cardioBlockId: block.cardioBlockId,
        activityType: block.activityType,
        minutes: block.targetMinutes,
        kind: block.kind,
        planName: planName,
        target: block.target,
      );

  /// Block eines Trainings mit dem Titel [title].
  factory CardioBlockPreset.workout(WorkoutCardioBlock block, String title) =>
      CardioBlockPreset._(
        cardioBlockId: block.cardioBlockId,
        activityType: block.activityType,
        minutes: block.targetMinutes,
        kind: block.kind,
        planName: title,
        target: block.target,
      );

  final String cardioBlockId;
  final CardioActivityType activityType;
  final int minutes;
  final CardioBlockKind kind;

  /// Name des Plans bzw. Titel des Trainings.
  final String planName;
  final CardioBlockTarget? target;

  /// Zeile unter dem Titel des Start-Sheets, z. B. „Aus „Push“ · Aufwärmen“.
  String get origin =>
      '${planName.isEmpty ? 'Aus deinem Plan' : 'Aus „$planName“'} · '
      '${kind.label}';
}

/// Ziel eines Blocks als Text: „Zone 2“, „125–140 bpm“ oder der Name der
/// Vorlage; null ohne Ziel. Kennt [templates] die Vorlage nicht (gelöscht oder
/// noch nicht geladen), steht „Vorlage“.
String? cardioBlockTargetLabel(
  CardioBlockTarget? target,
  List<CardioTemplate> templates,
) => switch (target) {
  null => null,
  CardioBlockRange(target: CardioZoneTarget(:final number)) => 'Zone $number',
  CardioBlockRange(target: CardioBpmTarget(:final low, :final high)) =>
    '$low–$high bpm',
  CardioBlockRange() => null,
  CardioBlockTemplate(:final templateId) =>
    templates
            .where((template) => template.id == templateId)
            .firstOrNull
            ?.name ??
        'Vorlage',
};
