import '../cardio/cardio_session.dart';
import '../cardio/cardio_template.dart';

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

/// Ziel eines Cardio-Blocks (#1186): Zone oder bpm-Bereich wie bei einer
/// Vorlagenphase oder eine Intervall-Vorlage. Ohne Ziel ist es `null`.
sealed class CardioBlockTarget {
  const CardioBlockTarget();

  /// Liest das Ziel im Sync-Format; `null` und `none` heißen „kein Ziel“.
  static CardioBlockTarget? fromJson(Object? json) {
    if (json is! Map<String, dynamic>) return null;
    if (json['type'] == _templateKind) {
      return CardioBlockTemplate(json['templateId'] as String);
    }
    final target = CardioPhaseTarget.fromJson(json);
    return target is CardioNoTarget ? null : CardioBlockRange(target);
  }

  static const _templateKind = 'template';

  /// Werte innerhalb der Grenzen des Servers.
  bool get isValid;

  Map<String, Object?> toJson();
}

/// Zone 1–5 (die bpm gelten erst beim Start) oder fester bpm-Bereich.
final class CardioBlockRange extends CardioBlockTarget {
  const CardioBlockRange(this.target);

  final CardioPhaseTarget target;

  @override
  bool get isValid => switch (target) {
    CardioZoneTarget(:final number) => number >= 1 && number <= 5,
    CardioBpmTarget(:final low, :final high) => CardioTargetZone(
      lowBpm: low,
      highBpm: high,
    ).isValid,
    CardioNoTarget() => false,
  };

  @override
  Map<String, Object?> toJson() => target.toJson();

  @override
  bool operator ==(Object other) =>
      other is CardioBlockRange && other.target == target;

  @override
  int get hashCode => target.hashCode;
}

/// Intervall-Vorlage, mitgeliefert oder eigen. Schwacher Verweis: Die Vorlage
/// kann inzwischen fehlen.
final class CardioBlockTemplate extends CardioBlockTarget {
  const CardioBlockTemplate(this.templateId);

  final String templateId;

  /// Zieldauer eines Blocks mit [template]: auf Minuten aufgerundet, 1 bis 180.
  static int minutesOf(CardioTemplate template) =>
      (template.totalSeconds / 60).ceil().clamp(
        CardioBlockLimits.minTargetMinutes,
        CardioBlockLimits.maxTargetMinutes,
      );

  static final _uuid = RegExp(
    r'^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$',
    caseSensitive: false,
  );

  /// Wie der Server: eine mitgelieferte Vorlage oder die UUID einer eigenen.
  /// Alte Geräte-IDs (`tpl-…`) kennt er nicht.
  @override
  bool get isValid =>
      CardioTemplate.builtIns.any((template) => template.id == templateId) ||
      _uuid.hasMatch(templateId);

  @override
  Map<String, Object?> toJson() => {
    'type': CardioBlockTarget._templateKind,
    'templateId': templateId,
  };

  @override
  bool operator ==(Object other) =>
      other is CardioBlockTemplate && other.templateId == templateId;

  @override
  int get hashCode => templateId.hashCode;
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
    this.target,
  }) : _targetKnown = true;

  /// [block] ohne Angabe zum Ziel.
  PlanCardioBlock._targetUnknown(PlanCardioBlock block)
    : cardioBlockId = block.cardioBlockId,
      placement = block.placement,
      kind = block.kind,
      activityType = block.activityType,
      targetMinutes = block.targetMinutes,
      intensity = block.intensity,
      target = null,
      _targetKnown = false;

  factory PlanCardioBlock.fromJson(Map<String, Object?> json) {
    final block = PlanCardioBlock(
      cardioBlockId: json['cardioBlockId'] as String,
      placement: CardioBlockPlacement.fromWireName(json['placement']),
      kind: CardioBlockKind.fromWireName(json['kind']),
      activityType: CardioActivityType.fromWireName(json['activityType']),
      targetMinutes: (json['targetMinutes'] as num).toInt(),
      intensity: json['intensity'] as String?,
      target: CardioBlockTarget.fromJson(json['target']),
    );
    return json.containsKey('target')
        ? block
        : PlanCardioBlock._targetUnknown(block);
  }

  final String cardioBlockId;
  final CardioBlockPlacement placement;
  final CardioBlockKind kind;
  final CardioActivityType activityType;

  /// Zieldauer in Minuten, 1 bis 180.
  final int targetMinutes;

  /// Optionaler Hinweis zur Intensität, z. B. „locker, leichtes Anschwitzen“.
  final String? intensity;

  /// Zone, bpm-Bereich oder Vorlage; null ohne Ziel.
  final CardioBlockTarget? target;

  /// false: Der gelesene Stand nennt kein Ziel, etwa weil ihn eine ältere
  /// App-Version geschrieben hat. Dann schreibt [toJson] das Feld auch nicht,
  /// und der Server behält ein gespeichertes Ziel.
  final bool _targetKnown;

  PlanCardioBlock copyWith({
    String? cardioBlockId,
    CardioBlockPlacement? placement,
    CardioBlockKind? kind,
    CardioActivityType? activityType,
    int? targetMinutes,
    String? Function()? intensity,
    CardioBlockTarget? Function()? target,
  }) {
    final block = PlanCardioBlock(
      cardioBlockId: cardioBlockId ?? this.cardioBlockId,
      placement: placement ?? this.placement,
      kind: kind ?? this.kind,
      activityType: activityType ?? this.activityType,
      targetMinutes: targetMinutes ?? this.targetMinutes,
      intensity: intensity != null ? intensity() : this.intensity,
      target: target != null ? target() : this.target,
    );
    return _targetKnown || block.target != null
        ? block
        : PlanCardioBlock._targetUnknown(block);
  }

  Map<String, Object?> toJson() => {
    'cardioBlockId': cardioBlockId,
    'placement': placement.wireName,
    'kind': kind.wireName,
    'activityType': activityType.wireName,
    'targetMinutes': targetMinutes,
    'intensity': intensity,
    if (_targetKnown) 'target': target?.toJson(),
  };

  @override
  bool operator ==(Object other) =>
      other is PlanCardioBlock &&
      other.cardioBlockId == cardioBlockId &&
      other.placement == placement &&
      other.kind == kind &&
      other.activityType == activityType &&
      other.targetMinutes == targetMinutes &&
      other.intensity == intensity &&
      other.target == target;

  @override
  int get hashCode => Object.hash(
    cardioBlockId,
    placement,
    kind,
    activityType,
    targetMinutes,
    intensity,
    target,
  );
}

/// Cardio-Block eines Trainings, beim Start aus dem Plan kopiert.
/// [completed] ist der Haken von Hand; eine Cardio-Einheit erledigt ihn
/// zusätzlich, ohne gespeichert zu werden ([cardioSessionsByBlock]).
class WorkoutCardioBlock {
  const WorkoutCardioBlock({
    required this.content,
    this.completed = false,
    this.planCardioBlockId,
  });

  /// Kopie eines Planblocks mit neuer ID, nicht abgehakt.
  factory WorkoutCardioBlock.fromPlan(PlanCardioBlock block, String id) =>
      WorkoutCardioBlock(
        content: block.copyWith(cardioBlockId: id),
        planCardioBlockId: block.cardioBlockId,
      );

  factory WorkoutCardioBlock.fromJson(Map<String, Object?> json) =>
      WorkoutCardioBlock(
        content: PlanCardioBlock.fromJson(json),
        completed: json['completed'] as bool? ?? false,
        planCardioBlockId: json['planCardioBlockId'] as String?,
      );

  /// Inhalt wie ein Planblock, mit der eigenen ID des Trainingsblocks.
  final PlanCardioBlock content;

  /// Von Hand abgehakt.
  final bool completed;

  /// Planblock, aus dem dieser kopiert wurde; eine aus dem Plan gestartete
  /// Einheit erledigt darüber auch diesen Block.
  final String? planCardioBlockId;

  String get cardioBlockId => content.cardioBlockId;
  CardioBlockPlacement get placement => content.placement;
  CardioBlockKind get kind => content.kind;
  CardioActivityType get activityType => content.activityType;
  int get targetMinutes => content.targetMinutes;
  String? get intensity => content.intensity;
  CardioBlockTarget? get target => content.target;

  /// Planblock mit neuer ID, ohne Haken („Als Plan speichern“).
  PlanCardioBlock toPlan(String id) => content.copyWith(cardioBlockId: id);

  WorkoutCardioBlock copyWith({bool? completed}) => WorkoutCardioBlock(
    content: content,
    completed: completed ?? this.completed,
    planCardioBlockId: planCardioBlockId,
  );

  Map<String, Object?> toJson() => {
    ...content.toJson(),
    'completed': completed,
    // Fehlt es, kennt der gelesene Stand es nicht oder es gibt keinen.
    'planCardioBlockId': ?planCardioBlockId,
  };

  @override
  bool operator ==(Object other) =>
      other is WorkoutCardioBlock &&
      other.content == content &&
      other.completed == completed &&
      other.planCardioBlockId == planCardioBlockId;

  @override
  int get hashCode => Object.hash(content, completed, planCardioBlockId);
}

/// Warum ein Cardio-Block erledigt ist. [wireName] wie `doneBy` in
/// `get_workout`.
enum CardioBlockDoneBy {
  manual('manual'),
  cardioSession('cardioSession');

  const CardioBlockDoneBy(this.wireName);

  final String wireName;
}

/// Was die Regel „erledigt“ von einer Cardio-Einheit braucht. [day] ist der
/// lokale Tag des Starts, [cardioBlockId] der Trainings- oder Planblock, aus
/// dem sie gestartet wurde.
typedef CardioBlockSession = ({
  String sessionId,
  CardioActivityType activityType,
  DateTime startedAtUtc,
  DateTime day,
  String? cardioBlockId,
});

/// [CardioBlockSession] einer Einheit mit dem Tag der Gerätezeitzone.
CardioBlockSession cardioBlockSessionOf(CardioSession session) => (
  sessionId: session.sessionId,
  activityType: session.activityType,
  startedAtUtc: session.startedAtUtc,
  day: localDayOf(session.startedAtUtc),
  cardioBlockId: session.cardioBlockId,
);

/// Lokaler Kalendertag eines Zeitpunkts (Gerätezeitzone), als Datum ohne Uhrzeit.
DateTime localDayOf(DateTime instant) {
  final local = instant.toLocal();
  return DateTime(local.year, local.month, local.day);
}

/// Regel „erledigt“ (Fixture `cardio-block-completion.v1.json`, wie der
/// Server): je Block-ID die Einheit, die ihn erledigt. Jede Einheit erledigt
/// höchstens einen Block: eine aus einem Block gestartete genau diesen (oder
/// am Tag des Trainings seine Kopie), jede andere derselben Sportart am Tag
/// des Trainings den ersten freien, zuerst einen ohne Haken von Hand.
Map<String, String> cardioSessionsByBlock(
  List<WorkoutCardioBlock> blocks,
  DateTime workoutDay,
  Iterable<CardioBlockSession> sessions,
) {
  final ordered = [...sessions]
    ..sort((a, b) {
      final byStart = a.startedAtUtc.compareTo(b.startedAtUtc);
      return byStart != 0 ? byStart : a.sessionId.compareTo(b.sessionId);
    });
  final assigned = <String, String>{};
  for (final session in ordered) {
    final block = _linkedBlock(blocks, workoutDay, session);
    if (block != null) {
      assigned.putIfAbsent(block.cardioBlockId, () => session.sessionId);
    }
  }
  for (final session in ordered) {
    if (session.cardioBlockId != null || !_sameDay(session.day, workoutDay)) {
      continue;
    }
    final free = blocks.where(
      (block) =>
          block.activityType == session.activityType &&
          !assigned.containsKey(block.cardioBlockId),
    );
    final block =
        free.where((block) => !block.completed).firstOrNull ?? free.firstOrNull;
    if (block != null) assigned[block.cardioBlockId] = session.sessionId;
  }
  return assigned;
}

/// Block, aus dem [session] gestartet wurde; null ohne Bezug zu [blocks].
WorkoutCardioBlock? _linkedBlock(
  List<WorkoutCardioBlock> blocks,
  DateTime workoutDay,
  CardioBlockSession session,
) {
  final id = session.cardioBlockId;
  if (id == null) return null;
  for (final block in blocks) {
    if (block.cardioBlockId == id) return block;
  }
  if (!_sameDay(session.day, workoutDay)) return null;
  for (final block in blocks) {
    if (block.planCardioBlockId == id) return block;
  }
  return null;
}

/// Warum [block] erledigt ist: durch eine Einheit aus [sessionsByBlock], sonst
/// von Hand, sonst `null` (offen).
CardioBlockDoneBy? cardioBlockDoneBy(
  WorkoutCardioBlock block,
  Map<String, String> sessionsByBlock,
) {
  if (sessionsByBlock.containsKey(block.cardioBlockId)) {
    return CardioBlockDoneBy.cardioSession;
  }
  return block.completed ? CardioBlockDoneBy.manual : null;
}

bool _sameDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;
