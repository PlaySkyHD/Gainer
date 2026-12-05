import 'rest_timer_state.dart';

/// Art einer Pause: nach Aufwärmsätzen oder nach normalen Sätzen. Ein
/// Dropsatz gilt als normal.
enum RestKind { warmup, normal }

/// Standardvorgabe für Aufwärmpausen in Sekunden.
const defaultWarmupRestSeconds = 120;

/// Standardvorgabe für normale Pausen in Sekunden.
const defaultNormalRestSeconds = 180;

/// Felder der synchronisierten Pausenvorgaben (Server: `TrainingRestSettings`).
enum TrainingRestSettingsField { warmupRestSeconds, normalRestSeconds }

/// Zwei globale Pausenvorgaben des Kontos. Sie sind Vorgaben für den Timer,
/// keine Messung absolvierter Pausen. Ohne gespeicherten Stand gelten
/// [TrainingRestSettings.defaults].
class TrainingRestSettings {
  const TrainingRestSettings({
    this.warmupRestSeconds = defaultWarmupRestSeconds,
    this.normalRestSeconds = defaultNormalRestSeconds,
  });

  static const defaults = TrainingRestSettings();

  final int warmupRestSeconds;
  final int normalRestSeconds;

  /// Vorgabe für [kind].
  int secondsFor(RestKind kind) => switch (kind) {
    RestKind.warmup => warmupRestSeconds,
    RestKind.normal => normalRestSeconds,
  };

  int valueOf(TrainingRestSettingsField field) => switch (field) {
    TrainingRestSettingsField.warmupRestSeconds => warmupRestSeconds,
    TrainingRestSettingsField.normalRestSeconds => normalRestSeconds,
  };

  TrainingRestSettings copyWith({
    int? warmupRestSeconds,
    int? normalRestSeconds,
  }) => TrainingRestSettings(
    warmupRestSeconds: warmupRestSeconds ?? this.warmupRestSeconds,
    normalRestSeconds: normalRestSeconds ?? this.normalRestSeconds,
  );

  /// Felder, in denen sich [other] von diesem Stand unterscheidet.
  Set<TrainingRestSettingsField> differingFrom(TrainingRestSettings other) => {
    for (final field in TrainingRestSettingsField.values)
      if (valueOf(field) != other.valueOf(field)) field,
  };

  /// Wirft [ArgumentError], wenn ein Wert außerhalb 5 s bis 30 min liegt.
  void requireValid() {
    for (final field in TrainingRestSettingsField.values) {
      final value = valueOf(field);
      if (!isValidRestSeconds(value)) {
        throw ArgumentError.value(
          value,
          field.name,
          'Expected $restTimerMinSeconds to $restTimerMaxSeconds seconds.',
        );
      }
    }
  }

  static bool isValidRestSeconds(Object? value) =>
      value is int &&
      value >= restTimerMinSeconds &&
      value <= restTimerMaxSeconds;

  Map<String, Object?> toJson() => {
    TrainingRestSettingsField.warmupRestSeconds.name: warmupRestSeconds,
    TrainingRestSettingsField.normalRestSeconds.name: normalRestSeconds,
  };

  /// Liest beide Werte; fehlende Werte erhalten ihren Standard, ungültige
  /// werfen [FormatException].
  factory TrainingRestSettings.fromJson(Map<String, dynamic> json) {
    int read(TrainingRestSettingsField field, int fallback) {
      final value = json[field.name];
      if (value == null) return fallback;
      if (value is num && value == value.toInt()) {
        final seconds = value.toInt();
        if (isValidRestSeconds(seconds)) return seconds;
      }
      throw FormatException('Invalid ${field.name}.', value);
    }

    return TrainingRestSettings(
      warmupRestSeconds: read(
        TrainingRestSettingsField.warmupRestSeconds,
        defaultWarmupRestSeconds,
      ),
      normalRestSeconds: read(
        TrainingRestSettingsField.normalRestSeconds,
        defaultNormalRestSeconds,
      ),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is TrainingRestSettings &&
      other.warmupRestSeconds == warmupRestSeconds &&
      other.normalRestSeconds == normalRestSeconds;

  @override
  int get hashCode => Object.hash(warmupRestSeconds, normalRestSeconds);

  @override
  String toString() =>
      'TrainingRestSettings($warmupRestSeconds, $normalRestSeconds)';
}

/// Gespeicherte Vorgaben samt Sync-Zustand: `pending`, solange eine lokale
/// Änderung auf die Bestätigung des Servers wartet; `saved`, sobald ein Stand
/// lokal oder vom Server existiert.
class StoredTrainingRestSettings {
  const StoredTrainingRestSettings({
    required this.settings,
    required this.pending,
    required this.saved,
  });

  static const unsaved = StoredTrainingRestSettings(
    settings: TrainingRestSettings.defaults,
    pending: false,
    saved: false,
  );

  final TrainingRestSettings settings;
  final bool pending;
  final bool saved;

  @override
  bool operator ==(Object other) =>
      other is StoredTrainingRestSettings &&
      other.settings == settings &&
      other.pending == pending &&
      other.saved == saved;

  @override
  int get hashCode => Object.hash(settings, pending, saved);
}

/// Quelle der Pausenvorgaben für Timer und Editor. Die App nutzt das
/// synchronisierte Repository; Tests einen Ersatz.
abstract interface class TrainingRestSettingsSource {
  /// Aktueller Stand; ohne gespeicherten Stand die Standardwerte.
  Future<StoredTrainingRestSettings> read();

  /// Aktueller Stand und jede spätere Änderung, lokal wie aus dem Sync.
  Stream<StoredTrainingRestSettings> watch();

  /// Speichert nur die angegebenen Werte lokal und merkt sie zum Sync vor.
  /// Ohne Unterschied zum aktuellen Stand entsteht keine Änderung. Wirft
  /// [TrainingRestSettingsSaveException] mit einer Nachricht für den Nutzer.
  Future<StoredTrainingRestSettings> save({
    int? warmupRestSeconds,
    int? normalRestSeconds,
  });
}

/// Speichern der Pausenvorgaben ist gescheitert; [message] ist für den Nutzer.
class TrainingRestSettingsSaveException implements Exception {
  const TrainingRestSettingsSaveException(this.message);

  final String message;

  @override
  String toString() => message;
}
