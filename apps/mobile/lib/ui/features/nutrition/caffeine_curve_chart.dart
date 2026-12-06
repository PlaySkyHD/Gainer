import 'dart:math' as math;

import 'package:flutter/cupertino.dart';

import '../../../domain/models/german_number_format.dart';
import '../../../domain/models/nutrition/caffeine_curve.dart';
import '../../core/theme.dart';

/// „150 mg“ mit Tausenderpunkt.
String formatCaffeineMilligrams(int milligrams) =>
    '${formatGermanNumber(milligrams)} mg';

/// Minute ab 00:00 des gewählten Tags als Uhrzeit; nach Mitternacht wieder
/// ab 00:00 („01:00“), 24:00 als „24:00“.
String formatCaffeineMinute(int minute) {
  if (minute == CaffeineCurve.minutesPerDay) return '24:00';
  final wrapped = minute % CaffeineCurve.minutesPerDay;
  final hours = (wrapped ~/ 60).toString().padLeft(2, '0');
  final minutes = (wrapped % 60).toString().padLeft(2, '0');
  return '$hours:$minutes';
}

/// Textalternative zur Kurve für VoiceOver: Tagessumme, Restmenge zur
/// Schlafenszeit und Toleranz.
String caffeineChartLabel(CaffeineCurve curve) =>
    'Koffeinverlauf. Tagessumme '
    '${formatCaffeineMilligrams(curve.dailyTotalMilligrams)}, zur '
    'Schlafenszeit ${formatCaffeineMinute(curve.bedtimeMinute)} etwa '
    '${formatCaffeineMilligrams(curve.bedtimeMilligrams)}, Toleranz '
    '${formatCaffeineMilligrams(curve.settings.toleranceMilligrams)}.';

/// Geschätzte Restmenge Koffein von 00:00 bis zum Kurvenende (D6), nach
/// Vorbild der Pulskurve: Linie in Textfarbe, Schlafenszeit als senkrechte
/// durchgezogene Linie und Toleranz als waagrechte gestrichelte Linie, beide
/// beschriftet, damit Farbe keine Information allein trägt. Für VoiceOver
/// ein Element mit Zusammenfassung ([caffeineChartLabel]).
class CaffeineCurveChart extends StatelessWidget {
  const CaffeineCurveChart({required this.curve, this.height = 200, super.key});

  final CaffeineCurve curve;
  final double height;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final scaler = MediaQuery.textScalerOf(context);
    final labelStyle = GainerTypography.caption.copyWith(
      color: colors.secondaryText,
    );
    // Größere Schrift braucht Platz für die Beschriftungen über und unter
    // der Fläche; die Fläche selbst bleibt gleich hoch.
    final labelHeight = scaler.scale(labelStyle.fontSize!) * 1.4;
    return Semantics(
      key: const ValueKey('caffeine-chart'),
      container: true,
      label: caffeineChartLabel(curve),
      excludeSemantics: true,
      child: SizedBox(
        height: height + 2 * labelHeight,
        child: CustomPaint(
          size: Size.infinite,
          painter: CaffeineChartPainter(
            samples: curve.samples(),
            endMinute: curve.endMinute,
            bedtimeMinute: curve.bedtimeMinute,
            toleranceMilligrams: curve.settings.toleranceMilligrams,
            colors: (
              line: colors.primaryText,
              grid: colors.separator,
              marker: colors.accent,
              label: colors.secondaryText,
            ),
            labelStyle: labelStyle,
            textScaler: scaler,
          ),
        ),
      ),
    );
  }
}

/// Farben der Kurve; gebündelt, damit der Painter wenige Parameter hat.
typedef CaffeineChartColors = ({
  Color line,
  Color grid,
  Color marker,
  Color label,
});

class CaffeineChartPainter extends CustomPainter {
  const CaffeineChartPainter({
    required this.samples,
    required this.endMinute,
    required this.bedtimeMinute,
    required this.toleranceMilligrams,
    required this.colors,
    required this.labelStyle,
    this.textScaler = TextScaler.noScaling,
  });

  final List<({int minute, double milligrams})> samples;
  final int endMinute;
  final int bedtimeMinute;
  final int toleranceMilligrams;
  final CaffeineChartColors colors;
  final TextStyle labelStyle;
  final TextScaler textScaler;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final axis = _text('000');
    final labelHeight = axis.height * 1.4;
    final plot = Rect.fromLTRB(
      axis.width + 8,
      labelHeight,
      size.width - 2,
      size.height - labelHeight,
    );
    final top = caffeineChartTop(samples, toleranceMilligrams);
    double yOf(num milligrams) => plot.bottom - plot.height * milligrams / top;
    double xOf(int minute) => plot.left + plot.width * minute / endMinute;

    _paintGrid(canvas, plot, top, yOf);
    _paintHours(canvas, plot, xOf);
    _paintTolerance(canvas, plot, yOf);
    _paintBedtime(canvas, plot, xOf);
    _paintLine(canvas, xOf, yOf);
  }

  TextPainter _text(String text, {Color? color}) => TextPainter(
    text: TextSpan(
      text: text,
      style: color == null ? labelStyle : labelStyle.copyWith(color: color),
    ),
    textDirection: TextDirection.ltr,
    textScaler: textScaler,
  )..layout();

  void _paintGrid(Canvas canvas, Rect plot, int top, double Function(num) yOf) {
    final grid = Paint()
      ..color = colors.grid
      ..strokeWidth = 0.5;
    for (final value in {0, top ~/ 2, top}) {
      final y = yOf(value);
      canvas.drawLine(Offset(plot.left, y), Offset(plot.right, y), grid);
      final label = _text(formatGermanNumber(value));
      label.paint(
        canvas,
        Offset(plot.left - label.width - 6, y - label.height / 2),
      );
    }
  }

  /// Uhrzeiten alle sechs Stunden unter der Fläche; passen sie bei großer
  /// Schrift nicht nebeneinander, alle zwölf Stunden.
  void _paintHours(Canvas canvas, Rect plot, double Function(int) xOf) {
    final width = _text('00:00').width + 8;
    var step = 360;
    while (step < CaffeineCurve.minutesPerDay &&
        width * (endMinute ~/ step + 1) > plot.width) {
      step *= 2;
    }
    for (var minute = 0; minute <= endMinute; minute += step) {
      final label = _text(formatCaffeineMinute(minute));
      final x = (xOf(minute) - label.width / 2).clamp(
        plot.left - label.width / 2,
        plot.right - label.width,
      );
      label.paint(canvas, Offset(x, plot.bottom + 4));
    }
  }

  /// Gestrichelte Toleranzlinie mit „Toleranz 30 mg“ darüber.
  void _paintTolerance(Canvas canvas, Rect plot, double Function(num) yOf) {
    final y = yOf(toleranceMilligrams);
    final dash = Paint()
      ..color = colors.label
      ..strokeWidth = 1.5;
    for (var x = plot.left; x < plot.right; x += 8) {
      canvas.drawLine(
        Offset(x, y),
        Offset(math.min(x + 4, plot.right), y),
        dash,
      );
    }
    final label = _text(
      'Toleranz ${formatCaffeineMilligrams(toleranceMilligrams)}',
    );
    label.paint(canvas, Offset(plot.left + 4, y - label.height - 2));
  }

  /// Senkrechte Linie zur Schlafenszeit mit „Schlafen 23:00“ oben.
  void _paintBedtime(Canvas canvas, Rect plot, double Function(int) xOf) {
    final x = xOf(bedtimeMinute);
    canvas.drawLine(
      Offset(x, plot.top),
      Offset(x, plot.bottom),
      Paint()
        ..color = colors.marker
        ..strokeWidth = 1.5,
    );
    final label = _text(
      'Schlafen ${formatCaffeineMinute(bedtimeMinute)}',
      color: colors.line,
    );
    // Steht die Linie weit rechts, steht die Beschriftung links von ihr.
    final left = x + 4 + label.width > plot.right ? x - 4 - label.width : x + 4;
    label.paint(canvas, Offset(left, plot.top - label.height - 2));
  }

  void _paintLine(
    Canvas canvas,
    double Function(int) xOf,
    double Function(num) yOf,
  ) {
    if (samples.isEmpty) return;
    final path = Path();
    for (final (index, sample) in samples.indexed) {
      final point = Offset(xOf(sample.minute), yOf(sample.milligrams));
      if (index == 0) {
        path.moveTo(point.dx, point.dy);
      } else {
        path.lineTo(point.dx, point.dy);
      }
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = colors.line
        ..strokeWidth = 2
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..style = PaintingStyle.stroke,
    );
  }

  @override
  bool shouldRepaint(covariant CaffeineChartPainter old) =>
      old.samples != samples ||
      old.endMinute != endMinute ||
      old.bedtimeMinute != bedtimeMinute ||
      old.toleranceMilligrams != toleranceMilligrams ||
      old.colors != colors ||
      old.labelStyle != labelStyle ||
      old.textScaler != textScaler;
}

/// Obere Grenze der y-Achse in vollen 50 mg über Spitze und Toleranz, mit
/// etwas Luft für die Beschriftung der Toleranz.
int caffeineChartTop(
  List<({int minute, double milligrams})> samples,
  int toleranceMilligrams,
) {
  final peak = samples.fold<double>(
    toleranceMilligrams.toDouble(),
    (max, sample) => math.max(max, sample.milligrams),
  );
  return math.max(50, ((peak * 1.15) / 50).ceil() * 50);
}
