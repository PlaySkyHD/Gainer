import 'package:flutter/services.dart';

import '../../../domain/models/body/progress_photo.dart';
import 'generated/mobile_platform_api.dart';

/// Schreibt ein Fortschrittsfoto geschützt auf das Gerät.
abstract interface class ProgressPhotoWriter {
  /// Kodiert [bytes] neu, ohne Metadaten und höchstens 2048 px lang, und legt
  /// das Bild vollständig oder gar nicht unter [path] ab. Wirft bei jedem
  /// Fehler eine [ProgressPhotoException].
  Future<void> write(Uint8List bytes, String path);
}

final class PigeonProgressPhotoWriter implements ProgressPhotoWriter {
  PigeonProgressPhotoWriter({MobilePlatformApi? api})
    : _api = api ?? MobilePlatformApi();

  final MobilePlatformApi _api;

  @override
  Future<void> write(Uint8List bytes, String path) async {
    try {
      await _api.writeProgressPhoto(bytes, path);
    } on PlatformException catch (error) {
      throw ProgressPhotoException(switch (error.code) {
        'storage_full' => ProgressPhotoFailure.storageFull,
        'device_locked' => ProgressPhotoFailure.deviceLocked,
        'unsupported_image' => ProgressPhotoFailure.unreadable,
        _ => ProgressPhotoFailure.other,
      });
    }
  }
}
