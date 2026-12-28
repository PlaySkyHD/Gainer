import 'dart:io';
import 'dart:typed_data';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../services/platform/pigeon_file_share_platform.dart';
import '../../services/platform/platform_ports.dart';

/// Teilt das Bild des Jahresrückblicks über das iOS-Teilen-Menü.
class YearReviewShareService {
  YearReviewShareService({
    FileSharePlatform? share,
    Future<Directory> Function()? directory,
  }) : _share = share ?? PigeonFileSharePlatform(),
       _directory = directory ?? getTemporaryDirectory;

  final FileSharePlatform _share;
  final Future<Directory> Function() _directory;

  /// Schreibt [png] in den temporären Ordner, öffnet das Teilen-Menü und
  /// löscht die Datei danach, auch bei einem Fehler.
  Future<void> shareImage(Uint8List png, {required int year}) async {
    final folder = Directory(p.join((await _directory()).path, 'year-review'));
    await folder.create(recursive: true);
    final file = File(p.join(folder.path, 'gainer-$year.png'));
    try {
      await file.writeAsBytes(png, flush: true);
      await _share.shareFile(file.path);
    } finally {
      if (await file.exists()) await file.delete();
    }
  }
}
