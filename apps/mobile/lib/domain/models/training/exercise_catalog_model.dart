import 'muscles.dart';
import 'workout_model.dart';

class CatalogExercise {
  const CatalogExercise({
    required this.id,
    required this.name,
    required this.exerciseType,
    this.englishName,
    this.description,
    this.targetMuscle,
    this.muscleGroup,
    this.equipment,
    this.notes,
    this.bodyweightFactor,
    this.weightFactor,
    this.primaryMuscles = const [],
    this.secondaryMuscles = const [],
    this.unknownPrimaryMuscles = const [],
    this.unknownSecondaryMuscles = const [],
    required this.isBase,
    this.isArchived = false,
  });

  factory CatalogExercise.fromJson(
    Map<String, Object?> json,
  ) => CatalogExercise(
    id: json['id'] as String,
    name: json['name'] as String,
    exerciseType: ExerciseKind.fromWireValue(json['exerciseType'] as String),
    englishName: json['englishName'] as String?,
    description: json['description'] as String?,
    targetMuscle: json['targetMuscle'] as String?,
    muscleGroup: json['muscleGroup'] as String?,
    equipment: json['equipment'] as String?,
    notes: json['notes'] as String?,
    bodyweightFactor: (json['bodyweightFactor'] as num?)?.toDouble(),
    weightFactor: (json['weightFactor'] as num?)?.toDouble(),
    primaryMuscles: Muscle.listFromJson(json['primaryMuscles']),
    secondaryMuscles: Muscle.listFromJson(json['secondaryMuscles']),
    unknownPrimaryMuscles: Muscle.unknownKeysFromJson(json['primaryMuscles']),
    unknownSecondaryMuscles: Muscle.unknownKeysFromJson(
      json['secondaryMuscles'],
    ),
    isBase: json['isBase'] as bool? ?? false,
    isArchived: json['isArchived'] as bool? ?? false,
  );

  final String id;
  final String name;
  final ExerciseKind exerciseType;

  /// Englischer Name einer Katalogübung für die Suche; null bei eigenen Übungen.
  final String? englishName;
  final String? description;
  final String? targetMuscle;
  final String? muscleGroup;
  final String? equipment;
  final String? notes;

  /// Anteil des Körpergewichts (0–1), wie in der Übungsdefinition gespeichert.
  final double? bodyweightFactor;

  /// Faktor auf das Zusatzgewicht (> 0, höchstens 10).
  final double? weightFactor;

  /// Hauptmuskeln; zählen einen ganzen Satz je Arbeitssatz.
  final List<Muscle> primaryMuscles;

  /// Hilfsmuskeln; zählen einen halben Satz je Arbeitssatz.
  final List<Muscle> secondaryMuscles;

  /// Haupt- und Hilfsmuskeln einer neueren App-Version, die diese Version
  /// nicht kennt. Sie zählen nirgends, bleiben aber beim Speichern erhalten.
  final List<String> unknownPrimaryMuscles;
  final List<String> unknownSecondaryMuscles;
  final bool isBase;
  final bool isArchived;

  /// Weder Haupt- noch Hilfsmuskeln: zählt in keiner Muskelübersicht.
  bool get hasNoMuscles => primaryMuscles.isEmpty && secondaryMuscles.isEmpty;

  /// Eigene Übung ohne Muskeln, deren Muskeln der Nutzer nachtragen kann.
  /// Basisübungen sind schreibgeschützt und zählen nicht.
  bool get needsMuscles => !isBase && hasNoMuscles;

  /// Eigener Faktor vor Katalogwert. Ohne beides: 0 bei Kraft, sonst 1.
  double get effectiveBodyweightFactor =>
      bodyweightFactor ??
      (exerciseType.hasRepetitions && exerciseType != ExerciseKind.strength
          ? 1
          : 0);

  /// Eigener Faktor vor Katalogwert. Ohne beides: 1.
  double get effectiveWeightFactor => weightFactor ?? 1;

  CatalogExercise copyWith({
    String? id,
    String? name,
    ExerciseKind? exerciseType,
    String? Function()? englishName,
    String? Function()? description,
    String? Function()? targetMuscle,
    String? Function()? muscleGroup,
    String? Function()? equipment,
    String? Function()? notes,
    double? Function()? bodyweightFactor,
    double? Function()? weightFactor,
    List<Muscle>? primaryMuscles,
    List<Muscle>? secondaryMuscles,
    List<String>? unknownPrimaryMuscles,
    List<String>? unknownSecondaryMuscles,
    bool? isBase,
    bool? isArchived,
  }) => CatalogExercise(
    id: id ?? this.id,
    name: name ?? this.name,
    exerciseType: exerciseType ?? this.exerciseType,
    englishName: englishName != null ? englishName() : this.englishName,
    description: description != null ? description() : this.description,
    targetMuscle: targetMuscle != null ? targetMuscle() : this.targetMuscle,
    muscleGroup: muscleGroup != null ? muscleGroup() : this.muscleGroup,
    equipment: equipment != null ? equipment() : this.equipment,
    notes: notes != null ? notes() : this.notes,
    bodyweightFactor: bodyweightFactor != null
        ? bodyweightFactor()
        : this.bodyweightFactor,
    weightFactor: weightFactor != null ? weightFactor() : this.weightFactor,
    primaryMuscles: primaryMuscles ?? this.primaryMuscles,
    secondaryMuscles: secondaryMuscles ?? this.secondaryMuscles,
    unknownPrimaryMuscles: unknownPrimaryMuscles ?? this.unknownPrimaryMuscles,
    unknownSecondaryMuscles:
        unknownSecondaryMuscles ?? this.unknownSecondaryMuscles,
    isBase: isBase ?? this.isBase,
    isArchived: isArchived ?? this.isArchived,
  );

  Map<String, Object?> toJson() => {
    'id': id,
    'name': name,
    'exerciseType': exerciseType.wireValue,
    // Nur Katalogübungen haben ihn; der Sync eigener Übungen bleibt unverändert.
    if (englishName != null) 'englishName': englishName,
    'description': description,
    'targetMuscle': targetMuscle,
    'muscleGroup': muscleGroup,
    'equipment': equipment,
    'notes': notes,
    'bodyweightFactor': bodyweightFactor,
    'weightFactor': weightFactor,
    'primaryMuscles': Muscle.listToJson(primaryMuscles, unknownPrimaryMuscles),
    'secondaryMuscles': Muscle.listToJson(
      secondaryMuscles,
      unknownSecondaryMuscles,
    ),
    'isBase': isBase,
    'isArchived': isArchived,
  };

  @override
  bool operator ==(Object other) =>
      other is CatalogExercise &&
      other.id == id &&
      other.name == name &&
      other.exerciseType == exerciseType &&
      other.englishName == englishName &&
      other.description == description &&
      other.targetMuscle == targetMuscle &&
      other.muscleGroup == muscleGroup &&
      other.equipment == equipment &&
      other.notes == notes &&
      other.bodyweightFactor == bodyweightFactor &&
      other.weightFactor == weightFactor &&
      listsEqual(other.primaryMuscles, primaryMuscles) &&
      listsEqual(other.secondaryMuscles, secondaryMuscles) &&
      listsEqual(other.unknownPrimaryMuscles, unknownPrimaryMuscles) &&
      listsEqual(other.unknownSecondaryMuscles, unknownSecondaryMuscles) &&
      other.isBase == isBase &&
      other.isArchived == isArchived;

  @override
  int get hashCode => Object.hash(
    id,
    name,
    exerciseType,
    englishName,
    description,
    targetMuscle,
    muscleGroup,
    equipment,
    notes,
    bodyweightFactor,
    weightFactor,
    Object.hashAll(primaryMuscles),
    Object.hashAll(secondaryMuscles),
    Object.hashAll(unknownPrimaryMuscles),
    Object.hashAll(unknownSecondaryMuscles),
    isBase,
    isArchived,
  );
}
