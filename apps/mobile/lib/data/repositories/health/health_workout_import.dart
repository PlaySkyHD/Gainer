import 'dart:math' as math;

import '../../../domain/models/cardio/cardio_session.dart';
import '../../services/platform/health_activity_platform.dart';

/// Reine Regeln des Workout-Imports aus Apple Health: Zuordnung der Sportart,
/// eigene Workouts erkennen, Überlappung und Pulsreihe.
abstract final class HealthWorkoutImport {
  /// Abstand der Pulswerte einer importierten Einheit, wie bei einer in Gainer
  /// aufgezeichneten Einheit. Server und App erlauben 1–60 s.
  static const sampleIntervalSeconds =
      CardioSession.defaultSampleIntervalSeconds;

  /// Lücken von höchstens zwei Intervallen füllt der vorige Wert; längere
  /// bleiben 0 („kein Signal“), damit keine Werte erfunden werden.
  static const maxCarriedGap = Duration(seconds: 10);

  /// Längste Einheit, die Server und App annehmen.
  static const maxDuration = Duration(hours: 24);

  /// Präfixe der Sync-Kennungen, die Gainer beim Export nach Apple Health
  /// setzt (`NativeHealthKit.stableCardioSyncIdentifier` und
  /// `stableWorkoutSyncIdentifier`).
  static const gainerSyncIdentifierPrefixes = [
    'gainer.cardio.',
    'gainer.health.workout.',
  ];

  /// Bundle-ID-Präfix der Strava-App; ihre Kopien sind zweite Wahl.
  static const stravaBundlePrefix = 'com.strava';

  /// Gainer-Sportart des Workouts; null, wenn Gainer die Art nicht importiert
  /// (Kraft, Schwimmen, Skilanglauf draußen …). Rad ohne Indoor-Kennzeichen
  /// ist Rad draußen (#823). Laufen und Gehen mit Indoor-Kennzeichen sind
  /// Laufband (#937); Wandern bleibt Wandern.
  static CardioActivityType? activityTypeOf(HealthWorkout workout) =>
      switch (workout.kind) {
        HealthWorkoutKind.running || HealthWorkoutKind.walking
            when workout.isIndoor =>
          CardioActivityType.treadmill,
        HealthWorkoutKind.running => CardioActivityType.running,
        HealthWorkoutKind.walking => CardioActivityType.walking,
        HealthWorkoutKind.hiking => CardioActivityType.hiking,
        HealthWorkoutKind.cycling =>
          workout.isIndoor
              ? CardioActivityType.indoorCycling
              : CardioActivityType.outdoorCycling,
        HealthWorkoutKind.rowing => CardioActivityType.rowing,
        HealthWorkoutKind.elliptical => CardioActivityType.elliptical,
        HealthWorkoutKind.stairClimbing => CardioActivityType.stairStepper,
        HealthWorkoutKind.crossCountrySkiing =>
          workout.isIndoor ? CardioActivityType.skiErgometer : null,
        HealthWorkoutKind.other => null,
      };

  /// Das Workout hat Gainer selbst geschrieben (gleiche App oder eine
  /// Gainer-Sync-Kennung, z. B. nach einer Neuinstallation).
  static bool isFromGainer(HealthWorkout workout) {
    if (workout.fromThisApp) return true;
    final identifier = workout.syncIdentifier;
    return identifier != null &&
        gainerSyncIdentifierPrefixes.any(identifier.startsWith);
  }

  static bool isFromStrava(HealthWorkout workout) => workout
      .sourceBundleIdentifier
      .toLowerCase()
      .startsWith(stravaBundlePrefix);

  /// Gemeinsame Zeit zweier Zeiträume; nie negativ.
  static Duration overlap(
    DateTime aStart,
    DateTime aEnd,
    DateTime bStart,
    DateTime bEnd,
  ) {
    final start = aStart.isAfter(bStart) ? aStart : bStart;
    final end = aEnd.isBefore(bEnd) ? aEnd : bEnd;
    return end.isAfter(start) ? end.difference(start) : Duration.zero;
  }

  /// Dieselbe Einheit, wenn sich beide Zeiträume um mindestens die Hälfte des
  /// kürzeren überlappen.
  static bool isSameActivity(
    DateTime aStart,
    DateTime aEnd,
    DateTime bStart,
    DateTime bEnd,
  ) {
    final shared = overlap(aStart, aEnd, bStart, bEnd);
    if (shared <= Duration.zero) return false;
    final aDuration = aEnd.difference(aStart);
    final bDuration = bEnd.difference(bStart);
    final shorter = aDuration < bDuration ? aDuration : bDuration;
    return shared.inMicroseconds * 2 >= shorter.inMicroseconds;
  }

  /// Ordnet Workouts derselben Einheit: zuerst Quellen außer Strava, dann mehr
  /// Pulswerte, dann längere Dauer, zuletzt die UUID (stabil).
  static int preferenceOrder(HealthWorkout a, HealthWorkout b) {
    final strava = (isFromStrava(a) ? 1 : 0) - (isFromStrava(b) ? 1 : 0);
    if (strava != 0) return strava;
    final heartRate = b.heartRate.length - a.heartRate.length;
    if (heartRate != 0) return heartRate;
    final duration = b.duration.compareTo(a.duration);
    if (duration != 0) return duration;
    return a.uuid.compareTo(b.uuid);
  }

  /// Pulsreihe im festen Abstand [sampleIntervalSeconds] ab Beginn: Mittelwert
  /// je Intervall (gerundet), leere Intervalle übernehmen den vorigen Wert,
  /// solange die Lücke höchstens [maxCarriedGap] lang ist, sonst 0. Werte
  /// außerhalb 25–250 bpm werden 0. Höchstens `floor(Dauer / Intervall) + 1`
  /// Werte; das liegt unter der Grenze von App und Server
  /// (`ceil(Dauer / Intervall) + 1`). Ohne Pulswerte eine leere Reihe.
  static List<int> resampleHeartRate(
    List<HealthHeartRatePoint> points,
    Duration duration, {
    int intervalSeconds = sampleIntervalSeconds,
  }) {
    if (points.isEmpty || duration <= Duration.zero) return const [];
    final means = _bucketMeans(points, duration, intervalSeconds);
    final maxCarriedBuckets = maxCarriedGap.inSeconds ~/ intervalSeconds;
    final result = List<int>.filled(means.length, 0);
    int? lastValue;
    var lastIndex = -1;
    for (var index = 0; index < means.length; index++) {
      final mean = means[index];
      if (mean != null) {
        final value = mean >= 25 && mean <= 250 ? mean : 0;
        result[index] = value;
        lastValue = value == 0 ? null : value;
        lastIndex = index;
      } else if (lastValue != null && index - lastIndex <= maxCarriedBuckets) {
        result[index] = lastValue;
      }
    }
    return result.any((bpm) => bpm > 0) ? result : const [];
  }

  /// Gerundeter Mittelwert je Intervall ab Beginn; null ohne Probe.
  static List<int?> _bucketMeans(
    List<HealthHeartRatePoint> points,
    Duration duration,
    int intervalSeconds,
  ) {
    final intervalMicros = intervalSeconds * Duration.microsecondsPerSecond;
    final count = duration.inMicroseconds ~/ intervalMicros + 1;
    final sums = List<double>.filled(count, 0);
    final counts = List<int>.filled(count, 0);
    for (final point in points) {
      final micros = point.offset.inMicroseconds;
      if (micros < 0 || micros > duration.inMicroseconds) continue;
      if (!point.bpm.isFinite || point.bpm <= 0) continue;
      final index = math.min(micros ~/ intervalMicros, count - 1);
      sums[index] += point.bpm;
      counts[index]++;
    }
    return [
      for (var index = 0; index < count; index++)
        counts[index] == 0 ? null : (sums[index] / counts[index]).round(),
    ];
  }

  /// Cardio-Einheit aus dem Workout; null, wenn App oder Server sie ablehnen
  /// würden (Ende nicht nach Beginn, länger als 24 h). Distanz und Energie
  /// außerhalb der Grenzen entfallen später in `CardioRepository.sanitize`.
  static CardioSession? sessionFrom(
    HealthWorkout workout,
    CardioActivityType activityType, {
    required DateTime now,
  }) {
    final start = workout.startUtc.toUtc();
    final end = workout.endUtc.toUtc();
    final duration = end.difference(start);
    if (duration <= Duration.zero || duration > maxDuration) return null;
    final distance = workout.distanceKm;
    final energy = workout.activeEnergyKcal;
    return CardioSession(
      sessionId: workout.uuid.toLowerCase(),
      activityType: activityType,
      startedAtUtc: start,
      endedAtUtc: end,
      sampleIntervalSeconds: sampleIntervalSeconds,
      heartRateBpm: resampleHeartRate(workout.heartRate, duration),
      rrIntervalsMs: const [],
      distanceKm: distance == null || !distance.isFinite || distance <= 0
          ? null
          : (distance * 100).round() / 100,
      energyKcal: _validEnergy(energy),
      // Energie aus Apple Health bleibt, wie sie kam (#820).
      energyMethod: _validEnergy(energy) == null
          ? null
          : UnitEnergyMethod.imported,
      origin: CardioSessionOrigin(
        source: CardioSessionSource.healthKit,
        sourceName: _sourceName(workout.sourceName),
      ),
      createdAtUtc: now.toUtc(),
      updatedAtUtc: now.toUtc(),
    );
  }

  static double? _validEnergy(double? energy) =>
      energy == null || !energy.isFinite || energy <= 0
      ? null
      : energy.roundToDouble();

  static String? _sourceName(String raw) {
    final value = raw.trim();
    if (value.isEmpty) return null;
    return value.length > CardioSessionSource.maxNameLength
        ? value.substring(0, CardioSessionSource.maxNameLength)
        : value;
  }
}
