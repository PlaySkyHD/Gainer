import 'rest_timer_state.dart';

/// Art einer Pause: nach Aufwärmsätzen oder nach normalen Sätzen. Ein
/// Dropsatz gilt als normal.
enum RestKind { warmup, normal }

/// Standardvorgabe für Aufwärmpausen in Sekunden.
const defaultWarmupRestSeconds = 120;

/// Standardvorgabe für normale Pausen in Sekunden.
const defaultNormalRestSeconds = 180;

/// Felder der synchronisierten Pausen- und Trainingsvorgaben (Server:
/// `TrainingRestSettings`). Die Pausen sind Sekunden (`int`), die beiden
/// Trainingsvorgaben Schalter (`bool`).
enum TrainingRestSettingsField {
  warmupRestSeconds,
  normalRestSeconds,
  suggestionsAsPreviousValues,
  showSuggestionHint;

  /// Schalter statt Sekunden.
  bool get isSwitch =>
      this == suggestionsAsPreviousValues || this == showSuggestionHint;
}

/// Zwei globale Pausenvorgaben des Kontos und zwei Trainingsvorgaben für das
/// laufende Training. Die Pausen sind Vorgaben für den Timer, keine Messung
/// absolvierter Pausen. [suggestionsAsPreviousValues] zeigt den Vorschlag der
/// Trainingsanalyse als Platzhalter, [showSuggestionHint] die Hinweiszeile
/// dazu; beide sind App-Einstellungen, keine Trainingsdaten. Ohne
/// gespeicherten Stand gelten [TrainingRestSettings.defaults].
class TrainingRestSettings {
  const TrainingRestSettings({
    this.warmupRestSeconds = defaultWarmupRestSeconds,
    this.normalRestSeconds = defaultNormalRestSeconds,
    this.suggestionsAsPreviousValues = true,
    this.showSuggestionHint = true,
  });

  static const defaults = TrainingRestSettings();

  final int warmupRestSeconds;
  final int normalRestSeconds;
  final bool suggestionsAsPreviousValues;
  final bool showSuggestionHint;

  /// Vorgabe für [kind].
  int secondsFor(RestKind kind) => switch (kind) {
    RestKind.warmup => warmupRestSeconds,
    RestKind.normal => normalRestSeconds,
  };

  /// Wert von [field]: Sekunden als `int`, Schalter als `bool`.
  Object valueOf(TrainingRestSettingsField field) => switch (field) {
    TrainingRestSettingsField.warmupRestSeconds => warmupRestSeconds,
    TrainingRestSettingsField.normalRestSeconds => normalRestSeconds,
    TrainingRestSettingsField.suggestionsAsPreviousValues =>
      suggestionsAsPreviousValues,
    TrainingRestSettingsField.showSuggestionHint => showSuggestionHint,
  };

  TrainingRestSettings copyWith({
    int? warmupRestSeconds,
    int? normalRestSeconds,
    bool? suggestionsAsPreviousValues,
    bool? showSuggestionHint,
  }) => TrainingRestSettings(
    warmupRestSeconds: warmupRestSeconds ?? this.warmupRestSeconds,
    normalRestSeconds: normalRestSeconds ?? this.normalRestSeconds,
    suggestionsAsPreviousValues:
        suggestionsAsPreviousValues ?? this.suggestionsAsPreviousValues,
    showSuggestionHint: showSuggestionHint ?? this.showSuggestionHint,
  );

  /// Felder, in denen sich [other] von diesem Stand unterscheidet.
  Set<TrainingRestSettingsField> differingFrom(TrainingRestSettings other) => {
    for (final field in TrainingRestSettingsField.values)
      if (valueOf(field) != other.valueOf(field)) field,
  };

  /// Wirft [ArgumentError], wenn eine Pause außerhalb 5 s bis 30 min liegt.
  void requireValid() {
    for (final field in TrainingRestSettingsField.values) {
      if (field.isSwitch) continue;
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
    for (final field in TrainingRestSettingsField.values)
      field.name: valueOf(field),
  };

  /// Liest alle Werte; fehlende Werte erhalten ihren Standard (Schalter:
  /// an), ungültige werfen [FormatException].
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

    bool readSwitch(TrainingRestSettingsField field) {
      final value = json[field.name];
      if (value == null) return true;
      if (value is bool) return value;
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
      suggestionsAsPreviousValues: readSwitch(
        TrainingRestSettingsField.suggestionsAsPreviousValues,
      ),
      showSuggestionHint: readSwitch(
        TrainingRestSettingsField.showSuggestionHint,
      ),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is TrainingRestSettings &&
      other.warmupRestSeconds == warmupRestSeconds &&
      other.normalRestSeconds == normalRestSeconds &&
      other.suggestionsAsPreviousValues == suggestionsAsPreviousValues &&
      other.showSuggestionHint == showSuggestionHint;

  @override
  int get hashCode => Object.hash(
    warmupRestSeconds,
    normalRestSeconds,
    suggestionsAsPreviousValues,
    showSuggestionHint,
  );

  @override
  String toString() =>
      'TrainingRestSettings($warmupRestSeconds, $normalRestSeconds, '
      '$suggestionsAsPreviousValues, $showSuggestionHint)';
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
    bool? suggestionsAsPreviousValues,
    bool? showSuggestionHint,
  });
}

/// Speichern der Pausenvorgaben ist gescheitert; [message] ist für den Nutzer.
class TrainingRestSettingsSaveException implements Exception {
  const TrainingRestSettingsSaveException(this.message);

  final String message;

  @override
  String toString() => message;
}
