import 'package:flutter/foundation.dart';

/// Die lokalen Erinnerungen mit Kennung, Ziel und Standard.
enum ReminderKind {
  training(id: 'training', destination: 'training', defaultMinute: 17 * 60),
  checkIn(id: 'check-in', destination: 'checkIn', defaultMinute: 8 * 60),
  weekReview(id: 'week-review', destination: 'overview', defaultMinute: 9 * 60),
  yearReview(
    id: 'year-review',
    destination: 'yearReview',
    defaultMinute: 11 * 60,
    defaultEnabled: true,
  );

  const ReminderKind({
    required this.id,
    required this.destination,
    required this.defaultMinute,
    this.defaultEnabled = false,
  });

  /// Teil der Mitteilungs-Id; bleibt über App-Versionen gleich.
  final String id;

  /// Ziel beim Antippen, wie in `GainerRoute` (Swift).
  final String destination;

  /// Minute des Tages, solange der Nutzer keine Uhrzeit gewählt hat.
  final int defaultMinute;

  /// Ob sie an ist, solange der Nutzer nichts gewählt hat.
  final bool defaultEnabled;
}

/// Eine Erinnerung: an oder aus und Uhrzeit als Minute des Tages (Ortszeit).
@immutable
class ReminderSetting {
  const ReminderSetting({required this.enabled, required this.minuteOfDay})
    : assert(minuteOfDay >= 0 && minuteOfDay < 1440);

  /// Ungültige oder fehlende Werte ergeben je Feld den Standard.
  factory ReminderSetting.fromJson(Object? json, ReminderKind kind) {
    final map = json is Map ? json : const <Object?, Object?>{};
    final enabled = map['enabled'];
    final minute = map['minute'];
    return ReminderSetting(
      enabled: enabled is bool ? enabled : kind.defaultEnabled,
      minuteOfDay: minute is int && minute >= 0 && minute < 1440
          ? minute
          : kind.defaultMinute,
    );
  }

  final bool enabled;
  final int minuteOfDay;

  Map<String, Object?> toJson() => {'enabled': enabled, 'minute': minuteOfDay};

  @override
  bool operator ==(Object other) =>
      other is ReminderSetting &&
      other.enabled == enabled &&
      other.minuteOfDay == minuteOfDay;

  @override
  int get hashCode => Object.hash(enabled, minuteOfDay);
}

/// Einstellungen der Erinnerungen; je Gerät und Konto, nicht synchronisiert.
@immutable
class ReminderPreferences {
  const ReminderPreferences._(this._settings);

  /// Liest den gespeicherten Stand; ohne lesbaren Stand gilt je
  /// Erinnerung der Standard.
  factory ReminderPreferences.fromJson(Object? json) {
    final map = json is Map ? json : const <Object?, Object?>{};
    return ReminderPreferences._({
      for (final kind in ReminderKind.values)
        kind: ReminderSetting.fromJson(map[kind.name], kind),
    });
  }

  static final defaults = ReminderPreferences.fromJson(null);

  final Map<ReminderKind, ReminderSetting> _settings;

  ReminderSetting operator [](ReminderKind kind) => _settings[kind]!;

  bool get anyEnabled => _settings.values.any((setting) => setting.enabled);

  ReminderPreferences change(
    ReminderKind kind, {
    bool? enabled,
    int? minuteOfDay,
  }) => ReminderPreferences._({
    ..._settings,
    kind: ReminderSetting(
      enabled: enabled ?? this[kind].enabled,
      minuteOfDay: minuteOfDay ?? this[kind].minuteOfDay,
    ),
  });

  Map<String, Object?> toJson() => {
    for (final MapEntry(:key, :value) in _settings.entries)
      key.name: value.toJson(),
  };

  @override
  bool operator ==(Object other) =>
      other is ReminderPreferences && mapEquals(other._settings, _settings);

  @override
  int get hashCode =>
      Object.hashAll([for (final kind in ReminderKind.values) this[kind]]);
}
