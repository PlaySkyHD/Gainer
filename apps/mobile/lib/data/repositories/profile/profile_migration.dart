import '../../../domain/models/body/user_profile.dart';
import '../../../domain/models/training/workout_input.dart' show WeightUnit;
import '../cardio/cardio_preferences.dart' show cardioPreferencesKey;
import '../sync/local_sync_store.dart';
import '../training/training_preferences.dart' show trainingPreferencesKey;
import 'profile_repository.dart';

/// Auftrag der Übernahme: Status, Konto und ID des Outbox-Eintrags.
const personalDataMigrationKey = 'personal-data-migration';

/// Gesetzt, sobald der Server die Übernahme verarbeitet hat (#424).
const personalDataMigratedKey = 'personal-data-migrated';

/// Persönliche Angaben, die vor #424 nur auf dem Gerät lagen: Puls und Alter
/// aus den Cardio-, die Einheit aus den Trainingseinstellungen. Jedes Konto
/// hat eine eigene Datenbank, die Werte gehören also immer zu diesem Konto.
class LegacyPersonalValues {
  const LegacyPersonalValues({
    this.maxHeartRate,
    this.restingHeartRate,
    this.age,
    this.weightUnit,
  });

  final int? maxHeartRate;
  final int? restingHeartRate;

  /// Nur ein Hinweis auf der Seite, nie ein Geburtsdatum.
  final int? age;

  /// Nur eine gewählte Einheit: lbs. Gespeichertes kg ist vom Standard nicht
  /// zu unterscheiden, den jede Trainingseinstellung mitschreibt.
  final WeightUnit? weightUnit;

  /// Die Werte, die die Übernahme ins Profil schreibt (ohne Alter).
  UserProfile get fillValues => UserProfile(
    maxHeartRateBpm: maxHeartRate,
    restingHeartRateBpm: restingHeartRate,
    weightUnit: weightUnit,
  );

  bool get hasFillValues =>
      maxHeartRate != null || restingHeartRate != null || weightUnit != null;

  @override
  bool operator ==(Object other) =>
      other is LegacyPersonalValues &&
      other.maxHeartRate == maxHeartRate &&
      other.restingHeartRate == restingHeartRate &&
      other.age == age &&
      other.weightUnit == weightUnit;

  @override
  int get hashCode =>
      Object.hash(maxHeartRate, restingHeartRate, age, weightUnit);
}

/// Liest die alten Werte roh, ohne Standardwerte: Was nie gespeichert wurde,
/// bleibt leer.
Future<LegacyPersonalValues> readLegacyPersonalValues(
  LocalSyncStore store,
) async {
  final cardio = await store.readSyncMetadata(cardioPreferencesKey);
  final training = await store.readSyncMetadata(trainingPreferencesKey);
  int? number(String key, int min, int max) {
    final value = cardio is Map ? cardio[key] : null;
    return value is num && value >= min && value <= max ? value.toInt() : null;
  }

  final unit = training is Map ? training['weightUnit'] : null;
  return LegacyPersonalValues(
    maxHeartRate: number(
      'maxHeartRate',
      UserProfileLimits.minMaxHeartRateBpm,
      UserProfileLimits.maxMaxHeartRateBpm,
    ),
    restingHeartRate: number(
      'restingHeartRate',
      UserProfileLimits.minRestingHeartRateBpm,
      UserProfileLimits.maxRestingHeartRateBpm,
    ),
    age: number('age', 10, 100),
    weightUnit: unit == WeightUnit.lbs.name ? WeightUnit.lbs : null,
  );
}

/// Übernimmt die alten Werte einmal je Konto ins Profil.
///
/// Geschrieben wird nur über [ProfileRepository.fillMissing]: Der Server füllt
/// nur leere, nie gesetzte Felder. Abgeschlossen ist die Übernahme erst, wenn
/// keine Profiländerung mehr wartet und der Server den Profilstand bestätigt
/// hat. Bis dahin bleiben die alten Werte Rückfall. Jeder Lauf ist
/// wiederholbar: Nach Abbruch oder Neustart setzt der nächste fort.
class ProfileMigration {
  ProfileMigration({required this.store, required this.profiles});

  final LocalSyncStore store;
  final ProfileRepository profiles;

  Future<bool> isCompleted() async =>
      await store.readSyncMetadata(personalDataMigratedKey) == true;

  /// Ein Schritt der Übernahme; `true`, sobald sie abgeschlossen ist.
  /// [serverChecked]: In dieser Sitzung lief ein vollständiger Pull, ein
  /// fehlendes Profil gibt es also auch auf dem Server nicht.
  Future<bool> run({required bool serverChecked}) async {
    if (await isCompleted()) return true;
    final job = await store.readSyncMetadata(personalDataMigrationKey);
    // Ein Auftrag gehört genau einem Konto; einen fremden nie fortsetzen.
    if (job is Map && job['accountId'] != store.accountId) return false;
    final legacy = await readLegacyPersonalValues(store);
    var mutationId = job is Map ? job['mutationId'] as String? : null;
    if (legacy.hasFillValues) {
      final id = profiles.ids();
      await profiles.fillMissing(legacy.fillValues, mutationId: id);
      if (await _outboxContains(id)) {
        mutationId = id;
        await store.writeSyncMetadata(
          personalDataMigrationKey,
          _job('pending', mutationId),
        );
      }
    }
    if (!await _confirmedByServer(serverChecked)) return false;
    await store.writeSyncMetadataBatch({
      personalDataMigrationKey: _job('completed', mutationId),
      personalDataMigratedKey: true,
    });
    return true;
  }

  Map<String, Object?> _job(String status, String? mutationId) => {
    'status': status,
    'accountId': store.accountId,
    'mutationId': mutationId,
  };

  /// Keine Profiländerung wartet mehr, und der Server kennt den Stand.
  Future<bool> _confirmedByServer(bool serverChecked) async {
    final outbox = await store.readOutbox();
    if (outbox.any((m) => m.aggregateType == userProfileAggregateType)) {
      return false;
    }
    return serverChecked || (await profiles.readStoredProfile()).serverKnown;
  }

  Future<bool> _outboxContains(String mutationId) async =>
      (await store.readOutbox()).any((m) => m.mutationId == mutationId);
}
