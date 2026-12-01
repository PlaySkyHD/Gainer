import 'dart:convert';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/repositories/profile/personal_data.dart';
import 'package:gainer_mobile/data/repositories/profile/profile_migration.dart';
import 'package:gainer_mobile/data/repositories/profile/profile_repository.dart';
import 'package:gainer_mobile/data/repositories/sync/local_sync_store.dart';
import 'package:gainer_mobile/data/repositories/sync/sync_repository.dart';
import 'package:gainer_mobile/data/services/api/api_client.dart';
import 'package:gainer_mobile/data/services/local/local_database.dart';
import 'package:gainer_mobile/domain/models/body/user_profile.dart';
import 'package:gainer_mobile/domain/models/training/workout_input.dart'
    show WeightUnit;

const _accountId = 'c1234567-1234-4234-8234-123456789abc';
final _now = DateTime.utc(2026, 11, 30, 9);

/// Übernahme der alten Gerätewerte ins Profil (#424) gegen einen Fake-Server,
/// der Profiländerungen wie `UserProfileMutationHandler` anwendet. Jedes Gerät
/// hat eine eigene Datenbank; „Neustart“ heißt neue `PersonalData` über
/// derselben Datenbank.
void main() {
  late _ProfileServer server;
  final devices = <_Device>[];

  Future<_Device> device(String clientId) async {
    final opened = await _Device.open(server, clientId);
    devices.add(opened);
    return opened;
  }

  setUp(() async {
    server = await _ProfileServer.start();
  });

  tearDown(() async {
    for (final opened in devices) {
      await opened.close();
    }
    devices.clear();
    await server.close();
  });

  group('lokal, Profil und beides', () {
    test('lokale Max-HF 190, Ruhepuls 55 und lbs gehen als Übernahme hinaus '
        'und erscheinen auf einem zweiten Gerät', () async {
      final phone = await device(_clientId(1));
      await phone.seedLegacy(maxHeartRate: 190, restingHeartRate: 55);
      await phone.seedLegacyUnit('lbs');
      await phone.start();

      final fill = (await phone.store.readOutbox()).single;
      expect(fill.aggregateType, userProfileAggregateType);
      expect((fill.body! as Map)['fillMissingOnly'], isTrue);
      expect(fill.accountId, _accountId);
      final job =
          await phone.store.readSyncMetadata(personalDataMigrationKey) as Map;
      expect(job['status'], 'pending');
      expect(job['accountId'], _accountId);
      expect(job['mutationId'], fill.mutationId);
      expect(phone.state.migrated, isFalse);

      await phone.synchronize();

      expect(server.values['maxHeartRateBpm'], 190);
      expect(server.values['restingHeartRateBpm'], 55);
      expect(server.values['weightUnit'], 'Lb');
      expect(phone.state.migrated, isTrue);
      expect(
        await phone.store.readSyncMetadata(personalDataMigratedKey),
        isTrue,
      );

      final tablet = await device(_clientId(2));
      await tablet.start();
      await tablet.synchronize();
      expect(tablet.state.maxHeartRate, 190);
      expect(tablet.state.restingHeartRate, 55);
      expect(tablet.state.weightUnit, WeightUnit.lbs);
      expect(await tablet.store.readOutbox(), isEmpty);
    });

    test('ein schon gesetzter Profilwert wird nicht überschrieben', () async {
      server.foreignChange({'maxHeartRateBpm': 180});
      final phone = await device(_clientId(1));
      await phone.seedLegacy(maxHeartRate: 190, restingHeartRate: 55);
      await phone.start();
      await phone.synchronize();
      // Die erste Übernahme ging vor dem Pull hinaus; der Server füllt nur
      // den leeren Ruhepuls.
      await phone.synchronize();

      expect(server.values['maxHeartRateBpm'], 180);
      expect(server.values['restingHeartRateBpm'], 55);
      expect(phone.state.maxHeartRate, 180);
      expect(phone.state.migrated, isTrue);
    });

    test(
      'ein lokal schon bekannter Profilwert geht gar nicht erst hinaus',
      () async {
        server.foreignChange({'maxHeartRateBpm': 180});
        final phone = await device(_clientId(1));
        // Das Profil ist schon gezogen, bevor die Übernahme läuft.
        await phone.sync.synchronize(now: _now);
        await phone.seedLegacy(maxHeartRate: 190, restingHeartRate: 55);

        await phone.start();
        await phone.synchronize();

        final sent = server.mutations.single['payload'] as Map;
        expect((sent['values'] as Map)['maxHeartRateBpm'], isNull);
        expect((sent['values'] as Map)['restingHeartRateBpm'], 55);
        expect(phone.state.maxHeartRate, 180);
      },
    );

    test('ohne alte Werte: nichts gesendet, abgeschlossen erst nach dem '
        'bestätigten Pull', () async {
      final phone = await device(_clientId(1));
      await phone.start();

      expect(phone.state.migrated, isFalse);
      expect(phone.state.missingRequired, isEmpty);

      await phone.synchronize();

      expect(server.mutations, isEmpty);
      expect(phone.state.migrated, isTrue);
      expect(phone.state.missingRequired, requiredProfileFields);
    });

    test('Standard kg ohne gewählte Einheit wird nicht übernommen', () async {
      final phone = await device(_clientId(1));
      // Jede Trainingseinstellung schrieb die Einheit mit, auch kg.
      await phone.store.writeSyncMetadata('trainingPreferences', {
        'showRir': true,
        'weightUnit': 'kg',
      });
      await phone.start();
      await phone.synchronize();

      expect(server.mutations, isEmpty);
      expect(server.marked, isEmpty);
      expect(phone.state.weightUnit, WeightUnit.kg);
      expect(phone.state.migrated, isTrue);
    });

    test('Alter 34 wird kein Geburtsdatum, bleibt Hinweis und gilt bis zum '
        'Abschluss für Cardio', () async {
      final phone = await device(_clientId(1));
      await phone.seedLegacy(age: 34);
      await phone.start();

      expect(await phone.store.readOutbox(), isEmpty);
      expect(phone.state.legacyAgeHint, 34);
      expect(phone.state.ageOn(_now), 34);

      await phone.synchronize();

      expect(server.values['birthDate'], isNull);
      expect(phone.state.migrated, isTrue);
      expect(phone.state.legacyAgeHint, 34);
      expect(phone.state.ageOn(_now), isNull);
    });

    test('ein bewusst geleertes Feld bleibt leer', () async {
      server.foreignChange({'restingHeartRateBpm': null});
      final phone = await device(_clientId(1));
      await phone.seedLegacy(maxHeartRate: 190, restingHeartRate: 55);
      await phone.start();

      await phone.synchronize();
      await phone.synchronize();

      expect(server.values['restingHeartRateBpm'], isNull);
      expect(server.values['maxHeartRateBpm'], 190);
      expect(phone.state.restingHeartRate, isNull);
      expect(phone.state.migrated, isTrue);
    });

    test('zwei Geräte: der zuerst übernommene Wert bleibt, das zweite füllt '
        'nur noch leere Felder', () async {
      final phone = await device(_clientId(1));
      await phone.seedLegacy(maxHeartRate: 190);
      final tablet = await device(_clientId(2));
      await tablet.seedLegacy(maxHeartRate: 175, restingHeartRate: 60);
      await phone.start();
      await tablet.start();

      await phone.synchronize();
      await tablet.synchronize();
      await phone.synchronize();

      expect(server.values['maxHeartRateBpm'], 190);
      expect(server.values['restingHeartRateBpm'], 60);
      for (final each in [phone, tablet]) {
        expect(each.state.maxHeartRate, 190);
        expect(each.state.restingHeartRate, 60);
        expect(each.state.migrated, isTrue);
      }
    });
  });

  group('offline, Abbruch und Wiederholung', () {
    test('erster Start offline: der Auftrag wartet, die App bleibt benutzbar, '
        'nach der Verbindung ist er abgeschlossen', () async {
      server.offline = true;
      final phone = await device(_clientId(1));
      await phone.seedLegacy(maxHeartRate: 190);
      await phone.start();
      expect(await phone.synchronize(), isNull);

      expect(phone.state.migrated, isFalse);
      expect(phone.state.maxHeartRate, 190);
      // Unbekannter Serverstand: keine fehlenden Angaben behaupten.
      expect(phone.state.missingRequired, isEmpty);

      await phone.restart();
      expect((await phone.store.readOutbox()), hasLength(1));
      expect(phone.state.migrated, isFalse);

      server.offline = false;
      await phone.synchronize();

      expect(server.values['maxHeartRateBpm'], 190);
      expect(phone.state.migrated, isTrue);
      expect(phone.state.missingRequired, requiredProfileFields);
    });

    test('Abbruch vor dem Schreiben des Auftrags: der nächste Start schreibt '
        'ihn', () async {
      final phone = await device(_clientId(1));
      await phone.seedLegacy(maxHeartRate: 190);
      phone.personalData.profiles.beforeCommitForTesting = () async =>
          throw const FileSystemException('App beendet');
      await phone.start();

      expect(await phone.store.readOutbox(), isEmpty);
      expect(
        await phone.store.readSyncMetadata(personalDataMigrationKey),
        isNull,
      );

      await phone.restart();
      expect(await phone.store.readOutbox(), hasLength(1));
      await phone.synchronize();
      expect(server.values['maxHeartRateBpm'], 190);
      expect(phone.state.migrated, isTrue);
    });

    test('Abbruch nach dem Schreiben des Auftrags: kein zweiter Auftrag, '
        'Abschluss erst nach der Bestätigung', () async {
      final phone = await device(_clientId(1));
      await phone.seedLegacy(maxHeartRate: 190, restingHeartRate: 55);
      // Der Outbox-Eintrag steht, der Verweis darauf fehlt noch.
      await phone.personalData.profiles.fillMissing(
        const UserProfile(maxHeartRateBpm: 190, restingHeartRateBpm: 55),
      );

      await phone.start();

      expect(await phone.store.readOutbox(), hasLength(1));
      expect(phone.state.migrated, isFalse);

      await phone.synchronize();

      expect(server.mutations, hasLength(1));
      expect(phone.state.migrated, isTrue);
    });

    test('nach der Bestätigung ändert eine Wiederholung nichts mehr', () async {
      final phone = await device(_clientId(1));
      await phone.seedLegacy(maxHeartRate: 190);
      await phone.start();
      await phone.synchronize();
      server.mutations.clear();

      await phone.restart();
      await phone.synchronize();

      expect(server.mutations, isEmpty);
      expect(
        await phone.personalData.migration.run(serverChecked: true),
        isTrue,
      );
      expect(await phone.store.readOutbox(), isEmpty);
      // Danach gelten die alten Werte nicht mehr als Rückfall.
      server.foreignChange({'maxHeartRateBpm': null});
      await phone.synchronize();
      expect(phone.state.maxHeartRate, isNull);
    });

    test('ein Auftrag eines anderen Kontos wird nie fortgesetzt', () async {
      final phone = await device(_clientId(1));
      await phone.seedLegacy(maxHeartRate: 190);
      await phone.store.writeSyncMetadata(personalDataMigrationKey, {
        'status': 'pending',
        'accountId': 'd1234567-1234-4234-8234-123456789abc',
        'mutationId': null,
      });

      await phone.start();
      await phone.synchronize();

      expect(server.mutations, isEmpty);
      expect(phone.state.migrated, isFalse);
    });
  });
}

String _clientId(int value) =>
    'e0000000-0000-4000-8000-${value.toString().padLeft(12, '0')}';

/// Ein Gerät des Kontos mit eigener Datenbank.
class _Device {
  _Device._(this.database, this.store, this.api, this.sync);

  final LocalDatabase database;
  final LocalSyncStore store;
  final ApiClient api;
  final SyncRepository sync;
  late PersonalData personalData;

  PersonalDataState get state => personalData.state.value;

  static Future<_Device> open(_ProfileServer server, String clientId) async {
    final database = LocalDatabase(NativeDatabase.memory());
    await database
        .into(database.installationMetadata)
        .insertOnConflictUpdate(
          InstallationMetadataCompanion.insert(
            key: 'installation-id',
            value: clientId,
          ),
        );
    final store = LocalSyncStore(database: database, accountId: _accountId);
    final api = ApiClient(
      configuration: ApiConfiguration(
        apiOrigin: Uri.parse('http://127.0.0.1:${server.port}'),
        allowInsecureLoopbackForDevelopment: true,
      ),
    );
    final device = _Device._(
      database,
      store,
      api,
      SyncRepository(
        store: store,
        api: api,
        installationIdentity: InstallationIdentityStore(database),
        displayName: 'Gainer iPhone',
      ),
    );
    device.personalData = device._newPersonalData();
    return device;
  }

  PersonalData _newPersonalData() => PersonalData(
    store: store,
    profiles: ProfileRepository(
      store: store,
      ids: newUuidV4,
      clock: () => _now,
    ),
    clock: () => _now,
  );

  /// Alte Werte aus den Cardio-Einstellungen, wie vor #424 gespeichert.
  Future<void> seedLegacy({
    int? maxHeartRate,
    int? restingHeartRate,
    int? age,
  }) => store.writeSyncMetadata('cardioPreferences', {
    'maxHeartRate': maxHeartRate,
    'restingHeartRate': restingHeartRate,
    'age': age,
    'warmupSeconds': 180,
  });

  Future<void> seedLegacyUnit(String unit) => store.writeSyncMetadata(
    'trainingPreferences',
    {'weightUnit': unit, 'showRir': false},
  );

  /// App-Start: Stand lesen, beobachten, Übernahme anstoßen.
  Future<void> start() async {
    await personalData.ready;
    await personalData.settle();
  }

  /// Wie `AccountScope._synchronizeAndRefresh`; `null`, wenn der Lauf
  /// scheitert (offline), dann wie dort ohne Bestätigung des Profilstands.
  Future<SyncRunReport?> synchronize() async {
    final SyncRunReport report;
    try {
      report = await sync.synchronize(now: _now);
    } on ApiException {
      await personalData.settle();
      return null;
    }
    await personalData.onSyncFinished(pulled: report.pullCompleted);
    await personalData.settle();
    return report;
  }

  /// Neustart der App über derselben Datenbank.
  Future<void> restart() async {
    await personalData.dispose();
    personalData = _newPersonalData();
    await start();
  }

  Future<void> close() async {
    await personalData.dispose();
    api.close();
    await database.close();
  }
}

/// Profil-Endpunkte des Sync wie `UserProfileMutationHandler`: Eine normale
/// Änderung setzt genau ihre Felder, eine Übernahme füllt nur leere, nie
/// gesetzte Felder. Jede angenommene Änderung legt einen Pull-Batch ab.
class _ProfileServer {
  _ProfileServer._(this._http);

  final HttpServer _http;
  final values = <String, Object?>{
    for (final field in UserProfileField.values) field.name: null,
  };
  final marked = <String>{};
  final mutations = <Map<String, dynamic>>[];
  final _batches = <Map<String, dynamic>>[];
  final _processed = <String>{};
  var _version = 0;
  var offline = false;

  int get port => _http.port;
  String get _profileId => userProfileId(_accountId);

  static Future<_ProfileServer> start() async {
    final server = _ProfileServer._(
      await HttpServer.bind(InternetAddress.loopbackIPv4, 0),
    );
    server._http.listen(server._handle);
    return server;
  }

  Future<void> close() => _http.close(force: true);

  /// Ändert das Profil wie ein anderes Gerät: setzt genau [changed].
  void foreignChange(Map<String, Object?> changed) => _apply({
    'values': changed,
    'explicitFields': changed.keys.toList(),
    'fillMissingOnly': false,
  }, null);

  void _apply(Map<String, dynamic> payload, String? origin) {
    final sent = Map<String, Object?>.from(payload['values'] as Map);
    final fields = payload['fillMissingOnly'] == true
        ? [
            for (final MapEntry(:key, :value) in sent.entries)
              if (value != null && values[key] == null && !marked.contains(key))
                key,
          ]
        : [for (final name in payload['explicitFields'] as List) '$name'];
    for (final name in fields) {
      values[name] = sent[name];
      marked.add(name);
    }
    _version++;
    _batches.add({
      'batchId':
          'f0000000-0000-4000-8000-${_version.toString().padLeft(12, '0')}',
      'revision': _version,
      'originMutationId': origin,
      'changes': [
        {
          'resourceType': 'UserProfile',
          'resourceId': _profileId,
          'version': _version,
          'isTombstone': false,
          'snapshot': {
            'userProfileId': _profileId,
            'values': Map.of(values),
            'initializedFields': marked.toList(),
            'createdAtUtc': '2026-11-30T09:00:00Z',
            'updatedAtUtc': '2026-11-30T09:00:00Z',
            'version': _version,
          },
        },
      ],
    });
  }

  Future<void> _handle(HttpRequest request) async {
    final path = request.uri.path;
    final response = request.response;
    response.headers.contentType = ContentType.json;
    if (offline) {
      response.statusCode = HttpStatus.serviceUnavailable;
      await response.close();
      return;
    }
    if (path == '/api/v1/auth/session') {
      response.write(
        jsonEncode({
          'userId': _accountId,
          'email': 'fixture@example.test',
          'isAccountOperator': false,
        }),
      );
    } else if (path.startsWith('/api/v1/sync/clients/')) {
      await utf8.decoder.bind(request).join();
      response.write(
        jsonEncode({
          'clientId': path.split('/').last,
          'displayName': 'Gainer iPhone',
          'protocolVersion': nativeSyncProtocolVersion,
          'isActiveWriter': true,
          'registeredAtUtc': '2026-11-30T08:00:00Z',
          'lastSeenAtUtc': '2026-11-30T08:00:00Z',
        }),
      );
    } else if (path.startsWith('/api/v1/sync/mutations/')) {
      final mutationId = path.split('/').last;
      final sent = jsonDecode(
        await utf8.decoder.bind(request).join(),
      ) as Map<String, dynamic>;
      final replayed = !_processed.add(mutationId);
      if (!replayed) {
        mutations.add(sent);
        _apply(sent['payload'] as Map<String, dynamic>, mutationId);
      }
      response.write(
        jsonEncode({
          'mutationId': mutationId,
          'replayed': replayed,
          'revision': _version,
          'resources': [],
        }),
      );
    } else if (path == '/api/v1/sync/changes') {
      final after = int.parse(request.uri.queryParameters['after']!);
      final batches = [
        for (final batch in _batches)
          if ((batch['revision'] as int) > after) batch,
      ];
      response.write(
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
      response.statusCode = HttpStatus.notFound;
    }
    await response.close();
  }
}
