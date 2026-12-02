import 'package:flutter/cupertino.dart';
import 'package:flutter/physics.dart';

import '../theme.dart';
import 'gainer_signal_surface.dart';

/// Gewicht einer Skala (Spec 6.1, 5.3).
enum GainerScaleEmphasis {
  /// Leitskala: Spur 8 pt, Füllung Signal mit Kontur, Zeiger 2 × 16,
  /// Teilstriche bei 0, 25, 50, 75 und 100 %.
  lead,

  /// Segmentskala für Pausenleiste und Pausentimer: Spur 4 pt in
  /// [GainerScale.segments] Zellen mit 2 pt Lücke, Füllung Signal,
  /// Zeiger 2 × 12, keine Teilstriche.
  segmented,

  /// Nebenskala (Makros, Wasser): Spur 4 pt, Füllung `macro`, Zeiger 2 × 12.
  secondary,
}

/// Gerades Band mit Teilstrichen und Zeiger statt Ring oder Balken
/// (Grundsatz 3). Die Zahl daneben trägt die Information, der Zeiger den
/// Grafikkontrast: Er steht in `needle` über der Füllung und überragt die
/// Spur je Seite um 4 pt.
///
/// - [progress] über 1: Füllung voll in `warning`, die Spur ragt 4 pt über
///   den Zeiger hinaus (Kerbe), damit „voll“ und „über“ verschieden aussehen.
/// - [endLabel] setzt darunter „0 … 2.400 Ziel“ in `scaleLabel`.
/// - Der Zeiger folgt neuen Werten mit einer kritisch gedämpften Feder; mit
///   [animateFromZero] läuft er einmal in 450 ms von 0 an. Bei reduzierter
///   Bewegung steht er sofort.
/// - VoiceOver liest nur [semanticsLabel], etwa „1.264 von 2.400
///   Kilokalorien“.
///
/// `lead` und `segmented` markieren sich als Signalfläche (`progress`),
/// solange der Wert das Ziel nicht überschreitet.
class GainerScale extends StatefulWidget {
  const GainerScale({
    required this.progress,
    required this.semanticsLabel,
    this.emphasis = GainerScaleEmphasis.lead,
    this.segments,
    this.startLabel,
    this.endLabel,
    this.animateFromZero = false,
    super.key,
  });

  /// Anteil am Ziel; über 1 heißt über dem Ziel.
  final double progress;
  final GainerScaleEmphasis emphasis;

  /// Zellen der Segmentskala, etwa eine je 30 s Pause.
  final int? segments;

  /// Beschriftung links unter der Skala; Standard „0“, nur mit [endLabel].
  final String? startLabel;

  /// Beschriftung rechts unter der Skala, etwa „2.400 Ziel“.
  final String? endLabel;

  /// Was VoiceOver liest; leer schweigt die Skala ganz.
  final String semanticsLabel;

  /// Beim ersten Öffnen des Tages einmal von 0 an füllen.
  final bool animateFromZero;

  /// Feder für Zeiger und Füllung: kritisch gedämpft (ζ ≈ 1), etwa 300 ms.
  static const spring = SpringDescription(
    mass: 1,
    stiffness: 300,
    damping: 34.6,
  );

  /// Einmaliges Füllen von 0.
  static const fillFromZero = Duration(milliseconds: 450);

  /// Länge der Kerbe über dem Ziel.
  static const notch = 4.0;

  /// Lücke zwischen den Zellen der Segmentskala.
  static const segmentGap = 2.0;

  /// Abstand zwischen Skala und Beschriftung.
  static const labelGap = 4.0;

  @override
  State<GainerScale> createState() => _GainerScaleState();
}

class _GainerScaleState extends State<GainerScale>
    with SingleTickerProviderStateMixin {
  late final AnimationController _shown = AnimationController.unbounded(
    vsync: this,
  );
  bool _started = false;

  double get _target => widget.progress.clamp(0, 1).toDouble();

  bool _reduceMotion() => MediaQuery.maybeDisableAnimationsOf(context) ?? false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (widget.animateFromZero && !_reduceMotion()) {
      _shown.value = 0;
      _shown.animateTo(
        _target,
        duration: GainerScale.fillFromZero,
        curve: Curves.easeOutCubic,
      );
    } else {
      _shown.value = _target;
    }
  }

  @override
  void didUpdateWidget(GainerScale oldWidget) {
    super.didUpdateWidget(oldWidget);
    final target = _target;
    if (target == oldWidget.progress.clamp(0, 1)) return;
    if (_reduceMotion()) {
      _shown.value = target;
      return;
    }
    _shown.animateWith(
      SpringSimulation(
        GainerScale.spring,
        _shown.value,
        target,
        _shown.velocity,
      ),
    );
  }

  @override
  void dispose() {
    _shown.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final emphasis = widget.emphasis;
    final exceeded = widget.progress > 1;
    final lead = emphasis == GainerScaleEmphasis.lead;
    final fill = exceeded
        ? colors.warning
        : emphasis == GainerScaleEmphasis.secondary
        ? colors.macro
        : colors.signal;
    final signal = !exceeded && emphasis != GainerScaleEmphasis.secondary;
    final geometry = _ScaleGeometry.of(emphasis);
    Widget scale = SizedBox(
      width: double.infinity,
      height: geometry.height,
      child: AnimatedBuilder(
        animation: _shown,
        builder: (context, _) => CustomPaint(
          painter: _ScalePainter(
            progress: _shown.value.clamp(0, 1).toDouble(),
            exceeded: exceeded,
            geometry: geometry,
            segments: emphasis == GainerScaleEmphasis.segmented
                ? (widget.segments ?? 1).clamp(1, 1000)
                : 1,
            track: colors.track,
            fill: fill,
            // Die Kontur gilt nur für Signalflächen und ist dunkel ohne
            // „Kontrast erhöhen“ gleich dem Signal, also unsichtbar.
            edge: signal && colors.signalEdge != colors.signal
                ? colors.signalEdge
                : null,
            needle: colors.needle,
            tick: lead ? colors.control : null,
          ),
        ),
      ),
    );
    if (signal) {
      scale = GainerSignalSurface(
        kind: GainerSignalKind.progress,
        child: scale,
      );
    }
    final end = widget.endLabel;
    final content = end == null
        ? scale
        : Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              scale,
              const SizedBox(height: GainerScale.labelGap),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.startLabel ?? '0',
                    style: GainerTypography.scaleLabel.copyWith(
                      color: colors.secondaryText,
                    ),
                  ),
                  const SizedBox(width: GainerSpacing.xs),
                  Expanded(
                    child: Text(
                      end,
                      textAlign: TextAlign.end,
                      style: GainerTypography.scaleLabel.copyWith(
                        color: colors.secondaryText,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          );
    if (widget.semanticsLabel.isEmpty) return ExcludeSemantics(child: content);
    return Semantics(
      container: true,
      label: widget.semanticsLabel,
      excludeSemantics: true,
      child: content,
    );
  }
}

/// Maße einer Skala in pt (Spec 5.2, 5.3).
@immutable
class _ScaleGeometry {
  const _ScaleGeometry({
    required this.track,
    required this.radius,
    required this.needle,
    required this.ticks,
  });

  factory _ScaleGeometry.of(GainerScaleEmphasis emphasis) => switch (emphasis) {
    GainerScaleEmphasis.lead => const _ScaleGeometry(
      track: 8,
      radius: GainerRadii.scale,
      needle: GainerSizes.needleHeight,
      ticks: true,
    ),
    _ => const _ScaleGeometry(
      track: 4,
      radius: GainerRadii.scaleSmall,
      needle: GainerSizes.needleHeightSmall,
      ticks: false,
    ),
  };

  final double track;
  final double radius;
  final double needle;
  final bool ticks;

  /// Oberkante der Spur: Der Zeiger steht mittig und beginnt bei 0.
  double get trackTop => (needle - track) / 2;
  double get trackBottom => trackTop + track;

  /// Oberkante der Teilstriche, 2 pt unter der Spur.
  double get tickTop => trackBottom + GainerSizes.tickGap;

  double get height => ticks
      ? [
          needle,
          tickTop + GainerSizes.tick.height,
        ].reduce((a, b) => a > b ? a : b)
      : needle;

  @override
  bool operator ==(Object other) =>
      other is _ScaleGeometry &&
      other.track == track &&
      other.radius == radius &&
      other.needle == needle &&
      other.ticks == ticks;

  @override
  int get hashCode => Object.hash(track, radius, needle, ticks);
}

class _ScalePainter extends CustomPainter {
  const _ScalePainter({
    required this.progress,
    required this.exceeded,
    required this.geometry,
    required this.segments,
    required this.track,
    required this.fill,
    required this.edge,
    required this.needle,
    required this.tick,
  });

  /// Angezeigter Anteil 0 bis 1.
  final double progress;
  final bool exceeded;
  final _ScaleGeometry geometry;
  final int segments;
  final Color track;
  final Color fill;

  /// Kontur der Signalfüllung; null ohne sichtbare Kontur.
  final Color? edge;
  final Color needle;

  /// Farbe der Teilstriche; null ohne Teilstriche.
  final Color? tick;

  @override
  void paint(Canvas canvas, Size size) {
    final width = size.width;
    final top = geometry.trackTop;
    final radius = Radius.circular(geometry.radius);
    // Über dem Ziel endet die Füllung 4 pt vor dem Ende der Spur.
    final end = exceeded ? width - GainerScale.notch : width;
    final x = exceeded ? end : progress * end;

    final cells = <RRect>[];
    if (segments <= 1) {
      cells.add(RRect.fromLTRBR(0, top, width, geometry.trackBottom, radius));
    } else {
      final gap = GainerScale.segmentGap;
      final cell = (width - gap * (segments - 1)) / segments;
      for (var i = 0; i < segments; i++) {
        final left = i * (cell + gap);
        cells.add(
          RRect.fromLTRBR(left, top, left + cell, geometry.trackBottom, radius),
        );
      }
    }

    final trackPaint = Paint()..color = track;
    final fillPaint = Paint()..color = fill;
    final edgeColor = edge;
    for (final cell in cells) {
      canvas.drawRRect(cell, trackPaint);
      final right = x.clamp(cell.left, cell.right);
      if (right <= cell.left) continue;
      final filled = Rect.fromLTRB(cell.left, cell.top, right, cell.bottom);
      canvas
        ..save()
        ..clipRRect(cell)
        ..drawRect(filled, fillPaint);
      if (edgeColor != null) {
        canvas.drawRect(
          filled.deflate(0.5),
          Paint()
            ..color = edgeColor
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1,
        );
      }
      canvas.restore();
    }

    final tickColor = tick;
    if (tickColor != null) {
      final tickPaint = Paint()..color = tickColor;
      const tickSize = GainerSizes.tick;
      for (var i = 0; i <= 4; i++) {
        final center = (width * i / 4).clamp(
          tickSize.width / 2,
          width - tickSize.width / 2,
        );
        canvas.drawRect(
          Rect.fromLTWH(
            center - tickSize.width / 2,
            geometry.tickTop,
            tickSize.width,
            tickSize.height,
          ),
          tickPaint,
        );
      }
    }

    // Zeiger zuletzt, über Füllung und Spur.
    const needleWidth = GainerSizes.needleWidth;
    final left = exceeded
        ? end - needleWidth
        : (x - needleWidth / 2).clamp(0.0, width - needleWidth);
    canvas.drawRect(
      Rect.fromLTWH(left, 0, needleWidth, geometry.needle),
      Paint()..color = needle,
    );
  }

  @override
  bool shouldRepaint(_ScalePainter old) =>
      old.progress != progress ||
      old.exceeded != exceeded ||
      old.geometry != geometry ||
      old.segments != segments ||
      old.track != track ||
      old.fill != fill ||
      old.edge != edge ||
      old.needle != needle ||
      old.tick != tick;
}
