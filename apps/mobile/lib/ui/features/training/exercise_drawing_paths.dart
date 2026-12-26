import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter/services.dart';
import 'package:path_parsing/path_parsing.dart';

/// Kantenlänge des gemeinsamen Zeichenfelds beider Phasen.
const double _fieldSize = 512;

final _viewBox = RegExp(r'viewBox="([\d.-]+) ([\d.-]+) ([\d.-]+) [\d.-]+"');
final _pathData = RegExp(r' d="([^"]+)"');

/// Je Bundle, damit Tests mit eigenem Bundle nichts voneinander sehen.
final _cache = Expando<Map<String, Path>>();

/// Schon gelesene Zeichnung; damit erscheint eine Zeile beim Zurückscrollen
/// ohne leeren Zwischenschritt.
Path? cachedExerciseDrawingPath(AssetBundle bundle, String asset) =>
    _cache[bundle]?[asset];

/// Liest eine Zeichnung aus `assets/exercises/` als Pfad im gemeinsamen Feld
/// beider Phasen. Null, wenn die Datei fehlt oder nicht lesbar ist: Die App
/// zeigt dann einfach keine Zeichnung.
Future<Path?> loadExerciseDrawingPath(AssetBundle bundle, String asset) async {
  final cached = cachedExerciseDrawingPath(bundle, asset);
  if (cached != null) return cached;
  try {
    // `load` statt `loadString`: Das Bundle behielte sonst den Text zusätzlich
    // zum fertigen Pfad im Speicher.
    final data = await bundle.load(asset);
    final path = _parse(utf8.decode(Uint8List.sublistView(data)));
    (_cache[bundle] ??= {})[asset] = path;
    return path;
  } on Object {
    return null;
  }
}

Path _parse(String svg) {
  final box = _viewBox.firstMatch(svg);
  final data = _pathData.firstMatch(svg);
  if (box == null || data == null) {
    throw const FormatException('Keine Übungszeichnung.');
  }
  final sink = _PathSink();
  writeSvgPathDataToPath(data[1], sink);
  final scale = _fieldSize / double.parse(box[3]!);
  final matrix = Float64List(16)
    ..[0] = scale
    ..[5] = scale
    ..[10] = 1
    ..[12] = -double.parse(box[1]!) * scale
    ..[13] = -double.parse(box[2]!) * scale
    ..[15] = 1;
  return sink.path.transform(matrix)..fillType = PathFillType.evenOdd;
}

class _PathSink extends PathProxy {
  final Path path = Path();

  @override
  void moveTo(double x, double y) => path.moveTo(x, y);

  @override
  void lineTo(double x, double y) => path.lineTo(x, y);

  @override
  void cubicTo(
    double x1,
    double y1,
    double x2,
    double y2,
    double x3,
    double y3,
  ) => path.cubicTo(x1, y1, x2, y2, x3, y3);

  @override
  void close() => path.close();
}
