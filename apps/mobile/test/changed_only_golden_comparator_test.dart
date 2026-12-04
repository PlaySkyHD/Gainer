import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

import 'changed_only_golden_comparator.dart';

/// 100 × 100 Pixel weiß, die ersten [marked] Pixel der obersten Zeile schwarz.
/// Ein Pixel entspricht 0,01 % der Fläche.
Future<Uint8List> _png({int marked = 0}) async {
  final recorder = ui.PictureRecorder();
  final canvas = ui.Canvas(recorder)
    ..drawRect(
      const ui.Rect.fromLTWH(0, 0, 100, 100),
      ui.Paint()..color = const ui.Color(0xFFFFFFFF),
    );
  if (marked > 0) {
    canvas.drawRect(
      ui.Rect.fromLTWH(0, 0, marked.toDouble(), 1),
      ui.Paint()..color = const ui.Color(0xFF000000),
    );
  }
  final image = await recorder.endRecording().toImage(100, 100);
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  return data!.buffer.asUint8List();
}

/// Dieselbe PNG mit einem zusätzlichen gültigen `tEXt`-Chunk nach `IHDR`.
Uint8List _withTextChunk(Uint8List png) {
  const ihdrEnd = 8 + 4 + 4 + 13 + 4;
  final payload = [...'tEXt'.codeUnits, ...'Comment\u0000gainer'.codeUnits];
  final chunk = BytesBuilder()
    ..add(_uint32(payload.length - 4))
    ..add(payload)
    ..add(_uint32(_crc32(payload)));
  return (BytesBuilder()
        ..add(png.sublist(0, ihdrEnd))
        ..add(chunk.takeBytes())
        ..add(png.sublist(ihdrEnd)))
      .takeBytes();
}

Uint8List _uint32(int value) =>
    (ByteData(4)..setUint32(0, value)).buffer.asUint8List();

int _crc32(List<int> bytes) {
  var crc = 0xFFFFFFFF;
  for (final byte in bytes) {
    crc ^= byte;
    for (var bit = 0; bit < 8; bit++) {
      crc = crc & 1 == 1 ? (crc >> 1) ^ 0xEDB88320 : crc >> 1;
    }
  }
  return crc ^ 0xFFFFFFFF;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory dir;
  late File reference;
  final golden = Uri.parse('goldens/sample.png');
  final past = DateTime(2020);

  ChangedOnlyGoldenComparator comparator({double maxDiffPercent = 0}) =>
      ChangedOnlyGoldenComparator(
        dir.uri.resolve('sample_test.dart'),
        maxDiffPercent: maxDiffPercent,
      );

  Future<void> seed(Uint8List bytes) async {
    await reference.parent.create(recursive: true);
    await reference.writeAsBytes(bytes, flush: true);
    await reference.setLastModified(past);
  }

  setUp(() {
    dir = Directory.systemTemp.createTempSync('golden_comparator_');
    reference = File('${dir.path}/goldens/sample.png');
  });

  tearDown(() => dir.deleteSync(recursive: true));

  test('flutter_test_config.dart setzt den Comparator', () {
    expect(goldenFileComparator, isA<ChangedOnlyGoldenComparator>());
  });

  test('schreibt ein fehlendes Golden', () async {
    final bytes = await _png();

    await comparator().update(golden, bytes);

    expect(reference.readAsBytesSync(), bytes);
  });

  test('lässt byte-gleiche Referenz unverändert', () async {
    final bytes = await _png();
    await seed(bytes);

    await comparator().update(golden, bytes);

    expect(reference.readAsBytesSync(), bytes);
    expect(reference.lastModifiedSync(), past);
  });

  test('lässt pixelgleiche, byte-verschiedene Referenz unverändert', () async {
    final bytes = await _png();
    final stored = _withTextChunk(bytes);
    await seed(stored);
    final decoded = await GoldenFileComparator.compareLists(bytes, stored);
    expect(decoded.passed, isTrue, reason: 'tEXt-Chunk ist gültig');
    decoded.dispose();

    await comparator().update(golden, bytes);

    expect(reference.readAsBytesSync(), stored);
    expect(reference.lastModifiedSync(), past);
  });

  test('überschreibt sichtbar abweichende Referenz', () async {
    await seed(await _png());
    final changed = await _png(marked: 1);

    await comparator().update(golden, changed);

    expect(reference.readAsBytesSync(), changed);
  });

  test('überschreibt nicht dekodierbare Referenz', () async {
    await seed(Uint8List.fromList([1, 2, 3]));
    final bytes = await _png();

    await comparator().update(golden, bytes);

    expect(reference.readAsBytesSync(), bytes);
  });

  test('Toleranz: innerhalb unverändert, darüber geschrieben', () async {
    final original = await _png();
    await seed(original);
    final tolerant = comparator(maxDiffPercent: 0.01);

    await tolerant.update(golden, await _png(marked: 1));
    expect(reference.readAsBytesSync(), original);
    expect(await tolerant.compare(await _png(marked: 1), golden), isTrue);

    final beyond = await _png(marked: 2);
    await tolerant.update(golden, beyond);
    expect(reference.readAsBytesSync(), beyond);
  });

  test('compare ohne Toleranz scheitert an einem Pixel', () async {
    await seed(await _png());
    final changed = await _png(marked: 1);

    await expectLater(
      comparator().compare(changed, golden),
      throwsA(isA<FlutterError>()),
    );
  });
}
