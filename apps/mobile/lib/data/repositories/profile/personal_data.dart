import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../domain/models/body/user_profile.dart';
import '../../../domain/models/cardio/cardio_zones.dart';
import '../../../domain/models/training/workout_input.dart' show WeightUnit;
import '../sync/local_sync_store.dart';
import 'profile_migration.dart';
import 'profile_repository.dart';

/// Gesetzt, sobald „Persönliche Daten“ einmal von selbst sichtbar war (#424).
const personalDataPromptShownKey = 'personal-data-prompt-shown';

/// Stand der persönlichen Daten, wie die App ihn anzeigt und nutzt.
@immutable
class PersonalDataState {
  const PersonalDataState({
    this.loaded = false,
    this.profile,
    this.serverKnown = false,
    this.migrated = false,
    this.legacy = const LegacyPersonalValues(),
    this.promptShown = false,
  });

  /// Profil, Übernahme und Flags sind gelesen.
  final bool loaded;

  /// Lokales Profil samt wartender Änderungen; `null` ohne Profil.
  final UserProfile? profile;

  /// Der Server hat den Profilstand bestätigt oder in dieser Sitzung lief ein
  /// vollständiger Pull. Erst dann gelten Angaben als fehlend.
  final bool serverKnown;

  /// Die Übernahme der alten Werte ist abgeschlossen; danach sind sie kein
  /// Rückfall mehr.
  final bool migrated;
  final LegacyPersonalValues legacy;
  final bool promptShown;

  UserProfile get values => profile ?? const UserProfile();

  /// Fehlende Pflichtangaben; leer, solange der Profilstand unbekannt ist.
  List<UserProfileField> get missingRequired =>
      loaded && serverKnown ? values.missingRequired : const [];

  /// Die Seite öffnet sich einmal von selbst.
  bool get promptDue => missingRequired.isNotEmpty && !promptShown;

  /// Alte Werte gelten nur vor Abschluss der Übernahme und nie für ein Feld,
  /// das im Profil ausdrücklich gesetzt oder geleert wurde.
  bool _fallsBack(UserProfileField field) =>
      !migrated && !values.initializedFields.contains(field);

  int? get maxHeartRate =>
      values.maxHeartRateBpm ??
      (_fallsBack(UserProfileField.maxHeartRateBpm)
          ? legacy.maxHeartRate
          : null);

  int? get restingHeartRate =>
      values.restingHeartRateBpm ??
      (_fallsBack(UserProfileField.restingHeartRateBpm)
          ? legacy.restingHeartRate
          : null);

  /// Alter am Tag [day]: aus dem Geburtsdatum, vor der Übernahme ersatzweise
  /// das alte Alter aus Cardio.
  int? ageOn(DateTime day) =>
      values.ageOn(day) ??
      (_fallsBack(UserProfileField.birthDate) ? legacy.age : null);

  /// Schätzung aus dem Alter mit derselben Formel wie die Cardio-Zonen.
  int? estimatedMaxHeartRateOn(DateTime day) => switch (ageOn(day)) {
    final age? => CardioZones.maxHeartRateFor(age),
    null => null,
  };

  WeightUnit get weightUnit =>
      values.weightUnit ??
      (_fallsBack(UserProfileField.weightUnit) ? legacy.weightUnit : null) ??
      WeightUnit.kg;

  /// Hinweis „In Cardio war Alter 34 hinterlegt“, solange kein Geburtsdatum
  /// eingetragen ist.
  int? get legacyAgeHint => values.birthDate == null ? legacy.age : null;

  PersonalDataState copyWith({
    bool? loaded,
    UserProfile? Function()? profile,
    bool? serverKnown,
    bool? migrated,
    LegacyPersonalValues? legacy,
    bool? promptShown,
  }) => PersonalDataState(
    loaded: loaded ?? this.loaded,
    profile: profile == null ? this.profile : profile(),
    serverKnown: serverKnown ?? this.serverKnown,
    migrated: migrated ?? this.migrated,
    legacy: legacy ?? this.legacy,
    promptShown: promptShown ?? this.promptShown,
  );

  @override
  bool operator ==(Object other) =>
      other is PersonalDataState &&
      other.loaded == loaded &&
      other.profile == profile &&
      other.serverKnown == serverKnown &&
      other.migrated == migrated &&
      other.legacy == legacy &&
      other.promptShown == promptShown;

  @override
  int get hashCode =>
      Object.hash(loaded, profile, serverKnown, migrated, legacy, promptShown);
}

/// Persönliche Daten eines Kontos: das synchronisierte Profil, die Übernahme
/// der alten Gerätewerte und der einmalige Hinweis. Gehört zur Kontositzung
/// und endet mit ihr ([dispose]).
class PersonalData {
  PersonalData({
    required this.store,
    required this.profiles,
    DateTime Function()? clock,
  }) : clock = clock ?? DateTime.now;

  final LocalSyncStore store;
  final ProfileRepository profiles;
  final DateTime Function() clock;

  late final ProfileMigration migration = ProfileMigration(
    store: store,
    profiles: profiles,
  );

  final ValueNotifier<PersonalDataState> _state = ValueNotifier(
    const PersonalDataState(),
  );

  ValueListenable<PersonalDataState> get state => _state;

  StreamSubscription<Object?>? _subscription;
  Future<void>? _loading;
  Future<void>? _migrations;
  bool _migrateAgain = false;
  int _reads = 0;
  int _applied = 0;
  bool _serverChecked = false;
  bool _disposed = false;

  /// Abgeschlossen, sobald der Stand gelesen ist; startet das Beobachten
  /// beim ersten Zugriff.
  Future<void> get ready => _loading ??= _load();

  /// Wartet nur, solange der Stand noch nicht gelesen ist. Ein schon
  /// abgeschlossenes [ready] erneut abzuwarten kostete einen Umweg über die
  /// Zone, in der es entstand (in Widget-Tests eine andere).
  Future<void> ensureLoaded() async {
    if (!_state.value.loaded) await ready;
  }

  /// Liest den Stand und folgt danach jeder lokalen Profiländerung. Gezogene
  /// Änderungen anderer Geräte liest [onSyncFinished] nach. Ein Beobachten
  /// der Tabelle fragte bei jedem Schreiben irgendeiner Ressource neu ab.
  Future<void> _load() async {
    _subscription = store.committedMutations
        .where((mutation) => mutation.aggregateType == userProfileAggregateType)
        .listen((_) => unawaited(_refresh()));
    try {
      final legacy = await readLegacyPersonalValues(store);
      final migrated = await migration.isCompleted();
      final promptShown =
          await store.readSyncMetadata(personalDataPromptShownKey) == true;
      if (_disposed) return;
      _state.value = _state.value.copyWith(
        legacy: legacy,
        migrated: migrated,
        promptShown: promptShown,
      );
      await _refresh();
      if (!_disposed) _state.value = _state.value.copyWith(loaded: true);
    } on Object catch (error) {
      // Endet die Sitzung während des Ladens, ist die Datenbank schon zu.
      // Sonst bleibt der Stand ungeladen: Es gelten keine fehlenden Angaben.
      if (!_disposed && kDebugMode) {
        debugPrint('Persönliche Daten: ${error.runtimeType}');
      }
    }
  }

  /// Liest das gespeicherte Profil neu. Ein älteres Lesen, das nach einem
  /// neueren fertig wird, überschreibt dessen Stand nicht.
  Future<void> _refresh() async {
    final read = ++_reads;
    final StoredProfile stored;
    try {
      stored = await profiles.readStoredProfile();
    } on Object catch (error) {
      if (kDebugMode) debugPrint('Profil: ${error.runtimeType}');
      return;
    }
    if (_disposed || read < _applied) return;
    _applied = read;
    _state.value = _state.value.copyWith(
      profile: () => stored.profile,
      serverKnown: stored.serverKnown || _serverChecked,
    );
    _scheduleMigration();
  }

  /// Nach einem Sync-Lauf: Ein vollständiger Pull bestätigt den Profilstand,
  /// auch wenn der Server noch kein Profil hat. Gezogene Werte werden gelesen,
  /// danach geht die Übernahme weiter.
  Future<void> onSyncFinished({required bool pulled}) async {
    if (_disposed) return;
    if (pulled) _serverChecked = true;
    await refresh();
    await _migrations;
  }

  /// Liest das Profil neu, etwa nachdem „Sync & Gerät“ selbst gezogen oder
  /// Konflikte aufgelöst hat; die Übernahme läuft danach im Hintergrund
  /// weiter.
  Future<void> refresh() async {
    if (_disposed) return;
    await ensureLoaded();
    await _refresh();
  }

  /// Wartet, bis keine Übernahme mehr läuft oder ansteht; nur für Tests.
  @visibleForTesting
  Future<void> settle() async {
    for (var idle = 0; idle < 3;) {
      final running = _migrations;
      if (running != null) await running;
      await Future<void>.delayed(Duration.zero);
      idle = _migrations == null ? idle + 1 : 0;
    }
  }

  /// Übernahmen laufen nacheinander. Kommt währenddessen ein Anlass dazu,
  /// folgt genau ein weiterer Lauf. Ein neuer Lauf beginnt in der Zone seines
  /// Anlasses, statt an eine ältere Future-Kette anzuhängen.
  void _scheduleMigration() {
    if (_disposed || _state.value.migrated) return;
    if (_migrations != null) {
      _migrateAgain = true;
      return;
    }
    _migrations = _runMigrations();
  }

  Future<void> _runMigrations() async {
    try {
      do {
        _migrateAgain = false;
        await _migrate();
      } while (_migrateAgain && !_disposed && !_state.value.migrated);
    } finally {
      _migrations = null;
    }
  }

  Future<void> _migrate() async {
    if (_disposed || _state.value.migrated) return;
    try {
      final done = await migration.run(serverChecked: _serverChecked);
      if (done && !_disposed) {
        _state.value = _state.value.copyWith(migrated: true);
      }
    } on Object catch (error) {
      // Bleibt wartend; der nächste Lauf (Sync, Profiländerung, Neustart)
      // setzt fort. Geloggt wird nur die Art des Fehlers.
      if (kDebugMode) debugPrint('Übernahme: ${error.runtimeType}');
    }
  }

  /// Speichert die Felder [fields] aus [values], leere Werte leeren das Feld.
  Future<void> save(UserProfile values, Set<UserProfileField> fields) async {
    if (_disposed) throw StateError('Die Kontositzung ist beendet.');
    await profiles.saveProfile(values, fields: fields);
  }

  /// Hält fest, dass die Seite einmal von selbst sichtbar war.
  Future<void> markPromptShown() async {
    if (_disposed || _state.value.promptShown) return;
    _state.value = _state.value.copyWith(promptShown: true);
    try {
      await store.writeSyncMetadata(personalDataPromptShownKey, true);
    } on Object catch (error) {
      // Ohne gespeichertes Flag erscheint die Seite beim nächsten Start
      // noch einmal; mehr passiert nicht.
      if (kDebugMode) debugPrint('Hinweis-Flag: ${error.runtimeType}');
    }
  }

  /// Beendet das Beobachten; danach ändert sich der Stand nicht mehr. Auf das
  /// Abmelden wird nicht gewartet: Nach [_disposed] wirkt kein Rückruf mehr.
  Future<void> dispose() async {
    _disposed = true;
    unawaited(_subscription?.cancel());
  }
}
