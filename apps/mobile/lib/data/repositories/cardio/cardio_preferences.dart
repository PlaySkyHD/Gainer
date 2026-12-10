import 'package:flutter/foundation.dart';

import '../../../domain/models/body/user_profile.dart';
import '../../../domain/models/cardio/cardio_session.dart';
import '../../../domain/models/cardio/cardio_template.dart';
import '../../../domain/models/cardio/cardio_zones.dart';
import '../profile/personal_data.dart';
import '../sync/local_sync_store.dart';
import 'cardio_template_repository.dart';

/// Metadaten-Schlüssel der Cardio-Einstellungen; die Übernahme (#424) liest
/// daraus die alten Pulswerte.
const cardioPreferencesKey = 'cardioPreferences';

/// Metadaten-Schlüssel des Schalters „Puls im Krafttraining aufzeichnen“
/// (#804). Eigener Schlüssel neben [cardioPreferencesKey], damit die schon
/// lange Werteklasse nicht weiter wächst; ohne Eintrag gilt „an“.
const strengthHeartRateKey = 'strengthHeartRateRecording';

/// Metadaten-Schlüssel der Einstellungen für draußen (#823): Auto-Pause und
/// der gemerkte Schalter „Strecke aufzeichnen“ je Sportart. Eigener Schlüssel
/// wie [strengthHeartRateKey], damit [CardioPreferenceValues] nicht wächst.
const cardioOutdoorKey = 'cardioOutdoorPreferences';

/// Einstellungen für Einheiten draußen (#823). Gerätezustand des Kontos.
final class CardioOutdoorPreferences {
  const CardioOutdoorPreferences({
    this.autoPauseEnabled = false,
    this.trackRecordingOff = const {},
  });

  factory CardioOutdoorPreferences.fromJson(Object? raw) {
    if (raw is! Map) return const CardioOutdoorPreferences();
    final off = raw['trackRecordingOff'];
    return CardioOutdoorPreferences(
      autoPauseEnabled: raw['autoPauseEnabled'] == true,
      // Unbekannte Sportarten (neuere App) entfallen.
      trackRecordingOff: {
        if (off is List)
          for (final value in off) ?CardioActivityType.tryFromWireName(value),
      },
    );
  }

  /// Auto-Pause bei Einheiten mit Strecke; Standard aus.
  final bool autoPauseEnabled;

  /// Sportarten, bei denen der Nutzer „Strecke aufzeichnen“ ausgeschaltet
  /// hat; alle anderen GPS-fähigen starten mit Strecke.
  final Set<CardioActivityType> trackRecordingOff;

  /// Gemerkter Schalter „Strecke aufzeichnen“ für [type]: an, solange der
  /// Nutzer ihn nicht ausgeschaltet hat; ohne GPS immer aus.
  bool recordsTrack(CardioActivityType type) =>
      type.supportsGps && !trackRecordingOff.contains(type);

  CardioOutdoorPreferences copyWith({bool? autoPauseEnabled}) =>
      CardioOutdoorPreferences(
        autoPauseEnabled: autoPauseEnabled ?? this.autoPauseEnabled,
        trackRecordingOff: trackRecordingOff,
      );

  /// Mit gemerktem Schalter [enabled] für [type].
  CardioOutdoorPreferences withTrackRecording(
    CardioActivityType type,
    bool enabled,
  ) => CardioOutdoorPreferences(
    autoPauseEnabled: autoPauseEnabled,
    trackRecordingOff: enabled
        ? (Set.of(trackRecordingOff)..remove(type))
        : {...trackRecordingOff, type},
  );

  Map<String, Object?> toJson() => {
    'autoPauseEnabled': autoPauseEnabled,
    'trackRecordingOff': [
      for (final type in CardioActivityType.values)
        if (trackRecordingOff.contains(type)) type.wireName,
    ],
  };

  @override
  bool operator ==(Object other) =>
      other is CardioOutdoorPreferences &&
      other.autoPauseEnabled == autoPauseEnabled &&
      setEquals(other.trackRecordingOff, trackRecordingOff);

  @override
  int get hashCode =>
      Object.hash(autoPauseEnabled, Object.hashAllUnordered(trackRecordingOff));
}

/// Angaben über die Person, die seit #424 aus „Persönliche Daten“ kommen. Sie
/// bleiben gespeichert, wie sie waren, damit die Übernahme sie lesen kann,
/// und werden nie mehr geschrieben.
const _personalKeys = ['maxHeartRate', 'age', 'restingHeartRate'];

/// Eigene Vorlagen vor #837. Bis zur Übernahme bleibt der Schlüssel, wie er
/// ist; nur [CardioTemplateRepository] liest und schreibt ihn.
const _templatesKey = 'templates';

/// Einstellungen für Cardio. Gerätezustand des Kontos, keine Sync-Mutation.
final class CardioPreferenceValues {
  const CardioPreferenceValues({
    this.maxHeartRate,
    this.age,
    this.restingHeartRate,
    this.lastZoneLow = 120,
    this.lastZoneHigh = 140,
    this.warmupSeconds = 180,
    this.alertsEnabled = true,
    this.weeklyTargetMinutes = defaultWeeklyTargetMinutes,
    this.hrvMinutes = defaultHrvMinutes,
    this.lastTemplateId,
    this.offerAfterStrength = true,
    this.voiceEnabled = false,
    this.voiceIntervalMinutes = 0,
    this.lastActivityType = CardioActivityType.indoorCycling,
  });

  static const defaultWeeklyTargetMinutes = 150;
  static const minWeeklyTargetMinutes = 30;
  static const maxWeeklyTargetMinutes = 600;
  static const defaultHrvMinutes = 2;
  static const minHrvMinutes = 1;
  static const maxHrvMinutes = 5;

  /// Erlaubte Intervalle der Sprachansage in Minuten; 0 = aus.
  static const voiceIntervalOptions = [0, 1, 2, 5, 10];

  /// Maximalpuls aus „Persönliche Daten“; hat Vorrang vor dem Alter.
  final int? maxHeartRate;

  /// Alter aus dem Geburtsdatum in „Persönliche Daten“.
  final int? age;

  /// Ruhepuls aus „Persönliche Daten“.
  final int? restingHeartRate;

  /// Zuletzt genutzter Zielbereich, Vorbelegung im Start-Sheet.
  final int lastZoneLow;
  final int lastZoneHigh;

  /// Aufwärmzeit ohne Alarm (0–600 s).
  final int warmupSeconds;
  final bool alertsEnabled;

  /// Wochenziel in Minuten im Zielbereich (30–600).
  final int weeklyTargetMinutes;

  /// Messdauer der HRV-Messung in Minuten (1–5).
  final int hrvMinutes;

  /// Zuletzt genutzte Vorlage; null = zuletzt freie Einheit mit Zielbereich.
  /// Die Vorlage selbst liefert [CardioTemplateRepository.templateById].
  final String? lastTemplateId;

  /// Nach dem Krafttraining „Cardio anhängen“ anbieten.
  final bool offerAfterStrength;

  /// Sprachansagen (Standard aus) und Intervall der Zeitansage (0 = aus).
  final bool voiceEnabled;
  final int voiceIntervalMinutes;

  /// Zuletzt genutzte Sportart: Vorbelegung im Start-Sheet, beim Angebot nach
  /// dem Krafttraining und als Filter der Cardio-Statistik.
  final CardioActivityType lastActivityType;

  /// Maximalpuls: angegebener Wert, sonst aus dem Alter, sonst null.
  int? get effectiveMaxHeartRate =>
      maxHeartRate ?? (age == null ? null : CardioZones.maxHeartRateFor(age!));

  /// Zonen 1–5 oder leer ohne Maximalpuls.
  List<CardioZone> get zones {
    final max = effectiveMaxHeartRate;
    return max == null ? const [] : CardioZones.compute(max, restingHeartRate);
  }

  CardioTargetZone get lastZone =>
      CardioTargetZone(lowBpm: lastZoneLow, highBpm: lastZoneHigh);

  /// Nullable Werte werden über Funktionen gesetzt (`age: () => null`).
  CardioPreferenceValues copyWith({
    int? Function()? maxHeartRate,
    int? Function()? age,
    int? Function()? restingHeartRate,
    int? lastZoneLow,
    int? lastZoneHigh,
    int? warmupSeconds,
    bool? alertsEnabled,
    int? weeklyTargetMinutes,
    int? hrvMinutes,
    String? Function()? lastTemplateId,
    bool? offerAfterStrength,
    bool? voiceEnabled,
    int? voiceIntervalMinutes,
    CardioActivityType? lastActivityType,
  }) => CardioPreferenceValues(
    maxHeartRate: maxHeartRate == null ? this.maxHeartRate : maxHeartRate(),
    age: age == null ? this.age : age(),
    restingHeartRate: restingHeartRate == null
        ? this.restingHeartRate
        : restingHeartRate(),
    lastZoneLow: lastZoneLow ?? this.lastZoneLow,
    lastZoneHigh: lastZoneHigh ?? this.lastZoneHigh,
    warmupSeconds: warmupSeconds ?? this.warmupSeconds,
    alertsEnabled: alertsEnabled ?? this.alertsEnabled,
    weeklyTargetMinutes: weeklyTargetMinutes ?? this.weeklyTargetMinutes,
    hrvMinutes: hrvMinutes ?? this.hrvMinutes,
    lastTemplateId: lastTemplateId == null
        ? this.lastTemplateId
        : lastTemplateId(),
    offerAfterStrength: offerAfterStrength ?? this.offerAfterStrength,
    voiceEnabled: voiceEnabled ?? this.voiceEnabled,
    voiceIntervalMinutes: voiceIntervalMinutes ?? this.voiceIntervalMinutes,
    lastActivityType: lastActivityType ?? this.lastActivityType,
  );

  Map<String, Object?> toJson() => {
    'maxHeartRate': maxHeartRate,
    'age': age,
    'restingHeartRate': restingHeartRate,
    'lastZoneLow': lastZoneLow,
    'lastZoneHigh': lastZoneHigh,
    'warmupSeconds': warmupSeconds,
    'alertsEnabled': alertsEnabled,
    'weeklyTargetMinutes': weeklyTargetMinutes,
    'hrvMinutes': hrvMinutes,
    'lastTemplateId': lastTemplateId,
    'offerAfterStrength': offerAfterStrength,
    'voiceEnabled': voiceEnabled,
    'voiceIntervalMinutes': voiceIntervalMinutes,
    'lastActivityType': lastActivityType.wireName,
  };

  @override
  bool operator ==(Object other) =>
      other is CardioPreferenceValues &&
      other.maxHeartRate == maxHeartRate &&
      other.age == age &&
      other.restingHeartRate == restingHeartRate &&
      other.lastZoneLow == lastZoneLow &&
      other.lastZoneHigh == lastZoneHigh &&
      other.warmupSeconds == warmupSeconds &&
      other.alertsEnabled == alertsEnabled &&
      other.weeklyTargetMinutes == weeklyTargetMinutes &&
      other.hrvMinutes == hrvMinutes &&
      other.lastTemplateId == lastTemplateId &&
      other.offerAfterStrength == offerAfterStrength &&
      other.voiceEnabled == voiceEnabled &&
      other.voiceIntervalMinutes == voiceIntervalMinutes &&
      other.lastActivityType == lastActivityType;

  @override
  int get hashCode => Object.hash(
    maxHeartRate,
    age,
    restingHeartRate,
    lastZoneLow,
    lastZoneHigh,
    warmupSeconds,
    alertsEnabled,
    weeklyTargetMinutes,
    hrvMinutes,
    lastTemplateId,
    offerAfterStrength,
    voiceEnabled,
    voiceIntervalMinutes,
    lastActivityType,
  );
}

/// Liest und schreibt die Cardio-Einstellungen über die kontogebundenen
/// Metadaten des lokalen Sync-Speichers (wie `TrainingPreferences`).
///
/// Maximalpuls, Alter und Ruhepuls kommen aus [personalData] (#424); ohne sie
/// gelten die alten, lokal gespeicherten Werte. Geschrieben werden diese drei
/// nie mehr.
class CardioPreferences {
  CardioPreferences({
    required this.store,
    this.personalData,
    String Function()? templateIds,
    DateTime Function()? clock,
  }) {
    personalData?.state.addListener(_onPersonalData);
    templates = CardioTemplateRepository(
      store: store,
      legacy: _LegacyTemplates(this),
      ids: templateIds,
      clock: clock,
    );
  }

  final LocalSyncStore store;

  /// Eigene Intervall-Vorlagen des Kontos (#837). Hängt hier, weil alle
  /// Cardio-Oberflächen die Einstellungen des Kontos schon erhalten.
  late final CardioTemplateRepository templates;

  /// „Persönliche Daten“ des Kontos; ohne Wert (Tests) nur die alten Werte.
  final PersonalData? personalData;

  /// Zuletzt gelesener oder geschriebener Stand; ändert sich bei jedem
  /// [read]/[write] und mit „Persönliche Daten“, damit Oberflächen sofort
  /// folgen.
  final ValueNotifier<CardioPreferenceValues> values = ValueNotifier(
    const CardioPreferenceValues(),
  );

  /// „Puls im Krafttraining aufzeichnen“, Standard an. Folgt [readStrengthHeartRate]
  /// und [writeStrengthHeartRate]; der Recorder eines laufenden Trainings
  /// hört darauf.
  final ValueNotifier<bool> recordsStrengthHeartRate = ValueNotifier(true);

  Future<bool> readStrengthHeartRate() async {
    final raw = await store.readSyncMetadata(strengthHeartRateKey);
    final value = raw is bool ? raw : true;
    recordsStrengthHeartRate.value = value;
    return value;
  }

  Future<void> writeStrengthHeartRate(bool value) async {
    await store.writeSyncMetadata(strengthHeartRateKey, value);
    recordsStrengthHeartRate.value = value;
  }

  /// Auto-Pause und gemerkte Schalter „Strecke aufzeichnen“ (#823). Folgt
  /// [readOutdoor] und [updateOutdoor]; eine laufende Einheit liest die
  /// Auto-Pause hieraus.
  final ValueNotifier<CardioOutdoorPreferences> outdoor = ValueNotifier(
    const CardioOutdoorPreferences(),
  );

  Future<CardioOutdoorPreferences> readOutdoor() async {
    final value = CardioOutdoorPreferences.fromJson(
      await store.readSyncMetadata(cardioOutdoorKey),
    );
    outdoor.value = value;
    return value;
  }

  /// Liest, wendet [change] an und schreibt nur bei Änderung; nacheinander
  /// wie [update].
  Future<CardioOutdoorPreferences> updateOutdoor(
    CardioOutdoorPreferences Function(CardioOutdoorPreferences current) change,
  ) => _serialized(() async {
    final current = await readOutdoor();
    final next = change(current);
    if (next != current) {
      await store.writeSyncMetadata(cardioOutdoorKey, next.toJson());
      outdoor.value = next;
    }
    return next;
  });

  /// Merkt den Schalter „Strecke aufzeichnen“ für [type].
  Future<CardioOutdoorPreferences> writeTrackRecording(
    CardioActivityType type,
    bool enabled,
  ) => updateOutdoor((current) => current.withTrackRecording(type, enabled));

  Future<CardioPreferenceValues> read() async {
    await personalData?.ensureLoaded();
    final decoded = _withPersonalData(
      _decode(await store.readSyncMetadata(cardioPreferencesKey)),
    );
    values.value = decoded;
    return decoded;
  }

  Future<void> write(CardioPreferenceValues next) async {
    final stored = await store.readSyncMetadata(cardioPreferencesKey);
    final json = next.toJson();
    for (final key in [..._personalKeys, _templatesKey]) {
      if (stored is Map && stored[key] != null) {
        json[key] = stored[key];
      } else {
        json.remove(key);
      }
    }
    await store.writeSyncMetadata(cardioPreferencesKey, json);
    values.value = _withPersonalData(next);
  }

  /// Übernimmt einen gemessenen Ruhepuls in „Persönliche Daten“.
  Future<void> saveRestingHeartRate(int bpm) async {
    final personal = personalData;
    if (personal == null) {
      throw StateError('Persönliche Daten sind nicht verfügbar.');
    }
    await personal.save(UserProfile(restingHeartRateBpm: bpm), {
      UserProfileField.restingHeartRateBpm,
    });
  }

  void _onPersonalData() {
    final next = _withPersonalData(values.value);
    if (next != values.value) values.value = next;
  }

  CardioPreferenceValues _withPersonalData(CardioPreferenceValues current) {
    final personal = personalData;
    if (personal == null) return current;
    final state = personal.state.value;
    return current.copyWith(
      maxHeartRate: () => state.maxHeartRate,
      age: () => state.ageOn(personal.clock()),
      restingHeartRate: () => state.restingHeartRate,
    );
  }

  Future<void> _queue = Future.value();

  /// Liest, wendet [change] an und schreibt nur bei Änderung zurück.
  /// Änderungen laufen nacheinander, damit zwei schnelle Eingaben nicht vom
  /// selben alten Stand ausgehen und sich überschreiben.
  Future<CardioPreferenceValues> update(
    CardioPreferenceValues Function(CardioPreferenceValues current) change,
  ) => _serialized(() async {
    final current = await read();
    final next = change(current);
    if (next != current) await write(next);
    return next;
  });

  /// Gemeinsame Warteschlange von [update] und dem alten Vorlagenspeicher.
  Future<T> _serialized<T>(Future<T> Function() action) {
    final result = _queue.then((_) => action());
    _queue = result.then((_) {}, onError: (_) {});
    return result;
  }

  static CardioPreferenceValues _decode(Object? raw) {
    if (raw == null) return const CardioPreferenceValues();
    if (raw is! Map<String, dynamic>) {
      throw const FormatException('Invalid cardio preferences.');
    }
    int? number(String key, int min, int max) {
      final value = raw[key];
      return value is num && value >= min && value <= max
          ? value.toInt()
          : null;
    }

    var low =
        number(
          'lastZoneLow',
          CardioTargetZone.minBpm,
          CardioTargetZone.maxBpm,
        ) ??
        120;
    var high =
        number(
          'lastZoneHigh',
          CardioTargetZone.minBpm,
          CardioTargetZone.maxBpm,
        ) ??
        140;
    if (low >= high) {
      low = 120;
      high = 140;
    }
    return CardioPreferenceValues(
      maxHeartRate: number('maxHeartRate', 100, 250),
      age: number('age', 10, 100),
      restingHeartRate: number('restingHeartRate', 30, 120),
      lastZoneLow: low,
      lastZoneHigh: high,
      warmupSeconds: number('warmupSeconds', 0, 600) ?? 180,
      alertsEnabled: raw['alertsEnabled'] is bool
          ? raw['alertsEnabled'] as bool
          : true,
      weeklyTargetMinutes:
          number(
            'weeklyTargetMinutes',
            CardioPreferenceValues.minWeeklyTargetMinutes,
            CardioPreferenceValues.maxWeeklyTargetMinutes,
          ) ??
          CardioPreferenceValues.defaultWeeklyTargetMinutes,
      hrvMinutes:
          number(
            'hrvMinutes',
            CardioPreferenceValues.minHrvMinutes,
            CardioPreferenceValues.maxHrvMinutes,
          ) ??
          CardioPreferenceValues.defaultHrvMinutes,
      lastTemplateId: raw['lastTemplateId'] is String
          ? raw['lastTemplateId'] as String
          : null,
      offerAfterStrength: raw['offerAfterStrength'] is bool
          ? raw['offerAfterStrength'] as bool
          : true,
      voiceEnabled: raw['voiceEnabled'] is bool
          ? raw['voiceEnabled'] as bool
          : false,
      voiceIntervalMinutes:
          CardioPreferenceValues.voiceIntervalOptions.contains(
            raw['voiceIntervalMinutes'],
          )
          ? (raw['voiceIntervalMinutes'] as num).toInt()
          : 0,
      // Unbekannte Werte (z. B. von einer neueren App) fallen auf das
      // Rad-Ergometer zurück, statt die Einstellungen zu verwerfen.
      lastActivityType:
          CardioActivityType.tryFromWireName(raw['lastActivityType']) ??
          CardioActivityType.indoorCycling,
    );
  }

  /// Ungültige oder doppelte Vorlagen entfallen einzeln, statt alle zu
  /// verwerfen.
  static List<CardioTemplate> _decodeTemplates(Object? raw) {
    if (raw is! List) return const [];
    final result = <CardioTemplate>[];
    final seen = <String>{
      for (final builtIn in CardioTemplate.builtIns) builtIn.id,
    };
    for (final entry in raw) {
      try {
        if (entry is! Map<String, dynamic>) continue;
        final template = CardioTemplate.fromJson(entry);
        if (template.validate() != null || !seen.add(template.id)) continue;
        result.add(template);
      } on Object {
        continue;
      }
    }
    return result.take(CardioTemplateRepository.maxTemplates).toList();
  }
}

/// Der alte Vorlagenspeicher im Schlüssel `templates` der Einstellungen.
final class _LegacyTemplates implements LegacyCardioTemplates {
  _LegacyTemplates(this._preferences);

  final CardioPreferences _preferences;

  LocalSyncStore get _store => _preferences.store;

  @override
  Future<List<CardioTemplate>?> read() async {
    final stored = await _store.readSyncMetadata(cardioPreferencesKey);
    if (stored is! Map || !stored.containsKey(_templatesKey)) return null;
    return CardioPreferences._decodeTemplates(stored[_templatesKey]);
  }

  @override
  Future<void> change(
    List<CardioTemplate> Function(List<CardioTemplate> current) change,
  ) => _preferences._serialized(() async {
    final stored = await _store.readSyncMetadata(cardioPreferencesKey);
    final json = stored is Map
        ? Map<String, Object?>.from(stored)
        : <String, Object?>{};
    final next = change(
      CardioPreferences._decodeTemplates(json[_templatesKey]),
    );
    json[_templatesKey] = [for (final template in next) template.toJson()];
    await _store.writeSyncMetadata(cardioPreferencesKey, json);
  });

  @override
  Future<void> retire({
    required Map<String, String> renamed,
    required String marker,
  }) => _preferences._serialized(() async {
    final stored = await _store.readSyncMetadata(cardioPreferencesKey);
    final writes = <String, Object?>{marker: true};
    if (stored is Map) {
      final json = Map<String, Object?>.from(stored)..remove(_templatesKey);
      final last = json['lastTemplateId'];
      if (last is String && renamed.containsKey(last)) {
        json['lastTemplateId'] = renamed[last];
      }
      writes[cardioPreferencesKey] = json;
    }
    await _store.writeSyncMetadataBatch(writes);
    final current = _preferences.values.value;
    final last = current.lastTemplateId;
    if (last != null && renamed.containsKey(last)) {
      _preferences.values.value = current.copyWith(
        lastTemplateId: () => renamed[last],
      );
    }
  });
}
