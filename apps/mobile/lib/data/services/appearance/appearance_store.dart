import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import '../../../domain/models/appearance/appearance_settings.dart';

/// Speichert die Darstellungswahl auf dem Gerät (Spec 8.2).
abstract interface class AppearanceStore {
  /// Liefert die gespeicherte Wahl oder die Standards, nie eine Ausnahme.
  Future<AppearanceSettings> load();

  Future<void> save(AppearanceSettings settings);
}

/// Datei `appearance.json` im Application-Support-Ordner.
///
/// Bewusst nicht in der Kontodatenbank: Die ist erst nach der Anmeldung
/// offen, Anmelde- und Startbildschirm brauchen die Farben aber vorher. Die
/// Datei liegt im Gerätebackup und kommt so auf ein neues iPhone mit.
final class FileAppearanceStore implements AppearanceStore {
  FileAppearanceStore({
    Future<Directory> Function()? directory,
    this.timeout = loadTimeout,
  }) : _directory = directory ?? getApplicationSupportDirectory;

  /// Höchstens so lange wartet der Start auf die Datei.
  static const loadTimeout = Duration(milliseconds: 300);

  static const _fileName = 'appearance.json';

  final Future<Directory> Function() _directory;
  final Duration timeout;

  /// Speichervorgänge laufen nacheinander, damit die letzte Wahl gewinnt
  /// und sich zwei Schreiber nicht die temporäre Datei teilen.
  Future<void> _writes = Future.value();

  @override
  Future<AppearanceSettings> load() =>
      _read().timeout(timeout, onTimeout: () => const AppearanceSettings());

  Future<AppearanceSettings> _read() async {
    try {
      final file = File('${(await _directory()).path}/$_fileName');
      if (!await file.exists()) return const AppearanceSettings();
      return AppearanceSettings.fromJson(jsonDecode(await file.readAsString()));
    } on Object catch (error) {
      if (kDebugMode) debugPrint('Darstellung laden: ${error.runtimeType}');
      return const AppearanceSettings();
    }
  }

  @override
  Future<void> save(AppearanceSettings settings) {
    final write = _writes.then((_) => _write(settings));
    // Ein Fehler hält spätere Speichervorgänge nicht auf.
    _writes = write.then<void>((_) {}, onError: (Object _) {});
    return write;
  }

  /// Schreibt atomar: erst eine temporäre Datei, dann `rename`.
  Future<void> _write(AppearanceSettings settings) async {
    final directory = await _directory();
    await directory.create(recursive: true);
    final temporary = File('${directory.path}/$_fileName.tmp');
    await temporary.writeAsString(jsonEncode(settings.toJson()), flush: true);
    await temporary.rename('${directory.path}/$_fileName');
  }
}

/// Hält die Wahl nur im Speicher; für Tests und Umgebungen ohne App.
final class InMemoryAppearanceStore implements AppearanceStore {
  InMemoryAppearanceStore([this._settings = const AppearanceSettings()]);

  AppearanceSettings _settings;

  @override
  Future<AppearanceSettings> load() async => _settings;

  @override
  Future<void> save(AppearanceSettings settings) async => _settings = settings;
}
