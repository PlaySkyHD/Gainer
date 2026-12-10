import 'dart:convert';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/repositories/body/body_repository.dart';
import 'package:gainer_mobile/data/repositories/health/health_authorization.dart';
import 'package:gainer_mobile/data/repositories/health/health_weight_sync.dart';
import 'package:gainer_mobile/data/repositories/sync/local_sync_store.dart';
import 'package:gainer_mobile/data/repositories/sync/sync_repository.dart';
import 'package:gainer_mobile/data/services/api/api_client.dart';
import 'package:gainer_mobile/data/services/local/local_database.dart';
import 'package:gainer_mobile/data/services/platform/platform_ports.dart';

import '../../support/fake_health_activity_platform.dart';
import '../../support/fake_health_platform.dart';

const _accountId = 'b1234567-1234-4234-8234-123456789abc';
const _clientId = 'e1234567-1234-4234-8234-123456789abc';
const _day = '2026-10-12';

String _id(int value) =>
    '00000000-0000-4000-8000-${value.toString().padLeft(12, '0')}';

final _serverId = _id(0xa00);

/// Gemeldetes Szenario aus dem Review von #786: Auf dem Server liegt für den
/// Tag ein von Hand eingegebenes Gewicht (anderes Gerät oder KI-Assistent),
/// das dieses Gerät noch nicht gezogen hat; Apple Health enthält für den Tag
/// eine Waagenmessung. Die automatische Übernahme darf den Server-Wert nicht
/// über die Tagesübernahme beim Pull ersetzen („Eingabe behalten“).
void main() {
  late HttpServer server;
  late LocalDatabase database;
  late LocalSyncStore store;
  late ApiClient api;
  late SyncRepository sync;
  late BodyRepository body;
  late List<Map<String, dynamic>> mutations;
  late FakeHealthPlatform health;
  late HealthWeightSync weight;
  late bool activeWriter;
  var counter = 0x400;
  // Der Server schreibt Dezimalwerte ohne Nachkommastellen als ganze Zahl.
  num serverCalories = 1800.0;

  Map<String, dynamic> serverBatch() => {
    'batchId': _id(0x901),
    'revision': 1,
    'originMutationId': _id(0xc01),
    'changes': [
      {
        'resourceType': 'DailyCheckIn',
        'resourceId': _serverId,
        'version': 3,
        'isTombstone': false,
        'snapshot': {
          'checkInId': _serverId,
          'localDate': _day,
          'values': {
            'weightKg': 82.0,
            'caloriesKcal': serverCalories,
            'proteinGrams': null,
            'carbohydrateGrams': null,
            'fatGrams': null,
            'steps': 4000,
            'sleepMinutes': null,
          },
          'createdAtUtc': '2026-10-12T06:00:00Z',
          'updatedAtUtc': '2026-10-12T06:00:00Z',
          'version': 3,
        },
      },
    ],
  };

  Future<void> handleMutation(HttpRequest request) async {
    final mutation = jsonDecode(
      await utf8.decoder.bind(request).join(),
    ) as Map<String, dynamic>;
    mutations.add(mutation);
    if (mutation['operation'] == 'createDailyCheckIn') {
      // Unique-Index (UserId, LocalDate): dauerhafte Ablehnung.
      request.response.statusCode = 422;
      request.response.write(
        jsonEncode({'code': 'invalid_payload', 'message': 'Invalid.'}),
      );
      return;
    }
    request.response.write(
      jsonEncode({
        'mutationId': request.uri.pathSegments.last,
        'replayed': false,
        'revision': 1 + mutations.length,
        'resources': [],
      }),
    );
  }

  void handleChanges(HttpRequest request) {
    final after = int.parse(request.uri.queryParameters['after']!);
    final batches = [if (after < 1) serverBatch()];
    request.response.write(
      jsonEncode({
        'protocolVersion': nativeSyncProtocolVersion,
        'nextCursor': batches.isEmpty ? after : 1,
        'hasMore': false,
        'batches': batches,
      }),
    );
  }

  setUp(() async {
    serverCalories = 1800.0;
    counter = 0x400;
    mutations = [];
    activeWriter = true;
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
            'registeredAtUtc': '2026-10-12T08:00:00Z',
            'lastSeenAtUtc': '2026-10-12T08:00:00Z',
          }),
        );
      } else if (path.startsWith('/api/v1/sync/mutations/')) {
        await handleMutation(request);
      } else if (path == '/api/v1/sync/changes') {
        handleChanges(request);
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
    body = BodyRepository(
      store: store,
      ids: () => _id(counter++),
      clock: () => DateTime.utc(2026, 10, 12, 9),
    );
    health = FakeHealthPlatform()
      ..bodyMass = [
        BodyMassSample(
          uuid: 'scale-1',
          measuredAtUtc: DateTime(2026, 10, 12, 7).toUtc(),
          weightKilograms: 80.4,
          sourceName: 'Waage',
        ),
      ];
    weight = HealthWeightSync(
      platform: health,
      authorization: HealthAuthorization(
        platform: health,
        weightReadRequested: MemoryHealthImportAuthorizationFlag()
          ..requested = true,
      ),
      body: body,
      setting: MemoryHealthWeightAutoImportSetting(),
      clock: () => DateTime(2026, 10, 12, 12),
    );
  });

  tearDown(() async {
    await weight.dispose();
    api.close();
    await server.close(force: true);
    await database.close();
  });

  /// Wie `AccountScope`: nach einem vollständigen Pull die Übernahme melden.
  Future<SyncRunReport> synchronize(DateTime now) async {
    final phase = weight.foregroundPhase;
    final report = await sync.synchronize(now: now);
    if (report.pullCompleted) await weight.onPullCompleted(phase);
    return report;
  }

  test('vor dem Pull übernimmt die App nichts, danach bleibt das '
      'Server-Gewicht', () async {
    // Rückkehr in die App: Kalender und Körper-Tab laden vor dem Sync.
    expect(await weight.run(), 0);
    expect(await store.readAggregates('daily-check-in'), isEmpty);

    final report = await synchronize(DateTime.utc(2026, 10, 12, 10));
    expect(report.pullCompleted, isTrue);
    expect(await weight.run(), 0);
    await synchronize(DateTime.utc(2026, 10, 12, 11));

    final value = (await body.read()).checkIns.single.value;
    expect(value.weightKg, 82);
    expect(value.caloriesKcal, 1800);
    expect(await store.readOutbox(aggregateType: 'daily-check-in'), isEmpty);
    expect(mutations, isEmpty);
    expect(health.bodyMassReads, isNotEmpty);
  });

  test('ein früher übernommener Server-Wert wird nach dem Pull durch eine '
      'neuere Messung ersetzt', () async {
    await synchronize(DateTime.utc(2026, 10, 12, 10));
    // Der Server-Wert ist selbst eine Messung des Tages aus Apple Health.
    health.bodyMass = [
      BodyMassSample(
        uuid: 'scale-0',
        measuredAtUtc: DateTime(2026, 10, 12, 6).toUtc(),
        weightKilograms: 82,
        sourceName: 'Waage',
      ),
      ...health.bodyMass,
    ];

    expect(await weight.run(), 1);

    expect((await body.read()).checkIns.single.value.weightKg, 80.4);
    final waiting = (await store.readOutbox(aggregateType: 'daily-check-in'))
        .single;
    expect(waiting.aggregateId, _serverId);
  });

  test(
    'ganzzahlige Server-Werte des Tages bleiben beim Ersetzen erhalten',
    () async {
      serverCalories = 1800;
      await synchronize(DateTime.utc(2026, 10, 12, 10));
      health.bodyMass = [
        BodyMassSample(
          uuid: 'scale-0',
          measuredAtUtc: DateTime(2026, 10, 12, 6).toUtc(),
          weightKilograms: 82,
          sourceName: 'Waage',
        ),
        ...health.bodyMass,
      ];

      expect(await weight.run(), 1);

      final value = (await body.read()).checkIns.single.value;
      expect(value.weightKg, 80.4);
      expect(value.caloriesKcal, 1800);
      expect(value.steps, 4000);
    },
  );
}
