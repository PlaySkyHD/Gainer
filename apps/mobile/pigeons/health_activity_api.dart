import 'package:pigeon/pigeon.dart';

// Eigene Pigeon-Definition für den automatischen Apple-Health-Import
// (Tagesaktivität und Workouts). Getrennt von `mobile_platform_api.dart`, damit
// beide unabhängig geändert werden können. Beide Swift-Dateien liegen im selben
// Modul: Deshalb hat diese Datei eine eigene Fehlerklasse, und alle Typen
// beginnen mit `HealthActivity`.
@ConfigurePigeon(
  PigeonOptions(
    dartOut: 'lib/data/services/platform/generated/health_activity_api.dart',
    swiftOut: 'ios/Runner/HealthActivityApi.g.swift',
    swiftOptions: SwiftOptions(errorClassName: 'HealthActivityPigeonError'),
    dartPackageName: 'gainer_mobile',
  ),
)
/// Summen eines lokalen Kalendertags. Null heißt: keine Probe an diesem Tag,
/// nie 0.
class HealthActivityDayData {
  const HealthActivityDayData({
    required this.localDate,
    this.steps,
    this.activeEnergyKcal,
  });

  /// „YYYY-MM-DD“ in der Zeitzone der Abfrage.
  final String localDate;
  final double? steps;
  final double? activeEnergyKcal;
}

/// Ein Pulswert, [offsetMilliseconds] nach Beginn des Workouts.
class HealthActivityHeartRatePoint {
  const HealthActivityHeartRatePoint({
    required this.offsetMilliseconds,
    required this.bpm,
  });

  final int offsetMilliseconds;
  final double bpm;
}

/// Ein Workout aus Apple Health.
class HealthActivityWorkout {
  const HealthActivityWorkout({
    required this.uuid,
    required this.activityTypeRawValue,
    required this.activityKind,
    required this.isIndoor,
    required this.startUtcEpochMilliseconds,
    required this.endUtcEpochMilliseconds,
    required this.durationSeconds,
    this.distanceKm,
    this.activeEnergyKcal,
    required this.sourceName,
    required this.sourceBundleIdentifier,
    required this.fromThisApp,
    this.syncIdentifier,
    required this.heartRate,
  });

  /// HKWorkout-UUID, klein geschrieben.
  final String uuid;

  /// `HKWorkoutActivityType.rawValue`, nur zur Information.
  final int activityTypeRawValue;

  /// Fester Name der Sportart aus Swift (`running`, `walking`, `cycling`,
  /// `rowing`, `elliptical`, `stairClimbing`, `crossCountrySkiing`), sonst
  /// `other`. Die Zuordnung zu Gainer-Sportarten macht Dart.
  final String activityKind;
  final bool isIndoor;
  final int startUtcEpochMilliseconds;
  final int endUtcEpochMilliseconds;
  final double durationSeconds;
  final double? distanceKm;
  final double? activeEnergyKcal;
  final String sourceName;
  final String sourceBundleIdentifier;

  /// Die Quelle ist diese App (gleiche Bundle-ID).
  final bool fromThisApp;
  final String? syncIdentifier;

  /// Pulswerte im Workout, nach Zeit sortiert; leer bei Sportarten, die nicht
  /// importiert werden, und bei Workouts dieser App.
  final List<HealthActivityHeartRatePoint> heartRate;
}

/// Neue Workouts seit dem übergebenen Anker und der neue Anker.
class HealthActivityWorkoutBatch {
  const HealthActivityWorkoutBatch({required this.workouts, this.anchor});

  final List<HealthActivityWorkout> workouts;

  /// Serialisierter `HKQueryAnchor` (NSKeyedArchiver); null, wenn HealthKit
  /// keinen geliefert hat.
  final Uint8List? anchor;
}

@HostApi()
abstract class HealthActivityApi {
  /// Fragt nur Lesen an (Schritte, aktive Energie, Puls, Workouts, Distanz
  /// Gehen/Laufen und Rad). HealthKit zeigt den Dialog nur für noch nicht
  /// entschiedene Typen. Das Ergebnis verrät keine Lese-Berechtigung; false,
  /// wenn Apple Health auf dem Gerät fehlt.
  @async
  bool requestActivityImportAuthorization();

  /// Tagessummen (Schritte, aktive Energie) je lokalem Tag von
  /// [fromUtcEpochMilliseconds] bis höchstens jetzt. [timeZoneId] ist eine
  /// IANA-Kennung; null oder unbekannt nutzt die Gerätezeitzone.
  @async
  List<HealthActivityDayData> readDailyActivity(
    int fromUtcEpochMilliseconds,
    int toUtcEpochMilliseconds,
    String? timeZoneId,
  );

  /// Workouts, die seit [anchor] hinzukamen und ab [sinceUtcEpochMilliseconds]
  /// begannen. Gelöschte Workouts werden ignoriert.
  @async
  HealthActivityWorkoutBatch readWorkouts(
    Uint8List? anchor,
    int sinceUtcEpochMilliseconds,
  );
}
