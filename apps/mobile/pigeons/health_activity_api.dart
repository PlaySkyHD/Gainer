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

/// Eine Nacht: frühester Beginn und spätestes Ende der Schlafphasen zwischen
/// 18:00 des Vortags und 14:00 von [localDate], ausgewertet wie im Check-in.
class HealthActivityNight {
  const HealthActivityNight({
    required this.localDate,
    required this.bedtimeUtcEpochMilliseconds,
    required this.wakeUtcEpochMilliseconds,
    required this.fromGainer,
  });

  final String localDate;
  final int bedtimeUtcEpochMilliseconds;
  final int wakeUtcEpochMilliseconds;

  /// Es liegen nur Schlafproben vor, die diese App geschrieben hat.
  final bool fromGainer;
}

/// Eine Messprobe: Ruhepuls in bpm oder HRV (SDNN) in ms.
class HealthActivityRecoverySample {
  const HealthActivityRecoverySample({
    required this.startUtcEpochMilliseconds,
    required this.endUtcEpochMilliseconds,
    required this.value,
  });

  final int startUtcEpochMilliseconds;
  final int endUtcEpochMilliseconds;
  final double value;
}

/// Rohe Erholungswerte eines Zeitraums; leere Listen heißen „keine Probe“.
class HealthActivityRecoveryData {
  const HealthActivityRecoveryData({
    required this.nights,
    required this.restingHeartRates,
    required this.heartRateVariabilities,
  });

  final List<HealthActivityNight> nights;
  final List<HealthActivityRecoverySample> restingHeartRates;
  final List<HealthActivityRecoverySample> heartRateVariabilities;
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

  /// Fester Name der Sportart aus Swift (`running`, `walking`, `hiking`,
  /// `cycling`, `rowing`, `elliptical`, `stairClimbing`,
  /// `crossCountrySkiing`), sonst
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
  /// Tagessummen (Schritte, aktive Energie) je lokalem Tag von
  /// [fromUtcEpochMilliseconds] bis höchstens jetzt. [timeZoneId] ist eine
  /// IANA-Kennung; null oder unbekannt nutzt die Gerätezeitzone.
  @async
  List<HealthActivityDayData> readDailyActivity(
    int fromUtcEpochMilliseconds,
    int toUtcEpochMilliseconds,
    String? timeZoneId,
  );

  /// Nächte sowie Ruhepuls- und HRV-Proben je lokalem Tag von
  /// [fromUtcEpochMilliseconds] bis höchstens jetzt, in der Gerätezeitzone.
  @async
  HealthActivityRecoveryData readRecovery(
    int fromUtcEpochMilliseconds,
    int toUtcEpochMilliseconds,
  );

  /// Workouts, die seit [anchor] hinzukamen und ab [sinceUtcEpochMilliseconds]
  /// begannen. Gelöschte Workouts werden ignoriert.
  @async
  HealthActivityWorkoutBatch readWorkouts(
    Uint8List? anchor,
    int sinceUtcEpochMilliseconds,
  );
}
