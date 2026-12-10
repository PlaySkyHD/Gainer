import 'dart:convert';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/repositories/nutrition/nutrition_repository.dart';
import 'package:gainer_mobile/data/repositories/nutrition/saved_food_repository.dart'
    show savedFoodAggregateType;
import 'package:gainer_mobile/data/repositories/sync/local_sync_store.dart';
import 'package:gainer_mobile/data/repositories/sync/sync_repository.dart';
import 'package:gainer_mobile/data/services/api/api_client.dart';
import 'package:gainer_mobile/data/services/local/local_database.dart';
import 'package:gainer_mobile/domain/models/nutrition/nutrition.dart';

const _accountId = 'c1234567-1234-4234-8234-123456789abc';
const _clientId = 'd1234567-1234-4234-8234-123456789abc';
const _barcode = '4006040000001';

String _id(int value) =>
    '00000000-0000-4000-8000-${value.toString().padLeft(12, '0')}';

/// Gespeicherte Lebensmittel gegen einen Fake-Server: offline anlegen und
/// später senden, Barcode-Konflikt als erzwingbaren Konflikt halten, fremde
/// Stände (z. B. vom Assistenten) übernehmen.
void main() {
  late HttpServer server;
  late LocalDatabase database;
  late LocalSyncStore store;
  late ApiClient api;
  late SyncRepository sync;
  late NutritionRepository nutrition;
  late List<Map<String, dynamic>> mutations;
  late List<String> mutationIds;
  late List<Map<String, dynamic>> pullBatches;
  late List<String?> pullProtocols;
  Map<String, Object?>? rejection;
  var rejectOnce = false;
  var counter = 0x500;

  setUp(() async {
    counter = 0x500;
    mutations = [];
    mutationIds = [];
    pullBatches = [];
    pullProtocols = [];
    rejection = null;
    rejectOnce = false;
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
            'isActiveWriter': true,
            'registeredAtUtc': '2026-12-10T08:00:00Z',
            'lastSeenAtUtc': '2026-12-10T08:00:00Z',
          }),
        );
      } else if (path.startsWith('/api/v1/sync/mutations/')) {
        mutations.add(
          jsonDecode(await utf8.decoder.bind(request).join())
              as Map<String, dynamic>,
        );
        mutationIds.add(path.split('/').last);
        if (rejection case final problem?) {
          if (rejectOnce) rejection = null;
          request.response.statusCode = 409;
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
    nutrition = NutritionRepository(
      store: store,
      ids: () => _id(counter++),
      clock: () => DateTime.utc(2026, 12, 10, 9),
    );
  });

  tearDown(() async {
    api.close();
    await server.close(force: true);
    await database.close();
  });

  Map<String, dynamic> snapshot(
    String id,
    String name,
    int version, {
    String category = 'DairyEggs',
    String status = 'Active',
  }) => {
    'savedFoodId': id,
    'origin': 'OpenFoodFacts',
    'sourceProvider': 'Open Food Facts',
    'sourceCode': null,
    'sourceRetrievedAtUtc': '2026-12-01T08:30:00Z',
    'valuesEditedByUser': false,
    'name': name,
    'brand': null,
    'category': category,
    'per100Grams': {
      'kilocalories': 63.0,
      'proteinGrams': 11.0,
      'carbohydrateGrams': 4.0,
      'fatGrams': 0.2,
      'saltGrams': null,
      'fiberGrams': null,
      'caffeineMilligrams': null,
    },
    'portions': [
      {'label': 'Becher', 'grams': 150.0},
    ],
    'barcodes': [_barcode],
    'status': status,
    'createdAtUtc': '2026-12-10T09:00:00Z',
    'updatedAtUtc': '2026-12-10T09:00:00Z',
    'version': version,
  };

  Map<String, dynamic> batch(
    int revision,
    Map<String, dynamic> food, {
    String? origin,
  }) => {
    'batchId': _id(0x900 + revision),
    'revision': revision,
    'originMutationId': origin ?? _id(0xc00 + revision),
    'changes': [
      {
        'resourceType': 'SavedFood',
        'resourceId': food['savedFoodId'],
        'version': food['version'],
        'isTombstone': false,
        'snapshot': food,
      },
    ],
  };

  SavedFood skyr(String name) => SavedFood(
    name: name,
    category: SavedFoodCategory.dairyEggs,
    per100Grams: const NutritionTotals(kilocalories: 63, proteinGrams: 11),
    barcodes: const [_barcode],
  );

  test('offline gespeichert, später gesendet und bestätigt', () async {
    final foodId = await nutrition.saveSavedFood(skyr('Skyr'));
    await nutrition.saveSavedFood(skyr('Skyr Natur'), id: foodId);
    final waiting = (await store.readOutbox()).single;
    final confirmed = {
      ...snapshot(foodId, 'Skyr Natur', 1),
      'origin': 'Own',
      'sourceProvider': null,
      'sourceRetrievedAtUtc': null,
    };
    pullBatches = [batch(1, confirmed, origin: waiting.mutationId)];

    final report = await sync.synchronize(now: DateTime.utc(2026, 12, 10, 9));

    expect(report.pushed, 1);
    expect(pullProtocols, everyElement('$nativeSyncProtocolVersion'));
    expect(mutations.single['operation'], 'saveSavedFood');
    expect(mutations.single['resources'], [
      {'resourceType': 'SavedFood', 'resourceId': foodId, 'baseVersion': 0},
    ]);
    final payload = mutations.single['payload'] as Map<String, dynamic>;
    expect(payload['savedFoodId'], foodId);
    expect(payload['name'], 'Skyr Natur');
    expect(payload['origin'], 'Own');
    expect(payload.containsKey('status'), isFalse);
    final envelope = await store.readAggregate(savedFoodAggregateType, foodId);
    expect(envelope!.serverVersion, 1);
    expect(await store.readOutbox(), isEmpty);

    await nutrition.archiveSavedFood(foodId);
    await sync.synchronize(now: DateTime.utc(2026, 12, 10, 10));
    expect(mutations.last['operation'], 'archiveSavedFood');
    expect(mutations.last['payload'], {
      'savedFoodId': foodId,
      'baseVersion': 1,
    });
  });

  test('ein vergebener Barcode bleibt als erzwingbarer Konflikt', () async {
    final foodId = await nutrition.saveSavedFood(skyr('Skyr'));
    final other = _id(0xabc);
    rejection = {
      'title': 'Barcode taken',
      'status': 409,
      'code': 'saved_food_barcode_taken',
      'savedFoodId': other,
      'name': 'Skyr vom Assistenten',
    };

    await sync.synchronize(now: DateTime.utc(2026, 12, 10, 9));

    final conflict = (await sync.readConflicts()).single;
    expect(conflict.code, 'saved_food_barcode_taken');
    expect(conflict.aggregateId, foodId);
    expect(
      conflict.detail,
      allOf(
        containsPair('savedFoodId', other),
        containsPair('name', 'Skyr vom Assistenten'),
      ),
    );
    // Nichts wird verworfen: Der lokale Stand bleibt sichtbar.
    expect((await nutrition.listSavedFoods()).single.value.name, 'Skyr');
    final info = (await sync.readConflictResourceInfos())[conflict.conflictId]!;
    expect(info.title, 'Skyr');
    expect(info.canForceLocal, isTrue);

    rejection = null;
    final replacement = _id(0xdef);
    await sync.forceLocalState(
      conflictId: conflict.conflictId,
      replacementMutationId: replacement,
      createdAtUtc: DateTime.utc(2026, 12, 10, 10),
    );
    await sync.synchronize(now: DateTime.utc(2026, 12, 10, 10));

    expect(await sync.readConflicts(), isEmpty);
    expect(mutations.last['operation'], 'saveSavedFood');
    expect(mutations.last['payload'], containsPair('name', 'Skyr'));
    expect(mutations.last['payload'], containsPair('baseVersion', 0));
  });

  /// Hält den ersten gesendeten Eintrag als Barcode-Konflikt, erzwingt den
  /// lokalen Stand und liefert die danach gesendeten Mutationen. [confirm]
  /// ist der Stand, den der Server für den Ersatz bestätigt.
  Future<List<Map<String, dynamic>>> forceAfterBarcodeConflict(
    Map<String, dynamic> confirm,
  ) async {
    rejection = {
      'title': 'Barcode taken',
      'status': 409,
      'code': 'saved_food_barcode_taken',
      'savedFoodId': _id(0xabc),
      'name': 'Skyr vom Assistenten',
    };
    await sync.synchronize(now: DateTime.utc(2026, 12, 10, 10));
    final conflict = (await sync.readConflicts()).single;
    rejection = null;
    final replacement = _id(0xdef);
    await sync.forceLocalState(
      conflictId: conflict.conflictId,
      replacementMutationId: replacement,
      createdAtUtc: DateTime.utc(2026, 12, 10, 11),
    );
    final sent = mutations.length;
    pullBatches = [
      ...pullBatches,
      batch(confirm['version'] as int, confirm, origin: replacement),
    ];
    await sync.synchronize(now: DateTime.utc(2026, 12, 10, 11));
    await sync.synchronize(now: DateTime.utc(2026, 12, 10, 12));
    expect(await sync.readConflicts(), isEmpty);
    return mutations.skip(sent).toList();
  }

  test('Erzwingen sendet wartende Änderungen vor dem Archivieren', () async {
    final foodId = _id(0x777);
    pullBatches = [batch(1, snapshot(foodId, 'Skyr', 1))];
    await sync.synchronize(now: DateTime.utc(2026, 12, 10, 9));
    // Offline umbenannt und danach archiviert: zwei wartende Einträge.
    await nutrition.saveSavedFood(skyr('Skyr Natur'), id: foodId);
    await nutrition.archiveSavedFood(foodId);
    expect(await store.readOutbox(), hasLength(2));

    final forced = await forceAfterBarcodeConflict(
      snapshot(foodId, 'Skyr Natur', 2),
    );

    expect(
      [for (final mutation in forced) mutation['operation']],
      ['saveSavedFood', 'archiveSavedFood'],
    );
    expect(
      forced.first['payload'],
      allOf(containsPair('name', 'Skyr Natur'), containsPair('baseVersion', 1)),
    );
    expect(forced.last['payload'], {'savedFoodId': foodId, 'baseVersion': 2});
  });

  test('Erzwingen legt ein nie gesendetes archiviertes zuerst an', () async {
    final foodId = await nutrition.saveSavedFood(skyr('Skyr'));
    await nutrition.archiveSavedFood(foodId);
    expect(await store.readOutbox(), hasLength(2));

    final forced = await forceAfterBarcodeConflict({
      ...snapshot(foodId, 'Skyr', 1),
      'origin': 'Own',
      'sourceProvider': null,
      'sourceRetrievedAtUtc': null,
    });

    expect(
      [for (final mutation in forced) mutation['operation']],
      ['saveSavedFood', 'archiveSavedFood'],
    );
    expect(
      forced.first['payload'],
      allOf(containsPair('name', 'Skyr'), containsPair('baseVersion', 0)),
    );
    expect(forced.last['payload'], {'savedFoodId': foodId, 'baseVersion': 1});
  });

  test('ein Stand vom Assistenten erscheint in der Liste', () async {
    final foodId = _id(0x777);
    pullBatches = [batch(1, snapshot(foodId, 'Skyr Natur', 1))];

    await sync.synchronize(now: DateTime.utc(2026, 12, 10, 9));

    final food = (await nutrition.listSavedFoods()).single;
    expect(food.id, foodId);
    expect(food.value.name, 'Skyr Natur');
    expect(food.value.origin, SavedFoodOrigin.openFoodFacts);
    expect((await nutrition.findSavedFoodByBarcode(_barcode))?.id, foodId);
    final working =
        (await store.readAggregate(
              savedFoodAggregateType,
              foodId,
            ))!.workingCopy!
            as Map;
    expect(working.containsKey('savedFoodId'), isFalse);
    expect(working.containsKey('version'), isFalse);

    // Wartende eigene Änderung und fremde Änderung gehen zusammen.
    await nutrition.saveSavedFood(
      SavedFood(
        name: 'Skyr Natur',
        category: SavedFoodCategory.dairyEggs,
        per100Grams: const NutritionTotals(
          kilocalories: 63,
          proteinGrams: 11,
          carbohydrateGrams: 4,
          fatGrams: 0.2,
        ),
        portions: const [SavedFoodPortion(label: 'Löffel', grams: 15)],
        barcodes: const [_barcode],
      ),
      id: foodId,
    );
    pullBatches = [
      ...pullBatches,
      batch(2, snapshot(foodId, 'Skyr Vanille', 2)),
    ];
    rejection = {'title': 'Stale', 'status': 409, 'code': 'stale_base_version'};
    await sync.synchronize(now: DateTime.utc(2026, 12, 10, 10));

    final merged = (await nutrition.listSavedFoods()).single.value;
    expect(merged.name, 'Skyr Vanille');
    expect(merged.portions.single.label, 'Löffel');
  });

  /// Offline Portion geändert und danach archiviert, während eine fremde
  /// Seite [theirs] als Version 2 schreibt. Liefert die nach der abgelehnten
  /// Basis gesendeten Mutationen, nachdem der Server den gesendeten Stand als
  /// Version 3 bestätigt hat.
  Future<List<Map<String, dynamic>>> mergeAfterEditAndArchive(
    String foodId,
    Map<String, dynamic> theirs,
  ) async {
    pullBatches = [batch(1, snapshot(foodId, 'Skyr', 1))];
    await sync.synchronize(now: DateTime.utc(2026, 12, 10, 9));
    await nutrition.saveSavedFood(
      SavedFood(
        name: 'Skyr',
        category: SavedFoodCategory.dairyEggs,
        per100Grams: const NutritionTotals(
          kilocalories: 63,
          proteinGrams: 11,
          carbohydrateGrams: 4,
          fatGrams: 0.2,
        ),
        portions: const [SavedFoodPortion(label: 'Löffel', grams: 15)],
        barcodes: const [_barcode],
      ),
      id: foodId,
    );
    await nutrition.archiveSavedFood(foodId);
    expect(await store.readOutbox(), hasLength(2));
    pullBatches = [...pullBatches, batch(2, theirs)];
    rejection = {'title': 'Stale', 'status': 409, 'code': 'stale_base_version'};
    rejectOnce = true;
    await sync.synchronize(now: DateTime.utc(2026, 12, 10, 10));
    await sync.synchronize(now: DateTime.utc(2026, 12, 10, 11));
    expect(mutations.first['payload'], containsPair('baseVersion', 1));
    final saved = mutations.indexed
        .skip(1)
        .where((entry) => entry.$2['operation'] == 'saveSavedFood');
    if (saved.isNotEmpty) {
      pullBatches = [
        ...pullBatches,
        batch(3, {
          ...snapshot(foodId, theirs['name'] as String, 3),
          'portions': [
            {'label': 'Löffel', 'grams': 15.0},
          ],
        }, origin: mutationIds[saved.first.$1]),
      ];
    }
    await sync.synchronize(now: DateTime.utc(2026, 12, 10, 12));
    await sync.synchronize(now: DateTime.utc(2026, 12, 10, 13));
    expect(await sync.readConflicts(), isEmpty);
    return mutations.skip(1).toList();
  }

  test('fremde Änderung gegen Ändern und Archivieren sendet beides', () async {
    final foodId = _id(0x777);

    final sent = await mergeAfterEditAndArchive(
      foodId,
      snapshot(foodId, 'Skyr Vanille', 2),
    );

    expect(
      [for (final mutation in sent) mutation['operation']],
      ['saveSavedFood', 'archiveSavedFood'],
      reason: 'Die Portion muss vor dem Archivieren beim Server ankommen.',
    );
    expect(
      sent.first['payload'],
      allOf(
        containsPair('name', 'Skyr Vanille'),
        containsPair('baseVersion', 2),
        containsPair('portions', [
          {'label': 'Löffel', 'grams': 15.0},
        ]),
      ),
    );
    expect(sent.last['payload'], {'savedFoodId': foodId, 'baseVersion': 3});
  });

  test(
    'fremdes Archivieren gegen Ändern und Archivieren sendet beides',
    () async {
      final foodId = _id(0x778);

      final sent = await mergeAfterEditAndArchive(
        foodId,
        snapshot(foodId, 'Skyr', 2, status: 'Archived'),
      );

      expect(
        [for (final mutation in sent) mutation['operation']],
        ['saveSavedFood', 'archiveSavedFood'],
        reason:
            'Die Portion darf beim schon archivierten nicht verloren gehen.',
      );
      expect(sent.first['payload'], containsPair('baseVersion', 2));
      expect(sent.last['payload'], {'savedFoodId': foodId, 'baseVersion': 3});
    },
  );

  test('eine unbekannte Kategorie verlangt ein Update', () async {
    pullBatches = [
      batch(1, snapshot(_id(0x778), 'Skyr', 1, category: 'Frozen')),
    ];

    final report = await sync.synchronize(now: DateTime.utc(2026, 12, 10, 9));

    expect(report.state, SyncRunState.upgradeRequired);
    expect(await nutrition.listSavedFoods(), isEmpty);
  });
}
