import 'dart:math' as math;

import 'package:flutter/cupertino.dart';

import '../../../domain/models/german_number_format.dart';
import '../../../domain/models/nutrition/caffeine_curve.dart';
import '../../../domain/models/nutrition/caffeine_period.dart';
import '../../core/german_date_time.dart';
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

/// Textalternative zur Kurve des gewählten Tags für VoiceOver: Tagessumme,
/// Restmenge zur Schlafenszeit und Toleranz.
String caffeineChartLabel(CaffeineCurve curve) =>
    'Koffeinverlauf. Tagessumme '
    '${formatCaffeineMilligrams(curve.dailyTotalMilligrams)}, zur '
    'Schlafenszeit ${formatCaffeineMinute(curve.bedtimeMinute)} etwa '
    '${formatCaffeineMilligrams(curve.bedtimeMilligrams)}, Toleranz '
    '${formatCaffeineMilligrams(curve.settings.toleranceMilligrams)}.';

/// Lokales Datum eines Kalendertags für die Datumsformate.
DateTime caffeineLocalDate(DateTime utcMidnight) =>
    DateTime(utcMidnight.year, utcMidnight.month, utcMidnight.day);

/// Titel einer Periode: „Heute“ / „Mo., 8. Dez.“, „8.–14. Dez.“,
/// „Dezember 2026“.
String caffeinePeriodTitle(CaffeinePeriod period, {required DateTime today}) {
  final first = caffeineLocalDate(period.firstDate);
  final last = caffeineLocalDate(period.lastDate);
  switch (period.zoom) {
    case CaffeineZoom.day:
      return formatGermanRelativeDate(first, today: today, weekday: true);
    case CaffeineZoom.week:
      if (first.month == last.month) {
        return '${first.day}.–${formatGermanDate(last, today: today)}';
      }
      return '${formatGermanDate(first, today: today)} – '
          '${formatGermanDate(last, today: today)}';
    case CaffeineZoom.month:
      return formatGermanMonthYear(first);
  }
}

/// Inhalt einer Seite: beide Linien als gezeichnete Werte (unter 0,5 mg auf
/// der Nulllinie), Zeitraum und Marken. Minuten sind absolut.
typedef CaffeineChartData = ({
  CaffeinePeriod period,
  int start,
  int end,
  List<CaffeineSample> main,
  List<CaffeineSample>? planned,
  int now,
  ({int tolerance, int bedtime}) marks,
});

/// Abstand der Punkte je Zoomstufe in Minuten.
int caffeineSampleStep(CaffeineZoom zoom) => switch (zoom) {
  CaffeineZoom.day => CaffeineCurve.sampleStepMinutes,
  CaffeineZoom.week => 30,
  CaffeineZoom.month => 120,
};

/// Linien einer Periode. „Mit Geplantem“ steht nur ab jetzt und nur, wenn
/// es sich in der Periode sichtbar von der Hauptlinie unterscheidet.
CaffeineChartData caffeineChartData(
  CaffeineTimeline timeline,
  CaffeinePeriod period,
) {
  final day = timeline.day(CaffeineTimeline.dateOfDayNumber(period.firstDay));
  final start = period.startMinute;
  final end = period.endMinute(day.endMinute);
  final step = caffeineSampleStep(period.zoom);
  List<CaffeineSample> line(int from, double Function(int) value) => [
    for (final sample in timeline.samples(
      from: from,
      to: end,
      step: step,
      value: value,
    ))
      (
        minute: sample.minute,
        milligrams: CaffeineTimeline.plotted(sample.milligrams),
      ),
  ];
  final main = line(start, timeline.mainAt);
  List<CaffeineSample>? planned;
  if (timeline.now < end && timeline.hasPlannedThrough(end)) {
    final candidate = line(
      math.max(start, timeline.now),
      timeline.withPlannedAt,
    );
    final differs = candidate.any(
      (sample) =>
          (sample.milligrams -
                  CaffeineTimeline.plotted(timeline.mainAt(sample.minute)))
              .abs() >=
          0.5,
    );
    if (differs) planned = candidate;
  }
  return (
    period: period,
    start: start,
    end: end,
    main: main,
    planned: planned,
    now: timeline.now,
    marks: (
      tolerance: timeline.settings.toleranceMilligrams,
      bedtime: day.bedtimeMinute,
    ),
  );
}

/// VoiceOver-Zusammenfassung einer Seite, die nicht den gewählten Tag
/// zeigt: Höchst- und Endwert der Hauptlinie, Toleranz, bei „Mit
/// Geplantem“ dessen Endwert.
String caffeinePeriodLabel(CaffeineChartData data, String title) {
  int rounded(double value) => value.round();
  final peak = data.main.fold<double>(
    0,
    (max, sample) => math.max(max, sample.milligrams),
  );
  final planned = data.planned;
  return 'Koffeinverlauf $title. Höchstens etwa '
      '${formatCaffeineMilligrams(rounded(peak))}, am Ende etwa '
      '${formatCaffeineMilligrams(rounded(data.main.last.milligrams))}, '
      'Toleranz ${formatCaffeineMilligrams(data.marks.tolerance)}.'
      '${planned == null ? '' : ' Mit Geplantem am Ende etwa '
                '${formatCaffeineMilligrams(rounded(planned.last.milligrams))}.'}';
}

/// Farben der Kurve; gebündelt, damit der Painter wenige Parameter hat.
typedef CaffeineChartColors = ({
  Color line,
  Color planned,
  Color grid,
  Color marker,
  Color label,
});

/// Farben aus dem Design.
CaffeineChartColors caffeineChartColors(BuildContext context) {
  final colors = GainerDesign.colorsOf(context);
  return (
    line: colors.primaryText,
    planned: colors.secondaryText,
    grid: colors.separator,
    marker: colors.accent,
    label: colors.secondaryText,
  );
}

/// Eine Seite des Koffeinverlaufs nach Vorbild der Pulskurve: Hauptlinie in
/// Textfarbe, „Mit Geplantem“ gestrichelt, Toleranz als waagrechte
/// gestrichelte Linie, Schlafenszeit und „Jetzt“ senkrecht und beschriftet,
/// damit Farbe keine Information allein trägt.
class CaffeinePeriodChart extends StatelessWidget {
  const CaffeinePeriodChart({required this.data, super.key});

  final CaffeineChartData data;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    return CustomPaint(
      size: Size.infinite,
      painter: CaffeineChartPainter(
        data: data,
        colors: caffeineChartColors(context),
        labelStyle: GainerTypography.caption.copyWith(
          color: colors.secondaryText,
        ),
        textScaler: MediaQuery.textScalerOf(context),
      ),
    );
  }
}

class CaffeineChartPainter extends CustomPainter {
  const CaffeineChartPainter({
    required this.data,
    required this.colors,
    required this.labelStyle,
    this.textScaler = TextScaler.noScaling,
  });

  final CaffeineChartData data;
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
    final top = caffeineChartTop([
      ...data.main,
      ...?data.planned,
    ], data.marks.tolerance);
    final scale = (
      plot: plot,
      y: (num milligrams) => plot.bottom - plot.height * milligrams / top,
      x: (int minute) =>
          plot.left +
          plot.width * (minute - data.start) / (data.end - data.start),
    );

    _paintGrid(canvas, plot, top, scale.y);
    _paintAxis(canvas, scale);
    _paintTolerance(canvas, plot, scale.y);
    _paintBedtimes(canvas, scale);
    _paintNow(canvas, scale);
    _paintLine(canvas, data.main, scale, dashed: false);
    if (data.planned case final planned?) {
      _paintLine(canvas, planned, scale, dashed: true);
    }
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

  void _paintAxis(Canvas canvas, _Scale scale) {
    switch (data.period.zoom) {
      case CaffeineZoom.day:
        _paintHours(canvas, scale);
        _paintDayChange(canvas, scale);
      case CaffeineZoom.week:
        _paintWeekdays(canvas, scale);
      case CaffeineZoom.month:
        _paintMonthDays(canvas, scale);
    }
  }

  void _label(Canvas canvas, _Scale scale, int minute, String text) {
    final label = _text(text);
    final x = (scale.x(minute) - label.width / 2).clamp(
      scale.plot.left - label.width / 2,
      scale.plot.right - label.width,
    );
    label.paint(canvas, Offset(x, scale.plot.bottom + 4));
  }

  /// Uhrzeiten alle sechs Stunden unter der Fläche; passen sie bei großer
  /// Schrift nicht nebeneinander, alle zwölf Stunden.
  void _paintHours(Canvas canvas, _Scale scale) {
    final length = data.end - data.start;
    final width = _text('00:00').width + 8;
    var step = 360;
    while (step < CaffeineCurve.minutesPerDay &&
        width * (length ~/ step + 1) > scale.plot.width) {
      step *= 2;
    }
    for (var minute = 0; minute <= length; minute += step) {
      _label(canvas, scale, data.start + minute, formatCaffeineMinute(minute));
    }
  }

  Paint get _thin => Paint()
    ..color = colors.grid
    ..strokeWidth = 1;

  void _vertical(Canvas canvas, _Scale scale, int minute, Paint paint) {
    final x = scale.x(minute);
    canvas.drawLine(
      Offset(x, scale.plot.top),
      Offset(x, scale.plot.bottom),
      paint,
    );
  }

  /// Reicht der Tag über 24:00, steht dort eine dünne Linie mit Datum.
  void _paintDayChange(Canvas canvas, _Scale scale) {
    final midnight = data.start + CaffeineCurve.minutesPerDay;
    if (data.end <= midnight) return;
    _vertical(canvas, scale, midnight, _thin);
    final next = caffeineLocalDate(data.period.firstDate)
        .add(const Duration(days: 1));
    final label = _text('${next.day}.${next.month}.');
    label.paint(
      canvas,
      Offset(scale.x(midnight) + 3, scale.plot.bottom - label.height - 2),
    );
  }

  static const _weekdays = ['Mo', 'Di', 'Mi', 'Do', 'Fr', 'Sa', 'So'];

  /// Wochentage mittig je Tag, dünne Linien beim Tageswechsel.
  void _paintWeekdays(Canvas canvas, _Scale scale) {
    for (var day = 0; day < 7; day++) {
      final start = data.start + day * CaffeineCurve.minutesPerDay;
      if (day > 0) _vertical(canvas, scale, start, _thin);
      _label(canvas, scale, start + 720, _weekdays[day]);
    }
  }

  /// „1.“, „8.“, „15.“, „22.“, „29.“ unter dem jeweiligen Tag.
  void _paintMonthDays(Canvas canvas, _Scale scale) {
    for (var day = 1; day <= data.period.dayCount; day += 7) {
      final start = data.start + (day - 1) * CaffeineCurve.minutesPerDay;
      if (day > 1) _vertical(canvas, scale, start, _thin);
      _label(canvas, scale, start, '$day.');
    }
  }

  /// Gestrichelte Toleranzlinie mit „Toleranz 30 mg“ darüber.
  void _paintTolerance(Canvas canvas, Rect plot, double Function(num) yOf) {
    final y = yOf(data.marks.tolerance);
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
      'Toleranz ${formatCaffeineMilligrams(data.marks.tolerance)}',
    );
    label.paint(canvas, Offset(plot.left + 4, y - label.height - 2));
  }

  /// Tag: Schlafenszeit als Linie mit „Schlafen 23:00“ oben. Woche: je Tag
  /// eine dünne Markierung oben ohne Text. Monat: keine.
  void _paintBedtimes(Canvas canvas, _Scale scale) {
    final marker = Paint()
      ..color = colors.marker
      ..strokeWidth = 1.5;
    switch (data.period.zoom) {
      case CaffeineZoom.day:
        final minute = data.start + data.marks.bedtime;
        _vertical(canvas, scale, minute, marker);
        _topLabel(
          canvas,
          scale,
          minute,
          'Schlafen ${formatCaffeineMinute(data.marks.bedtime)}',
        );
      case CaffeineZoom.week:
        for (var day = 0; day < 7; day++) {
          final minute =
              data.start +
              day * CaffeineCurve.minutesPerDay +
              data.marks.bedtime;
          if (minute >= data.end) continue;
          final x = scale.x(minute);
          canvas.drawLine(
            Offset(x, scale.plot.top),
            Offset(x, scale.plot.top + 8),
            marker,
          );
        }
      case CaffeineZoom.month:
        break;
    }
  }

  /// Beschriftung über der Fläche; steht die Linie weit rechts, links von
  /// ihr.
  void _topLabel(Canvas canvas, _Scale scale, int minute, String text) {
    final x = scale.x(minute);
    final label = _text(text, color: colors.line);
    final left = x + 4 + label.width > scale.plot.right
        ? x - 4 - label.width
        : x + 4;
    label.paint(canvas, Offset(left, scale.plot.top - label.height - 2));
  }

  /// Senkrechte Linie „Jetzt“, wenn jetzt in der Periode liegt; die
  /// Beschriftung steht innen oben, damit sie die Schlafenszeit nicht
  /// verdeckt.
  void _paintNow(Canvas canvas, _Scale scale) {
    if (data.now <= data.start || data.now >= data.end) return;
    _vertical(
      canvas,
      scale,
      data.now,
      Paint()
        ..color = colors.label
        ..strokeWidth = 1,
    );
    final x = scale.x(data.now);
    final label = _text('Jetzt');
    final left = x - 3 - label.width < scale.plot.left
        ? x + 3
        : x - 3 - label.width;
    label.paint(canvas, Offset(left, scale.plot.top + 2));
  }

  void _paintLine(
    Canvas canvas,
    List<CaffeineSample> samples,
    _Scale scale, {
    required bool dashed,
  }) {
    if (samples.isEmpty) return;
    final path = Path();
    for (final (index, sample) in samples.indexed) {
      final point = Offset(scale.x(sample.minute), scale.y(sample.milligrams));
      if (index == 0) {
        path.moveTo(point.dx, point.dy);
      } else {
        path.lineTo(point.dx, point.dy);
      }
    }
    final paint = Paint()
      ..color = dashed ? colors.planned : colors.line
      ..strokeWidth = 2
      ..strokeCap = dashed ? StrokeCap.butt : StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;
    canvas.drawPath(dashed ? caffeineDashed(path) : path, paint);
  }

  @override
  bool shouldRepaint(covariant CaffeineChartPainter old) =>
      old.data != data ||
      old.colors != colors ||
      old.labelStyle != labelStyle ||
      old.textScaler != textScaler;
}

/// Maßstab einer Seite.
typedef _Scale = ({
  Rect plot,
  double Function(num milligrams) y,
  double Function(int minute) x,
});

/// Gestrichelte Version von [source]: 6 px Strich, 4 px Lücke.
Path caffeineDashed(Path source) {
  final result = Path();
  for (final metric in source.computeMetrics()) {
    for (var distance = 0.0; distance < metric.length; distance += 10) {
      result.addPath(
        metric.extractPath(distance, math.min(distance + 6, metric.length)),
        Offset.zero,
      );
    }
  }
  return result;
}

/// Obere Grenze der y-Achse in vollen 50 mg über Spitze und Toleranz, mit
/// etwas Luft für die Beschriftung der Toleranz.
int caffeineChartTop(List<CaffeineSample> samples, int toleranceMilligrams) {
  final peak = samples.fold<double>(
    toleranceMilligrams.toDouble(),
    (max, sample) => math.max(max, sample.milligrams),
  );
  return math.max(50, ((peak * 1.15) / 50).ceil() * 50);
}
