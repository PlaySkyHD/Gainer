import '../cardio/heart_rate_buckets.dart';
import 'workout_heart_rate.dart';
import 'workout_model.dart';

/// Laufende Pulsaufzeichnung eines Krafttrainings (#804), nur lokal als
/// Sync-Metadatum des Kontos gesichert, nie synchronisiert. Hält die schon
/// verdichteten Intervalle, den Cursor in der nativen Überwachung und den
/// Namen der Quelle.
class WorkoutHeartRateDraft {
  const WorkoutHeartRateDraft({
    required this.workoutId,
    required this.buckets,
    this.monitorSessionId,
    this.sensorName,
  });

  /// Neuer Entwurf ab dem Trainingsstart. Ein fortgesetztes Training setzt
  /// die gespeicherte Reihe fort; Intervalle bis jetzt ohne Wert bleiben 0.
  factory WorkoutHeartRateDraft.start({
    required String workoutId,
    required DateTime startedAtUtc,
    WorkoutHeartRate? stored,
  }) => WorkoutHeartRateDraft(
    workoutId: workoutId,
    buckets: HeartRateBuckets(
      startedAtUtc: startedAtUtc.toUtc(),
      sampleIntervalSeconds:
          stored?.sampleIntervalSeconds ??
          WorkoutHeartRate.defaultSampleIntervalSeconds,
      buckets: stored?.heartRateBpm ?? const [],
    ),
    sensorName: stored?.sensorName,
  );

  factory WorkoutHeartRateDraft.fromJson(Map<String, Object?> json) =>
      WorkoutHeartRateDraft(
        workoutId: json['workoutId']! as String,
        buckets: HeartRateBuckets(
          startedAtUtc: DateTime.parse(json['startedAtUtc']! as String).toUtc(),
          sampleIntervalSeconds: (json['sampleIntervalSeconds']! as num)
              .toInt(),
          buckets: [
            for (final value in json['buckets']! as List<Object?>)
              (value! as num).toInt(),
          ],
          lastSequence: (json['lastSequence']! as num).toInt(),
          openSum: (json['openSum']! as num).toInt(),
          openCount: (json['openCount']! as num).toInt(),
        ),
        monitorSessionId: json['monitorSessionId'] as String?,
        sensorName: json['sensorName'] as String?,
      );

  final String workoutId;
  final HeartRateBuckets buckets;

  /// Native Überwachung, auf die sich der Cursor `buckets.lastSequence`
  /// bezieht; null, solange keine gelesen wurde.
  final String? monitorSessionId;

  /// Name der zuletzt gemeldeten Quelle (Gurt oder Apple Watch).
  final String? sensorName;

  WorkoutHeartRateDraft copyWith({
    HeartRateBuckets? buckets,
    String? Function()? monitorSessionId,
    String? Function()? sensorName,
  }) => WorkoutHeartRateDraft(
    workoutId: workoutId,
    buckets: buckets ?? this.buckets,
    monitorSessionId: monitorSessionId != null
        ? monitorSessionId()
        : this.monitorSessionId,
    sensorName: sensorName != null ? sensorName() : this.sensorName,
  );

  /// Reihe des beendeten Trainings [finished], ab dessen Start bis zu dessen
  /// Ende; null, wenn keine Quelle je einen Wert geliefert hat. Dann behält
  /// das Training eine gespeicherte Reihe. Wurde der Start im laufenden
  /// Training geändert, verschiebt sich die Reihe um ganze Intervalle.
  WorkoutHeartRate? seriesFor(Workout finished) {
    final ended = finished.endedAtUtc;
    if (ended == null) return null;
    final intervalMs = buckets.sampleIntervalSeconds * 1000;
    final shift =
        finished.startedAtUtc.difference(buckets.startedAtUtc).inMilliseconds ~/
        intervalMs;
    final values = buckets.finish(ended.toUtc());
    final series = WorkoutHeartRate(
      sampleIntervalSeconds: buckets.sampleIntervalSeconds,
      heartRateBpm: switch (shift) {
        0 => values,
        > 0 => values.length > shift ? values.sublist(shift) : const [],
        _ => [...List.filled(-shift, 0), ...values],
      },
      sensorName: sensorName,
    ).sanitized();
    return series.hasSignal ? series : null;
  }

  Map<String, Object?> toJson() => {
    'workoutId': workoutId,
    'startedAtUtc': buckets.startedAtUtc.toUtc().toIso8601String(),
    'sampleIntervalSeconds': buckets.sampleIntervalSeconds,
    'buckets': buckets.buckets,
    'lastSequence': buckets.lastSequence,
    'openSum': buckets.openSum,
    'openCount': buckets.openCount,
    'monitorSessionId': monitorSessionId,
    'sensorName': sensorName,
  };
}
