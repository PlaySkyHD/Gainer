import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/repositories/insights/year_review_share_service.dart';
import 'package:gainer_mobile/data/services/platform/platform_ports.dart';

void main() {
  late Directory folder;

  setUp(
    () async => folder = await Directory.systemTemp.createTemp('year-review'),
  );
  tearDown(() => folder.delete(recursive: true));

  for (final fails in [false, true]) {
    test('löscht die Datei nach ${fails ? 'Fehler' : 'Erfolg'}', () async {
      final share = _RecordingShare(fails: fails);
      final service = YearReviewShareService(
        share: share,
        directory: () async => folder,
      );

      final result = service.shareImage(
        Uint8List.fromList([1, 2, 3]),
        year: 2026,
      );

      await expectLater(result, fails ? throwsStateError : completes);
      expect(share.shared, [
        [1, 2, 3],
      ]);
      final left = folder.listSync(recursive: true).whereType<File>();
      expect(left, isEmpty);
    });
  }
}

class _RecordingShare implements FileSharePlatform {
  _RecordingShare({required this.fails});

  final bool fails;
  final shared = <List<int>>[];

  @override
  Future<void> shareFile(String path) async {
    shared.add(await File(path).readAsBytes());
    if (fails) throw StateError('share failed');
  }
}
