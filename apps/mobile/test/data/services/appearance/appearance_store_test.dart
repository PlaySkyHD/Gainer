import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/services/appearance/appearance_store.dart';
import 'package:gainer_mobile/domain/models/appearance/appearance_settings.dart';

/// Datei `appearance.json` im Gerät (Spec 8.2): atomar geschrieben, beim
/// Start mit Zeitlimit gelesen; defekt, fehlend oder zu langsam ergibt die
/// Standards ohne Ausnahme.
void main() {
  late Directory directory;

  setUp(() async {
    directory = await Directory.systemTemp.createTemp('gainer-appearance-');
  });

  tearDown(() async {
    if (directory.existsSync()) await directory.delete(recursive: true);
  });

  FileAppearanceStore storeIn(Directory dir) =>
      FileAppearanceStore(directory: () async => dir);

  File settingsFile() => File('${directory.path}/appearance.json');

  test(
    'Rundlauf: gespeicherte Wahl kommt beim nächsten Laden zurück',
    () async {
      const settings = AppearanceSettings(
        mode: AppearanceMode.dark,
        colorWorldId: 'iris',
      );

      await storeIn(directory).save(settings);

      expect(await storeIn(directory).load(), settings);
      expect(settingsFile().existsSync(), isTrue);
    },
  );

  test('gespeichertes „mint“ lädt als „mitternacht“ (R5 B.6)', () async {
    await settingsFile().writeAsString(
      '{"mode": "dark", "colorWorldId": "mint"}',
    );

    expect(
      await storeIn(directory).load(),
      const AppearanceSettings(
        mode: AppearanceMode.dark,
        colorWorldId: 'mitternacht',
      ),
    );
  });

  test('schreibt atomar: keine temporäre Datei bleibt liegen', () async {
    final store = storeIn(directory);

    await store.save(const AppearanceSettings(mode: AppearanceMode.light));
    await store.save(const AppearanceSettings(mode: AppearanceMode.dark));

    final names = directory
        .listSync()
        .map((entry) => entry.uri.pathSegments.last)
        .toList();
    expect(names, ['appearance.json']);
    expect(
      await store.load(),
      const AppearanceSettings(mode: AppearanceMode.dark),
    );
  });

  test('schnell hintereinander gespeichert gewinnt die letzte Wahl', () async {
    final store = storeIn(directory);

    await Future.wait([
      store.save(const AppearanceSettings(mode: AppearanceMode.light)),
      store.save(const AppearanceSettings(mode: AppearanceMode.dark)),
      store.save(const AppearanceSettings()),
    ]);

    expect(await store.load(), const AppearanceSettings());
  });

  test('legt den Ordner an, falls er noch fehlt', () async {
    final nested = Directory('${directory.path}/Application Support');

    await storeIn(nested)
        .save(const AppearanceSettings(mode: AppearanceMode.dark));

    expect(
      await storeIn(nested).load(),
      const AppearanceSettings(mode: AppearanceMode.dark),
    );
  });

  test('fehlende Datei ergibt die Standards', () async {
    expect(await storeIn(directory).load(), const AppearanceSettings());
  });

  test('defekte Datei ergibt die Standards', () async {
    await settingsFile().writeAsString('{"mode": "dark"');

    expect(await storeIn(directory).load(), const AppearanceSettings());
  });

  test('fremder Inhalt ergibt die Standards', () async {
    await settingsFile().writeAsString('["dark"]');

    expect(await storeIn(directory).load(), const AppearanceSettings());
  });

  test('ohne Ordner ergibt Laden die Standards', () async {
    final store = FileAppearanceStore(
      directory: () async => throw const FileSystemException('kein Ordner'),
    );

    expect(await store.load(), const AppearanceSettings());
  });

  test('Zeitlimit: hängt das Laden, kommen die Standards', () async {
    final never = Completer<Directory>();
    final store = FileAppearanceStore(
      directory: () => never.future,
      timeout: const Duration(milliseconds: 20),
    );

    final watch = Stopwatch()..start();
    final settings = await store.load();

    expect(settings, const AppearanceSettings());
    expect(watch.elapsed, lessThan(const Duration(seconds: 2)));
  });

  test('das Zeitlimit beträgt standardmäßig 300 ms', () {
    expect(FileAppearanceStore.loadTimeout, const Duration(milliseconds: 300));
  });

  test('In-Memory-Speicher hält die Wahl nur im Prozess', () async {
    final store = InMemoryAppearanceStore();

    expect(await store.load(), const AppearanceSettings());
    await store.save(const AppearanceSettings(mode: AppearanceMode.light));
    expect(
      await store.load(),
      const AppearanceSettings(mode: AppearanceMode.light),
    );
  });
}
