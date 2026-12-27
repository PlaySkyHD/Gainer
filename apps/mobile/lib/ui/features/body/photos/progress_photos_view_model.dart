import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:flutter/services.dart';

import '../../../../data/repositories/body/progress_photo_store.dart';
import '../../../../data/services/platform/platform_ports.dart';
import '../../../../domain/models/body/progress_photo.dart';

enum ProgressPhotoSource { camera, library }

/// Warum eine Aktion nicht ging, mit dem Satz für die Oberfläche.
enum ProgressPhotoProblem {
  cameraDenied(
    'Gainer darf die Kamera nicht nutzen. Erlaube den Zugriff in den '
    'iOS-Einstellungen oder wähle ein Foto aus der Mediathek.',
  ),
  cameraUnavailable(
    'Die Kamera ist gerade nicht verfügbar. Wähle ein Foto aus der Mediathek.',
  ),
  captureBusy(
    'Die Kamera ist noch geöffnet. Schließe sie und versuche es erneut.',
  ),
  unreadable(
    'Das Foto konnte nicht gelesen werden. Versuche es mit einem anderen.',
  ),
  storageFull(
    'Der Speicher des iPhones ist voll. Gib Platz frei und versuche es erneut.',
  ),
  futureDay(
    'Der gewählte Tag liegt jetzt in der Zukunft. Prüfe das Datum und '
    'versuche es erneut.',
  ),
  deviceLocked('Entsperre das iPhone und versuche es erneut.'),
  failed('Das hat nicht geklappt. Versuche es erneut.');

  const ProgressPhotoProblem(this.message);

  final String message;

  /// Fehlercodes aus `NativeCapture.swift` und Gründe des Stores.
  static ProgressPhotoProblem of(Object error) => switch (error) {
    ProgressPhotoException(:final failure) => switch (failure) {
      ProgressPhotoFailure.storageFull => storageFull,
      ProgressPhotoFailure.deviceLocked => deviceLocked,
      ProgressPhotoFailure.unreadable => unreadable,
      ProgressPhotoFailure.other => failed,
    },
    PlatformException(:final code) => switch (code) {
      'camera_permission_denied' ||
      'camera_permission_unavailable' => cameraDenied,
      'camera_unavailable' || 'capture_unavailable' => cameraUnavailable,
      'capture_in_progress' => captureBusy,
      'unsupported_image' ||
      'capture_failed' ||
      'image_too_large' => unreadable,
      _ => failed,
    },
    FileSystemException(osError: OSError(errorCode: _noSpaceLeft)) =>
      storageFull,
    _ => failed,
  };

  static const _noSpaceLeft = 28;
}

/// Aufgenommenes oder gewähltes Bild; beides null heißt abgebrochen.
typedef PickedProgressPhoto = ({
  Uint8List? bytes,
  ProgressPhotoProblem? problem,
});

/// Fortschrittsfotos des geöffneten Kontos. Sie kommen nur aus dem Ordner des
/// Kontos und gehen nirgendwohin.
class ProgressPhotosViewModel extends ChangeNotifier {
  ProgressPhotosViewModel({
    required this._store,
    required this._capture,
    this.openSettings,
  });

  final ProgressPhotoStore _store;
  final CapturePlatform _capture;

  /// Öffnet die iOS-Einstellungen der App.
  final Future<void> Function()? openSettings;

  /// null, solange der Stand des Ordners unbekannt ist: vor dem ersten Laden
  /// und nach einem gescheiterten. Eine alte Liste verschwiege sonst Fotos,
  /// die dann ohne Rückfrage ersetzt würden.
  List<ProgressPhoto>? photos;
  bool isLoading = false;
  bool loadFailed = false;
  bool _disposed = false;

  /// Tage mit Fotos, neueste zuerst.
  List<String> get days =>
      {for (final photo in photos ?? const <ProgressPhoto>[]) photo.localDate}
          .toList()
        ..sort((a, b) => b.compareTo(a));

  /// Tage mit einem Foto in [pose], älteste zuerst.
  List<String> daysOf(ProgressPhotoPose pose) => [
    for (final photo in photos ?? const <ProgressPhoto>[])
      if (photo.pose == pose) photo.localDate,
  ]..sort();

  /// Perspektiven, die an mindestens zwei Tagen vorliegen.
  List<ProgressPhotoPose> get comparable => [
    for (final pose in ProgressPhotoPose.values)
      if (daysOf(pose).length > 1) pose,
  ];

  ProgressPhoto? at(String localDate, ProgressPhotoPose pose) =>
      photos?.where((photo) => photo.isAt(localDate, pose)).firstOrNull;

  /// Der Store liest nacheinander: Jede Antwort ist neuer als die vorige, und
  /// nach dem Warten steht hier der Stand nach allen früheren Änderungen.
  Future<void> load() async {
    isLoading = true;
    _notify();
    try {
      final loaded = await _store.list();
      if (_disposed) return;
      photos = List.unmodifiable(loaded);
      loadFailed = false;
    } on Object {
      if (_disposed) return;
      photos = null;
      loadFailed = true;
    }
    isLoading = false;
    _notify();
  }

  /// Nimmt ein Foto auf oder lässt eines wählen. Gespeichert ist es damit noch
  /// nicht; wie lange das dauert, bestimmt der Nutzer.
  Future<PickedProgressPhoto> pick(ProgressPhotoSource source) async {
    try {
      final image = await switch (source) {
        ProgressPhotoSource.camera => _capture.capturePhoto(),
        ProgressPhotoSource.library => _capture.chooseImage(),
      };
      return (bytes: image?.bytes, problem: null);
    } on Object catch (error) {
      return (bytes: null, problem: ProgressPhotoProblem.of(error));
    }
  }

  /// Speichert [bytes]; ein Foto an derselben Stelle wird ersetzt. Null bei
  /// Erfolg.
  Future<ProgressPhotoProblem?> save(
    Uint8List bytes, {
    required String localDate,
    required ProgressPhotoPose pose,
  }) => _attempt(() => _store.save(localDate, pose, bytes));

  /// Ändert Tag oder Perspektive; null bei Erfolg.
  Future<ProgressPhotoProblem?> move(
    ProgressPhoto photo, {
    required String localDate,
    required ProgressPhotoPose pose,
  }) => _attempt(() => _store.move(photo, localDate, pose));

  Future<ProgressPhotoProblem?> delete(ProgressPhoto photo) =>
      _attempt(() => _store.delete(photo));

  Future<ProgressPhotoProblem?> deleteAll() => _attempt(_store.deleteAll);

  /// Führt [action] aus und zeigt danach den wirklichen Stand des Ordners,
  /// auch nach einem Fehler.
  Future<ProgressPhotoProblem?> _attempt(Future<void> Function() action) async {
    ProgressPhotoProblem? problem;
    try {
      await action();
    } on Object catch (error) {
      problem = ProgressPhotoProblem.of(error);
    }
    if (_disposed) return problem;
    _forgetImages();
    await load();
    return problem;
  }

  /// Beendet den Zugriff, bevor das Konto geschlossen ist: Ein laufendes
  /// Speichern endet noch, spätere werden abgelehnt.
  Future<void> close() async {
    await _store.close();
    _forgetImages();
  }

  /// Kein Bild bleibt nach dem Löschen oder Abmelden im Speicher.
  static void _forgetImages() => PaintingBinding.instance.imageCache
    ..clear()
    ..clearLiveImages();

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
