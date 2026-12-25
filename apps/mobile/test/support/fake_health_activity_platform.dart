import 'dart:async';
import 'dart:typed_data';

import 'package:gainer_mobile/data/repositories/health/health_activity_importer.dart';
import 'package:gainer_mobile/data/services/platform/health_activity_platform.dart';

/// Apple Health für den Import ohne Gerät: feste Tage und Workouts, ein
/// einfacher Anker (Anzahl gelieferter Workouts) und Aufrufprotokoll.
class FakeHealthActivityPlatform implements HealthActivityPlatform {
  Object? dailyError;
  Object? workoutsError;

  /// Tagessummen je lokalem Datum; fehlende Tage liefern null-Werte.
  final Map<String, ({double? steps, double? activeEnergyKcal})> days = {};

  /// Rohe Erholungswerte, unabhängig vom angefragten Zeitraum geliefert.
  HealthRecoveryReading recovery = const HealthRecoveryReading();
  Object? recoveryError;

  /// Alle Workouts in Apple Health in Schreibreihenfolge.
  final List<HealthWorkout> workouts = [];

  final dailyRequests = <({DateTime fromUtc, DateTime toUtc})>[];
  final workoutRequests = <({Uint8List? anchor, DateTime sinceUtc})>[];

  /// Hält `readWorkouts` an, bis der Test sie freigibt.
  Completer<void>? workoutGate;

  @override
  Future<List<HealthActivityDaySample>> readDailyActivity({
    required DateTime fromUtc,
    required DateTime toUtc,
  }) async {
    dailyRequests.add((fromUtc: fromUtc, toUtc: toUtc));
    if (dailyError case final error?) throw error;
    final result = <HealthActivityDaySample>[];
    var day = DateTime(
      fromUtc.toLocal().year,
      fromUtc.toLocal().month,
      fromUtc.toLocal().day,
    );
    final end = toUtc.toLocal();
    while (day.isBefore(end)) {
      final key = _iso(day);
      final values = days[key];
      result.add(
        HealthActivityDaySample(
          localDate: key,
          steps: values?.steps,
          activeEnergyKcal: values?.activeEnergyKcal,
        ),
      );
      day = DateTime(day.year, day.month, day.day + 1);
    }
    return result;
  }

  @override
  Future<HealthRecoveryReading> readRecovery({
    required DateTime fromUtc,
    required DateTime toUtc,
  }) async {
    if (recoveryError case final error?) throw error;
    return recovery;
  }

  @override
  Future<HealthWorkoutBatch> readWorkouts({
    Uint8List? anchor,
    required DateTime sinceUtc,
  }) async {
    workoutRequests.add((anchor: anchor, sinceUtc: sinceUtc));
    await workoutGate?.future;
    if (workoutsError case final error?) throw error;
    final seen = anchor == null || anchor.isEmpty ? 0 : anchor.first;
    final fresh = [
      for (final workout in workouts.skip(seen))
        if (!workout.startUtc.isBefore(sinceUtc)) workout,
    ];
    return HealthWorkoutBatch(
      workouts: fresh,
      anchor: Uint8List.fromList([workouts.length]),
    );
  }

  static String _iso(DateTime day) =>
      '${day.year.toString().padLeft(4, '0')}-'
      '${day.month.toString().padLeft(2, '0')}-'
      '${day.day.toString().padLeft(2, '0')}';
}

/// Merker der Import-Berechtigung im Speicher.
class MemoryHealthImportAuthorizationFlag
    implements HealthImportAuthorizationFlag {
  bool requested = false;

  @override
  Future<bool> wasRequested() async => requested;

  @override
  Future<void> markRequested() async => requested = true;
}
