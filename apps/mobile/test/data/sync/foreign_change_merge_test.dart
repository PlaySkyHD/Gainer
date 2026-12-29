import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/models/local/local_mutation.dart';
import 'package:gainer_mobile/data/repositories/nutrition/nutrition_repository.dart';
import 'package:gainer_mobile/data/repositories/nutrition/water_intake_repository.dart';
import 'package:gainer_mobile/data/repositories/sync/local_sync_store.dart';
import 'package:gainer_mobile/data/repositories/sync/sync_repository.dart';
import 'package:gainer_mobile/data/repositories/training/api_exercise_catalog_provider.dart';
import 'package:gainer_mobile/data/repositories/training/training_log_repository.dart';
import 'package:gainer_mobile/data/services/api/api_client.dart';
import 'package:gainer_mobile/data/services/local/local_database.dart';
import 'package:gainer_mobile/domain/models/nutrition/nutrition.dart';
import 'package:gainer_mobile/domain/models/training/exercise_catalog_model.dart';
import 'package:gainer_mobile/domain/models/training/workout_model.dart';

const _accountId = 'b1234567-1234-4234-8234-123456789abc';
const _clientId = 'e1234567-1234-4234-8234-123456789abc';
const _day = '2026-11-30';

String _id(int value) =>
    '00000000-0000-4000-8000-${value.toString().padLeft(12, '0')}';

final _dayId = _id(0xa00);
final _oatsId = _id(0xa01);
final _skyrId = _id(0xa02);
final _bananaId = _id(0xb01);

/// Eintrag im Serverstand.
Map<String, Object?> _serverEntry(
  String id,
  String name, {
  int position = 0,
  num amount = 100,
  num kcal = 100,
}) => {
  'entryId': id,
  'meal': 'Breakfast',
  'position': position,
  'productName': name,
  'brand': null,
  'amountGrams': amount,
  'totals': {'kilocalories': kcal * amount / 100},
  'per100Grams': {'kilocalories': kcal},
  'source': null,
  'portion': null,
};

Map<String, Object?> _serverDay(
  List<Map<String, Object?>> entries,
  int version,
) => {
  'nutritionDayId': _dayId,
  'localDate': _day,
  'entries': entries,
  'totals': {'kilocalories': 0},
  'createdAtUtc': '2026-11-30T06:00:00Z',
  'updatedAtUtc': '2026-11-30T0$version:00:00Z',
  'version': version,
};

/// ID, unter der der Assistent einen Wassertag anlegt: nicht die feste ID, die
/// die Geräte des Kontos bilden.
String _assistantWaterDayId(String day) => waterIntakeDayId(_clientId, day);

/// Wassertag im Serverstand, ohne [id] unter der festen ID der Geräte.
Map<String, Object?> _serverWaterDay(
  int amountMl,
  int version, {
  String day = _day,
  String? id,
}) => {
  'waterIntakeDayId': id ?? waterIntakeDayId(_accountId, day),
  'localDate': day,
  'amountMl': amountMl,
  'createdAtUtc': '2026-11-30T06:00:00Z',
  'updatedAtUtc': '2026-11-30T0$version:00:00Z',
  'version': version,
};

final _planId = _id(0xc00);
const _bench = '00000000-0000-4000-8000-0000000000e1';

/// Plan im Serverstand; Einträge mit ID und Arbeitssätzen.
Map<String, Object?> _serverPlan(
  String name,
  List<(String, int)> entries,
  int version, {
  bool archived = false,
  Object? target,
}) => {
  'planId': _planId,
  'name': name,
  'notes': null,
  'previousValueSource': 'exercise',
  'entries': [
    for (final (id, workingSets) in entries)
      {
        'entryId': id,
        'exerciseId': _bench,
        'warmupSets': 0,
        'workingSets': workingSets,
        'notes': null,
        'supersetId': null,
        'repetitionTarget': target,
      },
  ],
  'sortOrder': 0,
  'isArchived': archived,
  'createdAtUtc': '2026-11-30T06:00:00Z',
  'updatedAtUtc': '2026-11-30T0$version:00:00Z',
  'version': version,
};

class _Catalog implements ExerciseCatalogProvider {
  @override
  bool get lastLoadWasStale => false;

  @override
  Future<BaseCatalog> loadBaseCatalog() async => const BaseCatalog(
    exercises: [
      CatalogExercise(
        id: _bench,
        name: 'Bankdrücken',
        exerciseType: ExerciseKind.strength,
        isBase: true,
      ),
    ],
  );
}

/// Der Assistent schreibt am Server; das Telefon hat offline geändert. Der
/// Server lehnt den Push mit `stale_base_version` ohne Version ab, weil die
/// neuere Version fremd ist; der Pull führt beide Stände zusammen und der
/// Lauf sendet sie in einer zweiten Runde (Spec `offline-sync`, „Fremde
/// Änderungen zusammenführen“).
void main() {
  late HttpServer server;
  late LocalDatabase database;
  late LocalSyncStore store;
  late ApiClient api;
  late SyncRepository sync;
  late NutritionRepository nutrition;
  late WaterIntakeRepository water;
  late TrainingLogRepository training;

  /// Jeder PUT, auch abgelehnte.
  late List<Map<String, dynamic>> pushes;
  late List<Map<String, dynamic>> feed;

  /// So viele Pushes lehnt der Server noch mit `stale_base_version` ab.
  late int staleRejections;

  /// So viele Pushes speichert der Server, die Antwort geht aber verloren
  /// (503, die App versucht es später erneut).
  late int lostResponses;

  /// False: Das Gerät zieht nur, seine Änderungen warten weiter.
  late bool isActiveWriter;

  /// Läuft, während der Server einen Push bearbeitet.
  Future<void> Function()? duringPush;

  /// Serverstand nach einem angenommenen Push (eigener Batch).
  late Map<String, Object?> Function(Map<String, dynamic> payload, int version)
  acceptedSnapshot;
  late String acceptedResourceType;

  /// ID, unter der die Gegenseite einen Wassertag führt.
  late String Function(String day) foreignWaterDayId;
  var counter = 0x400;

  void addBatch({
    required String resourceType,
    required String resourceId,
    required int version,
    required Map<String, Object?> snapshot,
    String? origin,
  }) {
    final revision = feed.length + 1;
    feed.add({
      'batchId': _id(0x900 + revision),
      'revision': revision,
      'originMutationId': origin,
      'changes': [
        {
          'resourceType': resourceType,
          'resourceId': resourceId,
          'version': version,
          'isTombstone': false,
          'snapshot': snapshot,
        },
      ],
    });
  }

  Future<void> handleMutation(HttpRequest request) async {
    final mutationId = request.uri.pathSegments.last;
    final body = jsonDecode(
      await utf8.decoder.bind(request).join(),
    ) as Map<String, dynamic>;
    pushes.add(body);
    await duringPush?.call();
    final payload = body['payload'] as Map<String, dynamic>;
    if (staleRejections > 0) {
      staleRejections--;
      final waterDayId = payload['waterIntakeDayId'];
      final isSecondWaterDay =
          waterDayId != null &&
          waterDayId != foreignWaterDayId(payload['localDate'] as String);
      // Fremde neuere Version: Der Server nennt sie nicht.
      request.response.statusCode = isSecondWaterDay ? 422 : 409;
      request.response.write(
        jsonEncode({
          'code': isSecondWaterDay ? 'water_day_exists' : 'stale_base_version',
          'message': 'The resource changed.',
        }),
      );
      return;
    }
    final resource = (body['resources'] as List).single as Map;
    final version = (resource['baseVersion'] as int) + 1;
    addBatch(
      resourceType: acceptedResourceType,
      resourceId: resource['resourceId'] as String,
      version: version,
      snapshot: acceptedSnapshot(payload, version),
      origin: mutationId,
    );
    if (lostResponses > 0) {
      lostResponses--;
      request.response.statusCode = 503;
      request.response.write(
        jsonEncode({
          'code': 'temporary_unavailable',
          'message': 'Retry later.',
        }),
      );
      return;
    }
    request.response.write(
      jsonEncode({
        'mutationId': mutationId,
        'replayed': false,
        'revision': feed.length,
        'resources': [],
      }),
    );
  }

  void handleChanges(HttpRequest request) {
    final after = int.parse(request.uri.queryParameters['after']!);
    final batches = [
      for (final batch in feed)
        if ((batch['revision'] as int) > after) batch,
    ];
    request.response.write(
      jsonEncode({
        'protocolVersion': int.parse(
          request.uri.queryParameters['protocolVersion']!,
        ),
        'nextCursor': batches.isEmpty ? after : batches.last['revision'],
        'hasMore': false,
        'batches': batches,
      }),
    );
  }

  setUp(() async {
    counter = 0x400;
    pushes = [];
    feed = [];
    staleRejections = 0;
    lostResponses = 0;
    isActiveWriter = true;
    duringPush = null;
    acceptedResourceType = 'NutritionDay';
    foreignWaterDayId = (day) => waterIntakeDayId(_accountId, day);
    acceptedSnapshot = (payload, version) => _serverDay([
      for (final entry in payload['entries'] as List)
        _serverEntry(
          (entry as Map)['entryId'] as String,
          entry['productName'] as String,
          position: entry['position'] as int,
          amount: entry['amountGrams'] as num,
          kcal: entry['kilocaloriesPer100Grams'] as num,
        ),
    ], version);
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
            'isActiveWriter': isActiveWriter,
            'registeredAtUtc': '2026-11-30T08:00:00Z',
            'lastSeenAtUtc': '2026-11-30T08:00:00Z',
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
    String ids() => _id(counter++);
    DateTime clock() => DateTime.utc(2026, 11, 30, 9);
    nutrition = NutritionRepository(store: store, ids: ids, clock: clock);
    water = WaterIntakeRepository(store: store, ids: ids, clock: clock);
    training = TrainingLogRepository(
      store: store,
      catalog: _Catalog(),
      ids: ids,
      clock: clock,
    );
  });

  tearDown(() async {
    api.close();
    await server.close(force: true);
    await database.close();
  });

  /// Der Tag liegt auf dem Server in Version 3 und ist gezogen.
  Future<void> seedDay(List<Map<String, Object?>> entries) async {
    addBatch(
      resourceType: 'NutritionDay',
      resourceId: _dayId,
      version: 3,
      snapshot: _serverDay(entries, 3),
    );
    await sync.synchronize(now: DateTime.utc(2026, 11, 30, 9));
    expect(
      (await store.readAggregate('nutrition-day', _dayId))?.serverVersion,
      3,
    );
  }

  NutritionEntry localEntry(
    String id,
    String name, {
    int position = 0,
    num amount = 100,
  }) => NutritionEntry.fromJson({
    ..._serverEntry(id, name, position: position, amount: amount),
  });

  List<String> names(Object? entries) => [
    for (final entry in entries! as List) (entry as Map)['productName'],
  ];

  test(
    'Assistent und Telefon am selben Tag: beide Einträge, kein Konflikt',
    () async {
      await seedDay([_serverEntry(_oatsId, 'Haferflocken')]);
      // Offline: Banane auf Basis 3.
      await nutrition.saveEntry(_day, localEntry(_bananaId, 'Banane'));
      final offline = (await store.readOutbox()).single;
      expect(offline.baseVersion, 3);
      // Der Assistent hängt Skyr an (Version 4, ohne Ursprungsmutation).
      addBatch(
        resourceType: 'NutritionDay',
        resourceId: _dayId,
        version: 4,
        snapshot: _serverDay([
          _serverEntry(_oatsId, 'Haferflocken'),
          _serverEntry(_skyrId, 'Skyr', position: 1, kcal: 60),
        ], 4),
      );
      staleRejections = 1;

      final report = await sync.synchronize(
        now: DateTime.utc(2026, 11, 30, 10),
      );

      expect(pushes, hasLength(2));
      expect((pushes.first['payload'] as Map)['baseVersion'], 3);
      final second = pushes.last['payload'] as Map;
      expect(second['baseVersion'], 4);
      expect(
        names(second['entries']),
        unorderedEquals(['Haferflocken', 'Skyr', 'Banane']),
      );
      final positions = [
        for (final entry in second['entries'] as List)
          (entry as Map)['position'],
      ];
      expect(positions.toSet(), hasLength(3));
      expect(report.pushed, 1);
      expect(await sync.readConflicts(), isEmpty);
      expect(await store.readOutbox(), isEmpty);
      final local = await store.readAggregate('nutrition-day', _dayId);
      expect(local!.serverVersion, 5);
      expect(
        names((local.workingCopy! as Map)['entries']),
        unorderedEquals(['Haferflocken', 'Skyr', 'Banane']),
      );
      final day = (await nutrition.read(_day)).day;
      expect(day.entries.map((entry) => entry.productName).toSet(), {
        'Haferflocken',
        'Skyr',
        'Banane',
      });
    },
  );

  test('derselbe Eintrag verschieden geändert bleibt ein Konflikt', () async {
    await seedDay([_serverEntry(_skyrId, 'Skyr', amount: 200)]);
    await nutrition.saveEntry(_day, localEntry(_skyrId, 'Skyr', amount: 150));
    addBatch(
      resourceType: 'NutritionDay',
      resourceId: _dayId,
      version: 4,
      snapshot: _serverDay([_serverEntry(_skyrId, 'Skyr', amount: 250)], 4),
    );
    staleRejections = 1;

    await sync.synchronize(now: DateTime.utc(2026, 11, 30, 10));

    expect(pushes, hasLength(1));
    final conflict = (await sync.readConflicts()).single;
    expect(conflict.code, 'stale_base_version');
    final waiting = (await store.readOutbox()).single;
    expect(waiting.status, LocalMutationStatus.conflict);
    expect(waiting.baseVersion, 3);
    // Nichts geht still verloren: lokal 150 g, auf dem Server 250 g.
    final local = await store.readAggregate('nutrition-day', _dayId);
    Object? amount(Object? day) =>
        (((day! as Map)['entries'] as List).single as Map)['amountGrams'];
    expect(amount(local!.workingCopy), 150);
    expect(amount(local.serverSnapshot), 250);
    expect(local.serverVersion, 4);
  });

  test('Wasser von beiden Seiten: 1.000 + 250 lokal + 500 fremd', () async {
    final waterId = waterIntakeDayId(_accountId, _day);
    acceptedResourceType = 'WaterIntakeDay';
    acceptedSnapshot = (payload, version) =>
        _serverWaterDay(payload['amountMl'] as int, version);
    addBatch(
      resourceType: 'WaterIntakeDay',
      resourceId: waterId,
      version: 1,
      snapshot: _serverWaterDay(1000, 1),
    );
    await sync.synchronize(now: DateTime.utc(2026, 11, 30, 9));
    expect(await water.read(_day), 1000);

    await water.add(_day, 250);
    addBatch(
      resourceType: 'WaterIntakeDay',
      resourceId: waterId,
      version: 2,
      snapshot: _serverWaterDay(1500, 2),
    );
    staleRejections = 1;

    await sync.synchronize(now: DateTime.utc(2026, 11, 30, 10));

    expect(pushes, hasLength(2));
    expect(pushes.last['payload'], {
      'waterIntakeDayId': waterId,
      'localDate': _day,
      'baseVersion': 2,
      'amountMl': 1750,
    });
    expect(await sync.readConflicts(), isEmpty);
    expect(await store.readOutbox(), isEmpty);
    expect(await water.read(_day), 1750);
  });

  /// Der Server nimmt Wassermengen an und liefert sie als eigenen Batch.
  void acceptWater() {
    acceptedResourceType = 'WaterIntakeDay';
    acceptedSnapshot = (payload, version) => _serverWaterDay(
      payload['amountMl'] as int,
      version,
      day: payload['localDate'] as String,
      id: payload['waterIntakeDayId'] as String,
    );
  }

  /// Die Gegenseite setzt den Wassertag auf dem Server auf [amountMl].
  void foreignWater(int amountMl, int version, {String day = _day}) => addBatch(
    resourceType: 'WaterIntakeDay',
    resourceId: foreignWaterDayId(day),
    version: version,
    snapshot: _serverWaterDay(
      amountMl,
      version,
      day: day,
      id: foreignWaterDayId(day),
    ),
    origin: _id(0xd00000 + feed.length),
  );

  /// Dieses Gerät legt den heutigen Wassertag mit [change] offline an, die
  /// Gegenseite hat ihn schon mit den Ständen [foreignMl] geschrieben. Erwartet
  /// [expectedMl] auf beiden Seiten ohne Konflikt, auch nach einem weiteren
  /// Lauf.
  Future<void> expectNewWaterDay({
    required List<int> foreignMl,
    required Future<void> Function() change,
    required int expectedMl,
  }) async {
    acceptWater();
    await change();
    for (final (index, amountMl) in foreignMl.indexed) {
      foreignWater(amountMl, index + 1);
    }
    staleRejections = 1;

    for (final hour in [10, 11]) {
      await sync.synchronize(now: DateTime.utc(2026, 11, 30, hour));

      expect(await sync.readConflicts(), isEmpty);
      expect(await store.readOutbox(), isEmpty);
      expect(await water.read(_day), expectedMl);
      expect(pushes, hasLength(2));
      expect(pushes.last['payload'], {
        'waterIntakeDayId': foreignWaterDayId(_day),
        'localDate': _day,
        'baseVersion': foreignMl.length,
        'amountMl': expectedMl,
      });
    }
  }

  test('neuer Wassertag auf zwei Geräten: Zugaben werden addiert', () async {
    await expectNewWaterDay(
      foreignMl: [500],
      change: () => water.add(_day, 250),
      expectedMl: 750,
    );
  });

  test('neuer Wassertag auf zwei Geräten: die gesetzte Menge gilt', () async {
    await expectNewWaterDay(
      foreignMl: [500],
      change: () => water.setAmount(_day, 300),
      expectedMl: 300,
    );
  });

  test('neuer Wassertag auf zwei Geräten: höchstens 10.000 ml', () async {
    await expectNewWaterDay(
      foreignMl: [9900],
      change: () => water.add(_day, 250),
      expectedMl: 10000,
    );
  });

  test('neuer Wassertag: die gesetzte Menge gilt auch, wenn das erste Gerät '
      'mehrmals geschrieben hat und einmal dieselbe Menge hatte', () async {
    await expectNewWaterDay(
      foreignMl: [300, 800],
      change: () => water.setAmount(_day, 300),
      expectedMl: 300,
    );
  });

  for (final (foreignMl, setMl, expectedMl) in [
    ([500, 800], 300, 300),
    ([300, 800], 300, 300),
    ([9900, 500], null, 750),
  ]) {
    test('neuer Wassertag unter anderer ID: fremd $foreignMl, eigen '
        '${setMl == null ? '+250' : '=$setMl'}', () async {
      foreignWaterDayId = _assistantWaterDayId;
      await expectNewWaterDay(
        foreignMl: foreignMl,
        change: () =>
            setMl == null ? water.add(_day, 250) : water.setAmount(_day, setMl),
        expectedMl: expectedMl,
      );
    });
  }

  Future<void> expectShownAmountSet() async {
    acceptWater();
    // Nur ziehen: Sonst wäre die Änderung vor dem zweiten Stand bestätigt.
    isActiveWriter = false;
    await water.add(_day, 250);
    foreignWater(500, 1);
    await sync.synchronize(now: DateTime.utc(2026, 11, 30, 10));
    expect(await water.read(_day), 750);
    await water.setAmount(_day, 750);
    foreignWater(9900, 2);
    await sync.synchronize(now: DateTime.utc(2026, 11, 30, 11));
    isActiveWriter = true;
    await sync.synchronize(now: DateTime.utc(2026, 11, 30, 12));

    expect(await sync.readConflicts(), isEmpty);
    expect(await store.readOutbox(), isEmpty);
    expect((pushes.single['payload'] as Map)['amountMl'], 750);
    expect(await water.read(_day), 750);
  }

  test(
    'neuer Wassertag: die ausdrücklich gesetzte angezeigte Menge gilt '
    'gegen den nächsten fremden Stand',
    expectShownAmountSet,
  );

  test('neuer Wassertag unter anderer ID: die ausdrücklich gesetzte '
      'angezeigte Menge gilt gegen den nächsten fremden Stand', () async {
    foreignWaterDayId = _assistantWaterDayId;
    await expectShownAmountSet();
  });

  Future<void> expectOnlyLaterAdditionCounts() async {
    acceptWater();
    await water.setAmount(_day, 300);
    foreignWater(500, 1);
    staleRejections = 1;
    // Der zweite Push (300 auf Version 1) kommt an, die Antwort geht verloren;
    // währenddessen kommen lokal 100 ml dazu.
    lostResponses = 1;
    duringPush = () async {
      if (pushes.length < 2) return;
      duringPush = null;
      await water.add(_day, 100);
    };
    await sync.synchronize(now: DateTime.utc(2026, 11, 30, 10));
    // Nach der Übernahme auf eine andere ID sendet erst der nächste Lauf.
    if (pushes.length < 2) {
      await sync.synchronize(now: DateTime.utc(2026, 11, 30, 10, 30));
    }
    expect(pushes, hasLength(2));
    expect((await store.readOutbox()).single.baseVersion, 2);

    foreignWater(900, 3);
    staleRejections = 1;
    await sync.synchronize(now: DateTime.utc(2026, 11, 30, 11));

    expect(await sync.readConflicts(), isEmpty);
    expect(await store.readOutbox(), isEmpty);
    expect((pushes.last['payload'] as Map)['amountMl'], 1000);
    expect(await water.read(_day), 1000);
  }

  test(
    'neuer Wassertag: nach der Bestätigung zählt nur noch die spätere Zugabe',
    expectOnlyLaterAdditionCounts,
  );

  test('neuer Wassertag unter anderer ID: nach der Bestätigung zählt nur '
      'noch die spätere Zugabe', () async {
    foreignWaterDayId = _assistantWaterDayId;
    await expectOnlyLaterAdditionCounts();
  });

  // Alle kurzen Folgen aus eigenen Änderungen, fremden Ständen und Pulls,
  // solange der neue Tag wartet. Das Soll kennt nur den letzten fremden Stand
  // und den eigenen Anteil seit der Anlage.
  Future<void> expectEverySequence({bool onlyWithForeign = false}) async {
    const own = ['+250', '=300'];
    const steps = [...own, '=angezeigt', 'fremd 500', 'fremd 9900', 'pull'];
    final sequences = [
      for (final first in own)
        for (final second in steps)
          for (final third in steps)
            for (final fourth in steps)
              // Direkte Wiederholungen und ein letzter Pull ändern nichts.
              if (first != second &&
                  second != third &&
                  third != fourth &&
                  fourth != 'pull' &&
                  (!onlyWithForeign ||
                      [
                        second,
                        third,
                        fourth,
                      ].any((step) => step.startsWith('fremd'))))
                [first, second, third, fourth],
    ];
    acceptWater();
    final expected = <String, (List<String>, int)>{};
    isActiveWriter = false;
    for (final (index, sequence) in sequences.indexed) {
      final day = DateTime.utc(2025)
          .add(Duration(days: index))
          .toIso8601String()
          .substring(0, 10);
      var (serverMl, version, ownMl, isSet) = (0, 0, 0, false);
      for (final step in sequence) {
        switch (step) {
          case '+250':
            // Mehr als 10.000 ml lehnt die App bei der Eingabe ab.
            if (await water.read(day) > 9750) continue;
            await water.add(day, 250);
            ownMl += 250;
          case '=300':
            await water.setAmount(day, 300);
            (ownMl, isSet) = (300, true);
          case '=angezeigt':
            // Dieselbe Menge ausdrücklich gesetzt.
            ownMl = await water.read(day);
            isSet = true;
            await water.setAmount(day, ownMl);
          case 'pull':
            await sync.synchronize(now: DateTime.utc(2026, 11, 30, 10));
          default:
            serverMl = int.parse(step.split(' ').last);
            foreignWater(serverMl, ++version, day: day);
        }
      }
      expected[day] = (
        sequence,
        isSet ? ownMl : math.min(serverMl + ownMl, 10000),
      );
    }
    // Erst alles ziehen, dann als Schreibgerät senden.
    await sync.synchronize(now: DateTime.utc(2026, 11, 30, 11));
    isActiveWriter = true;
    await sync.synchronize(now: DateTime.utc(2026, 11, 30, 12));

    expect(await sync.readConflicts(), isEmpty);
    expect(await store.readOutbox(), isEmpty);
    final serverMl = {
      for (final batch in feed)
        if ((batch['changes'] as List).single case {
          'snapshot': {'localDate': final String day, 'amountMl': final int ml},
        })
          day: ml,
    };
    for (final MapEntry(key: day, value: (sequence, amountMl))
        in expected.entries) {
      expect(await water.read(day), amountMl, reason: '$sequence in der App');
      expect(serverMl[day], amountMl, reason: '$sequence auf dem Server');
    }
  }

  test(
    'neuer Wassertag: jede Folge ergibt Servermenge plus eigene Zugaben oder '
    'die gesetzte Menge',
    expectEverySequence,
    timeout: const Timeout(Duration(minutes: 2)),
  );

  test('neuer Wassertag unter anderer ID: jede Folge ergibt Servermenge plus '
      'eigene Zugaben oder die gesetzte Menge', () async {
    foreignWaterDayId = _assistantWaterDayId;
    // Ohne fremden Stand gibt es keine andere ID.
    await expectEverySequence(onlyWithForeign: true);
  }, timeout: const Timeout(Duration(minutes: 2)));

  test('ein eigener Batch bestätigt die Änderung wie bisher', () async {
    await seedDay([_serverEntry(_oatsId, 'Haferflocken')]);
    await nutrition.saveEntry(_day, localEntry(_bananaId, 'Banane'));
    final offline = (await store.readOutbox()).single;

    final report = await sync.synchronize(now: DateTime.utc(2026, 11, 30, 10));

    expect(report.pushed, 1);
    expect(pushes, hasLength(1));
    // Der eigene Batch (Ursprung in der Outbox) wird nicht zusammengeführt:
    // Die gesendete Mutation ist die ursprüngliche, kein Ersatz.
    expect(feed.last['originMutationId'], offline.mutationId);
    expect((pushes.single['payload'] as Map)['baseVersion'], 3);
    expect(await sync.readConflicts(), isEmpty);
    expect(await store.readOutbox(), isEmpty);
    final local = await store.readAggregate('nutrition-day', _dayId);
    expect(local!.serverVersion, 4);
    expect(names((local.workingCopy! as Map)['entries']), [
      'Haferflocken',
      'Banane',
    ]);
  });

  test('ein eigener Batch mit noch wartendem Eintrag wird nicht '
      'zusammengeführt', () async {
    await seedDay([_serverEntry(_oatsId, 'Haferflocken')]);
    await nutrition.saveEntry(_day, localEntry(_bananaId, 'Banane'));
    final offline = (await store.readOutbox()).single;
    // Der Server speichert Banane (Version 4, eigener Batch), die Antwort
    // geht verloren; währenddessen kommt lokal Apfel dazu (Basis 3).
    lostResponses = 1;
    duringPush = () async {
      duringPush = null;
      await nutrition.saveEntry(
        _day,
        localEntry(_id(0xb02), 'Apfel', position: 2),
      );
    };

    await sync.synchronize(now: DateTime.utc(2026, 11, 30, 10));

    // Kein zweiter Push: Der eigene Stand ist bestätigt, der spätere
    // Eintrag wartet unverändert auf Version 4 (bisheriges Verhalten).
    expect(pushes, hasLength(1));
    expect(feed.last['originMutationId'], offline.mutationId);
    final waiting = (await store.readOutbox()).single;
    expect(waiting.mutationId, isNot(offline.mutationId));
    expect(waiting.status, LocalMutationStatus.pending);
    expect(waiting.baseVersion, 4);
    expect(names((waiting.body! as Map)['entries']), [
      'Haferflocken',
      'Banane',
      'Apfel',
    ]);
    expect(await sync.readConflicts(), isEmpty);
    final local = await store.readAggregate('nutrition-day', _dayId);
    expect(local!.serverVersion, 4);
    expect(names((local.workingCopy! as Map)['entries']), [
      'Haferflocken',
      'Banane',
      'Apfel',
    ]);
  });

  test(
    'Plan: fremde Einträge und eigener Name ohne Konflikt (Protokoll 7)',
    () async {
      final a = _id(0xc01);
      final b = _id(0xc02);
      final c = _id(0xc03);
      acceptedResourceType = 'TrainingPlan';
      acceptedSnapshot = (payload, version) {
        final plan = payload['plan'] as Map;
        return _serverPlan(plan['name'] as String, [
          for (final entry in plan['entries'] as List)
            ((entry as Map)['entryId'] as String, entry['workingSets'] as int),
        ], version);
      };
      addBatch(
        resourceType: 'TrainingPlan',
        resourceId: _planId,
        version: 3,
        snapshot: _serverPlan('Push', [(a, 3), (b, 3)], 3),
      );
      await sync.synchronize(now: DateTime.utc(2026, 11, 30, 9));
      // Offline: neuer Name auf Basis 3.
      final plan = (await training.readPlan(_planId))!;
      await training.updatePlan(plan.copyWith(name: 'Push A'));
      // Der Assistent ändert Eintrag b und hängt c an (Version 4, fremd).
      addBatch(
        resourceType: 'TrainingPlan',
        resourceId: _planId,
        version: 4,
        snapshot: _serverPlan('Push', [(a, 3), (b, 5), (c, 2)], 4),
      );
      staleRejections = 1;

      await sync.synchronize(now: DateTime.utc(2026, 11, 30, 10));

      expect(pushes, hasLength(2));
      final second = pushes.last['payload'] as Map;
      expect(second['baseVersion'], 4);
      final sent = second['plan'] as Map;
      expect(sent['name'], 'Push A');
      expect(
        [
          for (final entry in sent['entries'] as List)
            ((entry as Map)['entryId'], entry['workingSets']),
        ],
        [(a, 3), (b, 5), (c, 2)],
      );
      expect(await sync.readConflicts(), isEmpty);
      expect(await store.readOutbox(), isEmpty);
      final local = (await training.readPlan(_planId))!;
      expect(local.name, 'Push A');
      expect(local.entries.map((entry) => entry.workingSets), [3, 5, 2]);
      expect(
        (await store.readAggregate('training-plan', _planId))!.serverVersion,
        5,
      );
    },
  );

  // Eigenes Ziel wartet, der Pull bringt zwei fremde Stände (#1349).
  const range = {'type': 'range', 'low': 8, 'high': 10};
  for (final (name, first, second, sets, sends) in [
    ('beide fremd', (5, null), (6, null), 6, true),
    ('der erste gleich dem eigenen', (3, range), (5, range), 5, false),
    ('der zweite gleich dem eigenen', (5, null), (3, range), 3, false),
  ]) {
    test('eigenes Wiederholungsziel, zwei fremde Stände: $name', () async {
      final a = _id(0xc21);
      void pulled(int version, (int, Object?) state) => addBatch(
        resourceType: 'TrainingPlan',
        resourceId: _planId,
        version: version,
        snapshot: _serverPlan(
          'Push',
          [(a, state.$1)],
          version,
          target: state.$2,
        ),
      );
      acceptedResourceType = 'TrainingPlan';
      acceptedSnapshot = (payload, version) {
        final entry =
            ((payload['plan'] as Map)['entries'] as List).single as Map;
        return _serverPlan(
          'Push',
          [(a, entry['workingSets'] as int)],
          version,
          target: entry['repetitionTarget'],
        );
      };
      pulled(3, (3, null));
      await sync.synchronize(now: DateTime.utc(2026, 11, 30, 9));
      final plan = (await training.readPlan(_planId))!;
      await training.updatePlan(
        plan.copyWith(
          entries: [
            plan.entries.single.copyWith(
              repetitionTarget: () => (low: 8, high: 10),
            ),
          ],
        ),
      );
      pulled(4, first);
      pulled(5, second);
      staleRejections = 1;

      await sync.synchronize(now: DateTime.utc(2026, 11, 30, 10));

      expect(pushes, hasLength(sends ? 2 : 1));
      final sent = (pushes.last['payload'] as Map)['plan'] as Map;
      expect(
        ((sent['entries'] as List).single as Map)['repetitionTarget'],
        range,
      );
      expect(await sync.readConflicts(), isEmpty);
      expect(await store.readOutbox(), isEmpty);
      final entry = (await training.readPlan(_planId))!.entries.single;
      expect(entry.repetitionTarget, (low: 8, high: 10));
      expect(entry.workingSets, sets);
    });
  }

  test(
    'Plan auf beiden Seiten archiviert: nichts zu senden, kein Konflikt',
    () async {
      final a = _id(0xc11);
      addBatch(
        resourceType: 'TrainingPlan',
        resourceId: _planId,
        version: 3,
        snapshot: _serverPlan('Push', [(a, 3)], 3),
      );
      await sync.synchronize(now: DateTime.utc(2026, 11, 30, 9));
      await training.archivePlan(_planId);
      addBatch(
        resourceType: 'TrainingPlan',
        resourceId: _planId,
        version: 4,
        snapshot: _serverPlan('Push', [(a, 3)], 4, archived: true),
      );
      staleRejections = 1;

      await sync.synchronize(now: DateTime.utc(2026, 11, 30, 10));

      // Nur der abgelehnte erste Versuch; der Pull erkennt den gleichen Stand.
      expect(pushes, hasLength(1));
      expect(await sync.readConflicts(), isEmpty);
      expect(await store.readOutbox(), isEmpty);
      final local = await store.readAggregate('training-plan', _planId);
      expect(local!.serverVersion, 4);
      expect((local.workingCopy! as Map)['isArchived'], isTrue);
    },
  );
}
