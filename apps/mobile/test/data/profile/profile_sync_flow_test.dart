import 'dart:convert';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/repositories/profile/profile_repository.dart';
import 'package:gainer_mobile/data/repositories/sync/local_conflict_recovery.dart';
import 'package:gainer_mobile/data/repositories/sync/local_sync_store.dart';
import 'package:gainer_mobile/data/repositories/sync/sync_repository.dart';
import 'package:gainer_mobile/data/services/api/api_client.dart';
import 'package:gainer_mobile/data/services/local/local_database.dart';
import 'package:gainer_mobile/domain/models/body/user_profile.dart';
import 'package:gainer_mobile/domain/models/training/workout_input.dart'
    show WeightUnit;

const _accountId = 'b1234567-1234-4234-8234-123456789abc';
const _clientId = 'e1234567-1234-4234-8234-123456789abc';

String _id(int value) =>
    '00000000-0000-4000-8000-${value.toString().padLeft(12, '0')}';

/// Push und Pull des Profils gegen einen Fake-Server. Ein Gerät, das nicht
/// schreibt, zieht nur: So lassen sich wartende Einträge und fremde
/// Änderungen nebeneinander prüfen.
void main() {
  late HttpServer server;
  late LocalDatabase database;
  late LocalSyncStore store;
  late ApiClient api;
  late SyncRepository sync;
  late ProfileRepository profiles;
  late List<Map<String, dynamic>> mutations;
  late List<Map<String, dynamic>> pullBatches;
  late bool activeWriter;
  var staleRejections = 0;
  var counter = 0x400;
  final profileId = userProfileId(_accountId);
  final now = DateTime.utc(2026, 11, 30, 9);
  // Server-Stand für Tests mit [onServer]: Werte, Marker und Version wie im
  // Handler. Ohne ihn nimmt der Fake jede Mutation an.
  var statefulServer = false;
  late Map<String, Object?> serverValues;
  late Set<String> serverMarked;
  late int serverVersion;

  Map<String, dynamic> batch(
    int revision,
    int version,
    Map<String, Object?> values,
    List<String> initialized, {
    String? origin,
  }) => {
    'batchId': _id(0x900 + revision),
    'revision': revision,
    'originMutationId': origin,
    'changes': [
      {
        'resourceType': 'UserProfile',
        'resourceId': profileId,
        'version': version,
        'isTombstone': false,
        'snapshot': {
          'userProfileId': profileId,
          'values': {
            'birthDate': null,
            'heightCm': null,
            'sex': null,
            'maxHeartRateBpm': null,
            'restingHeartRateBpm': null,
            'weightUnit': null,
            ...values,
          },
          'initializedFields': initialized,
          'createdAtUtc': '2026-11-30T09:00:00Z',
          'updatedAtUtc': '2026-11-30T09:00:00Z',
          'version': version,
        },
      },
    ],
  };

  /// Wendet eine Profiländerung wie `UserProfileMutationHandler` an: Eine
  /// normale Änderung braucht die aktuelle Basis und setzt genau ihre Felder,
  /// eine Übernahme füllt unabhängig von der Basis nur leere, nie gesetzte
  /// Felder. Gibt den Ablehnungscode zurück oder `null`; jede angenommene
  /// Änderung erhöht die Version und legt einen Batch ab.
  String? onServer(Map<String, dynamic> payload, {String? origin}) {
    final values = Map<String, Object?>.from(payload['values'] as Map);
    final fill = payload['fillMissingOnly'] == true;
    if (!fill && payload['baseVersion'] != serverVersion) {
      return serverVersion == 0 ? 'resource_not_found' : 'stale_base_version';
    }
    final fields = fill
        ? [
            for (final MapEntry(:key, :value) in values.entries)
              if (value != null &&
                  serverValues[key] == null &&
                  !serverMarked.contains(key))
                key,
          ]
        : [for (final name in payload['explicitFields'] as List) '$name'];
    for (final name in fields) {
      serverValues[name] = values[name];
      serverMarked.add(name);
    }
    serverVersion++;
    final revision = pullBatches.isEmpty
        ? 1
        : (pullBatches.last['revision'] as int) + 1;
    pullBatches.add(
      batch(
        revision,
        serverVersion,
        Map.of(serverValues),
        serverMarked.toList(),
        origin: origin,
      ),
    );
    return null;
  }

  setUp(() async {
    counter = 0x400;
    mutations = [];
    pullBatches = [];
    activeWriter = true;
    staleRejections = 0;
    statefulServer = false;
    serverValues = {
      for (final field in UserProfileField.values) field.name: null,
    };
    serverMarked = {};
    serverVersion = 0;
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((request) async {
      final path = request.uri.path;
      request.response.headers.contentType = ContentType.json;
      if (path == '/api/v1/auth/session') {
        request.response.write(
          jsonEncode({
            'userId': _accountId,
            'email': 'fixture@example.test',
            'isAccountOperator': false,
          }),
        );
      } else if (path.startsWith('/api/v1/sync/clients/')) {
        await utf8.decoder.bind(request).join();
        request.response.write(
          jsonEncode({
            'clientId': _clientId,
            'displayName': 'Gainer iPhone',
            'protocolVersion': nativeSyncProtocolVersion,
            'isActiveWriter': activeWriter,
            'registeredAtUtc': '2026-11-30T08:00:00Z',
            'lastSeenAtUtc': '2026-11-30T08:00:00Z',
          }),
        );
      } else if (path.startsWith('/api/v1/sync/mutations/')) {
        final sent = jsonDecode(
          await utf8.decoder.bind(request).join(),
        ) as Map<String, dynamic>;
        mutations.add(sent);
        final rejection = statefulServer
            ? onServer(
                sent['payload'] as Map<String, dynamic>,
                origin: path.split('/').last,
              )
            : staleRejections-- > 0
            ? 'stale_base_version'
            : null;
        if (rejection != null) {
          request.response.statusCode = 409;
          request.response.write(
            jsonEncode({'code': rejection, 'message': 'Rejected.'}),
          );
          await request.response.close();
          return;
        }
        request.response.write(
          jsonEncode({
            'mutationId': path.split('/').last,
            'replayed': false,
            'revision': mutations.length,
            'resources': [],
          }),
        );
      } else if (path == '/api/v1/sync/changes') {
        final after = int.parse(request.uri.queryParameters['after']!);
        final batches = [
          for (final batch in pullBatches)
            if ((batch['revision'] as int) > after) batch,
        ];
        request.response.write(
          jsonEncode({
            'protocolVersion': nativeSyncProtocolVersion,
            'nextCursor': batches.isEmpty
                ? after
                : batches.last['revision'] as int,
            'hasMore': false,
            'batches': batches,
          }),
        );
      } else {
        request.response.statusCode = 404;
      }
      await request.response.close();
    });
    database = LocalDatabase(NativeDatabase.memory());
    store = LocalSyncStore(database: database, accountId: _accountId);
    await database
        .into(database.installationMetadata)
        .insertOnConflictUpdate(
          InstallationMetadataCompanion.insert(
            key: 'installation-id',
            value: _clientId,
          ),
        );
    api = ApiClient(
      configuration: ApiConfiguration(
        apiOrigin: Uri.parse('http://127.0.0.1:${server.port}'),
        allowInsecureLoopbackForDevelopment: true,
      ),
    );
    sync = SyncRepository(
      store: store,
      api: api,
      installationIdentity: InstallationIdentityStore(database),
      displayName: 'Gainer iPhone',
    );
    profiles = ProfileRepository(
      store: store,
      ids: () => _id(counter++),
      clock: () => now,
    );
  });

  tearDown(() async {
    api.close();
    await server.close(force: true);
    await database.close();
  });

  /// Ändert das Profil wie ein anderes Gerät oder der Assistent: setzt genau
  /// die Felder aus [values] auf dem aktuellen Serverstand.
  void foreignChange(Map<String, Object?> values) => onServer({
    'baseVersion': serverVersion,
    'values': values,
    'explicitFields': values.keys.toList(),
    'fillMissingOnly': false,
  });

  /// Eine Übernahme eines anderen Geräts (`fillMissingOnly`).
  void foreignFill(Map<String, Object?> values) =>
      onServer({'baseVersion': 0, 'values': values, 'fillMissingOnly': true});

  Future<List<LocalConflict>> conflicts() =>
      database.select(database.localConflicts).get();

  test(
    'eine Änderung geht mit ihren Feldern hinaus und wird bestätigt',
    () async {
      await profiles.saveProfile(
        const UserProfile(heightCm: 182.5, sex: ProfileSex.female),
        fields: {UserProfileField.heightCm, UserProfileField.sex},
      );
      final waiting = (await store.readOutbox()).single;
      pullBatches = [
        batch(
          1,
          1,
          {'heightCm': 182.5, 'sex': 'Female'},
          ['heightCm', 'sex'],
          origin: waiting.mutationId,
        ),
      ];

      final report = await sync.synchronize(now: now);

      expect(report.pushed, 1);
      final sent = mutations.single;
      expect(sent['protocolVersion'], greaterThanOrEqualTo(8));
      expect(sent['operation'], 'saveUserProfile');
      expect(sent['resources'], [
        {
          'resourceType': 'UserProfile',
          'resourceId': profileId,
          'baseVersion': 0,
        },
      ]);
      expect(sent['payload'], {
        'userProfileId': profileId,
        'baseVersion': 0,
        'values': {
          'birthDate': null,
          'heightCm': 182.5,
          'sex': 'Female',
          'maxHeartRateBpm': null,
          'restingHeartRateBpm': null,
          'weightUnit': null,
          'caffeineHalfLifeHours': null,
          'caffeineBedtime': null,
          'caffeineToleranceMilligrams': null,
        },
        'explicitFields': ['heightCm', 'sex'],
        'fillMissingOnly': false,
      });
      final confirmed = await store.readAggregate(
        userProfileAggregateType,
        profileId,
      );
      expect(confirmed!.serverVersion, 1);
      expect(await store.readOutbox(), isEmpty);
      expect((await profiles.readProfile())!.sex, ProfileSex.female);
    },
  );

  test('eine fremde Änderung macht wartende Übernahmen nicht zum Konflikt '
      'und verwandelt sie nicht in eine Speicherung', () async {
    activeWriter = false;
    await profiles.fillMissing(
      const UserProfile(heightCm: 175, maxHeartRateBpm: 190),
    );
    // Ein anderes Gerät hat die Größe schon gesetzt, der Ruhepuls ist bewusst
    // geleert.
    pullBatches = [
      batch(1, 1, {'heightCm': 180}, ['heightCm', 'restingHeartRateBpm']),
    ];

    await sync.synchronize(now: now);

    expect(mutations, isEmpty);
    final envelope = await store.readAggregate(
      userProfileAggregateType,
      profileId,
    );
    expect(envelope!.serverVersion, 1);
    final profile = (await profiles.readProfile())!;
    expect(profile.heightCm, 180);
    expect(profile.maxHeartRateBpm, 190);
    expect(await database.select(database.localConflicts).get(), isEmpty);
    final row = (await store.readOutbox()).single;
    expect(row.status.name, 'pending');
    expect(row.body, containsPair('fillMissingOnly', true));
    expect((row.body! as Map).containsKey('explicitFields'), isFalse);

    // Als Schreibgerät geht die Übernahme unverändert hinaus.
    activeWriter = true;
    await sync.synchronize(now: now);
    final payload = mutations.single['payload'] as Map<String, dynamic>;
    expect(payload['fillMissingOnly'], isTrue);
    expect(payload.containsKey('explicitFields'), isFalse);
    expect(payload['values'], containsPair('maxHeartRateBpm', 190));
  });

  test(
    'der Merge mit einer fremden Änderung behält die eigenen Felder',
    () async {
      activeWriter = false;
      pullBatches = [
        batch(1, 1, {'heightCm': 170, 'sex': 'Male'}, ['heightCm', 'sex']),
      ];
      await sync.synchronize(now: now);
      await profiles.saveProfile(
        const UserProfile(heightCm: 171),
        fields: {UserProfileField.heightCm},
      );
      // Der Assistent setzt die maximale Herzfrequenz.
      pullBatches.add(
        batch(
          2,
          2,
          {'heightCm': 170, 'sex': 'Male', 'maxHeartRateBpm': 195},
          ['heightCm', 'sex', 'maxHeartRateBpm'],
        ),
      );

      await sync.synchronize(now: now);

      final row = (await store.readOutbox()).single;
      expect(row.baseVersion, 2);
      expect(row.body, {
        'values': {
          'birthDate': null,
          'heightCm': 171,
          'sex': 'Male',
          'maxHeartRateBpm': 195,
          'restingHeartRateBpm': null,
          'weightUnit': null,
          'caffeineHalfLifeHours': null,
          'caffeineBedtime': null,
          'caffeineToleranceMilligrams': null,
        },
        'explicitFields': ['heightCm'],
        'fillMissingOnly': false,
      });
      final profile = (await profiles.readProfile())!;
      expect(profile.heightCm, 171);
      expect(profile.maxHeartRateBpm, 195);
      expect(
        profile.initializedFields,
        contains(UserProfileField.maxHeartRateBpm),
      );
      expect(await database.select(database.localConflicts).get(), isEmpty);
    },
  );

  test(
    'ein bewusst geleertes leeres Feld geht trotz gleicher Werte hinaus',
    () async {
      activeWriter = false;
      pullBatches = [
        batch(1, 1, {'heightCm': 170}, ['heightCm']),
      ];
      await sync.synchronize(now: now);
      // Nur der Marker ändert sich: Der Ruhepuls war leer und bleibt leer.
      await profiles.saveProfile(
        const UserProfile(),
        fields: {UserProfileField.restingHeartRateBpm},
      );
      pullBatches.add(
        batch(2, 2, {'heightCm': 170, 'sex': 'Male'}, ['heightCm', 'sex']),
      );

      await sync.synchronize(now: now);

      final row = (await store.readOutbox()).single;
      expect(row.baseVersion, 2);
      expect(row.body, containsPair('explicitFields', ['restingHeartRateBpm']));
      expect((await profiles.readProfile())!.sex, ProfileSex.male);
    },
  );

  test('eine abgelehnte Basis bleibt ein sichtbarer Konflikt mit Feldliste, '
      'ohne Erzwingen', () async {
    await profiles.saveProfile(
      const UserProfile(heightCm: 180),
      fields: {UserProfileField.heightCm},
    );
    staleRejections = 1;

    await sync.synchronize(now: now);

    final row = (await store.readOutbox()).single;
    expect(row.status.name, 'conflict');
    expect(row.body, containsPair('explicitFields', ['heightCm']));
    final info = (await store.readConflictResourceInfos()).values.single;
    expect(info.title, 'Persönliche Daten');
    expect(info.canForceLocal, isFalse);
  });

  group('gegen den Serverstand', () {
    setUp(() => statefulServer = true);

    /// Zieht den Serverstand, ohne zu senden.
    Future<void> pullOnly() async {
      activeWriter = false;
      await sync.synchronize(now: now);
      activeWriter = true;
    }

    /// Ohne neuen Merge sendet ein Lauf je Ressource nur den ältesten
    /// Eintrag; der nächste geht nach dessen Bestätigung im folgenden Lauf.
    Future<void> syncAsWriter() async {
      await sync.synchronize(now: now);
      await sync.synchronize(now: now);
    }

    Future<void> expectSynchronized(Map<String, Object?> values) async {
      expect(await conflicts(), isEmpty);
      expect(await store.readOutbox(), isEmpty);
      expect(serverValues, {...serverValues, ...values});
      final local = (await profiles.readProfile())!;
      for (final field in UserProfileField.values) {
        expect(
          local.valuesJson()[field.name],
          serverValues[field.name],
          reason: field.name,
        );
      }
    }

    // Eine Übernahme und eine normale Änderung warten zusammen; der Assistent
    // setzt die maximale Herzfrequenz.
    Future<void> fillThenEditThenForeign() async {
      foreignChange({'sex': 'Male'});
      await pullOnly();
      await profiles.fillMissing(
        const UserProfile(restingHeartRateBpm: 55, weightUnit: WeightUnit.lbs),
      );
      await profiles.saveProfile(
        const UserProfile(heightCm: 181),
        fields: {UserProfileField.heightCm},
      );
      foreignChange({'maxHeartRateBpm': 195});
    }

    const allIntents = {
      'sex': 'Male',
      'maxHeartRateBpm': 195,
      'heightCm': 181,
      'restingHeartRateBpm': 55,
      'weightUnit': 'Lb',
    };

    test('Übernahme und Änderung warten zusammen: Das Schreibgerät bringt '
        'beide trotz fremder Änderung ohne Konflikt hinaus', () async {
      await fillThenEditThenForeign();

      await sync.synchronize(now: now);

      await expectSynchronized(allIntents);
    });

    test('Übernahme und Änderung warten zusammen: Der Pull ohne Schreibrecht '
        'führt zusammen, die Übernahme wartet unverändert weiter', () async {
      await fillThenEditThenForeign();

      await pullOnly();

      expect(await conflicts(), isEmpty);
      final rows = await store.readOutbox();
      expect(rows, hasLength(2));
      expect(rows.first.body, containsPair('fillMissingOnly', true));
      expect(rows.last.baseVersion, 2);
      expect(rows.last.body, containsPair('explicitFields', ['heightCm']));
      final local = (await profiles.readProfile())!;
      expect(local.maxHeartRateBpm, 195);
      expect(local.heightCm, 181);
      expect(local.restingHeartRateBpm, 55);

      await syncAsWriter();

      await expectSynchronized(allIntents);
    });

    test('erst Änderung, dann Übernahme: Die abgelehnte Änderung wird '
        'zusammengeführt, die Übernahme geht danach hinaus', () async {
      foreignChange({'sex': 'Male'});
      await pullOnly();
      await profiles.saveProfile(
        const UserProfile(heightCm: 181),
        fields: {UserProfileField.heightCm},
      );
      await profiles.fillMissing(
        const UserProfile(restingHeartRateBpm: 55, weightUnit: WeightUnit.lbs),
      );
      foreignChange({'maxHeartRateBpm': 195});

      await syncAsWriter();

      await expectSynchronized(allIntents);
    });

    test('nach dem Neuaufsetzen reiner Übernahmen lässt sich eine spätere '
        'Änderung weiter zusammenführen', () async {
      foreignChange({'sex': 'Male'});
      await pullOnly();
      await profiles.fillMissing(const UserProfile(restingHeartRateBpm: 55));
      foreignChange({'maxHeartRateBpm': 195});
      await pullOnly();
      await profiles.saveProfile(
        const UserProfile(heightCm: 181),
        fields: {UserProfileField.heightCm},
      );
      foreignChange({'birthDate': '1990-05-17'});

      await pullOnly();

      expect(await conflicts(), isEmpty);
      await syncAsWriter();
      await expectSynchronized({
        'sex': 'Male',
        'maxHeartRateBpm': 195,
        'restingHeartRateBpm': 55,
        'heightCm': 181,
        'birthDate': '1990-05-17',
      });
    });

    test('ein Gerät ohne gezogenes Profil ändert ein schon angelegtes Profil '
        'ohne Konflikt', () async {
      // Gerät B war offline, als A das Profil angelegt hat.
      await profiles.saveProfile(
        const UserProfile(heightCm: 181),
        fields: {UserProfileField.heightCm},
      );
      expect((await store.readOutbox()).single.operation.name, 'create');
      foreignChange({'sex': 'Male', 'maxHeartRateBpm': 195});

      await sync.synchronize(now: now);

      await expectSynchronized({
        'sex': 'Male',
        'maxHeartRateBpm': 195,
        'heightCm': 181,
      });
      expect(serverMarked, containsAll(['sex', 'maxHeartRateBpm', 'heightCm']));
    });

    test('ohne gezogenes Profil wird nur ein auf beiden Seiten verschieden '
        'gesetztes Feld zum Konflikt', () async {
      await profiles.saveProfile(
        const UserProfile(heightCm: 181),
        fields: {UserProfileField.heightCm},
      );
      foreignChange({'heightCm': 175});

      await pullOnly();

      expect(await conflicts(), hasLength(1));
      expect(serverValues['heightCm'], 175);
    });

    test('eine Übernahme ohne Wirkung auf einem anderen Gerät setzt eine '
        'wartende Änderung nur neu auf', () async {
      foreignChange({'heightCm': 175});
      await pullOnly();
      await profiles.saveProfile(
        const UserProfile(heightCm: 181),
        fields: {UserProfileField.heightCm},
      );
      // Füllt nichts, erhöht aber die Version (siehe UserProfileMutationHandler).
      foreignFill({'heightCm': 170});
      expect(serverVersion, 2);

      await sync.synchronize(now: now);

      await expectSynchronized({'heightCm': 181});
    });

    test('Speichern prüft nur die geänderten Felder, das Geburtsdatum bis '
        'heute in UTC+14', () async {
      // Der Server hat um 20:00 UTC den 01.12. angenommen (in UTC+14 heute).
      foreignChange({'birthDate': '2026-12-01'});
      await pullOnly();
      final evening = ProfileRepository(
        store: store,
        ids: () => _id(counter++),
        clock: () => DateTime.utc(2026, 11, 30, 20),
      );

      await evening.saveProfile(
        const UserProfile(heightCm: 181),
        fields: {UserProfileField.heightCm},
      );
      // Um 09:00 UTC wäre der 01.12. auch in UTC+14 noch Zukunft; das
      // gespeicherte, nicht geänderte Geburtsdatum blockiert trotzdem nichts.
      await profiles.saveProfile(
        const UserProfile(restingHeartRateBpm: 55),
        fields: {UserProfileField.restingHeartRateBpm},
      );
      await expectLater(
        evening.saveProfile(
          const UserProfile(birthDate: '2026-12-02'),
          fields: {UserProfileField.birthDate},
        ),
        throwsA(isA<UserProfileValidationException>()),
      );

      await syncAsWriter();
      await expectSynchronized({
        'birthDate': '2026-12-01',
        'heightCm': 181,
        'restingHeartRateBpm': 55,
      });
    });

    test('ein Geburtsdatum, das lokal noch Zukunft ist, macht den Merge nicht '
        'zum Konflikt', () async {
      // Der Merge prüft mit der echten Uhr: das späteste Datum, das der
      // Server gerade annimmt.
      final latest = UserProfileLimits.latestBirthDate(DateTime.now());
      foreignChange({'birthDate': latest});
      await pullOnly();
      await profiles.saveProfile(
        const UserProfile(heightCm: 181),
        fields: {UserProfileField.heightCm},
      );
      foreignChange({'maxHeartRateBpm': 195});

      await pullOnly();

      expect(await conflicts(), isEmpty);
      await sync.synchronize(now: now);
      await expectSynchronized({
        'birthDate': latest,
        'heightCm': 181,
        'maxHeartRateBpm': 195,
      });
    });
  });
}
