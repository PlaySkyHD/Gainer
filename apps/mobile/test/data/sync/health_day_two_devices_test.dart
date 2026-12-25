import 'dart:convert';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/repositories/health/daily_activity_repository.dart';
import 'package:gainer_mobile/data/repositories/health/daily_recovery_repository.dart';
import 'package:gainer_mobile/data/repositories/sync/local_sync_store.dart';
import 'package:gainer_mobile/data/repositories/sync/sync_repository.dart';
import 'package:gainer_mobile/data/services/api/api_client.dart';
import 'package:gainer_mobile/data/services/local/local_database.dart';
import 'package:gainer_mobile/domain/models/health/daily_activity.dart';
import 'package:gainer_mobile/domain/models/health/daily_recovery.dart';

const _accountId = 'b1234567-1234-4234-8234-123456789abc';
const _clientId = 'e1234567-1234-4234-8234-123456789abc';
const _day = '2026-12-03';
final _now = DateTime.utc(2026, 12, 3, 10);

String _id(int value) =>
    '00000000-0000-4000-8000-${value.toString().padLeft(12, '0')}';

/// Zwei Geräte desselben Kontos legen denselben Tag aus Apple Health an. Beide
/// bilden dieselbe ID, das zweite trifft auf Version 1 des ersten.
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

  void foreignDay(String type, String idField, Map<String, Object?> values) {
    final id = type == 'DailyRecoveryDay'
        ? dailyRecoveryDayId(_accountId, _day)
        : dailyActivityDayId(_accountId, _day);
    serverChange = {
      'resourceType': type,
      'resourceId': id,
      'version': 1,
      'isTombstone': false,
      'snapshot': {
        idField: id,
        'localDate': _day,
        ...values,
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

  DailyRecoveryRepository recovery() =>
      DailyRecoveryRepository(store: store, ids: ids, clock: () => _now);

  void sleepOnServer() => foreignDay('DailyRecoveryDay', 'dailyRecoveryDayId', {
    'sleepMinutes': 455,
    'restingHeartRateBpm': null,
    'hrvSdnnMs': null,
  });

  test('Schlaf vom ersten und Ruhepuls vom zweiten Gerät ergeben einen Tag '
      'ohne Konflikt', () async {
    sleepOnServer();
    await recovery().save(
      DailyRecoveryDay(localDate: _day, restingHeartRateBpm: 56),
    );

    await sync.synchronize(now: _now);
    await sync.synchronize(now: _now.add(const Duration(minutes: 1)));

    expect(await sync.readConflicts(), isEmpty);
    expect(
      await recovery().read(_day),
      DailyRecoveryDay(
        localDate: _day,
        sleepMinutes: 455,
        restingHeartRateBpm: 56,
      ),
    );
    expect(accepted.single['sleepMinutes'], 455);
    expect(accepted.single['restingHeartRateBpm'], 56);
  });

  test('verschiedene Werte desselben Felds bleiben ein Konflikt', () async {
    sleepOnServer();
    await recovery().save(DailyRecoveryDay(localDate: _day, sleepMinutes: 440));

    await sync.synchronize(now: _now);

    expect(await sync.readConflicts(), hasLength(1));
    expect(accepted, isEmpty);
  });

  test('die Tagesaktivität ergänzt sich ebenso', () async {
    foreignDay('DailyActivityDay', 'dailyActivityDayId', {
      'steps': 8000,
      'activeEnergyKcal': null,
    });
    final activity = DailyActivityRepository(
      store: store,
      ids: ids,
      clock: () => _now,
    );
    await activity.save(
      DailyActivityDay(localDate: _day, activeEnergyKcal: 300),
    );

    await sync.synchronize(now: _now);
    await sync.synchronize(now: _now.add(const Duration(minutes: 1)));

    expect(await sync.readConflicts(), isEmpty);
    expect(
      await activity.read(_day),
      DailyActivityDay(localDate: _day, steps: 8000, activeEnergyKcal: 300),
    );
  });
}
