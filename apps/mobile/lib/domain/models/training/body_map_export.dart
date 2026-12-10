import 'dart:convert';

import 'body_map_geometry.dart';
import 'muscles.dart';

/// Pfad der eingecheckten Ausgabe, relativ zu `apps/mobile`.
const bodyMapExportPath = '../../src/Gainer.Api/Sharing/body-map.json';

/// Befehl zum Neuerzeugen von [bodyMapExportPath].
const bodyMapExportCommand = 'dart run tool/export_body_map.dart';

/// Körperkarte als JSON für die Teilen-Seite des Servers: SVG-Pfade je
/// Ansicht und Muskel, Silhouette, Trennlinien und deutsche Muskelnamen.
/// Catmull-Rom-Kurven werden zu kubischen Bézier-Befehlen, Ovale zu Bögen.
String bodyMapExportJson() {
  final document = {
    'generator': 'apps/mobile/tool/export_body_map.dart',
    'width': _number(BodyMapGeometry.width),
    'height': _number(BodyMapGeometry.height),
    'figureWidth': _number(BodyMapGeometry.figureWidth),
    'labels': {
      for (final muscle in Muscle.values) muscle.wireValue: muscle.label,
    },
    'silhouette': [
      for (final shape in BodyMapGeometry.silhouette) _svgPath(shape),
    ],
    'abdominalLines': {
      'ys': [for (final y in BodyMapGeometry.abdominalLineYs) _number(y)],
      'x1': _number(BodyMapGeometry.abdominalLineStartX),
      'x2': _number(BodyMapGeometry.abdominalLineEndX),
    },
    'views': [
      for (final view in BodyMapGeometry.views)
        {
          'view': view.isFront ? 'front' : 'back',
          'offsetX': _number(view.offsetX),
          'layers': [
            for (final layer in view.layers)
              {
                'muscle': layer.muscle.wireValue,
                'path': layer.shapes.map(_svgPath).join(' '),
              },
          ],
        },
    ],
  };
  return '${const JsonEncoder.withIndent('  ').convert(document)}\n';
}

String _svgPath(BodyMapShape shape) => switch (shape) {
  BodyMapCurve(:final points, :final segments) => [
    'M ${_point(points.first)}',
    for (final (:c1, :c2, :end) in segments)
      'C ${_point(c1)} ${_point(c2)} ${_point(end)}',
    'Z',
  ].join(' '),
  BodyMapOval(:final center, :final width, :final height) => _oval(
    center,
    width / 2,
    height / 2,
  ),
};

String _oval(BodyMapPoint center, double rx, double ry) {
  final left = '${_format(center.x - rx)} ${_format(center.y)}';
  final right = '${_format(center.x + rx)} ${_format(center.y)}';
  final radii = '${_format(rx)} ${_format(ry)}';
  return 'M $left A $radii 0 1 0 $right A $radii 0 1 0 $left Z';
}

String _point(BodyMapPoint point) => '${_format(point.x)} ${_format(point.y)}';

/// Höchstens zwei Nachkommastellen, ohne Nullen am Ende.
String _format(double value) {
  final fixed = value.toStringAsFixed(2);
  final trimmed = fixed.replaceFirst(RegExp(r'\.?0+$'), '');
  return trimmed == '-0' ? '0' : trimmed;
}

num _number(double value) =>
    value == value.roundToDouble() ? value.toInt() : value;
