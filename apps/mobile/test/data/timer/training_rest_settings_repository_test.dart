import 'dart:convert';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/models/local/local_aggregate.dart';
import 'package:gainer_mobile/data/repositories/sync/local_conflict_recovery.dart';
import 'package:gainer_mobile/data/repositories/sync/local_sync_store.dart';
import 'package:gainer_mobile/data/repositories/sync/sync_repository.dart';
import 'package:gainer_mobile/data/repositories/timer/training_rest_settings_repository.dart';
import 'package:gainer_mobile/data/services/api/api_client.dart';
import 'package:gainer_mobile/data/services/local/local_database.dart';
import 'package:gainer_mobile/domain/models/timer/training_rest_settings.dart';

import '../../support/contract_fixture.dart';

const _accountId = 'b1234567-1234-4234-8234-123456789abc';
const _otherAccountId = 'c1234567-1234-4234-8234-123456789abc';
const _clientId = 'e1234567-1234-4234-8234-123456789abc';

String _id(int value) =>
    '00000000-0000-4000-8000-${value.toString().padLeft(12, '0')}';

StoredTrainingRestSettings _stored(
  int warmup,
  int normal, {
  required bool pending,
}) => StoredTrainingRestSettings(
  settings: TrainingRestSettings(
    warmupRestSeconds: warmup,
    normalRestSeconds: normal,
  ),
  pending: pending,
  saved: true,
);

/// Repository und Sync der Pausenvorgaben gegen einen Fake-Server, der
/// `saveTrainingRestSettings` wie der Handler anwendet: Basis 0 legt die
/// Ressource mit Standardwerten an, eine andere Basis als die aktuelle ist
/// ein Konflikt, nur genannte Felder ändern sich, jede Mutation erhöht die
/// Version. Ein Gerät, das nicht schreibt, zieht nur.
void main() {
  late HttpServer server;
  late LocalDatabase database;
  late LocalSyncStore store;
  late ApiClient api;
  late SyncRepository sync;
  late TrainingRestSettingsRepository settings;
  late List<Map<String, dynamic>> mutations;
  late List<Map<String, dynamic>> pullBatches;
  late bool activeWriter;
  late Map<String, Object> serverValues;
  late int serverVersion;
  var counter = 0x400;
  final settingsId = trainingRestSettingsId(_accountId);
  final now = DateTime.utc(2026, 12, 5, 9);

  /// Wendet eine Mutation an; gibt den Ablehnungscode zurück oder `null`.
  String? onServer(Map<String, dynamic> payload, {String? origin}) {
    final base = payload['baseVersion'];
    if (base != serverVersion) {
      return serverVersion == 0 ? 'resource_not_found' : 'stale_base_version';
    }
    for (final field in TrainingRestSettingsField.values) {
      if (payload.containsKey(field.name)) {
        serverValues[field.name] = payload[field.name] as Object;
      }
    }
    serverVersion++;
    final revision = pullBatches.length + 1;
    pullBatches.add({
      'batchId': _id(0x900 + revision),
      'revision': revision,
      'originMutationId': origin,
      'changes': [
        {
          'resourceType': 'TrainingRestSettings',
          'resourceId': settingsId,
          'version': serverVersion,
          'isTombstone': false,
          'snapshot': {
            'trainingRestSettingsId': settingsId,
            ...serverValues,
            'createdAtUtc': '2026-12-05T08:00:00Z',
            'updatedAtUtc': '2026-12-05T08:00:00Z',
            'version': serverVersion,
          },
        },
      ],
    });
    return null;
  }

  /// Ändert die Vorgaben wie ein anderes Gerät oder der Assistent.
  void foreignChange(Map<String, int> values) =>
      onServer({'baseVersion': serverVersion, ...values});

  TrainingRestSettingsRepository repository(LocalSyncStore on) =>
      TrainingRestSettingsRepository(
        store: on,
        ids: () => _id(counter++),
        clock: () => now,
      );

  setUp(() async {
    counter = 0x400;
    mutations = [];
    pullBatches = [];
    activeWriter = true;
    serverValues = {'warmupRestSeconds': 120, 'normalRestSeconds': 180};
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
            'registeredAtUtc': '2026-12-05T08:00:00Z',
            'lastSeenAtUtc': '2026-12-05T08:00:00Z',
          }),
        );
      } else if (path.startsWith('/api/v1/sync/mutations/')) {
        final sent = jsonDecode(
          await utf8.decoder.bind(request).join(),
        ) as Map<String, dynamic>;
        mutations.add(sent);
        final rejection = onServer(
          sent['payload'] as Map<String, dynamic>,
          origin: path.split('/').last,
        );
        if (rejection != null) {
          request.response.statusCode = 409;
          request.response.write(
            jsonEncode({'code': rejection, 'message': 'Rejected.'}),
          );
        } else {
          request.response.write(
            jsonEncode({
              'mutationId': path.split('/').last,
              'replayed': false,
              'revision': pullBatches.length,
              'resources': [],
            }),
          );
        }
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
    settings = repository(store);
  });

  tearDown(() async {
    api.close();
    await server.close(force: true);
    await database.close();
  });

  Future<List<LocalConflict>> conflicts() =>
      database.select(database.localConflicts).get();

  group('feste ID wie auf dem Server', () {
    for (final testCase in loadFixtureCases('training-rest-settings-id.json')) {
      test(testCase['name']! as String, () {
        expect(
          trainingRestSettingsId(testCase['userId']! as String),
          testCase['expected'],
        );
      });
    }
  });

  test('ohne Stand gelten die Standardwerte, und Lesen speichert nichts '
      '(auch kein Sync lädt Standardwerte hoch)', () async {
    expect(await settings.read(), StoredTrainingRestSettings.unsaved);
    await settings.save(warmupRestSeconds: 120, normalRestSeconds: 180);
    await sync.synchronize(now: now);

    expect(await settings.read(), StoredTrainingRestSettings.unsaved);
    expect(await store.readOutbox(), isEmpty);
    expect(mutations, isEmpty);
  });

  test('offline nur Aufwärmen 90: ein Eintrag nennt nur Aufwärmen, der Server '
      'erhält 90 ohne Normal', () async {
    final saved = await settings.save(warmupRestSeconds: 90);

    expect(saved, _stored(90, 180, pending: true));
    expect(await settings.read(), _stored(90, 180, pending: true));
    final row = (await store.readOutbox()).single;
    expect(row.aggregateType, trainingRestSettingsAggregateType);
    expect(row.aggregateId, settingsId);
    expect(row.accountId, _accountId);
    expect(row.body, {'warmupRestSeconds': 90});

    // Gleiche Werte noch einmal: keine weitere Mutation.
    expect(
      await settings.save(warmupRestSeconds: 90, normalRestSeconds: 180),
      _stored(90, 180, pending: true),
    );
    expect(await store.readOutbox(), hasLength(1));

    await sync.synchronize(now: now);

    final sent = mutations.single;
    expect(sent['operation'], 'saveTrainingRestSettings');
    expect(sent['protocolVersion'], nativeSyncProtocolVersion);
    expect(sent['payload'], {
      'trainingRestSettingsId': settingsId,
      'baseVersion': 0,
      'warmupRestSeconds': 90,
    });
    expect(serverValues, {'warmupRestSeconds': 90, 'normalRestSeconds': 180});
    expect(await store.readOutbox(), isEmpty);
    expect(await settings.read(), _stored(90, 180, pending: false));
  });

  test('ein Schalter allein: der Body nennt nur ihn, Pausen bleiben, nach '
      'dem Sync ist er aus', () async {
    final saved = await settings.save(showSuggestionHint: false);

    expect(saved.settings.showSuggestionHint, isFalse);
    expect(saved.settings.suggestionsAsPreviousValues, isTrue);
    expect((await store.readOutbox()).single.body, {
      'showSuggestionHint': false,
    });

    await sync.synchronize(now: now);

    expect(mutations.single['payload'], {
      'trainingRestSettingsId': settingsId,
      'baseVersion': 0,
      'showSuggestionHint': false,
    });
    expect(serverValues['showSuggestionHint'], isFalse);
    final read = await settings.read();
    expect(read.settings.showSuggestionHint, isFalse);
    expect(read.settings.normalRestSeconds, 180);
    expect(read.pending, isFalse);
  });

  test('offline erst Aufwärmen, dann Normal: zwei Einträge mit je einem Feld, '
      'der Server erhält beide Werte', () async {
    await settings.save(warmupRestSeconds: 90);
    await settings.save(normalRestSeconds: 150);

    final outbox = await store.readOutbox();
    expect(outbox.map((row) => row.body), [
      {'warmupRestSeconds': 90},
      {'normalRestSeconds': 150},
    ]);

    // Je Lauf geht ein Eintrag der Ressource hinaus; der Pull der eigenen
    // Änderung hebt die Basis des folgenden an.
    await sync.synchronize(now: now);
    final next = (await store.readOutbox()).single;
    expect(next.body, {'normalRestSeconds': 150});
    expect(next.baseVersion, 1);
    await sync.synchronize(now: now);

    expect(mutations.map((sent) => sent['payload']), [
      {
        'trainingRestSettingsId': settingsId,
        'baseVersion': 0,
        'warmupRestSeconds': 90,
      },
      {
        'trainingRestSettingsId': settingsId,
        'baseVersion': 1,
        'normalRestSeconds': 150,
      },
    ]);
    expect(serverValues, {'warmupRestSeconds': 90, 'normalRestSeconds': 150});
    expect(await conflicts(), isEmpty);
    expect(await store.readOutbox(), isEmpty);
    expect(await settings.read(), _stored(90, 150, pending: false));
  });

  test('Neustart behält Wert und wartenden Stand', () async {
    await settings.save(warmupRestSeconds: 90);

    final restarted = repository(
      LocalSyncStore(database: database, accountId: _accountId),
    );

    expect(await restarted.read(), _stored(90, 180, pending: true));
    expect(await restarted.watch().first, _stored(90, 180, pending: true));
    expect((await store.readOutbox()).single.body, {'warmupRestSeconds': 90});
  });

  test('ungültige Werte speichern nichts', () async {
    expect(() => settings.save(warmupRestSeconds: 4), throwsArgumentError);
    expect(() => settings.save(normalRestSeconds: 1801), throwsArgumentError);
    expect(await store.readOutbox(), isEmpty);
  });

  test('der Pull eines anderen Geräts aktualisiert watch', () async {
    activeWriter = false;
    final seen = <StoredTrainingRestSettings>[];
    final subscription = settings.watch().listen(seen.add);
    await pumpEventQueue();
    foreignChange({'normalRestSeconds': 240});

    await sync.synchronize(now: now);
    await pumpEventQueue();
    await subscription.cancel();

    expect(seen.first, StoredTrainingRestSettings.unsaved);
    expect(seen.last, _stored(120, 240, pending: false));
    expect(mutations, isEmpty);
  });

  test('fremde Änderung des anderen Felds: Merge, der Eintrag nennt nur '
      'Aufwärmen', () async {
    activeWriter = false;
    // Nie gezogen: Basis sind die Standardwerte in Version 0.
    await settings.save(warmupRestSeconds: 90);
    foreignChange({'normalRestSeconds': 240});

    await sync.synchronize(now: now);

    expect(await conflicts(), isEmpty);
    final row = (await store.readOutbox()).single;
    expect(row.baseVersion, 1);
    expect(row.body, {'warmupRestSeconds': 90});
    expect(await settings.read(), _stored(90, 240, pending: true));

    activeWriter = true;
    await sync.synchronize(now: now);

    expect(mutations.single['payload'], {
      'trainingRestSettingsId': settingsId,
      'baseVersion': 1,
      'warmupRestSeconds': 90,
    });
    expect(serverValues, {'warmupRestSeconds': 90, 'normalRestSeconds': 240});
    expect(await store.readOutbox(), isEmpty);
    expect(await settings.read(), _stored(90, 240, pending: false));
  });

  test('dasselbe Feld gleich geändert: nichts zu senden', () async {
    activeWriter = false;
    await settings.save(normalRestSeconds: 240);
    foreignChange({'normalRestSeconds': 240});

    await sync.synchronize(now: now);

    expect(await store.readOutbox(), isEmpty);
    expect(await conflicts(), isEmpty);
    expect(await settings.read(), _stored(120, 240, pending: false));
  });

  test('dasselbe Feld verschieden: Konflikt „Pausenzeiten“, erneut senden '
      'auf aktueller Basis', () async {
    activeWriter = false;
    await settings.save(normalRestSeconds: 200);
    foreignChange({'normalRestSeconds': 240});

    await sync.synchronize(now: now);

    final conflict = (await conflicts()).single;
    final info = (await store
        .readConflictResourceInfos())[conflict.conflictId]!;
    expect(info.title, 'Pausenzeiten');
    expect(info.canForceLocal, isFalse);
    expect(info.canRetry, isTrue);
    expect((await settings.read()).settings.normalRestSeconds, 200);

    await store.retryConflictOnCurrentServerVersion(
      conflictId: conflict.conflictId,
      replacementMutationId: _id(0x777),
    );
    activeWriter = true;
    await sync.synchronize(now: now);

    expect(mutations.last['payload'], {
      'trainingRestSettingsId': settingsId,
      'baseVersion': 1,
      'normalRestSeconds': 200,
    });
    expect(serverValues, {'warmupRestSeconds': 120, 'normalRestSeconds': 200});
  });

  test('ein dazwischenkommender Stand wird neu gelesen', () async {
    await settings.save(warmupRestSeconds: 90);
    var raced = false;
    settings.beforeCommitForTesting = () async {
      if (raced) return;
      raced = true;
      final envelope = await store.readAggregate(
        trainingRestSettingsAggregateType,
        settingsId,
      );
      // Ein Pull schreibt einen neuen Stand mit Normal 240.
      await database
          .into(database.localResources)
          .insertOnConflictUpdate(
            LocalResourcesCompanion.insert(
              aggregateType: trainingRestSettingsAggregateType,
              aggregateId: settingsId,
              envelopeJson: LocalAggregateEnvelope<Object?>(
                aggregateId: envelope!.aggregateId,
                serverSnapshot: null,
                workingCopy: {
                  ...(envelope.workingCopy! as Map<String, Object?>),
                  'normalRestSeconds': 240,
                },
                serverVersion: null,
                optimisticVersion: envelope.optimisticVersion + 1,
                syncState: LocalSyncState.pending,
              ).encode(),
              updatedAtEpochMs: 1,
            ),
          );
    };

    final saved = await settings.save(
      warmupRestSeconds: 60,
      normalRestSeconds: 240,
    );

    expect(raced, isTrue);
    expect(saved, _stored(60, 240, pending: true));
    expect((await store.readOutbox()).last.body, {'warmupRestSeconds': 60});
  });

  test('während der Geräteübergabe scheitert Speichern mit Hinweis', () async {
    await store.freezeWritesIfOutboxEmpty();

    await expectLater(
      settings.save(warmupRestSeconds: 90),
      throwsA(
        isA<TrainingRestSettingsSaveException>().having(
          (error) => error.message,
          'message',
          contains('Geräteübergabe'),
        ),
      ),
    );
    expect(await store.readOutbox(), isEmpty);
  });

  test('das Repository nutzt den Store seines Kontos', () async {
    final otherDatabase = LocalDatabase(NativeDatabase.memory());
    addTearDown(otherDatabase.close);
    final other = repository(
      LocalSyncStore(database: otherDatabase, accountId: _otherAccountId),
    );
    await settings.save(warmupRestSeconds: 90);

    expect(other.settingsId, trainingRestSettingsId(_otherAccountId));
    expect(other.settingsId, isNot(settingsId));
    expect(await other.read(), StoredTrainingRestSettings.unsaved);
    await other.save(normalRestSeconds: 200);
    final otherRow = (await other.store.readOutbox()).single;
    expect(otherRow.accountId, _otherAccountId);
    expect(otherRow.aggregateId, other.settingsId);
    expect((await store.readOutbox()).single.accountId, _accountId);
  });
}
