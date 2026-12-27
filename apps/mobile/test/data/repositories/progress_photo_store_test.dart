import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/repositories/body/progress_photo_store.dart';
import 'package:gainer_mobile/data/services/platform/progress_photo_writer.dart';
import 'package:gainer_mobile/domain/models/body/progress_photo.dart';

const _accountA = '00000000-0000-4000-8000-00000000000a';
const _accountB = '00000000-0000-4000-8000-00000000000b';
const _front = ProgressPhotoPose.front;
const _side = ProgressPhotoPose.side;
const _full = ProgressPhotoException(ProgressPhotoFailure.storageFull);

Uint8List _bytes(String content) => Uint8List.fromList(utf8.encode(content));

/// Schreibt wie iOS erst unter fremdem Namen und benennt dann um; mit
/// [failing] bleibt nur dieser Rest liegen.
class _Writer implements ProgressPhotoWriter {
  bool failing = false;
  Completer<void>? gate;

  @override
  Future<void> write(Uint8List bytes, String path) async {
    final part = await File('$path.tmp').writeAsBytes(bytes);
    await gate?.future;
    if (failing) throw _full;
    await part.rename(path);
  }
}

typedef _Slot = (String, ProgressPhotoPose);

void main() {
  late Directory root;
  late _Writer writer;
  setUp(() {
    root = Directory.systemTemp.createTempSync('gainer-photos-');
    writer = _Writer();
  });
  tearDown(() => root.deleteSync(recursive: true));

  Future<Map<_Slot, String>> contents(ProgressPhotoStore store) async => {
    for (final photo in await store.list())
      (photo.localDate, photo.pose): await File(photo.path).readAsString(),
  };

  // Jeder Schritt gegen ein einfaches Soll: Was gelingt, wirkt ganz; was
  // scheitert, ändert nichts. Löschen kann jederzeit scheitern, die Uhr läuft
  // auch rückwärts, und die App startet zwischendurch neu.
  test(
    'zufällige Folgen mit Fehlern verlieren und verdoppeln kein Foto',
    () async {
      const days = ['2026-12-11', '2026-12-12'];
      const poses = [_front, _side];
      for (var seed = 0; seed < 150; seed++) {
        final random = Random(seed);
        final folder = Directory('${root.path}/$seed');
        var removalsFail = false;
        ProgressPhotoStore open() => ProgressPhotoStore(
          directory: () async => folder,
          writer: writer,
          clock: () => DateTime(2026, 12, 12, random.nextInt(24)),
          remove: (file) async {
            if (removalsFail && random.nextBool()) {
              throw const FileSystemException('busy');
            }
            if (await file.exists()) await file.delete();
          },
        );
        var store = open();
        final expected = <_Slot, String>{};
        final log = <String>[];
        for (var step = 0; step < 14; step++) {
          writer.failing = random.nextInt(4) == 0;
          removalsFail = random.nextInt(3) > 0;
          final slot = (days[random.nextInt(2)], poses[random.nextInt(2)]);
          final photos = await store.list();
          final photo = photos.isEmpty
              ? null
              : photos[random.nextInt(photos.length)];
          final from = photo == null ? null : (photo.localDate, photo.pose);
          final action = random.nextInt(9);
          log.add('$action $slot von $from');
          var clears = false;
          try {
            switch (action) {
              case 0 || 1 || 2:
                await store.save(slot.$1, slot.$2, _bytes('$seed-$step'));
                expected[slot] = '$seed-$step';
              case 3 || 4 when photo != null:
                await store.move(photo, slot.$1, slot.$2);
                expected[slot] = expected.remove(from)!;
              case 5 || 6 when photo != null:
                await store.delete(photo);
                expected.remove(from);
              case 7 when random.nextInt(3) == 0:
                clears = true;
                await store.deleteAll();
                expected.clear();
              case _:
                await store.close();
                store = open();
            }
          } on Exception {
            // „Alle löschen“ darf teilweise gelingen, aber nie eine ältere
            // Fassung zurückbringen.
            if (clears) {
              final left = await contents(store);
              expected.removeWhere((slot, _) => !left.containsKey(slot));
            }
          }
          expect(await contents(store), expected, reason: 'Folge $seed: $log');
        }
        removalsFail = false;
        await store.list();
        expect(
          folder.existsSync() ? folder.listSync().length : 0,
          expected.length,
          reason: 'Folge $seed: keine Reste',
        );
      }
    },
    // Tausende Dateizugriffe; auf einem ausgelasteten Rechner über 30 s.
    timeout: const Timeout(Duration(minutes: 2)),
  );

  // Samoa hat den 30.12.2011 übersprungen. Die Zeitzone steht beim Start des
  // Prozesses fest, daher liest ein eigener Prozess den Dateinamen.
  test('Ein Foto bleibt gültig, wenn sein Tag in der Zeitzone fehlt', () async {
    final folder = await Directory.systemTemp.createTemp('photo-zone');
    addTearDown(() => folder.delete(recursive: true));
    final script = File('${folder.path}/main.dart');
    await script.writeAsString('''
import 'package:gainer_mobile/domain/models/body/progress_photo.dart';

void main() {
  final skipped = DateTime(2011, 12, 30).day != 30;
  final photo = ProgressPhoto.tryParse('/f/2011-12-30_front_1.jpg');
  final invalid = ProgressPhoto.tryParse('/f/2011-02-31_front_1.jpg');
  print('\$skipped \${photo?.localDate} \$invalid');
}
''');

    final result = await Process.run(
      '${Platform.environment['FLUTTER_ROOT']}/bin/cache/dart-sdk/bin/dart',
      ['--packages=.dart_tool/package_config.json', script.path],
      environment: {'TZ': 'Pacific/Apia'},
    );

    expect(result.stderr, isEmpty);
    expect(result.stdout.toString().trim(), 'true 2011-12-30 null');
  });

  test('Laden behält nach einem Abbruch die neue Fassung und räumt Reste '
      'weg', () async {
    final folder = Directory('${root.path}/a')..createSync();
    for (final name in [
      '2026-12-12_front_100.jpg',
      '2026-12-12_front_200.jpg',
      '2026-12-12_side_50.jpg',
      '2026-02-31_side_50.jpg',
      '.dat.nosync01.abc',
    ]) {
      File('${folder.path}/$name').writeAsStringSync(name);
    }
    final store = ProgressPhotoStore(
      directory: () async => folder,
      writer: writer,
    );
    expect(await contents(store), {
      ('2026-12-12', _front): '2026-12-12_front_200.jpg',
      ('2026-12-12', _side): '2026-12-12_side_50.jpg',
    });
    expect(folder.listSync(), hasLength(2));
  });

  test('Löschen bringt keine ältere Fassung zurück, die sich nicht aufräumen '
      'ließ', () async {
    for (final stamp in [100, 200]) {
      File('${root.path}/2026-12-12_front_$stamp.jpg')
          .writeAsStringSync('$stamp');
    }
    var olderIsBusy = true;
    final store = ProgressPhotoStore(
      directory: () async => root,
      writer: writer,
      remove: (file) async {
        if (olderIsBusy && file.path.endsWith('_100.jpg')) {
          throw const FileSystemException('busy');
        }
        file.deleteSync();
      },
    );
    final photo = (await store.list()).single;
    await expectLater(store.delete(photo), throwsA(isA<FileSystemException>()));
    expect((await contents(store)).values, ['200']);

    olderIsBusy = false;
    await store.delete(photo);
    expect(root.listSync(), isEmpty);
  });

  test('Alle löschen macht nach einem Fehler weiter und lässt nie nur die '
      'ältere Fassung zurück', () async {
    const names = [
      '2026-12-10_front_10.jpg',
      '2026-12-11_front_100.jpg',
      '2026-12-11_front_200.jpg',
      '2026-12-11_side_150.jpg',
      '2026-12-12_front_300.jpg',
    ];
    // Jede Teilmenge der Dateien kann sich nicht entfernen lassen.
    for (var busy = 0; busy < 1 << names.length; busy++) {
      for (final name in names) {
        File('${root.path}/$name').writeAsStringSync(name);
      }
      final stuck = {
        for (final (i, name) in names.indexed)
          if (busy & (1 << i) != 0) name,
      };
      final store = ProgressPhotoStore(
        directory: () async => root,
        writer: writer,
        remove: (file) async {
          if (stuck.contains(file.uri.pathSegments.last)) {
            throw const FileSystemException('busy');
          }
          file.deleteSync();
        },
      );
      final deleting = store.deleteAll();
      await (stuck.isEmpty
          ? deleting
          : expectLater(deleting, throwsA(isA<FileSystemException>())));

      // Hängt die ältere Fassung, bleibt die neuere davor stehen.
      expect(
        {for (final file in root.listSync()) file.uri.pathSegments.last},
        {
          ...stuck,
          if (stuck.contains('2026-12-11_front_100.jpg'))
            '2026-12-11_front_200.jpg',
        },
        reason: 'nicht entfernbar: $stuck',
      );
      for (final file in root.listSync()) {
        file.deleteSync();
      }
    }
  });

  test('Laden während des Speicherns stört es nicht', () async {
    final store = ProgressPhotoStore(
      directory: () async => root,
      writer: writer,
    );
    final gate = writer.gate = Completer<void>();
    final saving = store.save('2026-12-12', _front, _bytes('A'));
    final loading = contents(store);
    // Genug Zeit für ein Laden, das nicht wartet.
    await Future<void>.delayed(const Duration(milliseconds: 50));
    gate.complete();
    await saving;
    expect(await loading, {('2026-12-12', _front): 'A'});
  });

  group('Konten', () {
    late ProgressPhotoFolders folders;
    setUp(
      () => folders = ProgressPhotoFolders(
        writer: writer,
        root: () async => root,
      ),
    );

    test('sehen nur eigene Fotos, Löschen trifft nur eines', () async {
      await folders.storeFor(_accountA).save('2026-12-12', _front, _bytes('A'));
      await folders.storeFor(_accountB).save('2026-12-12', _front, _bytes('B'));

      await folders.deleteForAccount(_accountA.toUpperCase());

      expect(await folders.storeFor(_accountA).list(), isEmpty);
      expect(await contents(folders.storeFor(_accountB)), {
        ('2026-12-12', _front): 'B',
      });
      await expectLater(
        folders.deleteForAccount('../$_accountB'),
        throwsFormatException,
      );
    });

    test('Schließen wartet auf das laufende Speichern und lehnt jedes '
        'spätere ab', () async {
      final store = folders.storeFor(_accountA);
      final gate = writer.gate = Completer<void>();
      final saving = store.save('2026-12-12', _front, _bytes('A'));
      var closed = false;
      final closing = store.close().then((_) => closed = true);
      await pumpEventQueue();
      expect(closed, isFalse);
      gate.complete();
      await saving;
      await closing;
      await folders.deleteForAccount(_accountA);

      await expectLater(
        store.save('2026-12-12', _side, _bytes('spät')),
        throwsA(isA<ProgressPhotoException>()),
      );
      expect(await folders.storeFor(_accountA).list(), isEmpty);
    });
  });
}
