import 'dart:async';
import 'dart:convert';

import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/repositories/cardio/cardio_repository.dart';
import 'package:gainer_mobile/data/repositories/cardio/watch_recording_importer.dart';
import 'package:gainer_mobile/data/repositories/sync/local_sync_store.dart';
import 'package:gainer_mobile/data/services/local/local_database.dart';
import 'package:gainer_mobile/data/services/platform/watch_recording_platform.dart';

import '../../domain/cardio/watch_recording_test.dart' show watchRecordingJson;

const _accountId = '00000000-0000-4000-8000-000000000001';
const _id = '6f9619ff-8b86-d011-b42d-00c04fc964ff';

class _FakeInbox implements WatchRecordingPlatform {
  final files = <String>[];
  final confirmed = <String>[];
  final available = StreamController<void>.broadcast();

  /// Kommt während des Lesens an: liegt erst für den nächsten Lauf bereit.
  String? arrivesWhileReading;

  @override
  Stream<void> get recordingsAvailable => available.stream;

  @override
  Future<List<String>> takeRecordings() async {
    final current = List.of(files);
    if (arrivesWhileReading case final file?) {
      arrivesWhileReading = null;
      files.add(file);
      available.add(null);
    }
    return current;
  }

  @override
  Future<void> confirm(String id) async {
    confirmed.add(id);
    files.removeWhere((file) => file.toLowerCase().contains(id));
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  late LocalDatabase database;
  late CardioRepository cardio;
  late _FakeInbox inbox;
  late WatchRecordingImporter importer;
  late int finished;
  var active = true;

  setUp(() {
    database = LocalDatabase(NativeDatabase.memory());
    cardio = CardioRepository(
      store: LocalSyncStore(database: database, accountId: _accountId),
      clock: () => DateTime.utc(2027, 1, 15, 12),
    );
    inbox = _FakeInbox();
    finished = 0;
    active = true;
    importer = WatchRecordingImporter(
      platform: inbox,
      cardio: cardio,
      onImported: () async => finished++,
      isActive: () => active,
    );
  });

  tearDown(() async {
    await importer.dispose();
    await inbox.available.close();
    cardio.tracks.dispose();
    await database.close();
  });

  String file([String id = _id]) =>
      jsonEncode(watchRecordingJson(id: id.toUpperCase()));

  test('legt die Einheit mit Strecke an und bestätigt sie', () async {
    inbox.files.add(file());

    expect(await importer.run(), 1);
    await pumpEventQueue();

    final saved = await cardio.readSession(_id);
    expect(saved!.trackRecorded, isTrue);
    expect(await cardio.tracks.readLocal(_id), isNotNull);
    expect(inbox.confirmed, [_id]);
    expect(finished, 1);
  });

  test('erneute Zustellung legt nichts an und bestätigt wieder', () async {
    inbox.files.add(file());
    await importer.run();
    inbox.files.add(file());

    expect(await importer.run(), 0);
    expect(inbox.confirmed, [_id, _id]);
    expect(await cardio.readSessions(), hasLength(1));
  });

  test('eine gelöschte Einheit kommt nicht zurück', () async {
    inbox.files.add(file());
    await importer.run();
    await cardio.deleteSession(_id);
    inbox.files.add(file());

    expect(await importer.run(), 0);
    expect(await cardio.readSession(_id), isNull);
    expect(inbox.confirmed, [_id, _id]);
  });

  test('eine unlesbare Datei bleibt unbestätigt, die übrigen laufen', () async {
    const other = '7a9619ff-8b86-d011-b42d-00c04fc964ff';
    final open = watchRecordingJson()..['endedAtMs'] = null;
    inbox.files
      ..add('{kein json')
      ..add(jsonEncode(open))
      ..add(file(other));

    expect(await importer.run(), 1);
    expect(inbox.confirmed, [other]);
    expect(inbox.files, hasLength(2));
  });

  /// Wartet begrenzt, bis [count] Bestätigungen da sind, ohne selbst einen
  /// Lauf zu starten.
  Future<void> untilConfirmed(int count) async {
    for (var i = 0; i < 100 && inbox.confirmed.length < count; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
  }

  test(
    'eine Datei, die während des Laufs ankommt, folgt im Nachlauf',
    () async {
      const other = '7a9619ff-8b86-d011-b42d-00c04fc964ff';
      inbox.arrivesWhileReading = file(other);
      importer.activate();
      await untilConfirmed(1);
      expect(inbox.confirmed, [other]);

      inbox.files.add(file());
      inbox.available.add(null);
      await untilConfirmed(2);
      expect(inbox.confirmed, [other, _id]);
    },
  );

  test('nach dem Kontowechsel legt der Rückruf nichts an', () async {
    importer.activate();
    await pumpEventQueue();
    active = false;
    inbox.files.add(file());
    inbox.available.add(null);
    await pumpEventQueue();

    expect(await importer.run(), 0);
    expect(inbox.confirmed, isEmpty);
  });
}
