import 'dart:convert';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/repositories/body/body_measurement_repository.dart';
import 'package:gainer_mobile/data/repositories/health/health_authorization.dart';
import 'package:gainer_mobile/data/repositories/health/health_waist_sync.dart';
import 'package:gainer_mobile/data/repositories/sync/local_conflict_recovery.dart';
import 'package:gainer_mobile/data/repositories/sync/local_sync_store.dart';
import 'package:gainer_mobile/data/repositories/sync/sync_payload_codec.dart';
import 'package:gainer_mobile/data/repositories/sync/sync_repository.dart';
import 'package:gainer_mobile/data/repositories/sync/three_way_merge.dart';
import 'package:gainer_mobile/data/services/api/api_client.dart';
import 'package:gainer_mobile/data/services/local/local_database.dart';
import 'package:gainer_mobile/data/services/platform/platform_ports.dart';
import 'package:gainer_mobile/domain/models/body/body_measurement.dart';

import '../../support/fake_health_activity_platform.dart';
import '../../support/fake_health_platform.dart';

const _accountId = 'b1234567-1234-4234-8234-123456789abc';
const _clientId = 'e1234567-1234-4234-8234-123456789abc';
const _day = '2026-12-03';
final _now = DateTime.utc(2026, 12, 3, 10);

String _id(int value) =>
    '00000000-0000-4000-8000-${value.toString().padLeft(12, '0')}';

/// Körpermaße über Outbox, Zusammenführen und einen fremden Eintrag desselben
/// Tages: von einem zweiten Gerät (gleiche ID) oder vom Assistenten (eigene ID).
void main() {
  late HttpServer server;
  late LocalDatabase database;
  late LocalSyncStore store;
  late ApiClient api;
  late SyncRepository sync;
  late Map<String, dynamic> serverChange;
  late List<Map<String, dynamic>> accepted;
  var counter = 0x400;

  String ids() => _id(counter++);

  void foreignDay(String id, Map<BodyMeasure, double> values) {
    serverChange = {
      'resourceType': 'BodyMeasurementDay',
      'resourceId': id,
      'version': 1,
      'isTombstone': false,
      'snapshot': {
        'bodyMeasurementDayId': id,
        ...BodyMeasurementDay(localDate: _day, values: values).toJson(),
        'createdAtUtc': '2026-12-03T06:00:00Z',
        'updatedAtUtc': '2026-12-03T06:00:00Z',
        'version': 1,
      },
    };
  }

  Object mutationReply(HttpRequest request, Map<String, dynamic> mutation) {
    final payload = mutation['payload'] as Map<String, dynamic>;
    if (payload['baseVersion'] != 1) {
      request.response.statusCode = 409;
      return {'title': 'Stale', 'status': 409, 'code': 'stale_base_version'};
    }
    accepted.add(payload);
    return {
      'mutationId': request.uri.pathSegments.last,
      'replayed': false,
      'revision': 2,
      'resources': <Object>[],
    };
  }

  Object changesReply(HttpRequest request) {
    final after = int.parse(request.uri.queryParameters['after']!);
    return {
      'protocolVersion': nativeSyncProtocolVersion,
      'nextCursor': after < 1 ? 1 : after,
      'hasMore': false,
      'batches': [
        if (after < 1)
          {
            'batchId': _id(0x901),
            'revision': 1,
            'originMutationId': _id(0xc01),
            'changes': [serverChange],
          },
      ],
    };
  }

  setUp(() async {
    counter = 0x400;
    accepted = [];
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((request) async {
      final path = request.uri.path;
      final body = await utf8.decoder.bind(request).join();
      request.response.headers.contentType = ContentType.json;
      final Object reply;
      if (path == '/api/v1/auth/session') {
        reply = {
          'userId': _accountId,
          'email': 'fixture@example.test',
          'isAccountOperator': false,
        };
      } else if (path.startsWith('/api/v1/sync/clients/')) {
        reply = {
          'clientId': _clientId,
          'displayName': 'Gainer iPhone',
          'protocolVersion': nativeSyncProtocolVersion,
          'isActiveWriter': true,
          'registeredAtUtc': '2026-12-03T08:00:00Z',
          'lastSeenAtUtc': '2026-12-03T08:00:00Z',
        };
      } else if (path.startsWith('/api/v1/sync/mutations/')) {
        reply = mutationReply(
          request,
          jsonDecode(body) as Map<String, dynamic>,
        );
      } else {
        reply = changesReply(request);
      }
      request.response.write(jsonEncode(reply));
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
  });

  tearDown(() async {
    api.close();
    await server.close(force: true);
    await database.close();
  });

  BodyMeasurementRepository measurements() =>
      BodyMeasurementRepository(store: store, ids: ids, clock: () => _now);

  Future<Map<BodyMeasure, double>?> stored() async =>
      (await measurements().read(_day))?.values;

  test('nur genannte Maße ändern sich, ein wartender Stand je Tag', () async {
    final repository = measurements();
    await repository.change(_day, {
      BodyMeasure.waist: 82.5,
      BodyMeasure.hip: 98,
    });
    await repository.change(_day, {
      BodyMeasure.hip: null,
      BodyMeasure.thighRight: 58.6,
    });

    final mutation = (await store.readOutbox()).single;
    final body = mutation.body! as Map<String, dynamic>;
    expect(
      SyncPayloadCodec.serverOperation(mutation, body),
      'setBodyMeasurements',
    );
    expect(SyncPayloadCodec.serverPayload(mutation, body, 0), {
      'bodyMeasurementDayId': bodyMeasurementDayId(_accountId, _day),
      'localDate': _day,
      'baseVersion': 0,
      'waistCm': 82.5,
      'hipCm': null,
      'chestCm': null,
      'upperArmLeftCm': null,
      'upperArmRightCm': null,
      'thighLeftCm': null,
      'thighRightCm': 58.6,
    });
  });

  test('ohne Werte entsteht kein Tag', () async {
    expect(
      await measurements().change(_day, {BodyMeasure.waist: null}),
      isFalse,
    );
    expect(await store.readOutbox(), isEmpty);
  });

  for (final (source, id) in [
    ('ein zweites Gerät', bodyMeasurementDayId(_accountId, _day)),
    ('der Assistent', _id(0x777)),
  ]) {
    test('$source hat denselben Tag angelegt: ein Tag mit allen Maßen, kein '
        'Konflikt', () async {
      foreignDay(id, {BodyMeasure.waist: 82.5});
      await measurements().change(_day, {BodyMeasure.hip: 98});

      await sync.synchronize(now: _now);
      await sync.synchronize(now: _now.add(const Duration(minutes: 1)));

      expect(await sync.readConflicts(), isEmpty);
      expect(await measurements().readAll(), hasLength(1));
      expect(await stored(), {BodyMeasure.waist: 82.5, BodyMeasure.hip: 98});
      expect(accepted.single['bodyMeasurementDayId'], id);
      expect(accepted.single['waistCm'], 82.5);
      expect(accepted.single['hipCm'], 98);
    });
  }

  test('zwei Geräte mit verschiedenen Werten desselben Maßes bleiben ein '
      'Konflikt', () async {
    foreignDay(bodyMeasurementDayId(_accountId, _day), {
      BodyMeasure.waist: 82.5,
    });
    await measurements().change(_day, {BodyMeasure.waist: 84});

    await sync.synchronize(now: _now);

    expect(await sync.readConflicts(), hasLength(1));
    expect(accepted, isEmpty);
  });

  test(
    'die Taille eines anderen Geräts aus dem Pull bleibt neben einer Messung '
    'aus Apple Health',
    () async {
      foreignDay(bodyMeasurementDayId(_accountId, _day), {
        BodyMeasure.waist: 82.5,
      });
      final waist = HealthWaistSync(
        platform: FakeHealthPlatform()
          ..waist = [
            WaistSample(
              uuid: 'tape-1',
              measuredAtUtc: DateTime.utc(2026, 12, 3, 7),
              centimeters: 85,
              sourceName: 'Maßband',
            ),
          ],
        measurements: measurements(),
        authorization: HealthAuthorization(
          platform: FakeHealthPlatform(),
          weightReadRequested: MemoryHealthImportAuthorizationFlag()
            ..requested = true,
        ),
        setting: MemoryHealthWeightAutoImportSetting(),
        clock: () => _now,
      );
      addTearDown(waist.dispose);
      // Vor dem Pull übernimmt die App nichts.
      expect(await waist.run(), 0);

      final phase = waist.foregroundPhase;
      final report = await sync.synchronize(now: _now);
      expect(report.pullCompleted, isTrue);
      expect(await waist.onPullCompleted(phase), 0);

      expect(await stored(), {BodyMeasure.waist: 82.5});
      expect(await store.readOutbox(), isEmpty);
    },
  );

  test('ein geleertes Maß bleibt leer, das fremd geänderte kommt an', () {
    Map<String, Object?> day(double? waist, double hip) => {
      ...BodyMeasurementDay(
        localDate: _day,
        values: {BodyMeasure.waist: ?waist, BodyMeasure.hip: hip},
      ).toJson(),
      'createdAtUtc': '2026-12-03T06:00:00Z',
      'updatedAtUtc': '2026-12-03T06:00:00Z',
    };

    final merged = threeWayMerge(
      base: day(82.5, 98),
      ours: day(null, 98),
      theirs: day(82.5, 97.5),
      aggregateType: bodyMeasurementAggregateType,
    )!;

    expect(merged['waistCm'], isNull);
    expect(merged['hipCm'], 97.5);
  });
}
