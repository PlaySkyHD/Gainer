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
    await gate?.future;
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

/// ViewModel über einem echten temporären Ordner.
class PhotoFixture {
  PhotoFixture._(this.folder);

  factory PhotoFixture() {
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

  late final model = ProgressPhotosViewModel(
    store: ProgressPhotoStore(
      directory: () async => folder,
      writer: writer,
      clock: () => DateTime(2026, 12, 12, 12),
      remove: (file) async {
        await removalGate?.future;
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
Future<void> settlePhotos(WidgetTester tester) async {
  for (var i = 0; i < 30; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 3)),
    );
    await tester.pump(const Duration(milliseconds: 50));
  }
}
