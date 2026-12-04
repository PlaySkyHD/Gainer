import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

/// Schreibt beim Update (`--update-goldens`) eine Referenz-PNG nur, wenn sie
/// fehlt oder [compare] an ihr scheitern würde. Pixelgleiche Referenzen
/// bleiben byte-gleich, sodass `git status` nur echte Änderungen zeigt.
///
/// [maxDiffPercent] erlaubt einen Anteil abweichender Pixel in Prozent; er
/// gilt für Vergleich und Schreibentscheidung gleich. Bei 0 bleibt [compare]
/// das von [LocalFileComparator].
class ChangedOnlyGoldenComparator extends LocalFileComparator {
  ChangedOnlyGoldenComparator(super.testFile, {this.maxDiffPercent = 0});

  final double maxDiffPercent;

  bool _accepts(ComparisonResult result) =>
      result.passed ||
      (maxDiffPercent > 0 && result.diffPercent * 100 <= maxDiffPercent);

  @override
  Future<bool> compare(Uint8List imageBytes, Uri golden) async {
    if (maxDiffPercent == 0) return super.compare(imageBytes, golden);
    final result = await GoldenFileComparator.compareLists(
      imageBytes,
      await getGoldenBytes(golden),
    );
    if (_accepts(result)) {
      result.dispose();
      return true;
    }
    final error = await generateFailureOutput(result, golden, basedir);
    result.dispose();
    throw FlutterError(error);
  }

  @override
  Future<void> update(Uri golden, Uint8List imageBytes) async {
    if (!await _matchesReference(golden, imageBytes)) {
      await super.update(golden, imageBytes);
    }
  }

  Future<bool> _matchesReference(Uri golden, Uint8List imageBytes) async {
    final file = File.fromUri(basedir.resolve(golden.path));
    if (!file.existsSync()) return false;
    final ComparisonResult result;
    try {
      result = await GoldenFileComparator.compareLists(
        imageBytes,
        await file.readAsBytes(),
      );
    } on Exception {
      // Nicht dekodierbare Referenz: neu schreiben.
      return false;
    }
    final accepted = _accepts(result);
    result.dispose();
    return accepted;
  }
}
