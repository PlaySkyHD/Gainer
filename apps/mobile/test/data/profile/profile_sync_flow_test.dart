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

  setUp(() async {
    counter = 0x400;
    mutations = [];
    pullBatches = [];
    activeWriter = true;
    staleRejections = 0;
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
        mutations.add(
          jsonDecode(await utf8.decoder.bind(request).join())
              as Map<String, dynamic>,
        );
        if (staleRejections > 0) {
          staleRejections--;
          request.response.statusCode = 409;
          request.response.write(
            jsonEncode({
              'code': 'stale_base_version',
              'message': 'The resource changed.',
            }),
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
      expect(sent['protocolVersion'], 8);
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
}
