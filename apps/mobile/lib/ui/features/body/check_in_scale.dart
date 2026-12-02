import 'dart:math' as math;

import 'package:flutter/cupertino.dart';
import 'package:flutter/physics.dart';

import '../../../domain/models/german_number_format.dart';
import '../../core/components/components.dart';
import '../../core/theme.dart';

/// Lage von Zeiger und Vorwert auf der Waagen-Skala bei einer Breite.
///
/// Alle x-Werte in pt von links. [center] ist der Wert (in der Kontoeinheit)
/// in der Mitte der Skala.
@immutable
class CheckInScaleLayout {
  const CheckInScaleLayout({
    required this.center,
    required this.needleX,
    required this.markerX,
    required this.edge,
  });

  /// Wert in der Mitte der Skala.
  final double center;

  /// Zeiger auf der Eingabe; `null` ohne Eingabe.
  final double? needleX;

  /// Hohles Dreieck auf dem Vorwert; `null` ohne Vorwert.
  final double? markerX;

  /// Liegt die Eingabe außerhalb des Ausschnitts, steht der Zeiger am Rand:
  /// −1 links, 1 rechts, sonst 0.
  final int edge;

  @override
  bool operator ==(Object other) =>
      other is CheckInScaleLayout &&
      other.center == center &&
      other.needleX == needleX &&
      other.markerX == markerX &&
      other.edge == edge;

  @override
  int get hashCode => Object.hash(center, needleX, markerX, edge);

  @override
  String toString() =>
      'CheckInScaleLayout(center: $center, needle: $needleX, '
      'marker: $markerX, edge: $edge)';
}

/// Rechnet aus, wo Zeiger und Vorwert auf einer Skala der Breite [width]
/// stehen; `null`, wenn es weder Eingabe noch Vorwert gibt.
///
/// - Der Ausschnitt folgt aus der Breite: 9 pt je 0,1 (Spec 5.3), auf einem
///   393-pt-iPhone also etwa ±1,8 um die Mitte.
/// - Mit beiden Werten liegt die Mitte zwischen ihnen, solange beide mit
///   Abstand [CheckInScale.edgeInset] zum Rand ins Bild passen.
/// - Sonst (Tippfehler „824“) steht der Vorwert in der Mitte und der Zeiger
///   am Rand, auf der Seite der Eingabe.
CheckInScaleLayout? checkInScaleLayout({
  required double width,
  double? value,
  double? reference,
}) {
  final input = _usable(value);
  final last = _usable(reference);
  if (input == null && last == null) return null;
  const perUnit = CheckInScale.pointsPerUnit;
  final mid = width / 2;
  double x(double center, double at) => mid + (at - center) * perUnit;
  if (input == null) {
    return CheckInScaleLayout(
      center: last!,
      needleX: null,
      markerX: mid,
      edge: 0,
    );
  }
  if (last == null) {
    return CheckInScaleLayout(
      center: input,
      needleX: mid,
      markerX: null,
      edge: 0,
    );
  }
  final usable = math.max(0, width - 2 * CheckInScale.edgeInset) / perUnit;
  if ((input - last).abs() <= usable) {
    final center = (input + last) / 2;
    return CheckInScaleLayout(
      center: center,
      needleX: x(center, input),
      markerX: x(center, last),
      edge: 0,
    );
  }
  final right = input > last;
  return CheckInScaleLayout(
    center: last,
    needleX: right ? width - CheckInScale.edgeInset : CheckInScale.edgeInset,
    markerX: mid,
    edge: right ? 1 : -1,
  );
}

double? _usable(double? value) =>
    value != null && value.isFinite && value > 0 ? value : null;

/// Waagen-Skala unter dem Gewicht im Check-in (Spec 5.3, 9.2): ein Lineal
/// mit Zeiger auf der Eingabe und einem hohlen Dreieck auf dem Vorwert.
///
/// - Hauptstrich je ganzer Einheit (14 pt, `control`) mit Zahl darunter,
///   Halb- und Nebenstriche (10 und 6 pt, `separator`) dekorativ.
/// - Der Zeiger (2 × 22 pt, `needle`) überragt die Hauptstriche um 8 pt;
///   liegt die Eingabe außerhalb, steht er am Rand mit einem Pfeil.
/// - Kein Signal und keine Differenzzahl: Die Skala wiederholt nur den
///   Feldwert und ist deshalb für VoiceOver ausgeblendet.
/// - Der Zeiger gleitet mit der kritisch gedämpften Feder der Skalen zum
///   neuen Wert; mit „Bewegung reduzieren“ springt er.
class CheckInScale extends StatefulWidget {
  const CheckInScale({required this.value, required this.reference, super.key});

  /// Eingabe in der Kontoeinheit; `null` ohne lesbare Eingabe.
  final double? value;

  /// Vorwert (jüngster Check-in) in der Kontoeinheit.
  final double? reference;

  /// 9 pt je 0,1 Einheit.
  static const double pointsPerUnit = 90;

  /// Mindestabstand von Zeiger und Dreieck zum Rand, damit der Pfeil am
  /// Rand Platz hat und nichts im Auslauf verschwindet.
  static const double edgeInset = 24;

  /// Breite des Auslaufs links und rechts, in dem die Striche verblassen.
  static const double fade = 28;

  /// Oberkante der Striche; darüber steht das Dreieck.
  static const double tickTop = 10;

  /// Hauptstrich, Halbstrich, Nebenstrich.
  static const double majorTick = 14;
  static const double halfTick = 10;
  static const double minorTick = 6;

  /// Höchste Textgröße der Zahlen unter den Hauptstrichen.
  static const double maxLabelScale = 1.3;

  @override
  State<CheckInScale> createState() => _CheckInScaleState();
}

class _CheckInScaleState extends State<CheckInScale>
    with SingleTickerProviderStateMixin {
  /// 0 → 1 vom vorigen zum aktuellen Stand.
  late final AnimationController _motion = AnimationController.unbounded(
    vsync: this,
    value: 1,
  );

  /// Stand zu Beginn der laufenden Bewegung und ihr Ziel, je Breite.
  CheckInScaleLayout? _from;
  CheckInScaleLayout? _to;
  double? _width;

  @override
  void didUpdateWidget(CheckInScale oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.value == widget.value &&
        oldWidget.reference == widget.reference) {
      return;
    }
    final width = _width;
    if (width == null) return;
    _moveTo(
      checkInScaleLayout(
        width: width,
        value: widget.value,
        reference: widget.reference,
      ),
    );
  }

  void _moveTo(CheckInScaleLayout? target) {
    final current = _current;
    _to = target;
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (current == null || target == null || reduceMotion) {
      _from = target;
      _motion.value = 1;
      return;
    }
    _from = current;
    _motion
      ..value = 0
      ..animateWith(SpringSimulation(GainerScale.spring, 0, 1, 0));
  }

  /// Stand im laufenden Bild zwischen [_from] und [_to].
  CheckInScaleLayout? get _current {
    final from = _from;
    final to = _to;
    if (from == null || to == null) return to;
    final t = _motion.value;
    double lerp(double a, double b) => a + (b - a) * t;
    double? lerpNullable(double? a, double? b) =>
        a == null || b == null ? b : lerp(a, b);
    return CheckInScaleLayout(
      center: lerp(from.center, to.center),
      needleX: lerpNullable(from.needleX, to.needleX),
      markerX: lerpNullable(from.markerX, to.markerX),
      edge: to.edge,
    );
  }

  @override
  void dispose() {
    _motion.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_usable(widget.value) == null && _usable(widget.reference) == null) {
      _width = null;
      _from = _to = null;
      return const SizedBox.shrink();
    }
    final colors = GainerDesign.colorsOf(context);
    final labelStyle = GainerTypography.scaleLabel.copyWith(
      color: colors.secondaryText,
    );
    final labelScaler = MediaQuery.textScalerOf(context)
        .clamp(maxScaleFactor: CheckInScale.maxLabelScale);
    final labelHeight = labelScaler.scale(
      (labelStyle.fontSize ?? 11) * (labelStyle.height ?? 1),
    );
    final height =
        CheckInScale.tickTop + _needleBottom + _labelGap + labelHeight;
    // Nur eine Grafik: Sie wiederholt den Feldwert ohne eigene Aussage.
    return ExcludeSemantics(
      child: SizedBox(
        key: const ValueKey('body-checkin-scale'),
        height: height,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth;
            if (_width != width) {
              // Erste Breite oder gedrehtes Gerät: ohne Bewegung neu setzen.
              _width = width;
              _from = _to = checkInScaleLayout(
                width: width,
                value: widget.value,
                reference: widget.reference,
              );
              _motion.value = 1;
            }
            return AnimatedBuilder(
              animation: _motion,
              builder: (context, _) => _frame(
                context,
                colors,
                _current!,
                width,
                labelStyle,
                labelScaler,
              ),
            );
          },
        ),
      ),
    );
  }

  /// Unterkante des Zeigers unter der Oberkante der Striche.
  static const double _needleBottom = CheckInScale.majorTick + _needleOverhang;

  /// Überstand des Zeigers über und unter dem Hauptstrich (zusammen 8 pt).
  static const double _needleOverhang =
      (GainerSizes.scaleNeedleHeight - CheckInScale.majorTick) / 2;

  /// Abstand zwischen Zeiger und Zahlen.
  static const double _labelGap = 2;

  /// Größe von Dreieck und Pfeil.
  static const double _glyph = 12;
  static const double _arrow = 14;

  Widget _frame(
    BuildContext context,
    GainerColors colors,
    CheckInScaleLayout layout,
    double width,
    TextStyle labelStyle,
    TextScaler labelScaler,
  ) {
    final needle = layout.needleX;
    final marker = layout.markerX;
    const top = CheckInScale.tickTop;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned.fill(
          // Die Striche laufen links und rechts aus; Zeiger, Dreieck und
          // Pfeil bleiben deckend.
          child: ShaderMask(
            blendMode: BlendMode.dstIn,
            shaderCallback: (bounds) => LinearGradient(
              colors: [
                colors.primaryText.withValues(alpha: 0),
                colors.primaryText,
                colors.primaryText,
                colors.primaryText.withValues(alpha: 0),
              ],
              stops: [
                0,
                _fadeStop(bounds.width),
                1 - _fadeStop(bounds.width),
                1,
              ],
            ).createShader(bounds),
            child: CustomPaint(
              painter: CheckInScalePainter(
                center: layout.center,
                major: colors.control,
                minor: colors.separator,
                labelStyle: labelStyle,
                labelScaler: labelScaler,
                labelTop: top + _needleBottom + _labelGap,
              ),
            ),
          ),
        ),
        if (marker != null)
          Positioned(
            key: const ValueKey('body-checkin-scale-marker'),
            left: marker - _glyph / 2,
            top: top - _glyph * 19 / 24,
            child: GainerGlyphIcon(
              GainerGlyph.triangleMarker,
              size: _glyph,
              color: colors.primaryText,
            ),
          ),
        if (needle != null)
          Positioned(
            key: const ValueKey('body-checkin-scale-needle'),
            left: needle - GainerSizes.needleWidth / 2,
            top: top - _needleOverhang,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: colors.needle,
                borderRadius: BorderRadius.circular(1),
              ),
              child: const SizedBox(
                width: GainerSizes.needleWidth,
                height: GainerSizes.scaleNeedleHeight,
              ),
            ),
          ),
        if (needle != null && layout.edge != 0)
          Positioned(
            key: const ValueKey('body-checkin-scale-arrow'),
            left: layout.edge > 0
                ? needle + GainerSizes.needleWidth
                : needle - GainerSizes.needleWidth - _arrow,
            top: top + CheckInScale.majorTick / 2 - _arrow / 2,
            child: Transform.flip(
              flipX: layout.edge < 0,
              child: GainerGlyphIcon(
                GainerGlyph.arrowEdge,
                size: _arrow,
                color: colors.primaryText,
              ),
            ),
          ),
      ],
    );
  }

  static double _fadeStop(double width) =>
      width <= 0 ? 0 : math.min(0.3, CheckInScale.fade / width);
}

/// Striche und Zahlen der Waagen-Skala um [center]; dekorativ.
@visibleForTesting
class CheckInScalePainter extends CustomPainter {
  CheckInScalePainter({
    required this.center,
    required this.major,
    required this.minor,
    required this.labelStyle,
    required this.labelScaler,
    required this.labelTop,
  });

  final double center;
  final Color major;
  final Color minor;
  final TextStyle labelStyle;
  final TextScaler labelScaler;
  final double labelTop;

  @override
  void paint(Canvas canvas, Size size) {
    const perTenth = CheckInScale.pointsPerUnit / 10;
    final mid = size.width / 2;
    final halfTenths = (mid / perTenth).ceil() + 1;
    final centerTenth = (center * 10).round();
    final paint = Paint()..strokeWidth = 1;
    for (
      var tenth = centerTenth - halfTenths;
      tenth <= centerTenth + halfTenths;
      tenth++
    ) {
      if (tenth < 0) continue;
      final x = mid + (tenth / 10 - center) * CheckInScale.pointsPerUnit;
      if (x < -perTenth || x > size.width + perTenth) continue;
      final (length, color) = switch (tenth % 10) {
        0 => (CheckInScale.majorTick, major),
        5 => (CheckInScale.halfTick, minor),
        _ => (CheckInScale.minorTick, minor),
      };
      // Auf halbe Pixel gesetzt, damit 1-pt-Striche scharf bleiben.
      final crisp = x.floorToDouble() + 0.5;
      canvas.drawLine(
        Offset(crisp, CheckInScale.tickTop),
        Offset(crisp, CheckInScale.tickTop + length),
        paint..color = color,
      );
      if (tenth % 10 == 0) _label(canvas, tenth ~/ 10, x, size.width);
    }
  }

  /// Zahl mittig unter dem Hauptstrich bei [x]. Eine Zahl, die über den
  /// Rand ragen würde, entfällt: halb abgeschnitten liest sie sich wie ein
  /// Darstellungsfehler, der Strich darüber läuft ohnehin aus.
  void _label(Canvas canvas, int value, double x, double width) {
    final painter = TextPainter(
      text: TextSpan(text: formatGermanNumber(value), style: labelStyle),
      textDirection: TextDirection.ltr,
      textScaler: labelScaler,
    )..layout();
    final left = x - painter.width / 2;
    if (left >= 0 && left + painter.width <= width) {
      painter.paint(canvas, Offset(left, labelTop));
    }
    painter.dispose();
  }

  @override
  bool shouldRepaint(CheckInScalePainter oldDelegate) =>
      oldDelegate.center != center ||
      oldDelegate.major != major ||
      oldDelegate.minor != minor ||
      oldDelegate.labelStyle != labelStyle ||
      oldDelegate.labelScaler != labelScaler ||
      oldDelegate.labelTop != labelTop;
}
