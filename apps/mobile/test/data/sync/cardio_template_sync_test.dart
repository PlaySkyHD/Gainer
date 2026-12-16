import 'dart:convert';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/models/local/local_mutation.dart';
import 'package:gainer_mobile/data/repositories/cardio/cardio_preferences.dart';
import 'package:gainer_mobile/data/repositories/cardio/cardio_template_repository.dart';
import 'package:gainer_mobile/data/repositories/sync/local_conflict_recovery.dart';
import 'package:gainer_mobile/data/repositories/sync/local_sync_store.dart';
import 'package:gainer_mobile/data/repositories/sync/sync_repository.dart';
import 'package:gainer_mobile/data/services/api/api_client.dart';
import 'package:gainer_mobile/data/services/local/local_database.dart';
import 'package:gainer_mobile/domain/models/cardio/cardio_template.dart';

import '../../support/cardio_templates.dart';

const _accountId = 'c1234567-1234-4234-8234-123456789abc';
const _clientId = 'd1234567-1234-4234-8234-123456789abc';

/// Intervall-Vorlagen gegen einen Fake-Server (#837): offline anlegen und
/// später senden, Ändern und Löschen, fremde Stände (z. B. vom Assistenten)
/// übernehmen, Ablehnungen sichtbar halten.
void main() {
  late HttpServer server;
  late LocalDatabase database;
  late LocalSyncStore store;
  late ApiClient api;
  late SyncRepository sync;
  late CardioTemplateRepository templates;
  late List<Map<String, dynamic>> mutations;
  late List<Map<String, dynamic>> pullBatches;
  late List<String?> pullProtocols;
  Map<String, Object?>? rejection;
  var activeWriter = true;
  var counter = 0x500;

  setUp(() async {
    counter = 0x500;
    activeWriter = true;
    mutations = [];
    pullBatches = [];
    pullProtocols = [];
    rejection = null;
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
            'registeredAtUtc': '2026-12-10T08:00:00Z',
            'lastSeenAtUtc': '2026-12-10T08:00:00Z',
          }),
        );
      } else if (path.startsWith('/api/v1/sync/mutations/')) {
        mutations.add(
          jsonDecode(await utf8.decoder.bind(request).join())
              as Map<String, dynamic>,
        );
        if (rejection case final problem?) {
          request.response.statusCode = problem['status']! as int;
          request.response.write(jsonEncode(problem));
        } else {
          request.response.write(
            jsonEncode({
              'mutationId': path.split('/').last,
              'replayed': false,
              'revision': mutations.length,
              'resources': [],
            }),
          );
        }
      } else if (path == '/api/v1/sync/changes') {
        final after = int.parse(request.uri.queryParameters['after']!);
        pullProtocols.add(request.uri.queryParameters['protocolVersion']);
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
    templates = CardioPreferences(
      store: store,
      templateIds: () => templateUuid(counter++),
      clock: () => DateTime.utc(2026, 12, 10, 9),
    ).templates;
    await store.writeSyncMetadata(cardioTemplatesMigratedKey, true);
  });

  tearDown(() async {
    api.close();
    await server.close(force: true);
    await database.close();
  });

  Map<String, Object?> phase(String name, int seconds, Object target) => {
    'name': name,
    'durationSeconds': seconds,
    'target': target,
  };

  Map<String, Object?> snapshot(
    String id,
    String name,
    int version, {
    List<Map<String, Object?>>? phases,
  }) => {
    'templateId': id,
    'name': name,
    'phases':
        phases ??
        [
          phase('Belastung', 240, {'type': 'zone', 'zone': 4}),
        ],
    'createdAtUtc': '2026-12-10T09:00:00Z',
    'updatedAtUtc': '2026-12-10T09:00:00Z',
    'version': version,
    'resource': {'kind': 'CardioTemplate', 'id': id},
  };

  Map<String, Object?> batch(
    int revision,
    String id,
    int version, {
    Map<String, Object?>? snapshot,
    String? origin,
  }) => {
    'batchId': templateUuid(0x900 + revision),
    'revision': revision,
    'originMutationId': origin ?? templateUuid(0xc00 + revision),
    'changes': [
      {
        'resourceType': 'CardioTemplate',
        'resourceId': id,
        'version': version,
        'isTombstone': snapshot == null,
        'snapshot': snapshot,
      },
    ],
  };

  CardioTemplate interval(String id, String name) => CardioTemplate(
    id: id,
    name: name,
    phases: const [
      CardioTemplatePhase(
        name: 'Belastung',
        durationSeconds: 240,
        target: CardioZoneTarget(4),
      ),
    ],
  );

  test('offline angelegt, später gesendet und bestätigt', () async {
    final id = templateUuid(1);
    await templates.save(interval(id, '4×4 Rad'));
    final waiting = (await store.readOutbox()).single;
    pullBatches = [
      batch(
        1,
        id,
        1,
        snapshot: snapshot(id, '4×4 Rad', 1),
        origin: waiting.mutationId,
      ),
    ];

    final report = await sync.synchronize(now: DateTime.utc(2026, 12, 10, 9));

    expect(report.pushed, 1);
    expect(pullProtocols, everyElement('$nativeSyncProtocolVersion'));
    expect(mutations.single['operation'], 'saveCardioTemplate');
    expect(mutations.single['resources'], [
      {'resourceType': 'CardioTemplate', 'resourceId': id, 'baseVersion': 0},
    ]);
    expect(mutations.single['payload'], {
      'templateId': id,
      'baseVersion': 0,
      'name': '4×4 Rad',
      'phases': [
        phase('Belastung', 240, {'type': 'zone', 'zone': 4}),
      ],
    });
    final envelope = await store.readAggregate(cardioTemplateAggregateType, id);
    expect(envelope!.serverVersion, 1);
    expect(await store.readOutbox(), isEmpty);

    await templates.save(interval(id, '4×4 Ergometer'));
    await templates.delete(id);
    await sync.synchronize(now: DateTime.utc(2026, 12, 10, 10));
    // Ändern und Löschen fassen sich zu einem Eintrag zusammen.
    expect(mutations.last['operation'], 'deleteCardioTemplate');
    expect(mutations.last['payload'], {'templateId': id, 'baseVersion': 1});
  });

  test(
    'ohne Schreibrecht übernimmt es nach dem Pull, die Einträge warten',
    () async {
      activeWriter = false;
      final preferences = CardioPreferences(
        store: store,
        templateIds: () => templateUuid(counter++),
        clock: () => DateTime.utc(2026, 12, 10, 9),
      );
      await store.deleteSyncMetadata(cardioTemplatesMigratedKey);
      await seedLegacyCardioTemplates(preferences, [
        interval('tpl-1', 'Schwelle 3×10'),
      ], lastTemplateId: 'tpl-1');
      final pulled = templateUuid(4);
      pullBatches = [
        batch(1, pulled, 1, snapshot: snapshot(pulled, 'Vom Assistenten', 1)),
      ];

      final report = await sync.synchronize(now: DateTime.utc(2026, 12, 10, 9));
      expect(report.state, SyncRunState.inactiveClient);
      expect(report.pullCompleted, isTrue);
      await preferences.templates.onSyncFinished(
        pullCompleted: report.pullCompleted,
      );

      expect(preferences.templates.own.value.map((t) => t.name), [
        'Vom Assistenten',
        'Schwelle 3×10',
      ]);
      expect(preferences.values.value.lastTemplateId, templateUuid(0x500));
      final waiting = (await store.readOutbox()).single;
      expect(waiting.operation, LocalMutationOperation.create);
      expect((waiting.body! as Map)['name'], 'Schwelle 3×10');
      expect(mutations, isEmpty);
    },
  );

  test('fremde Stände erscheinen, fremdes Löschen entfernt', () async {
    final id = templateUuid(2);
    pullBatches = [
      batch(1, id, 1, snapshot: snapshot(id, 'Vom Assistenten', 1)),
    ];
    await sync.synchronize(now: DateTime.utc(2026, 12, 10, 9));
    expect((await templates.load()).single.name, 'Vom Assistenten');

    pullBatches = [...pullBatches, batch(2, id, 2)];
    await sync.synchronize(now: DateTime.utc(2026, 12, 10, 10));
    expect(await templates.load(), isEmpty);
  });

  test(
    'eine anderswo gelöschte Vorlage lässt sich nicht neu sichern',
    () async {
      final id = templateUuid(8);
      pullBatches = [batch(1, id, 1, snapshot: snapshot(id, 'Schwelle', 1))];
      await sync.synchronize(now: DateTime.utc(2026, 12, 10, 9));
      // Ein Editor hält „Schwelle“, während der Assistent sie löscht.
      final open = (await templates.load()).single;
      pullBatches = [...pullBatches, batch(2, id, 2)];
      await sync.synchronize(now: DateTime.utc(2026, 12, 10, 10));

      await expectLater(
        templates.save(open.copyWith(name: 'Schwelle neu')),
        throwsA(
          isA<CardioTemplateSaveException>().having(
            (error) => error.message,
            'message',
            'Die Vorlage wurde inzwischen gelöscht.',
          ),
        ),
      );
      expect(await store.readOutbox(), isEmpty);
      expect(await templates.load(), isEmpty);
    },
  );

  test('eigene Phasen und fremder Name führen zusammen', () async {
    final id = templateUuid(3);
    pullBatches = [batch(1, id, 1, snapshot: snapshot(id, '4×4', 1))];
    await sync.synchronize(now: DateTime.utc(2026, 12, 10, 9));
    await templates.save(
      interval(id, '4×4').copyWith(
        phases: const [
          CardioTemplatePhase(
            name: 'Belastung',
            durationSeconds: 300,
            target: CardioZoneTarget(4),
          ),
        ],
      ),
    );
    // Der Assistent benennt um, bevor die eigene Änderung gesendet ist.
    pullBatches = [
      ...pullBatches,
      batch(2, id, 2, snapshot: snapshot(id, '4×4 Rad', 2)),
    ];
    rejection = {'title': 'Stale', 'status': 409, 'code': 'stale_base_version'};
    await sync.synchronize(now: DateTime.utc(2026, 12, 10, 10));
    rejection = null;
    await sync.synchronize(now: DateTime.utc(2026, 12, 10, 11));

    final merged = (await templates.load()).single;
    expect(merged.name, '4×4 Rad');
    expect(merged.phases.single.durationSeconds, 300);
    expect(mutations.last['payload'], containsPair('name', '4×4 Rad'));
    expect(mutations.last['payload'], containsPair('baseVersion', 2));
  });

  test('beide ändern den Namen: ein sichtbarer Konflikt', () async {
    final id = templateUuid(6);
    pullBatches = [batch(1, id, 1, snapshot: snapshot(id, 'Schwelle', 1))];
    await sync.synchronize(now: DateTime.utc(2026, 12, 10, 9));
    await templates.save(interval(id, 'Schwelle B'));
    // Der Assistent benennt um, bevor die eigene Änderung gesendet ist.
    pullBatches = [
      ...pullBatches,
      batch(2, id, 2, snapshot: snapshot(id, 'Schwelle A', 2)),
    ];
    rejection = {'title': 'Stale', 'status': 409, 'code': 'stale_base_version'};

    await sync.synchronize(now: DateTime.utc(2026, 12, 10, 10));

    final conflict = (await sync.readConflicts()).single;
    expect(conflict.code, 'stale_base_version');
    final info = (await sync.readConflictResourceInfos())[conflict.conflictId]!;
    expect(info.title, 'Schwelle B');
    // Lokaler und Serverstand bleiben beide erhalten.
    final local = await store.readAggregate(cardioTemplateAggregateType, id);
    expect((local!.workingCopy! as Map)['name'], 'Schwelle B');
    expect((local.serverSnapshot! as Map)['name'], 'Schwelle A');
    expect(local.serverVersion, 2);
    expect((await templates.load()).single.name, 'Schwelle B');
  });

  test(
    'fremdes Löschen gegen eigene Änderung: Konflikt, Phasen bleiben',
    () async {
      final id = templateUuid(7);
      pullBatches = [batch(1, id, 1, snapshot: snapshot(id, 'Schwelle', 1))];
      await sync.synchronize(now: DateTime.utc(2026, 12, 10, 9));
      await templates.save(
        interval(id, 'Schwelle').copyWith(
          phases: const [
            CardioTemplatePhase(
              name: 'Belastung',
              durationSeconds: 600,
              target: CardioZoneTarget(4),
            ),
          ],
        ),
      );
      // Der Assistent löscht, bevor die eigene Änderung gesendet ist.
      pullBatches = [...pullBatches, batch(2, id, 2)];
      rejection = {
        'title': 'Gone',
        'status': 409,
        'code': 'resource_not_found',
      };

      await sync.synchronize(now: DateTime.utc(2026, 12, 10, 10));

      // Die abgelehnte Änderung und das gezogene Löschen stehen beide als
      // Konflikt dieser Vorlage in der Liste.
      final conflicts = await sync.readConflicts();
      expect(
        conflicts.map((c) => c.code),
        unorderedEquals(['server_deleted_local_pending', 'resource_not_found']),
      );
      expect(conflicts.map((c) => c.aggregateId), everyElement(id));
      final infos = await sync.readConflictResourceInfos();
      expect(
        conflicts.map((c) => infos[c.conflictId]?.title),
        everyElement('Schwelle'),
      );
      final waiting = (await store.readOutbox()).single;
      expect(waiting.status, LocalMutationStatus.conflict);
      expect(
        ((waiting.body! as Map)['phases'] as List).single,
        containsPair('durationSeconds', 600),
      );
    },
  );

  test(
    'eine Ablehnung des Servers bleibt mit dem Vorlagennamen sichtbar',
    () async {
      final id = templateUuid(4);
      await templates.save(interval(id, 'Überzählig'));
      rejection = {
        'title': 'Validation failed',
        'status': 422,
        'code': 'validation_failed',
        'errors': {
          'templates': ['The user already has 50 own cardio templates.'],
        },
      };

      await sync.synchronize(now: DateTime.utc(2026, 12, 10, 9));

      final conflict = (await sync.readConflicts()).single;
      expect(conflict.code, 'validation_failed');
      expect(conflict.aggregateType, cardioTemplateAggregateType);
      final info = (await sync
          .readConflictResourceInfos())[conflict.conflictId]!;
      expect(info.title, 'Überzählig');
      // Nichts verschwindet still: Die Vorlage bleibt lokal sichtbar.
      expect((await templates.load()).single.name, 'Überzählig');
      expect(forceableAggregateTypes, contains(cardioTemplateAggregateType));
    },
  );

  test('ein unbekannter Zieltyp verlangt ein Update', () async {
    final id = templateUuid(5);
    pullBatches = [
      batch(
        1,
        id,
        1,
        snapshot: snapshot(
          id,
          'Tempo',
          1,
          phases: [
            phase('Lauf', 600, {'type': 'pace', 'secondsPerKm': 300}),
          ],
        ),
      ),
    ];

    final report = await sync.synchronize(now: DateTime.utc(2026, 12, 10, 9));

    expect(report.state, SyncRunState.upgradeRequired);
    expect(await templates.load(), isEmpty);
    expect(await store.readSyncMetadata('pull-cursor'), isNull);
  });
}
