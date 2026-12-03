import 'dart:math' as math;

import 'package:flutter/cupertino.dart';

import '../../../domain/models/cardio/cardio_session.dart';
import '../../core/components/components.dart';
import '../../core/theme.dart';

/// Wo der Puls die Spur des Zonenbalkens verlässt.
enum CardioZoneOverflow {
  /// Der Puls liegt auf der Spur (oder fehlt).
  none,

  /// Unter dem linken Spurende: Zeiger links mit Pfeil nach außen.
  below,

  /// Über dem rechten Spurende: Zeiger rechts mit Pfeil nach außen.
  above,
}

/// Lage von Band und Zeiger im Zonenbalken als Anteile der Spurbreite
/// (0 links, 1 rechts). Die Spur reicht [margin] bpm über beide Grenzen des
/// Zielbereichs hinaus, so liegt das Band immer mit Luft in der Mitte.
@immutable
final class CardioZoneBarGeometry {
  const CardioZoneBarGeometry._({
    required this.minBpm,
    required this.maxBpm,
    required this.bandStart,
    required this.bandEnd,
    required this.needle,
    required this.overflow,
  });

  factory CardioZoneBarGeometry.of(CardioTargetZone zone, {int? bpm}) {
    final min = zone.lowBpm - margin;
    final max = zone.highBpm + margin;
    final span = (max - min).toDouble();
    double at(int value) => (value - min) / span;
    return CardioZoneBarGeometry._(
      minBpm: min,
      maxBpm: max,
      bandStart: at(zone.lowBpm),
      bandEnd: at(zone.highBpm),
      needle: bpm == null ? null : at(bpm).clamp(0.0, 1.0),
      overflow: _overflow(bpm, min: min, max: max),
    );
  }

  /// Luft der Spur über beiden Grenzen, in bpm.
  static const margin = 20;

  static CardioZoneOverflow _overflow(
    int? bpm, {
    required int min,
    required int max,
  }) => switch (bpm) {
    final value? when value < min => CardioZoneOverflow.below,
    final value? when value > max => CardioZoneOverflow.above,
    _ => CardioZoneOverflow.none,
  };

  /// Puls am linken und rechten Spurende.
  final int minBpm;
  final int maxBpm;

  /// Linke und rechte Kante des Zielbands.
  final double bandStart;
  final double bandEnd;

  /// Lage des Zeigers, am Rand begrenzt; null ohne Puls.
  final double? needle;
  final CardioZoneOverflow overflow;

  @override
  bool operator ==(Object other) =>
      other is CardioZoneBarGeometry &&
      other.minBpm == minBpm &&
      other.maxBpm == maxBpm &&
      other.bandStart == bandStart &&
      other.bandEnd == bandEnd &&
      other.needle == needle &&
      other.overflow == overflow;

  @override
  int get hashCode =>
      Object.hash(minBpm, maxBpm, bandStart, bandEnd, needle, overflow);
}

/// Linke Kanten der beiden Grenzzahlen unter dem Band: mittig unter den
/// Bandkanten; ist das Band zu schmal, rücken beide um die Bandmitte
/// auseinander, statt sich zu überlagern. Beide bleiben in [width].
({double low, double high}) cardioZoneLabelOffsets({
  required double width,
  required double bandStart,
  required double bandEnd,
  required double lowWidth,
  required double highWidth,
}) {
  const gap = CardioZoneBar.labelSpacing;
  final lowEdge = bandStart * width;
  final highEdge = bandEnd * width;
  var low = lowEdge - lowWidth / 2;
  var high = highEdge - highWidth / 2;
  if (low + lowWidth + gap > high) {
    final middle = (lowEdge + highEdge) / 2;
    low = middle - gap / 2 - lowWidth;
    high = middle + gap / 2;
  }
  return (
    low: low.clamp(0.0, math.max(0.0, width - lowWidth)),
    high: high.clamp(0.0, math.max(0.0, width - highWidth)),
  );
}

/// Zonenbalken unter dem Puls im Cardio-Live (R5 E #10): Spur 8 pt in
/// `track` über Zielbereich ± 20 bpm, das Zielband als Füllung in `signal`
/// (Council R4 N3; hell und HC mit 1-px-Tintenkontur `signalEdge` wie jede
/// Signalfläche, ohne Verlauf), der Zeiger 2 × 16 in `needle` am aktuellen
/// Puls. Verlässt der Puls die Spur, steht der Zeiger am Rand mit einem
/// Pfeil nach außen; ohne Puls gibt es keinen Zeiger. Darunter stehen die
/// Grenzen („120“, „140“) in `scaleLabel` an den Bandkanten.
///
/// Rein visuell: Puls und Zonenstatus („Zu hoch“ mit ↑) stehen als Zahl und
/// Wort darüber bzw. darunter, VoiceOver liest sie dort. Das Band zählt als
/// Signalfläche (`progress`), die Grenzzahlen nicht.
class CardioZoneBar extends StatelessWidget {
  const CardioZoneBar({required this.zone, required this.bpm, super.key});

  final CardioTargetZone zone;

  /// Aktueller Puls; null ohne Signal.
  final int? bpm;

  static const lowLabelKey = ValueKey('cardio-zone-bar-low');
  static const highLabelKey = ValueKey('cardio-zone-bar-high');

  /// Spurhöhe; der Zeiger überragt sie je Seite um 4 pt.
  static const trackHeight = 8.0;

  /// Abstand zwischen Spur und Grenzzahlen.
  static const labelGap = 4.0;

  /// Mindestabstand zwischen den beiden Grenzzahlen.
  static const labelSpacing = 4.0;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final geometry = CardioZoneBarGeometry.of(zone, bpm: bpm);
    return ExcludeSemantics(
      child: SizedBox(
        width: double.infinity,
        child: LayoutBuilder(
          builder: (context, constraints) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              GainerSignalSurface(
                kind: GainerSignalKind.progress,
                child: SizedBox(
                  height: GainerSizes.needleHeight,
                  child: CustomPaint(
                    painter: _ZoneBarPainter(
                      geometry: geometry,
                      track: colors.track,
                      band: colors.signal,
                      // Dunkel ist die Kontur gleich dem Signal, also aus.
                      bandEdge: colors.signalEdge == colors.signal
                          ? null
                          : colors.signalEdge,
                      needle: colors.needle,
                      panel: colors.surface,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: labelGap),
              _labels(context, colors, constraints.maxWidth, geometry),
            ],
          ),
        ),
      ),
    );
  }

  Widget _labels(
    BuildContext context,
    GainerColors colors,
    double width,
    CardioZoneBarGeometry geometry,
  ) {
    final style = GainerTypography.scaleLabel.copyWith(
      color: colors.secondaryText,
    );
    final scaler = MediaQuery.textScalerOf(context);
    final low = '${zone.lowBpm}';
    final high = '${zone.highBpm}';
    final lowSize = _measure(low, style, scaler);
    final highSize = _measure(high, style, scaler);
    final offsets = cardioZoneLabelOffsets(
      width: width,
      bandStart: geometry.bandStart,
      bandEnd: geometry.bandEnd,
      lowWidth: lowSize.width,
      highWidth: highSize.width,
    );
    return SizedBox(
      height: math.max(lowSize.height, highSize.height),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(
            left: offsets.low,
            top: 0,
            child: Text(low, key: lowLabelKey, style: style, maxLines: 1),
          ),
          Positioned(
            left: offsets.high,
            top: 0,
            child: Text(high, key: highLabelKey, style: style, maxLines: 1),
          ),
        ],
      ),
    );
  }

  static Size _measure(String text, TextStyle style, TextScaler scaler) {
    final painter = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: TextDirection.ltr,
      textScaler: scaler,
      maxLines: 1,
    )..layout();
    final size = painter.size;
    painter.dispose();
    return size;
  }
}

class _ZoneBarPainter extends CustomPainter {
  const _ZoneBarPainter({
    required this.geometry,
    required this.track,
    required this.band,
    required this.bandEdge,
    required this.needle,
    required this.panel,
  });

  final CardioZoneBarGeometry geometry;
  final Color track;
  final Color band;

  /// 1-px-Kontur des Bands (hell und HC); null ohne.
  final Color? bandEdge;
  final Color needle;

  /// Fläche des Panels: je 1 pt Aussparung neben dem Zeiger auf der Spur,
  /// damit er sich auch im Band abhebt.
  final Color panel;

  /// Pfeil nach außen neben dem Zeiger am Rand: 6 × 12 pt, mittig auf der
  /// Spur (höher als sie, kürzer als der Zeiger), 1 pt Luft zum Zeiger.
  static const _arrow = Size(6, 12);
  static const _arrowGap = 1.0;

  /// Aussparung je Seite des Zeigers.
  static const _cutout = 1.0;

  @override
  void paint(Canvas canvas, Size size) {
    final top = (size.height - CardioZoneBar.trackHeight) / 2;
    final bottom = top + CardioZoneBar.trackHeight;
    final spur = RRect.fromLTRBR(
      0,
      top,
      size.width,
      bottom,
      const Radius.circular(GainerRadii.scale),
    );
    canvas.drawRRect(spur, Paint()..color = track);
    _paintBand(canvas, spur, size.width, top: top, bottom: bottom);
    final at = geometry.needle;
    if (at == null) return;
    _paintNeedle(canvas, size, at, top: top, bottom: bottom);
    _paintArrow(canvas, size);
  }

  /// Zielband in `signal`, auf die Spur geschnitten; hell und HC mit
  /// Tintenkontur innen.
  void _paintBand(
    Canvas canvas,
    RRect spur,
    double width, {
    required double top,
    required double bottom,
  }) {
    final rect = Rect.fromLTRB(
      geometry.bandStart * width,
      top,
      geometry.bandEnd * width,
      bottom,
    );
    canvas
      ..save()
      ..clipRRect(spur)
      ..drawRect(rect, Paint()..color = band);
    if (bandEdge case final edge?) {
      canvas.drawRect(
        rect.deflate(0.5),
        Paint()
          ..color = edge
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1,
      );
    }
    canvas.restore();
  }

  void _paintNeedle(
    Canvas canvas,
    Size size,
    double at, {
    required double top,
    required double bottom,
  }) {
    const width = GainerSizes.needleWidth;
    final left = (at * size.width - width / 2).clamp(0.0, size.width - width);
    canvas
      ..save()
      ..clipRect(Offset.zero & size)
      ..drawRect(
        Rect.fromLTRB(left - _cutout, top, left + width + _cutout, bottom),
        Paint()..color = panel,
      )
      ..restore()
      ..drawRect(
        Rect.fromLTWH(left, 0, width, size.height),
        Paint()..color = needle,
      );
  }

  void _paintArrow(Canvas canvas, Size size) {
    final middle = size.height / 2;
    final top = middle - _arrow.height / 2;
    final bottom = middle + _arrow.height / 2;
    const tip = GainerSizes.needleWidth + _arrowGap;
    final path = switch (geometry.overflow) {
      CardioZoneOverflow.none => null,
      CardioZoneOverflow.below =>
        Path()
          ..moveTo(tip, middle)
          ..lineTo(tip + _arrow.width, top)
          ..lineTo(tip + _arrow.width, bottom)
          ..close(),
      CardioZoneOverflow.above =>
        Path()
          ..moveTo(size.width - tip, middle)
          ..lineTo(size.width - tip - _arrow.width, top)
          ..lineTo(size.width - tip - _arrow.width, bottom)
          ..close(),
    };
    if (path != null) canvas.drawPath(path, Paint()..color = needle);
  }

  @override
  bool shouldRepaint(_ZoneBarPainter old) =>
      old.geometry != geometry ||
      old.track != track ||
      old.band != band ||
      old.bandEdge != bandEdge ||
      old.needle != needle ||
      old.panel != panel;
}
