import 'dart:async';
import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart';

import '../../../domain/models/body/user_profile.dart';
import '../../models/local/local_aggregate.dart';
import '../../models/local/local_mutation.dart';
import '../sync/local_conflict_recovery.dart' show userProfileAggregateType;
import '../sync/local_sync_store.dart';
import '../sync/user_profile_sync.dart';

export '../sync/local_conflict_recovery.dart' show userProfileAggregateType;

/// Namensraum der Profil-ID (UUID v8, SHA-256); gleich auf dem Server
/// (`UserProfileIdentity`), Fixture `contracts/fixtures/user-profile-id.json`.
const _profileNamespace = 'b3a1d7e4-5c2f-4e8a-9d61-7f0c2e9a4b15';

/// Wie oft eine Änderung neu gelesen und erneut versucht wird, wenn ein Pull
/// oder eine Bestätigung das Profil zwischen Lesen und Schreiben ändert.
const _maxCommitAttempts = 3;

/// Speichern des Profils ist gescheitert; [message] ist für den Nutzer.
class ProfileSaveException implements Exception {
  const ProfileSaveException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Das synchronisierte Nutzerprofil über die kontogebundene Outbox.
///
/// Es gibt genau ein Profil je Konto unter fester ID ([userProfileId]), damit
/// zwei Geräte und der Assistent es nie unter zwei IDs anlegen. Änderungen
/// laufen nacheinander; der Commit prüft, dass der gelesene Stand noch gilt,
/// sonst wird neu gelesen. Profiländerungen werden nicht zusammengefasst: Jede
/// trägt ihre ausdrücklich geänderten Felder bzw. den Übernahmemodus.
class ProfileRepository {
  ProfileRepository({
    required this.store,
    required this.ids,
    required this.clock,
  });

  final LocalSyncStore store;
  final String Function() ids;
  final DateTime Function() clock;

  /// Läuft nach dem Lesen und vor dem Commit; nur für Tests, die ein
  /// Wettrennen mit dem Sync nachstellen.
  @visibleForTesting
  Future<void> Function()? beforeCommitForTesting;

  Future<void> _queue = Future.value();

  /// Feste ID des Profils dieses Kontos.
  String get profileId => userProfileId(store.accountId);

  /// Das Profil mit wartenden Änderungen; `null`, solange nichts gespeichert
  /// oder gezogen wurde.
  Future<UserProfile?> readProfile() async => _profileOf(
    await store.readAggregate(userProfileAggregateType, profileId),
  );

  /// Das Profil und jede spätere Änderung, lokal wie aus dem Sync.
  Stream<UserProfile?> watchProfile() async* {
    await store.ensureAccountBound();
    final database = store.database;
    yield* (database.select(database.localResources)..where(
          (t) =>
              t.aggregateType.equals(userProfileAggregateType) &
              t.aggregateId.equals(profileId),
        ))
        .watchSingleOrNull()
        .map(
          (row) => row == null
              ? null
              : _profileOf(
                  LocalAggregateEnvelope<Object?>.fromJson(
                    jsonDecode(row.envelopeJson) as Map<String, dynamic>,
                  ),
                ),
        )
        .distinct();
  }

  /// Das gespeicherte Profil samt der Angabe, ob der Server einen Stand davon
  /// bestätigt hat (`serverKnown`). Ein nur lokal angelegtes Profil ist noch
  /// kein bestätigter Serverzustand (#424).
  Future<StoredProfile> readStoredProfile() async =>
      _storedOf(await store.readAggregate(userProfileAggregateType, profileId));

  /// Speichert die Felder [fields] aus [profile], auch leere Werte (Leeren);
  /// alle übrigen Felder bleiben, wie sie sind. Die Felder gelten danach als
  /// ausdrücklich gesetzt, eine spätere Übernahme füllt sie nie. Geprüft
  /// werden nur diese Felder: Ein gespeicherter Wert eines anderen Felds (vom
  /// Assistenten oder einem anderen Gerät) blockiert keine Änderung.
  Future<UserProfile> saveProfile(
    UserProfile profile, {
    required Set<UserProfileField> fields,
  }) => _serialized(
    () => _change((current) {
      final next = current.withFieldsFrom(profile, fields).marking(fields);
      if (next == current) return null;
      const UserProfile().withFieldsFrom(next, fields).requireValid(clock());
      return (
        profile: next,
        body: {
          userProfileValuesKey: next.valuesJson(),
          userProfileExplicitFieldsKey: [
            for (final field in UserProfileField.values)
              if (fields.contains(field)) field.name,
          ],
          userProfileFillMissingOnlyKey: false,
        },
      );
    }),
  );

  /// Übernimmt Werte, die bisher nur auf dem Gerät lagen (#424): Der Server
  /// füllt nur Felder, die leer sind und nie ausdrücklich gesetzt oder geleert
  /// wurden, und ersetzt nie einen Wert. Gesendet werden nur die Werte, die
  /// hier noch füllbar sind; ohne solche geschieht nichts. Ein ungültiger
  /// füllbarer Wert wirft [UserProfileValidationException]. [mutationId]
  /// legt die ID des Outbox-Eintrags fest, damit die Übernahme ihn findet.
  Future<UserProfile> fillMissing(UserProfile values, {String? mutationId}) =>
      _serialized(
        () => _change(mutationId: mutationId, (current) {
          final fillable = current.fillableFrom(values);
          if (fillable.isEmpty) return null;
          final filled = const UserProfile().withFieldsFrom(values, fillable);
          filled.requireValid(clock());
          return (
            profile: current.withFieldsFrom(values, fillable).marking(fillable),
            body: {
              userProfileValuesKey: filled.valuesJson(),
              userProfileFillMissingOnlyKey: true,
            },
          );
        }),
      );

  /// [plan] bildet den gelesenen Stand auf den neuen Stand und den Body ab;
  /// `null` heißt: nichts zu speichern.
  Future<UserProfile> _change(
    ({UserProfile profile, Map<String, Object?> body})? Function(
      UserProfile current,
    )
    plan, {
    String? mutationId,
  }) async {
    for (var attempt = 1; ; attempt++) {
      final existing = await store.readAggregate(
        userProfileAggregateType,
        profileId,
      );
      final current = _profileOf(existing) ?? const UserProfile();
      final change = plan(current);
      if (change == null) return current;
      await beforeCommitForTesting?.call();
      try {
        await _commit(
          existing,
          change.profile,
          change.body,
          mutationId ?? ids(),
        );
        return change.profile;
      } on LocalResourceChangedException {
        // Ein Pull oder eine Bestätigung kam dazwischen: neu lesen.
        if (attempt >= _maxCommitAttempts) {
          throw const ProfileSaveException(
            'Die persönlichen Daten haben sich gerade beim Synchronisieren '
            'geändert. Bitte versuche es noch einmal.',
          );
        }
      } on LocalWritesFrozenException {
        throw const ProfileSaveException(
          'Während der Geräteübergabe lässt sich nichts ändern. Schließe sie '
          'zuerst ab oder brich sie ab.',
        );
      }
    }
  }

  Future<void> _commit(
    LocalAggregateEnvelope<Object?>? existing,
    UserProfile profile,
    Map<String, Object?> body,
    String mutationId,
  ) {
    final id = profileId;
    final now = clock().toUtc().toIso8601String();
    final previous = existing?.workingCopy;
    final working = <String, Object?>{
      ...profile.toJson(),
      'createdAtUtc':
          (previous is Map ? previous['createdAtUtc'] : null) ?? now,
      'updatedAtUtc': now,
    };
    return store.commitMutation(
      MutationDraft(
        mutationId: mutationId,
        aggregateType: userProfileAggregateType,
        aggregateId: id,
        operation: existing == null
            ? LocalMutationOperation.create
            : LocalMutationOperation.update,
        baseVersion: existing?.serverVersion,
        body: body,
        envelope: existing == null
            ? localEnvelope(aggregateId: id, workingCopy: working)
            : LocalAggregateEnvelope(
                aggregateId: existing.aggregateId,
                serverSnapshot: existing.serverSnapshot,
                workingCopy: working,
                serverVersion: existing.serverVersion,
                optimisticVersion: existing.optimisticVersion + 1,
                syncState: LocalSyncState.pending,
              ),
        // Gilt der gelesene Stand beim Commit nicht mehr, schlägt er fehl.
        resourceExpectations: [
          LocalResourceExpectation(
            aggregateType: userProfileAggregateType,
            aggregateId: id,
            optimisticVersion: existing?.optimisticVersion,
            serverVersion: existing?.serverVersion,
          ),
        ],
        createdAtUtc: clock().toUtc(),
      ),
    );
  }

  Future<T> _serialized<T>(Future<T> Function() action) {
    final result = _queue.then((_) => action());
    _queue = result.then((_) {}, onError: (_) {});
    return result;
  }

  static UserProfile? _profileOf(LocalAggregateEnvelope<Object?>? envelope) {
    final working = envelope?.workingCopy;
    return working is Map
        ? UserProfile.fromJson(Map<String, dynamic>.from(working))
        : null;
  }

  static StoredProfile _storedOf(LocalAggregateEnvelope<Object?>? envelope) => (
    profile: _profileOf(envelope),
    serverKnown: envelope?.serverVersion != null,
  );
}

/// Das lokal gespeicherte Profil (`null`, solange keins da ist) und ob der
/// Server einen Stand davon bestätigt hat.
typedef StoredProfile = ({UserProfile? profile, bool serverKnown});

/// Namensbasierte UUID v8 (RFC 9562) aus dem Konto: die ersten 16 Byte des
/// SHA-256 über Namensraum und klein geschriebene Konto-ID, mit Version 8 und
/// Variante RFC 4122. Der Server bildet dieselbe ID (`UserProfileIdentity`).
String userProfileId(String accountId) {
  final namespace = _uuidBytes(_profileNamespace);
  final name = utf8.encode(accountId.toLowerCase());
  final hash = sha256.convert([...namespace, ...name]).bytes.sublist(0, 16);
  hash[6] = (hash[6] & 0x0f) | 0x80;
  hash[8] = (hash[8] & 0x3f) | 0x80;
  final hex = hash.map((byte) => byte.toRadixString(16).padLeft(2, '0')).join();
  return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-'
      '${hex.substring(12, 16)}-${hex.substring(16, 20)}-${hex.substring(20)}';
}

List<int> _uuidBytes(String uuid) {
  final hex = uuid.replaceAll('-', '');
  return [
    for (var i = 0; i < hex.length; i += 2)
      int.parse(hex.substring(i, i + 2), radix: 16),
  ];
}
