import 'cardio_block.dart';
import 'strength_active_time.dart';
import 'unit_energy.dart';
import 'unknown_wire_value_exception.dart';
import 'workout_heart_rate.dart';

typedef IdFactory = String Function();

enum ExerciseKind {
  strength,
  bodyweightLoaded,
  bodyweightOnly,
  assisted,

  /// Auf Zeit gehalten, etwa Unterarmstütz (#1189).
  duration,

  /// Auf Zeit gehalten, Zusatzgewicht freiwillig.
  durationLoaded,

  /// Gewicht über eine Strecke oder Zeit getragen, etwa Farmer's Walk.
  carry;

  String get wireValue => name;

  /// Messart der Sätze.
  SetMeasure get measure => switch (this) {
    duration || durationLoaded => SetMeasure.duration,
    carry => SetMeasure.carry,
    strength ||
    bodyweightLoaded ||
    bodyweightOnly ||
    assisted => SetMeasure.repetitions,
  };

  /// Ob die Sätze Wiederholungen haben, nicht Zeit oder Strecke.
  bool get hasRepetitions => measure == SetMeasure.repetitions;

  /// Ob die Sätze ein Gewichtsfeld haben.
  bool get hasWeight => this != bodyweightOnly && this != duration;

  static ExerciseKind fromWireValue(String value) {
    final kind = _enumByName(values, value);
    if (kind == null) {
      throw UnknownWireValueException('Unbekannter Übungstyp: $value');
    }
    return kind;
  }
}

/// Was die Sätze einer Übung messen. Vorwerte, Rekorde und Vergleiche mischen
/// Messarten nie (#1189).
enum SetMeasure { repetitions, duration, carry }

enum SetType {
  normal,
  warmup,
  dropset;

  String get wireValue => name;

  /// Unbekannte Typen aus dem Sync werden bewusst als normale Sätze gelesen.
  static SetType fromWireValue(String? value) =>
      _enumByName(values, value) ?? SetType.normal;
}

enum PreviousValueSource {
  exercise,
  plan,
  workout;

  String get wireValue => name;

  static PreviousValueSource fromWireValue(String value) {
    final source = _enumByName(values, value);
    if (source == null) {
      throw UnknownWireValueException('Unbekannte Vorwertquelle: $value');
    }
    return source;
  }
}

/// Eingetragene Werte eines Satzes ohne RIR und Notiz.
typedef SetValues = ({
  double? weightKg,
  int? repetitions,
  int? durationSeconds,
  int? distanceMeters,
});

const SetValues noSetValues = (
  weightKg: null,
  repetitions: null,
  durationSeconds: null,
  distanceMeters: null,
);

/// Dauer und Strecke eines Satzes (#1189).
typedef MeasuredValues = ({int? durationSeconds, int? distanceMeters});

const MeasuredValues notMeasured = (
  durationSeconds: null,
  distanceMeters: null,
);

class LoggedSet {
  /// Satz in Wiederholungen oder ohne Werte; Sätze auf Zeit oder Strecke baut
  /// [LoggedSet.withValues].
  const LoggedSet({
    required this.setId,
    this.setType = SetType.normal,
    this.weightKg,
    this.repetitions,
    this.rir,
    this.notes,
    this.completedAtUtc,
  }) : durationSeconds = null,
       distanceMeters = null;

  LoggedSet.withValues({
    required this.setId,
    required SetValues values,
    this.setType = SetType.normal,
    this.rir,
    this.notes,
    this.completedAtUtc,
  }) : weightKg = values.weightKg,
       repetitions = values.repetitions,
       durationSeconds = values.durationSeconds,
       distanceMeters = values.distanceMeters;

  factory LoggedSet.fromJson(Map<String, Object?> json) => LoggedSet.withValues(
    setId: json['setId'] as String,
    setType: SetType.fromWireValue(json['setType'] as String?),
    values: (
      weightKg: (json['weightKg'] as num?)?.toDouble(),
      repetitions: (json['repetitions'] as num?)?.toInt(),
      durationSeconds: (json['durationSeconds'] as num?)?.toInt(),
      distanceMeters: (json['distanceMeters'] as num?)?.toInt(),
    ),
    rir: (json['rir'] as num?)?.toDouble(),
    notes: json['notes'] as String?,
    // Ältere Stände und Sätze ohne Satzzeit kennen das Feld nicht.
    completedAtUtc: _nullableDateTimeFromJson(json['completedAtUtc']),
  );

  final String setId;
  final SetType setType;
  final double? weightKg;
  final int? repetitions;

  /// Wiederholungen in Reserve, 0 bis 10 mit bis zu zwei Nachkommastellen
  /// wie auf dem Server.
  final double? rir;
  final String? notes;

  /// Satzzeit (#804): Zeitpunkt, zu dem der Satz im aktiven Training
  /// vollständig wurde, sekundengenau in UTC. null bei offenen Sätzen, in
  /// beendeten Trainings erfassten und vom Assistenten angelegten Sätzen.
  final DateTime? completedAtUtc;

  /// Gehaltene oder getragene Zeit in Sekunden, nur bei Übungen auf Zeit oder
  /// Strecke.
  final int? durationSeconds;

  /// Getragene Strecke in Metern.
  final int? distanceMeters;

  MeasuredValues get measured =>
      (durationSeconds: durationSeconds, distanceMeters: distanceMeters);

  SetValues get values => (
    weightKg: weightKg,
    repetitions: repetitions,
    durationSeconds: durationSeconds,
    distanceMeters: distanceMeters,
  );

  LoggedSet copyWith({
    String? setId,
    SetType? setType,
    double? Function()? weightKg,
    int? Function()? repetitions,
    double? Function()? rir,
    String? Function()? notes,
    DateTime? Function()? completedAtUtc,
  }) => LoggedSet.withValues(
    setId: setId ?? this.setId,
    setType: setType ?? this.setType,
    values: (
      weightKg: weightKg != null ? weightKg() : this.weightKg,
      repetitions: repetitions != null ? repetitions() : this.repetitions,
      durationSeconds: durationSeconds,
      distanceMeters: distanceMeters,
    ),
    rir: rir != null ? rir() : this.rir,
    notes: notes != null ? notes() : this.notes,
    completedAtUtc: completedAtUtc != null
        ? completedAtUtc()
        : this.completedAtUtc,
  );

  /// Derselbe Satz mit anderen Werten; RIR, Notiz und Satzzeit bleiben.
  LoggedSet copyWithValues(SetValues values) => LoggedSet.withValues(
    setId: setId,
    setType: setType,
    values: values,
    rir: rir,
    notes: notes,
    completedAtUtc: completedAtUtc,
  );

  /// Derselbe Satz mit anderer Dauer und Strecke.
  LoggedSet copyWithMeasured(MeasuredValues measured) => copyWithValues((
    weightKg: weightKg,
    repetitions: repetitions,
    durationSeconds: measured.durationSeconds,
    distanceMeters: measured.distanceMeters,
  ));

  Map<String, Object?> toJson() => {
    'setId': setId,
    'setType': setType.wireValue,
    'weightKg': weightKg,
    'repetitions': repetitions,
    'rir': rir,
    'notes': notes,
    'completedAtUtc': completedAtUtc == null
        ? null
        : _dateTimeToJson(completedAtUtc!),
    'durationSeconds': durationSeconds,
    'distanceMeters': distanceMeters,
  };

  @override
  bool operator ==(Object other) =>
      other is LoggedSet &&
      other.setId == setId &&
      other.setType == setType &&
      other.weightKg == weightKg &&
      other.repetitions == repetitions &&
      other.rir == rir &&
      other.notes == notes &&
      other.completedAtUtc == completedAtUtc &&
      other.durationSeconds == durationSeconds &&
      other.distanceMeters == distanceMeters;

  @override
  int get hashCode => Object.hash(
    setId,
    setType,
    weightKg,
    repetitions,
    rir,
    notes,
    completedAtUtc,
    durationSeconds,
    distanceMeters,
  );
}

class WorkoutBlock {
  WorkoutBlock({
    required this.workoutExerciseId,
    required this.sourceExerciseId,
    required this.exerciseNameSnapshot,
    required this.exerciseTypeSnapshot,
    this.notes,
    this.supersetId,
    List<LoggedSet> sets = const [],
  }) : sets = List.unmodifiable(sets);

  factory WorkoutBlock.fromJson(Map<String, Object?> json) => WorkoutBlock(
    workoutExerciseId: json['workoutExerciseId'] as String,
    sourceExerciseId: json['sourceExerciseId'] as String,
    exerciseNameSnapshot: json['exerciseNameSnapshot'] as String,
    exerciseTypeSnapshot: ExerciseKind.fromWireValue(
      json['exerciseTypeSnapshot'] as String,
    ),
    notes: json['notes'] as String?,
    supersetId: json['supersetId'] as String?,
    sets: [
      for (final set in (json['sets'] as List<Object?>? ?? const []))
        LoggedSet.fromJson(set! as Map<String, Object?>),
    ],
  );

  final String workoutExerciseId;
  final String sourceExerciseId;
  final String exerciseNameSnapshot;
  final ExerciseKind exerciseTypeSnapshot;
  final String? notes;
  final String? supersetId;
  final List<LoggedSet> sets;

  WorkoutBlock copyWith({
    String? workoutExerciseId,
    String? sourceExerciseId,
    String? exerciseNameSnapshot,
    ExerciseKind? exerciseTypeSnapshot,
    String? Function()? notes,
    String? Function()? supersetId,
    List<LoggedSet>? sets,
  }) => WorkoutBlock(
    workoutExerciseId: workoutExerciseId ?? this.workoutExerciseId,
    sourceExerciseId: sourceExerciseId ?? this.sourceExerciseId,
    exerciseNameSnapshot: exerciseNameSnapshot ?? this.exerciseNameSnapshot,
    exerciseTypeSnapshot: exerciseTypeSnapshot ?? this.exerciseTypeSnapshot,
    notes: notes != null ? notes() : this.notes,
    supersetId: supersetId != null ? supersetId() : this.supersetId,
    sets: sets ?? this.sets,
  );

  Map<String, Object?> toJson() => {
    'workoutExerciseId': workoutExerciseId,
    'sourceExerciseId': sourceExerciseId,
    'exerciseNameSnapshot': exerciseNameSnapshot,
    'exerciseTypeSnapshot': exerciseTypeSnapshot.wireValue,
    'notes': notes,
    'supersetId': supersetId,
    'sets': [for (final set in sets) set.toJson()],
  };

  @override
  bool operator ==(Object other) =>
      other is WorkoutBlock &&
      other.workoutExerciseId == workoutExerciseId &&
      other.sourceExerciseId == sourceExerciseId &&
      other.exerciseNameSnapshot == exerciseNameSnapshot &&
      other.exerciseTypeSnapshot == exerciseTypeSnapshot &&
      other.notes == notes &&
      other.supersetId == supersetId &&
      listsEqual(other.sets, sets);

  @override
  int get hashCode => Object.hash(
    workoutExerciseId,
    sourceExerciseId,
    exerciseNameSnapshot,
    exerciseTypeSnapshot,
    notes,
    supersetId,
    Object.hashAll(sets),
  );
}

/// Eintrag des Blocks „Dehnen & Mobilität“ eines Trainings. Kein Satz: Er
/// fließt nicht in Volumen, Statistik, Rekorde, Vorwerte oder Alternativen ein.
class MobilityEntry {
  const MobilityEntry({
    required this.mobilityEntryId,
    required this.mobilityExerciseId,
    required this.durationSeconds,
    required this.perSide,
  });

  factory MobilityEntry.fromJson(Map<String, Object?> json) => MobilityEntry(
    mobilityEntryId: json['mobilityEntryId'] as String,
    mobilityExerciseId: json['mobilityExerciseId'] as String,
    durationSeconds: (json['durationSeconds'] as num).toInt(),
    perSide: json['perSide'] as bool? ?? false,
  );

  static const minDurationSeconds = 5;
  static const maxDurationSeconds = 1800;
  static const maxEntriesPerWorkout = 50;

  final String mobilityEntryId;

  /// ID im Katalog für Dehnen, Mobilität und Faszienrolle.
  final String mobilityExerciseId;

  /// Dauer in Sekunden, bei [perSide] je Seite.
  final int durationSeconds;

  /// Beim Hinzufügen aus dem Katalog kopiert.
  final bool perSide;

  /// Gesamtdauer; bei „je Seite“ zählt die Dauer doppelt.
  int get totalSeconds => perSide ? durationSeconds * 2 : durationSeconds;

  MobilityEntry copyWith({
    String? mobilityEntryId,
    String? mobilityExerciseId,
    int? durationSeconds,
    bool? perSide,
  }) => MobilityEntry(
    mobilityEntryId: mobilityEntryId ?? this.mobilityEntryId,
    mobilityExerciseId: mobilityExerciseId ?? this.mobilityExerciseId,
    durationSeconds: durationSeconds ?? this.durationSeconds,
    perSide: perSide ?? this.perSide,
  );

  Map<String, Object?> toJson() => {
    'mobilityEntryId': mobilityEntryId,
    'mobilityExerciseId': mobilityExerciseId,
    'durationSeconds': durationSeconds,
    'perSide': perSide,
  };

  @override
  bool operator ==(Object other) =>
      other is MobilityEntry &&
      other.mobilityEntryId == mobilityEntryId &&
      other.mobilityExerciseId == mobilityExerciseId &&
      other.durationSeconds == durationSeconds &&
      other.perSide == perSide;

  @override
  int get hashCode => Object.hash(
    mobilityEntryId,
    mobilityExerciseId,
    durationSeconds,
    perSide,
  );
}

class Workout {
  Workout({
    required this.workoutId,
    required this.title,
    this.notes,
    required this.startedAtUtc,
    this.endedAtUtc,
    required this.previousValueSource,
    this.sourcePlanId,
    this.sourceWorkoutId,
    List<WorkoutBlock> exercises = const [],
    List<MobilityEntry> mobilityEntries = const [],
    List<WorkoutCardioBlock> cardioBlocks = const [],
    this.heartRate,
    this.energy = UnitEnergyValue.none,
    this.deletedAtUtc,
  }) : exercises = List.unmodifiable(exercises),
       mobilityEntries = List.unmodifiable(mobilityEntries),
       cardioBlocks = List.unmodifiable(cardioBlocks);

  factory Workout.fromJson(Map<String, Object?> json) => Workout(
    workoutId: json['workoutId'] as String,
    title: json['title'] as String,
    notes: json['notes'] as String?,
    startedAtUtc: _dateTimeFromJson(json['startedAtUtc'] as String),
    endedAtUtc: _nullableDateTimeFromJson(json['endedAtUtc']),
    previousValueSource: PreviousValueSource.fromWireValue(
      json['previousValueSource'] as String,
    ),
    sourcePlanId: json['sourcePlanId'] as String?,
    sourceWorkoutId: json['sourceWorkoutId'] as String?,
    exercises: [
      for (final block in (json['exercises'] as List<Object?>? ?? const []))
        WorkoutBlock.fromJson(block! as Map<String, Object?>),
    ],
    // Ältere gespeicherte Stände und Server ohne Block kennen das Feld nicht.
    mobilityEntries: [
      for (final entry
          in (json['mobilityEntries'] as List<Object?>? ?? const []))
        MobilityEntry.fromJson(entry! as Map<String, Object?>),
    ],
    cardioBlocks: [
      for (final block in (json['cardioBlocks'] as List<Object?>? ?? const []))
        WorkoutCardioBlock.fromJson(block! as Map<String, Object?>),
    ],
    // Ältere Stände und Trainings ohne Aufzeichnung haben keine Reihe.
    heartRate: json['heartRate'] == null
        ? null
        : WorkoutHeartRate.fromJson(json['heartRate']! as Map<String, Object?>),
    energy: unitEnergyFromJson(json, UnitEnergyMethod.manual),
    deletedAtUtc: _nullableDateTimeFromJson(json['deletedAtUtc']),
  );

  final String workoutId;
  final String title;
  final String? notes;
  final DateTime startedAtUtc;
  final DateTime? endedAtUtc;
  final PreviousValueSource previousValueSource;
  final String? sourcePlanId;
  final String? sourceWorkoutId;
  final List<WorkoutBlock> exercises;

  /// Block „Dehnen & Mobilität“ in seiner Reihenfolge; leer ohne Block.
  final List<MobilityEntry> mobilityEntries;

  /// Cardio-Blöcke aus dem Plan; leer ohne Plan oder ohne Cardio.
  final List<WorkoutCardioBlock> cardioBlocks;

  /// Beim Beenden gespeicherte Pulsreihe (#804); null ohne Aufzeichnung.
  final WorkoutHeartRate? heartRate;

  /// Aktive Energie über dem Grundumsatz (#820); [UnitEnergyValue.none] bei
  /// laufenden Trainings und ohne Gewicht.
  final UnitEnergyValue energy;
  final DateTime? deletedAtUtc;

  /// Ein Training ist aktiv, solange es weder beendet noch gelöscht ist.
  bool get isActive => endedAtUtc == null && deletedAtUtc == null;

  /// Energie nach [UnitEnergy.resolve] mit der Dauer von Start bis Ende:
  /// gemessene oder eingegebene bleibt, eine Schätzung wird neu gerechnet. Ein
  /// laufendes Training hat keine Schätzung. Die aktive Zeit der Einheiten in
  /// [cardio] zählt nicht mit, sie tragen ihre eigene Energie (#1186).
  UnitEnergyValue resolvedEnergy(
    UnitEnergyPerson person, {
    Iterable<CardioPeriod> cardio = const [],
  }) {
    final ended = endedAtUtc;
    if (ended == null) {
      return energy.isEstimate ? UnitEnergyValue.none : energy;
    }
    return UnitEnergy.resolve(
      kind: UnitEnergy.strengthKind,
      activeSeconds: strengthActiveSeconds(startedAtUtc, ended, cardio),
      person: person,
      current: energy,
    );
  }

  Workout copyWith({
    String? workoutId,
    String? title,
    String? Function()? notes,
    DateTime? startedAtUtc,
    DateTime? Function()? endedAtUtc,
    PreviousValueSource? previousValueSource,
    String? Function()? sourcePlanId,
    String? Function()? sourceWorkoutId,
    List<WorkoutBlock>? exercises,
    List<MobilityEntry>? mobilityEntries,
    List<WorkoutCardioBlock>? cardioBlocks,
    WorkoutHeartRate? Function()? heartRate,
    UnitEnergyValue? energy,
    DateTime? Function()? deletedAtUtc,
  }) => Workout(
    workoutId: workoutId ?? this.workoutId,
    title: title ?? this.title,
    notes: notes != null ? notes() : this.notes,
    startedAtUtc: startedAtUtc ?? this.startedAtUtc,
    endedAtUtc: endedAtUtc != null ? endedAtUtc() : this.endedAtUtc,
    previousValueSource: previousValueSource ?? this.previousValueSource,
    sourcePlanId: sourcePlanId != null ? sourcePlanId() : this.sourcePlanId,
    sourceWorkoutId: sourceWorkoutId != null
        ? sourceWorkoutId()
        : this.sourceWorkoutId,
    exercises: exercises ?? this.exercises,
    mobilityEntries: mobilityEntries ?? this.mobilityEntries,
    cardioBlocks: cardioBlocks ?? this.cardioBlocks,
    heartRate: heartRate != null ? heartRate() : this.heartRate,
    energy: energy ?? this.energy,
    deletedAtUtc: deletedAtUtc != null ? deletedAtUtc() : this.deletedAtUtc,
  );

  /// Serialisiert alle Felder, auch lokale Zustände wie `deletedAtUtc`, damit
  /// gespeicherte Envelopes verlustfrei zurückgelesen werden. Der Sync-Codec
  /// wählt die Payload-Felder aus.
  Map<String, Object?> toJson() => {
    'workoutId': workoutId,
    'title': title,
    'notes': notes,
    'startedAtUtc': _dateTimeToJson(startedAtUtc),
    'endedAtUtc': endedAtUtc == null ? null : _dateTimeToJson(endedAtUtc!),
    'previousValueSource': previousValueSource.wireValue,
    'sourcePlanId': sourcePlanId,
    'sourceWorkoutId': sourceWorkoutId,
    'exercises': [for (final block in exercises) block.toJson()],
    'mobilityEntries': [for (final entry in mobilityEntries) entry.toJson()],
    'cardioBlocks': [for (final block in cardioBlocks) block.toJson()],
    'heartRate': heartRate?.toJson(),
    'energyKcal': energy.energyKcal,
    'energyMethod': energy.method?.wireName,
    'energyAlgorithm': energy.algorithm,
    'deletedAtUtc': deletedAtUtc == null
        ? null
        : _dateTimeToJson(deletedAtUtc!),
  };

  @override
  bool operator ==(Object other) =>
      other is Workout &&
      other.workoutId == workoutId &&
      other.title == title &&
      other.notes == notes &&
      other.startedAtUtc == startedAtUtc &&
      other.endedAtUtc == endedAtUtc &&
      other.previousValueSource == previousValueSource &&
      other.sourcePlanId == sourcePlanId &&
      other.sourceWorkoutId == sourceWorkoutId &&
      other.deletedAtUtc == deletedAtUtc &&
      other.heartRate == heartRate &&
      other.energy == energy &&
      listsEqual(other.exercises, exercises) &&
      listsEqual(other.mobilityEntries, mobilityEntries) &&
      listsEqual(other.cardioBlocks, cardioBlocks);

  @override
  int get hashCode => Object.hash(
    workoutId,
    title,
    notes,
    startedAtUtc,
    endedAtUtc,
    previousValueSource,
    sourcePlanId,
    sourceWorkoutId,
    deletedAtUtc,
    heartRate,
    energy,
    Object.hashAll(exercises),
    Object.hashAll(mobilityEntries),
    Object.hashAll(cardioBlocks),
  );
}

/// Begrenzt eine Dauer auf 5 bis 1.800 Sekunden.
int clampMobilityDuration(int seconds) => seconds
    .clamp(MobilityEntry.minDurationSeconds, MobilityEntry.maxDurationSeconds)
    .toInt();

/// Gesamtdauer des Blocks „Dehnen & Mobilität“ in Sekunden; „je Seite“ zählt
/// doppelt.
int mobilityTotalSeconds(Iterable<MobilityEntry> entries) =>
    entries.fold(0, (sum, entry) => sum + entry.totalSeconds);

/// Gesamtdauer in ganzen Minuten, kaufmännisch gerundet und mindestens 1
/// (30 s → 1, 89 s → 1, 90 s → 2, 420 s → 7).
int mobilityTotalMinutes(Iterable<MobilityEntry> entries) {
  final minutes = (mobilityTotalSeconds(entries) + 30) ~/ 60;
  return minutes < 1 ? 1 : minutes;
}

/// Gleiche Länge und gleiche Elemente in gleicher Reihenfolge.
bool listsEqual<T>(List<T> a, List<T> b) {
  if (identical(a, b)) return true;
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

T? _enumByName<T extends Enum>(List<T> values, String? name) {
  for (final value in values) {
    if (value.name == name) return value;
  }
  return null;
}

DateTime _dateTimeFromJson(String value) => DateTime.parse(value).toUtc();

DateTime? _nullableDateTimeFromJson(Object? value) =>
    value == null ? null : _dateTimeFromJson(value as String);

String _dateTimeToJson(DateTime value) => value.toUtc().toIso8601String();
