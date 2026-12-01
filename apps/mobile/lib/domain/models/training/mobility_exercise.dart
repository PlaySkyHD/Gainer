import 'package:flutter/foundation.dart';

import 'muscle_regions.dart';

/// Art eines Eintrags im Katalog für Dehnen, Mobilität und Faszienrolle.
enum MobilityKind {
  stretch('stretch', 'Dehnen'),
  mobility('mobility', 'Mobilität'),
  foamRoll('foamRoll', 'Faszienrolle');

  const MobilityKind(this.wireValue, this.label);

  final String wireValue;
  final String label;

  static MobilityKind fromWireValue(String value) {
    for (final kind in values) {
      if (kind.wireValue == value) return kind;
    }
    throw FormatException('Unknown mobility kind: $value');
  }
}

/// Nur lesbarer Eintrag des Katalogs für Dehnen, Mobilität und Faszienrolle.
/// Er ist vom Kraftkatalog getrennt: keine Sätze, kein Volumen, keine
/// Alternativen.
@immutable
class MobilityExercise {
  const MobilityExercise({
    required this.id,
    required this.name,
    required this.instructions,
    required this.kind,
    required this.regions,
    required this.equipment,
    required this.perSide,
    required this.defaultDurationSeconds,
    required this.catalogVersion,
    this.englishName,
  });

  /// Gleich dem Wert für „kein Equipment“ des Servers.
  static const noEquipment = 'none';

  factory MobilityExercise.fromJson(Map<String, dynamic> json) {
    final regions = json['regions'];
    final duration = json['defaultDurationSeconds'];
    if (json['id'] is! String ||
        json['name'] is! String ||
        json['instructions'] is! String ||
        json['kind'] is! String ||
        regions is! List ||
        json['equipment'] is! String ||
        json['perSide'] is! bool ||
        duration is! int ||
        json['catalogVersion'] is! String) {
      throw const FormatException('Invalid mobility exercise.');
    }
    return MobilityExercise(
      id: json['id'] as String,
      name: json['name'] as String,
      englishName: json['englishName'] as String?,
      instructions: json['instructions'] as String,
      kind: MobilityKind.fromWireValue(json['kind'] as String),
      regions: [for (final region in regions) region as String],
      equipment: json['equipment'] as String,
      perSide: json['perSide'] as bool,
      defaultDurationSeconds: duration,
      catalogVersion: json['catalogVersion'] as String,
    );
  }

  final String id;
  final String name;
  final String? englishName;
  final String instructions;
  final MobilityKind kind;

  /// Schlüssel der Körperregionen (`MuscleRegion.wireValue`), nur zum Filtern.
  final List<String> regions;
  final String equipment;
  final bool perSide;
  final int defaultDurationSeconds;
  final String catalogVersion;

  /// Regionen in Anzeigereihenfolge; unbekannte Schlüssel entfallen.
  List<MuscleRegion> get regionValues => [
    for (final region in MuscleRegion.values)
      if (regions.contains(region.wireValue)) region,
  ];

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'englishName': ?englishName,
    'instructions': instructions,
    'kind': kind.wireValue,
    'regions': regions,
    'equipment': equipment,
    'perSide': perSide,
    'defaultDurationSeconds': defaultDurationSeconds,
    'catalogVersion': catalogVersion,
  };

  @override
  bool operator ==(Object other) =>
      other is MobilityExercise &&
      other.id == id &&
      other.name == name &&
      other.englishName == englishName &&
      other.instructions == instructions &&
      other.kind == kind &&
      listEquals(other.regions, regions) &&
      other.equipment == equipment &&
      other.perSide == perSide &&
      other.defaultDurationSeconds == defaultDurationSeconds &&
      other.catalogVersion == catalogVersion;

  @override
  int get hashCode => Object.hash(
    id,
    name,
    englishName,
    instructions,
    kind,
    Object.hashAll(regions),
    equipment,
    perSide,
    defaultDurationSeconds,
    catalogVersion,
  );
}
