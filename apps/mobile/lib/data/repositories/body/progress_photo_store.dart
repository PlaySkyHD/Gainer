import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:path_provider/path_provider.dart';

import '../../../domain/models/body/progress_photo.dart';
import '../../services/local/local_database.dart';
import '../../services/platform/progress_photo_writer.dart';

/// Fotoordner aller Konten auf diesem Gerät: `progress-photos/<Konto-ID>`
/// unter Application Support. Der Ordner liegt im iPhone-Backup und verlässt
/// das Gerät sonst nie.
class ProgressPhotoFolders {
  ProgressPhotoFolders({
    ProgressPhotoWriter? writer,
    Future<Directory> Function()? root,
  }) : _writer = writer ?? PigeonProgressPhotoWriter(),
       _root = root ?? getApplicationSupportDirectory;

  final ProgressPhotoWriter _writer;
  final Future<Directory> Function() _root;

  ProgressPhotoStore storeFor(String accountId) => ProgressPhotoStore(
    directory: () => _directoryOf(accountId),
    writer: _writer,
  );

  /// Löscht alle Fotos genau dieses Kontos. Sein Store muss geschlossen sein.
  Future<void> deleteForAccount(String accountId) async {
    final directory = await _directoryOf(accountId);
    if (await directory.exists()) await directory.delete(recursive: true);
  }

  /// Ein Pfad für Öffnen und Löschen, damit eine Löschung nie den Ordner
  /// eines anderen Kontos trifft.
  Future<Directory> _directoryOf(String accountId) async {
    if (!RegExp(LocalDatabase.accountIdPattern).hasMatch(accountId)) {
      throw const FormatException('Invalid account id');
    }
    final root = await _root();
    return Directory('${root.path}/progress-photos/${accountId.toLowerCase()}');
  }
}

/// Fortschrittsfotos eines Kontos als Dateien, ohne Datenbank.
///
/// Zugriffe laufen nacheinander: [list] räumt den Ordner auf und darf dabei
/// kein Foto treffen, das gerade entsteht. Nach [close] beginnt keiner mehr;
/// so entsteht nach einer Kontolöschung kein Foto, auch wenn die Kamera beim
/// Schließen des Kontos noch offen war.
class ProgressPhotoStore {
  ProgressPhotoStore({
    required this._directory,
    required this._writer,
    this._clock = DateTime.now,
    Future<void> Function(File file)? remove,
  }) : _remove = remove ?? _delete;

  final Future<Directory> Function() _directory;
  final ProgressPhotoWriter _writer;
  final DateTime Function() _clock;
  final Future<void> Function(File file) _remove;

  Future<void> _last = Future.value();
  bool _closed = false;

  /// Alle Fotos, je Tag und Perspektive das neueste. Entfernt dabei ältere
  /// Fassungen und Reste eines abgebrochenen Schreibens.
  Future<List<ProgressPhoto>> list() => _enqueue(() async {
    final current = <(String, ProgressPhotoPose), ProgressPhoto>{};
    for (final photo in await _files(removeOthers: true)) {
      final older = current[(photo.localDate, photo.pose)];
      if (older != null) await _tryRemove(older.path);
      current[(photo.localDate, photo.pose)] = photo;
    }
    return current.values.toList();
  });

  /// Speichert [bytes] und entfernt danach das bisherige Foto an der Stelle.
  /// Scheitert das Schreiben, bleibt alles, wie es war.
  Future<void> save(
    String localDate,
    ProgressPhotoPose pose,
    Uint8List bytes,
  ) => _enqueue(() async {
    final replaced = await _filesAt(localDate, pose);
    final photo = await _next(localDate, pose, replaced);
    await Directory(photo.directory).create(recursive: true);
    await _writer.write(bytes, photo.path);
    await _tryRemoveAll(replaced);
  });

  /// Verschiebt [photo]; ein Foto am Ziel wird ersetzt.
  Future<void> move(
    ProgressPhoto photo,
    String localDate,
    ProgressPhotoPose pose,
  ) => _enqueue(() async {
    if (photo.isAt(localDate, pose)) return;
    await _removeOlder(photo);
    final replaced = await _filesAt(localDate, pose);
    final target = await _next(localDate, pose, replaced);
    await File(photo.path).rename(target.path);
    await _tryRemoveAll(replaced);
  });

  /// Entfernt [photo]. Ältere Fassungen gehen zuerst, damit keine wieder
  /// erscheint; scheitert das, bleibt das Foto.
  Future<void> delete(ProgressPhoto photo) => _enqueue(() async {
    await _removeOlder(photo);
    await _remove(File(photo.path));
  });

  /// Entfernt alle Fotos. Lässt sich eines nicht entfernen, folgen trotzdem
  /// die übrigen, und am Ende kommt der erste Fehler. Neuere Fassungen an
  /// seiner Stelle bleiben, sonst erschiene die ältere wieder.
  Future<void> deleteAll() => _enqueue(() async {
    final stuck = <(String, ProgressPhotoPose)>{};
    (Object, StackTrace)? failure;
    for (final photo in await _files(removeOthers: true)) {
      final place = (photo.localDate, photo.pose);
      if (stuck.contains(place)) continue;
      try {
        await _remove(File(photo.path));
      } on Object catch (error, stackTrace) {
        stuck.add(place);
        failure ??= (error, stackTrace);
      }
    }
    if (failure case (final error, final stackTrace)) {
      Error.throwWithStackTrace(error, stackTrace);
    }
  });

  /// Wartet auf laufende Zugriffe und lehnt spätere ab.
  Future<void> close() {
    _closed = true;
    return _last;
  }

  Future<T> _enqueue<T>(Future<T> Function() action) {
    if (_closed) {
      return Future.error(
        const ProgressPhotoException(ProgressPhotoFailure.other),
      );
    }
    final result = _last.then((_) => action());
    _last = result.then<void>((_) {}, onError: (Object _) {});
    return result;
  }

  /// Fotodateien, älteste Fassung zuerst.
  Future<List<ProgressPhoto>> _files({bool removeOthers = false}) async {
    final directory = await _directory();
    if (!await directory.exists()) return const [];
    final photos = <ProgressPhoto>[];
    await for (final entry in directory.list(followLinks: false)) {
      if (entry is! File) continue;
      final photo = ProgressPhoto.tryParse(entry.path);
      if (photo != null) {
        photos.add(photo);
      } else if (removeOthers) {
        await _tryRemove(entry.path);
      }
    }
    return photos..sort((a, b) => a.stamp.compareTo(b.stamp));
  }

  Future<List<ProgressPhoto>> _filesAt(
    String localDate,
    ProgressPhotoPose pose,
  ) async => [
    for (final photo in await _files())
      if (photo.isAt(localDate, pose)) photo,
  ];

  /// Die nächste Fassung an einer Stelle; neuer als [existing], auch wenn die
  /// Uhr zurückgestellt wurde.
  Future<ProgressPhoto> _next(
    String localDate,
    ProgressPhotoPose pose,
    List<ProgressPhoto> existing,
  ) async => ProgressPhoto(
    localDate: localDate,
    pose: pose,
    stamp: math.max(
      _clock().millisecondsSinceEpoch,
      (existing.lastOrNull?.stamp ?? 0) + 1,
    ),
    directory: (await _directory()).path,
  );

  Future<void> _removeOlder(ProgressPhoto photo) async {
    for (final other in await _filesAt(photo.localDate, photo.pose)) {
      if (other.stamp < photo.stamp) await _remove(File(other.path));
    }
  }

  Future<void> _tryRemoveAll(List<ProgressPhoto> photos) async {
    for (final photo in photos) {
      await _tryRemove(photo.path);
    }
  }

  /// Was hier liegen bleibt, räumt das nächste [list] weg.
  Future<void> _tryRemove(String path) async {
    try {
      await _remove(File(path));
    } on Object {
      // Siehe oben.
    }
  }

  static Future<void> _delete(File file) async {
    if (await file.exists()) await file.delete();
  }
}
