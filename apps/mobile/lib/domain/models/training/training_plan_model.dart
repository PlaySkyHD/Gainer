import 'cardio_block.dart';
import 'workout_model.dart';

/// Wiederholungen von–bis, etwa als Ziel eines Planeintrags; [low] und [high]
/// zählen mit.
typedef RepetitionRange = ({int low, int high});

/// „8–10 Wdh.“, bei gleichen Grenzen „8 Wdh.“.
String repetitionRangeLabel(RepetitionRange range) => range.low == range.high
    ? '${range.low} Wdh.'
    : '${range.low}–${range.high} Wdh.';

/// Wie [repetitionRangeLabel], zum Vorlesen: „8 bis 10 Wiederholungen“.
String spokenRepetitionRange(RepetitionRange range) => switch (range) {
  (low: 1, high: 1) => '1 Wiederholung',
  _ when range.low == range.high => '${range.low} Wiederholungen',
  _ => '${range.low} bis ${range.high} Wiederholungen',
};

class PlanEntry {
  const PlanEntry({
    required this.entryId,
    required this.exerciseId,
    this.warmupSets = 0,
    this.workingSets = 3,
    this.notes,
    this.supersetId,
    this.repetitionTarget,
  }) : _targetKnown = true;

  /// [entry] ohne Angabe zum Wiederholungsziel.
  PlanEntry._targetUnknown(PlanEntry entry)
    : entryId = entry.entryId,
      exerciseId = entry.exerciseId,
      warmupSets = entry.warmupSets,
      workingSets = entry.workingSets,
      notes = entry.notes,
      supersetId = entry.supersetId,
      repetitionTarget = null,
      _targetKnown = false;

  factory PlanEntry.fromJson(Map<String, Object?> json) {
    final target = json['repetitionTarget'] as Map<String, Object?>?;
    final type = target?['type'];
    final entry = PlanEntry(
      entryId: json['entryId'] as String,
      exerciseId: json['exerciseId'] as String,
      warmupSets: (json['warmupSets'] as num).toInt(),
      workingSets: (json['workingSets'] as num).toInt(),
      notes: json['notes'] as String?,
      supersetId: json['supersetId'] as String?,
      repetitionTarget: type == _rangeKind
          ? (
              low: (target!['low'] as num).toInt(),
              high: (target['high'] as num).toInt(),
            )
          : null,
    );
    // Eine Zielart einer neueren Version bleibt auf dem Server stehen.
    final known =
        json.containsKey('repetitionTarget') &&
        (type == null || type == _rangeKind || type == 'none');
    return known ? entry : PlanEntry._targetUnknown(entry);
  }

  static const _rangeKind = 'range';

  final String entryId;
  final String exerciseId;
  final int warmupSets;
  final int workingSets;
  final String? notes;
  final String? supersetId;

  /// Wiederholungsziel je Arbeitssatz, 1 bis 100; `null` ohne Ziel. Übungen
  /// auf Zeit oder Strecke zeigen keines.
  final RepetitionRange? repetitionTarget;

  /// False bei einem Stand ohne Angabe zum Ziel, den eine ältere App-Version
  /// geschrieben hat. Dann schreibt [toJson] das Feld auch nicht, und der
  /// Server behält ein gespeichertes Ziel.
  final bool _targetKnown;

  PlanEntry copyWith({
    String? entryId,
    String? exerciseId,
    int? warmupSets,
    int? workingSets,
    String? Function()? notes,
    String? Function()? supersetId,
    RepetitionRange? Function()? repetitionTarget,
  }) {
    final entry = PlanEntry(
      entryId: entryId ?? this.entryId,
      exerciseId: exerciseId ?? this.exerciseId,
      warmupSets: warmupSets ?? this.warmupSets,
      workingSets: workingSets ?? this.workingSets,
      notes: notes != null ? notes() : this.notes,
      supersetId: supersetId != null ? supersetId() : this.supersetId,
      repetitionTarget: repetitionTarget != null
          ? repetitionTarget()
          : this.repetitionTarget,
    );
    return _targetKnown || entry.repetitionTarget != null
        ? entry
        : PlanEntry._targetUnknown(entry);
  }

  Map<String, Object?> toJson() => {
    'entryId': entryId,
    'exerciseId': exerciseId,
    'warmupSets': warmupSets,
    'workingSets': workingSets,
    'notes': notes,
    'supersetId': supersetId,
    if (_targetKnown)
      'repetitionTarget': switch (repetitionTarget) {
        (:final low, :final high) => {
          'type': _rangeKind,
          'low': low,
          'high': high,
        },
        null => null,
      },
  };

  @override
  bool operator ==(Object other) =>
      other is PlanEntry &&
      other.entryId == entryId &&
      other.exerciseId == exerciseId &&
      other.warmupSets == warmupSets &&
      other.workingSets == workingSets &&
      other.notes == notes &&
      other.supersetId == supersetId &&
      other.repetitionTarget == repetitionTarget;

  @override
  int get hashCode => Object.hash(
    entryId,
    exerciseId,
    warmupSets,
    workingSets,
    notes,
    supersetId,
    repetitionTarget,
  );
}

/// Wiederholungsziel der Übung [exerciseId] in [plan]: das des ersten Eintrags
/// mit ihr, der eines hat.
RepetitionRange? planRepetitionTarget(
  TrainingPlanModel plan,
  String exerciseId,
) {
  for (final entry in plan.entries) {
    if (entry.exerciseId != exerciseId) continue;
    if (entry.repetitionTarget case final target?) return target;
  }
  return null;
}

class TrainingPlanModel {
  TrainingPlanModel({
    required this.planId,
    required this.name,
    this.notes,
    required this.previousValueSource,
    List<PlanEntry> entries = const [],
    this.sortOrder = 0,
    this.isArchived = false,
    List<PlanCardioBlock> cardioBlocks = const [],
  }) : entries = List.unmodifiable(entries),
       cardioBlocks = List.unmodifiable(cardioBlocks);

  factory TrainingPlanModel.fromJson(
    Map<String, Object?> json,
  ) => TrainingPlanModel(
    planId: json['planId'] as String,
    name: json['name'] as String,
    notes: json['notes'] as String?,
    previousValueSource: PreviousValueSource.fromWireValue(
      json['previousValueSource'] as String,
    ),
    entries: [
      for (final entry in (json['entries'] as List<Object?>? ?? const []))
        PlanEntry.fromJson(entry! as Map<String, Object?>),
    ],
    sortOrder: (json['sortOrder'] as num?)?.toInt() ?? 0,
    isArchived: json['isArchived'] as bool? ?? false,
    // Ältere gespeicherte Stände und Server ohne Cardio kennen das Feld nicht.
    cardioBlocks: [
      for (final block in (json['cardioBlocks'] as List<Object?>? ?? const []))
        PlanCardioBlock.fromJson(block! as Map<String, Object?>),
    ],
  );

  final String planId;
  final String name;
  final String? notes;
  final PreviousValueSource previousValueSource;
  final List<PlanEntry> entries;
  final int sortOrder;
  final bool isArchived;

  /// Cardio vor oder nach dem Kraftteil, getrennt von den Einträgen.
  final List<PlanCardioBlock> cardioBlocks;

  TrainingPlanModel copyWith({
    String? planId,
    String? name,
    String? Function()? notes,
    PreviousValueSource? previousValueSource,
    List<PlanEntry>? entries,
    int? sortOrder,
    bool? isArchived,
    List<PlanCardioBlock>? cardioBlocks,
  }) => TrainingPlanModel(
    planId: planId ?? this.planId,
    name: name ?? this.name,
    notes: notes != null ? notes() : this.notes,
    previousValueSource: previousValueSource ?? this.previousValueSource,
    entries: entries ?? this.entries,
    sortOrder: sortOrder ?? this.sortOrder,
    isArchived: isArchived ?? this.isArchived,
    cardioBlocks: cardioBlocks ?? this.cardioBlocks,
  );

  Map<String, Object?> toJson() => {
    'planId': planId,
    'name': name,
    'notes': notes,
    'previousValueSource': previousValueSource.wireValue,
    'entries': [for (final entry in entries) entry.toJson()],
    'sortOrder': sortOrder,
    'isArchived': isArchived,
    'cardioBlocks': [for (final block in cardioBlocks) block.toJson()],
  };

  @override
  bool operator ==(Object other) =>
      other is TrainingPlanModel &&
      other.planId == planId &&
      other.name == name &&
      other.notes == notes &&
      other.previousValueSource == previousValueSource &&
      other.sortOrder == sortOrder &&
      other.isArchived == isArchived &&
      listsEqual(other.entries, entries) &&
      listsEqual(other.cardioBlocks, cardioBlocks);

  @override
  int get hashCode => Object.hash(
    planId,
    name,
    notes,
    previousValueSource,
    sortOrder,
    isArchived,
    Object.hashAll(entries),
    Object.hashAll(cardioBlocks),
  );
}
