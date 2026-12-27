import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/repositories/body/progress_photo_store.dart';
import 'package:gainer_mobile/data/services/platform/platform_ports.dart';
import 'package:gainer_mobile/data/services/platform/progress_photo_writer.dart';
import 'package:gainer_mobile/domain/models/body/progress_photo.dart';
import 'package:gainer_mobile/ui/features/body/photos/progress_photo_image.dart';
import 'package:gainer_mobile/ui/features/body/photos/progress_photos_view_model.dart';

/// Kamera und Mediathek mit neutralen Farbflächen statt Aufnahmen.
class FakePhotoCapture implements CapturePlatform {
  /// Nächstes Bild; null heißt abgebrochen.
  Uint8List? next;
  String? errorCode;

  /// Hält Kamera und Mediathek offen, bis der Test sie enden lässt.
  Completer<void>? gate;
  int cameraCalls = 0;
  int libraryCalls = 0;

  Future<CapturedImage?> _result() async {
    await gate?.future;
    if (errorCode case final code?) throw PlatformException(code: code);
    final bytes = next;
    return bytes == null
        ? null
        : CapturedImage(bytes: bytes, mimeType: 'image/jpeg');
  }

  @override
  Future<CapturedImage?> capturePhoto() async {
    cameraCalls++;
    return _result();
  }

  @override
  Future<CapturedImage?> chooseImage() async {
    libraryCalls++;
    return _result();
  }

  @override
  Future<String?> scanBarcode() async => null;
}

/// Legt die Bytes unverändert ab; die Neukodierung prüft der XCTest.
class FakePhotoWriter implements ProgressPhotoWriter {
  ProgressPhotoFailure? failure;

  /// Hält das Speichern an, bis der Test es weiterlaufen lässt.
  Completer<void>? gate;

  @override
  Future<void> write(Uint8List bytes, String path) async {
    await _StoreAccess.hold(gate);
    if (failure case final failure?) throw ProgressPhotoException(failure);
    File(path).writeAsBytesSync(bytes);
  }
}

/// Einfarbige Fläche als PNG.
Future<Uint8List> flatImage(
  Color color, {
  int width = 30,
  int height = 40,
}) async {
  final recorder = ui.PictureRecorder();
  Canvas(recorder).drawColor(color, BlendMode.src);
  final image = await recorder.endRecording().toImage(width, height);
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  return data!.buffer.asUint8List();
}

/// Zählt offene Zugriffe des Stores, damit [settlePhotos] auf sie wartet.
/// Zugriffe, die ein Test an einem Tor festhält, zählen nicht.
abstract final class _StoreAccess {
  static int _running = 0;
  static int _held = 0;

  static bool get isBusy => _running > _held;

  static void reset() => _running = _held = 0;

  static Future<T> track<T>(Future<T> Function() action) async {
    _running++;
    try {
      return await action();
    } finally {
      _running--;
    }
  }

  static Future<void> hold(Completer<void>? gate) async {
    if (gate == null || gate.isCompleted) return;
    _held++;
    // Schon beim Öffnen, nicht erst, wenn der Zugriff weiterläuft.
    unawaited(gate.future.whenComplete(() => _held--));
    await gate.future;
  }
}

class _TrackedPhotoStore extends ProgressPhotoStore {
  _TrackedPhotoStore({
    required super.directory,
    required super.writer,
    super.clock,
    super.remove,
  });

  @override
  Future<List<ProgressPhoto>> list() => _StoreAccess.track(super.list);

  @override
  Future<void> save(
    String localDate,
    ProgressPhotoPose pose,
    Uint8List bytes,
  ) => _StoreAccess.track(() => super.save(localDate, pose, bytes));

  @override
  Future<void> move(
    ProgressPhoto photo,
    String localDate,
    ProgressPhotoPose pose,
  ) => _StoreAccess.track(() => super.move(photo, localDate, pose));

  @override
  Future<void> delete(ProgressPhoto photo) =>
      _StoreAccess.track(() => super.delete(photo));

  @override
  Future<void> deleteAll() => _StoreAccess.track(super.deleteAll);
}

/// ViewModel über einem echten temporären Ordner.
class PhotoFixture {
  PhotoFixture._(this.folder);

  factory PhotoFixture() {
    _StoreAccess.reset();
    final folder = Directory.systemTemp.createTempSync('gainer-photos-');
    final fixture = PhotoFixture._(folder);
    addTearDown(() {
      fixture.model.dispose();
      folder.deleteSync(recursive: true);
    });
    return fixture;
  }

  final Directory folder;
  final capture = FakePhotoCapture();
  final writer = FakePhotoWriter();
  bool removalsFail = false;
  Completer<void>? removalGate;
  int settingsOpened = 0;

  /// Läuft vor jedem Zugriff auf den Ordner, etwa für eine langsame Platte.
  Future<void> Function()? beforeAccess;

  late final model = ProgressPhotosViewModel(
    store: _TrackedPhotoStore(
      directory: () async {
        await beforeAccess?.call();
        return folder;
      },
      writer: writer,
      clock: () => DateTime(2026, 12, 12, 12),
      remove: (file) async {
        await _StoreAccess.hold(removalGate);
        if (removalsFail) throw const FileSystemException('busy');
        if (file.existsSync()) file.deleteSync();
      },
    ),
    capture: capture,
    openSettings: () async => settingsOpened++,
  );

  /// Legt ein Foto direkt in den Ordner.
  void put(String localDate, ProgressPhotoPose pose, List<int> bytes) =>
      File('${folder.path}/${localDate}_${pose.name}_1.jpg')
          .writeAsBytesSync(bytes);

  /// Inhalt des Ordners ohne Zeitstempel.
  List<String> get stored => [
    for (final file in folder.listSync())
      file.uri.pathSegments.last.split('_').take(2).join(' '),
  ]..sort();
}

/// Lässt Datei- und Bildzugriffe in echter Zeit laufen und zeichnet weiter.
///
/// Dauert ein Zugriff länger, wartet der Schritt auf ihn, ohne die simulierte
/// Zeit weiterzudrehen. Nach [limit] scheitert der Test.
Future<void> settlePhotos(
  WidgetTester tester, {
  Duration limit = const Duration(seconds: 10),
}) async {
  final waited = Stopwatch()..start();
  for (var i = 0; i < 30; i++) {
    await _realTime(tester);
    while (_StoreAccess.isBusy || _isLoadingImage) {
      if (waited.elapsed > limit) {
        fail(
          'Nach ${limit.inMilliseconds} ms noch offen: '
          '${_StoreAccess.isBusy ? 'Zugriff auf den Fotoordner' : 'Bild'}',
        );
      }
      await _realTime(tester);
      // Mit Dauer null laufen auch fällige Timer ab, die Uhr bleibt stehen.
      await tester.pump(Duration.zero);
    }
    await tester.pump(const Duration(milliseconds: 50));
  }
}

Future<void> _realTime(WidgetTester tester) => tester.runAsync(
  () => Future<void>.delayed(const Duration(milliseconds: 3)),
);

/// Ein sichtbares Foto ohne Bild lädt noch; bei einem Fehler steht dort Text.
bool get _isLoadingImage => find
    .descendant(
      of: find.byType(ProgressPhotoImage),
      matching: find.byWidgetPredicate(
        (widget) => widget is RawImage && widget.image == null,
      ),
    )
    .evaluate()
    .isNotEmpty;
