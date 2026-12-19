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

  @override
  Stream<void> get recordingsAvailable => const Stream.empty();

  @override
  Future<List<String>> takeRecordings() async => List.of(files);

  @override
  Future<void> confirm(String id) async {
    confirmed.add(id);
    files.removeWhere((file) => file.toLowerCase().contains(id));
  }
}

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  late LocalDatabase database;
  late CardioRepository cardio;
  late _FakeInbox inbox;
  late WatchRecordingImporter importer;
  late int finished;

  setUp(() {
    database = LocalDatabase(NativeDatabase.memory());
    cardio = CardioRepository(
      store: LocalSyncStore(database: database, accountId: _accountId),
      clock: () => DateTime.utc(2027, 1, 15, 12),
    );
    inbox = _FakeInbox();
    finished = 0;
    importer = WatchRecordingImporter(
      platform: inbox,
      cardio: cardio,
      onImported: () async => finished++,
    );
  });

  tearDown(() async {
    await importer.dispose();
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
}
