/// Pulsreihe eines Krafttrainings (#804): ein Wert je
/// [sampleIntervalSeconds] ab dem Trainingsstart, 0 ohne Signal. Grenzen wie
/// bei Cardio und auf dem Server (`WorkoutHeartRateSeries`).
class WorkoutHeartRate {
  WorkoutHeartRate({
    this.sampleIntervalSeconds = defaultSampleIntervalSeconds,
    required List<int> heartRateBpm,
    this.sensorName,
  }) : heartRateBpm = List.unmodifiable(heartRateBpm);

  factory WorkoutHeartRate.fromJson(Map<String, Object?> json) =>
      WorkoutHeartRate(
        sampleIntervalSeconds:
            (json['sampleIntervalSeconds'] as num?)?.toInt() ??
            defaultSampleIntervalSeconds,
        heartRateBpm: [
          for (final value in (json['heartRateBpm'] as List<Object?>? ?? []))
            (value as num?)?.toInt() ?? 0,
        ],
        sensorName: json['sensorName'] as String?,
      );

  static const defaultSampleIntervalSeconds = 5;
  static const minSampleIntervalSeconds = 1;
  static const maxSampleIntervalSeconds = 60;
  static const minBpm = 25;
  static const maxBpm = 250;
  static const maxSensorNameLength = 100;
  static const _maxDurationSeconds = 24 * 60 * 60;

  final int sampleIntervalSeconds;

  /// Ein Wert je Intervall ab Start; 0 heißt kein Signal.
  final List<int> heartRateBpm;

  /// Name des Brustgurts; null bei der Uhr oder ohne Quelle.
  final String? sensorName;

  /// Höchstens 24 h Werte plus das angefangene Intervall. Die Länge hängt
  /// nicht an der Trainingsdauer, weil Start und Ende editierbar bleiben.
  static int maxValues(int sampleIntervalSeconds) =>
      _maxDurationSeconds ~/ sampleIntervalSeconds + 1;

  /// Hat mindestens einen Wert mit Signal.
  bool get hasSignal => heartRateBpm.any((value) => value > 0);

  /// Dieselbe Reihe, wenn der Trainingsstart um [startDelta] wandert: Die
  /// Werte behalten ihre Uhrzeit, gerechnet in ganzen Intervallen. Ein
  /// späterer Start lässt die ersten Werte fallen, ein früherer stellt leere
  /// voran. Geklemmt wie [sanitized]; null, wenn kein Wert mit Signal bleibt.
  WorkoutHeartRate? withStartMovedBy(Duration startDelta) {
    final clean = sanitized();
    final values = clean.heartRateBpm;
    final interval = clean.sampleIntervalSeconds;
    final shift = startDelta.inMilliseconds ~/ (interval * 1000);
    final series = WorkoutHeartRate(
      sampleIntervalSeconds: interval,
      heartRateBpm: switch (shift) {
        0 => values,
        > 0 when shift < values.length => values.sublist(shift),
        > 0 => const [],
        _ => [...List.filled(-shift, 0), ...values],
      },
      sensorName: clean.sensorName,
    ).sanitized();
    return series.hasSignal ? series : null;
  }

  /// Klemmt die Reihe in die Grenzen des Servers: Intervall 1 bis 60 s,
  /// Werte außerhalb 25 bis 250 als 0, höchstens [maxValues] Werte, Gurtname
  /// getrimmt und auf 100 Zeichen gekürzt. So lehnt der Server keinen Stand
  /// ab, den die App gespeichert hat.
  WorkoutHeartRate sanitized() {
    final interval = sampleIntervalSeconds
        .clamp(minSampleIntervalSeconds, maxSampleIntervalSeconds)
        .toInt();
    final name = sensorName?.trim();
    return WorkoutHeartRate(
      sampleIntervalSeconds: interval,
      heartRateBpm: [
        for (final bpm in heartRateBpm.take(maxValues(interval)))
          bpm >= minBpm && bpm <= maxBpm ? bpm : 0,
      ],
      sensorName: name == null || name.isEmpty
          ? null
          : name.substring(0, name.length.clamp(0, maxSensorNameLength)),
    );
  }

  Map<String, Object?> toJson() => {
    'sampleIntervalSeconds': sampleIntervalSeconds,
    'heartRateBpm': heartRateBpm,
    'sensorName': sensorName,
  };

  @override
  bool operator ==(Object other) {
    if (other is! WorkoutHeartRate ||
        other.sampleIntervalSeconds != sampleIntervalSeconds ||
        other.sensorName != sensorName ||
        other.heartRateBpm.length != heartRateBpm.length) {
      return false;
    }
    for (var i = 0; i < heartRateBpm.length; i++) {
      if (other.heartRateBpm[i] != heartRateBpm[i]) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hash(
    sampleIntervalSeconds,
    sensorName,
    Object.hashAll(heartRateBpm),
  );
}
