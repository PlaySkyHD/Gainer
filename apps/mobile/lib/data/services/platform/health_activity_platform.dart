import 'dart:typed_data';

/// Lesender Zugriff auf Tagesaktivität und Workouts in Apple Health für den
/// automatischen Import. Getrennt von `HealthPlatform` (Check-in); das
/// Leserecht kommt aus der gemeinsamen Anfrage (`HealthAuthorization`).
/// Schreibt nichts nach Apple Health.
abstract interface class HealthActivityPlatform {
  /// Ein Eintrag je lokalem Tag von [fromUtc] bis höchstens jetzt.
  Future<List<HealthActivityDaySample>> readDailyActivity({
    required DateTime fromUtc,
    required DateTime toUtc,
  });

  /// Workouts seit [anchor] mit Beginn ab [sinceUtc]; der neue Anker kommt mit.
  Future<HealthWorkoutBatch> readWorkouts({
    Uint8List? anchor,
    required DateTime sinceUtc,
  });
}

/// Rohe Tagessummen; null heißt „keine Probe“, nie 0.
class HealthActivityDaySample {
  const HealthActivityDaySample({
    required this.localDate,
    this.steps,
    this.activeEnergyKcal,
  });

  final String localDate;
  final double? steps;
  final double? activeEnergyKcal;
}

/// Pulswert [offset] nach Beginn des Workouts.
class HealthHeartRatePoint {
  const HealthHeartRatePoint({required this.offset, required this.bpm});

  final Duration offset;
  final double bpm;
}

/// Sportart eines Workouts, wie Swift sie meldet. Nur diese Arten kann Gainer
/// importieren; alles andere ist [other].
enum HealthWorkoutKind {
  running,
  walking,
  hiking,
  cycling,
  rowing,
  elliptical,
  stairClimbing,
  crossCountrySkiing,
  other;

  static HealthWorkoutKind fromWire(String value) => values.firstWhere(
    (kind) => kind.name == value,
    orElse: () => HealthWorkoutKind.other,
  );
}

/// Ein Workout aus Apple Health.
class HealthWorkout {
  const HealthWorkout({
    required this.uuid,
    required this.kind,
    this.activityTypeRawValue = 0,
    required this.isIndoor,
    required this.startUtc,
    required this.endUtc,
    this.distanceKm,
    this.activeEnergyKcal,
    required this.sourceName,
    required this.sourceBundleIdentifier,
    this.fromThisApp = false,
    this.syncIdentifier,
    this.heartRate = const [],
  });

  /// HKWorkout-UUID, klein geschrieben.
  final String uuid;
  final HealthWorkoutKind kind;
  final int activityTypeRawValue;
  final bool isIndoor;
  final DateTime startUtc;
  final DateTime endUtc;
  final double? distanceKm;
  final double? activeEnergyKcal;
  final String sourceName;
  final String sourceBundleIdentifier;

  /// Die Quelle hat dieselbe Bundle-ID wie Gainer.
  final bool fromThisApp;
  final String? syncIdentifier;

  /// Pulswerte, nach Zeit sortiert.
  final List<HealthHeartRatePoint> heartRate;

  Duration get duration => endUtc.difference(startUtc);
}

class HealthWorkoutBatch {
  const HealthWorkoutBatch({required this.workouts, this.anchor});

  final List<HealthWorkout> workouts;

  /// Serialisierter Anker für den nächsten Lauf; null ohne neuen Anker.
  final Uint8List? anchor;
}
