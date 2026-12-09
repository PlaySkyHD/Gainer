import '../cardio/cardio_session.dart';

/// Lage eines Cardio-Blocks zum Kraftteil. [wireName] ist der Wert im
/// Sync-Vertrag.
enum CardioBlockPlacement {
  before('before', 'Vorher'),
  after('after', 'Danach');

  const CardioBlockPlacement(this.wireName, this.label);

  final String wireName;

  /// Anzeigename in der Oberfläche.
  final String label;

  static CardioBlockPlacement fromWireName(Object? value) => values.firstWhere(
    (placement) => placement.wireName == value,
    orElse: () => throw FormatException('Unbekannte Cardio-Lage: $value.'),
  );
}

/// Zweck eines Cardio-Blocks. [wireName] ist der Wert im Sync-Vertrag.
enum CardioBlockKind {
  warmup('warmup', 'Aufwärmen'),
  cooldown('cooldown', 'Cool-down'),
  standalone('standalone', 'Eigenständig');

  const CardioBlockKind(this.wireName, this.label);

  final String wireName;

  /// Anzeigename in der Oberfläche.
  final String label;

  static CardioBlockKind fromWireName(Object? value) => values.firstWhere(
    (kind) => kind.wireName == value,
    orElse: () => throw FormatException('Unbekannte Cardio-Art: $value.'),
  );
}

/// Grenzen von Cardio-Blöcken in Plan und Training (wie der Server).
abstract final class CardioBlockLimits {
  static const maxBlocks = 10;
  static const minTargetMinutes = 1;
  static const maxTargetMinutes = 180;
  static const maxIntensityLength = 200;
}

/// Cardio-Block eines Plans, z. B. 5 min locker auf dem Crosstrainer vor dem
/// Kraftteil. Kein Planeintrag: Er wird nie zu Sätzen und zählt nicht in
/// Volumen, Statistik oder Rekorde.
class PlanCardioBlock {
  const PlanCardioBlock({
    required this.cardioBlockId,
    required this.placement,
    required this.kind,
    required this.activityType,
    required this.targetMinutes,
    this.intensity,
  });

  factory PlanCardioBlock.fromJson(Map<String, Object?> json) =>
      PlanCardioBlock(
        cardioBlockId: json['cardioBlockId'] as String,
        placement: CardioBlockPlacement.fromWireName(json['placement']),
        kind: CardioBlockKind.fromWireName(json['kind']),
        activityType: CardioActivityType.fromWireName(json['activityType']),
        targetMinutes: (json['targetMinutes'] as num).toInt(),
        intensity: json['intensity'] as String?,
      );

  final String cardioBlockId;
  final CardioBlockPlacement placement;
  final CardioBlockKind kind;
  final CardioActivityType activityType;

  /// Zieldauer in Minuten, 1 bis 180.
  final int targetMinutes;

  /// Optionaler Hinweis zur Intensität, z. B. „locker, leichtes Anschwitzen“.
  final String? intensity;

  PlanCardioBlock copyWith({
    String? cardioBlockId,
    CardioBlockPlacement? placement,
    CardioBlockKind? kind,
    CardioActivityType? activityType,
    int? targetMinutes,
    String? Function()? intensity,
  }) => PlanCardioBlock(
    cardioBlockId: cardioBlockId ?? this.cardioBlockId,
    placement: placement ?? this.placement,
    kind: kind ?? this.kind,
    activityType: activityType ?? this.activityType,
    targetMinutes: targetMinutes ?? this.targetMinutes,
    intensity: intensity != null ? intensity() : this.intensity,
  );

  Map<String, Object?> toJson() => {
    'cardioBlockId': cardioBlockId,
    'placement': placement.wireName,
    'kind': kind.wireName,
    'activityType': activityType.wireName,
    'targetMinutes': targetMinutes,
    'intensity': intensity,
  };

  @override
  bool operator ==(Object other) =>
      other is PlanCardioBlock &&
      other.cardioBlockId == cardioBlockId &&
      other.placement == placement &&
      other.kind == kind &&
      other.activityType == activityType &&
      other.targetMinutes == targetMinutes &&
      other.intensity == intensity;

  @override
  int get hashCode => Object.hash(
    cardioBlockId,
    placement,
    kind,
    activityType,
    targetMinutes,
    intensity,
  );
}

/// Cardio-Block eines Trainings, beim Start aus dem Plan kopiert.
/// [completed] ist der Haken von Hand; eine passende Cardio-Einheit am Tag des
/// Trainings erledigt ihn zusätzlich, ohne gespeichert zu werden
/// ([cardioBlockDoneBy]).
class WorkoutCardioBlock {
  const WorkoutCardioBlock({
    required this.cardioBlockId,
    required this.placement,
    required this.kind,
    required this.activityType,
    required this.targetMinutes,
    this.intensity,
    this.completed = false,
  });

  /// Kopie eines Planblocks mit neuer ID, nicht abgehakt.
  factory WorkoutCardioBlock.fromPlan(PlanCardioBlock block, String id) =>
      WorkoutCardioBlock(
        cardioBlockId: id,
        placement: block.placement,
        kind: block.kind,
        activityType: block.activityType,
        targetMinutes: block.targetMinutes,
        intensity: block.intensity,
      );

  factory WorkoutCardioBlock.fromJson(Map<String, Object?> json) =>
      WorkoutCardioBlock(
        cardioBlockId: json['cardioBlockId'] as String,
        placement: CardioBlockPlacement.fromWireName(json['placement']),
        kind: CardioBlockKind.fromWireName(json['kind']),
        activityType: CardioActivityType.fromWireName(json['activityType']),
        targetMinutes: (json['targetMinutes'] as num).toInt(),
        intensity: json['intensity'] as String?,
        completed: json['completed'] as bool? ?? false,
      );

  final String cardioBlockId;
  final CardioBlockPlacement placement;
  final CardioBlockKind kind;
  final CardioActivityType activityType;
  final int targetMinutes;
  final String? intensity;

  /// Von Hand abgehakt.
  final bool completed;

  /// Planblock mit neuer ID, ohne Haken („Als Plan speichern“).
  PlanCardioBlock toPlan(String id) => PlanCardioBlock(
    cardioBlockId: id,
    placement: placement,
    kind: kind,
    activityType: activityType,
    targetMinutes: targetMinutes,
    intensity: intensity,
  );

  WorkoutCardioBlock copyWith({bool? completed}) => WorkoutCardioBlock(
    cardioBlockId: cardioBlockId,
    placement: placement,
    kind: kind,
    activityType: activityType,
    targetMinutes: targetMinutes,
    intensity: intensity,
    completed: completed ?? this.completed,
  );

  Map<String, Object?> toJson() => {
    'cardioBlockId': cardioBlockId,
    'placement': placement.wireName,
    'kind': kind.wireName,
    'activityType': activityType.wireName,
    'targetMinutes': targetMinutes,
    'intensity': intensity,
    'completed': completed,
  };

  @override
  bool operator ==(Object other) =>
      other is WorkoutCardioBlock &&
      other.cardioBlockId == cardioBlockId &&
      other.placement == placement &&
      other.kind == kind &&
      other.activityType == activityType &&
      other.targetMinutes == targetMinutes &&
      other.intensity == intensity &&
      other.completed == completed;

  @override
  int get hashCode => Object.hash(
    cardioBlockId,
    placement,
    kind,
    activityType,
    targetMinutes,
    intensity,
    completed,
  );
}

/// Warum ein Cardio-Block erledigt ist. [wireName] wie `doneBy` in
/// `get_workout`.
enum CardioBlockDoneBy {
  manual('manual'),
  cardioSession('cardioSession');

  const CardioBlockDoneBy(this.wireName);

  final String wireName;
}

/// Sportart und lokaler Tag einer Cardio-Einheit.
typedef CardioSessionDay = ({CardioActivityType activityType, DateTime day});

/// Lokaler Kalendertag eines Zeitpunkts (Gerätezeitzone), als Datum ohne Uhrzeit.
DateTime localDayOf(DateTime instant) {
  final local = instant.toLocal();
  return DateTime(local.year, local.month, local.day);
}

/// Regel „erledigt“ (Fixture `cardio-block-completion.v1.json`, wie der
/// Server): eine Einheit derselben Sportart, die am lokalen Tag des Trainings
/// beginnt, erledigt den Block; sonst der Haken von Hand; sonst `null`.
/// [workoutDay] und die Tage der Einheiten sind lokale Tage ohne Uhrzeit.
CardioBlockDoneBy? cardioBlockDoneBy(
  WorkoutCardioBlock block,
  DateTime workoutDay,
  Iterable<CardioSessionDay> sessions,
) {
  for (final session in sessions) {
    if (session.activityType == block.activityType &&
        _sameDay(session.day, workoutDay)) {
      return CardioBlockDoneBy.cardioSession;
    }
  }
  return block.completed ? CardioBlockDoneBy.manual : null;
}

bool _sameDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;
