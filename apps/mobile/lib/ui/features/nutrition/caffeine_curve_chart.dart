import 'dart:math' as math;

import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';

import '../../../domain/models/german_number_format.dart';
import '../../../domain/models/nutrition/caffeine_curve.dart';
import '../../../domain/models/nutrition/caffeine_window.dart';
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

/// Kalendertag [day] als lokales Datum.
DateTime caffeineDateOfDay(int day) => caffeineLocalDate(
  DateTime.fromMillisecondsSinceEpoch(
    day * Duration.millisecondsPerDay,
    isUtc: true,
  ),
);

/// Titel eines Tags: „Heute“ / „Mo., 8. Dez.“.
String caffeineDayTitle(int day, {required DateTime today}) =>
    formatGermanRelativeDate(
      caffeineDateOfDay(day),
      today: today,
      weekday: true,
    );

/// Titel der Tage [firstDay] bis [lastDay]: „2.–8. Dez.“ im selben Monat,
/// sonst „28. Nov. – 4. Dez.“.
String caffeineDaysTitle(int firstDay, int lastDay, {required DateTime today}) {
  final first = caffeineDateOfDay(firstDay);
  final last = caffeineDateOfDay(lastDay);
  if (first.year == last.year && first.month == last.month) {
    return '${first.day}.–${formatGermanDate(last, today: today)}';
  }
  return '${formatGermanDate(first, today: today)} – '
      '${formatGermanDate(last, today: today)}';
}

/// Datum am Tageswechsel („8. Dez.“); das Jahr steht nur außerhalb des
/// Jahres von [now] (absolute Minute), nie abhängig von der echten Uhr.
String caffeineDayChangeLabel(int day, {required int now}) => formatGermanDate(
  caffeineDateOfDay(day),
  today: caffeineDateOfDay(now ~/ CaffeineTimeline.minutesPerDay),
);

/// Titel eines Ausschnitts: in „Tag“ der Mitteltag ([middleDay], sonst der
/// des Ausschnitts), in Woche und Monat die gezählten Tage.
String caffeineWindowTitle(
  CaffeineWindow window, {
  required DateTime today,
  int? middleDay,
}) => window.zoom == CaffeineZoom.day
    ? caffeineDayTitle(middleDay ?? window.middleDay, today: today)
    : caffeineDaysTitle(
        window.countedFirstDay,
        window.countedLastDay,
        today: today,
      );

/// Inhalt eines Ausschnitts: beide Linien als gezeichnete Werte (unter
/// 0,5 mg auf der Nulllinie) von einem Schritt vor [start] bis einen nach
/// [end], dazu Marken. Minuten sind absolut; die Schlafenszeit zählt ab
/// 00:00 jedes Tags.
typedef CaffeineChartData = ({
  CaffeineZoom zoom,
  int start,
  int end,
  List<CaffeineSample> main,
  List<CaffeineSample>? planned,
  int now,
  ({int tolerance, int bedtime}) marks,
  ({double main, double? planned}) atEnd,
});

/// Abstand der Punkte je Zoomstufe in Minuten.
int caffeineSampleStep(CaffeineZoom zoom) => switch (zoom) {
  CaffeineZoom.day => CaffeineCurve.sampleStepMinutes,
  CaffeineZoom.week => 30,
  CaffeineZoom.month => 120,
};

/// Linien des Ausschnitts [window]. „Mit Geplantem“ steht nur ab jetzt und
/// nur, wenn es sich im Ausschnitt sichtbar von der Hauptlinie
/// unterscheidet.
CaffeineChartData caffeineChartData(
  CaffeineTimeline timeline,
  CaffeineWindow window,
) {
  final step = caffeineSampleStep(window.zoom);
  final from = window.start - step;
  final to = window.end + step;
  List<CaffeineSample> line(int start, double Function(int) value) => [
    for (final sample in timeline.samples(
      from: start,
      to: to,
      step: step,
      value: value,
    ))
      (
        minute: sample.minute,
        milligrams: CaffeineTimeline.plotted(sample.milligrams),
      ),
  ];
  List<CaffeineSample>? planned;
  if (timeline.now < window.end && timeline.hasPlannedThrough(window.end)) {
    final candidate = line(
      math.max(from, timeline.now),
      timeline.withPlannedAt,
    );
    final differs = candidate.any(
      (sample) =>
          sample.minute >= window.start &&
          sample.minute <= window.end &&
          (sample.milligrams -
                      CaffeineTimeline.plotted(timeline.mainAt(sample.minute)))
                  .abs() >=
              0.5,
    );
    if (differs) planned = candidate;
  }
  final day = timeline.day(CaffeineTimeline.dateOfDayNumber(window.middleDay));
  return (
    zoom: window.zoom,
    start: window.start,
    end: window.end,
    main: line(from, timeline.mainAt),
    planned: planned,
    now: timeline.now,
    atEnd: (
      main: CaffeineTimeline.plotted(timeline.mainAt(window.end)),
      planned: planned == null
          ? null
          : CaffeineTimeline.plotted(timeline.withPlannedAt(window.end)),
    ),
    marks: (
      tolerance: timeline.settings.toleranceMilligrams,
      bedtime: day.bedtimeMinute,
    ),
  );
}

/// Punkte von [line] innerhalb des Ausschnitts.
Iterable<CaffeineSample> _visible(
  CaffeineChartData data,
  List<CaffeineSample> line,
) => line.where(
  (sample) => sample.minute >= data.start && sample.minute <= data.end,
);

/// Gezeichneter Wert von [line] bei [minute]: linear zwischen den
/// Nachbarpunkten, so wie der Painter sie verbindet.
double? _drawnAt(List<CaffeineSample> line, int minute) {
  for (var i = 1; i < line.length; i++) {
    final a = line[i - 1];
    final b = line[i];
    if (minute < a.minute || minute > b.minute) continue;
    if (a.minute == b.minute) return b.milligrams;
    final t = (minute - a.minute) / (b.minute - a.minute);
    return a.milligrams + (b.milligrams - a.milligrams) * t;
  }
  return null;
}

/// Sichtbare Punkte von [line] samt der gezeichneten Werte an beiden
/// Rändern; ein Abschnitt zwischen zwei Punkten außerhalb zählt mit.
Iterable<CaffeineSample> _drawn(
  CaffeineChartData data,
  List<CaffeineSample> line,
) sync* {
  yield* _visible(data, line);
  for (final minute in [data.start, data.end]) {
    final value = _drawnAt(line, minute);
    if (value != null) yield (minute: minute, milligrams: value);
  }
}

/// Obere Grenze der y-Achse für den Ausschnitt: über beide Linien im
/// sichtbaren Bereich und die Toleranz.
int caffeineWindowTop(CaffeineChartData data) => caffeineChartTop([
  ..._drawn(data, data.main),
  ..._drawn(data, data.planned ?? const []),
], data.marks.tolerance);

/// VoiceOver-Zusammenfassung eines Ausschnitts, der nicht den gewählten Tag
/// zeigt: Höchst- und Endwert der Hauptlinie am rechten Rand, Toleranz,
/// bei „Mit Geplantem“ dessen Endwert.
String caffeineWindowLabel(CaffeineChartData data, String title) {
  int rounded(double value) => value.round();
  final peak = _visible(
    data,
    data.main,
  ).fold<double>(0, (max, sample) => math.max(max, sample.milligrams));
  final planned = data.atEnd.planned;
  return 'Koffeinverlauf $title. Höchstens etwa '
      '${formatCaffeineMilligrams(rounded(peak))}, am Ende etwa '
      '${formatCaffeineMilligrams(rounded(data.atEnd.main))}, '
      'Toleranz ${formatCaffeineMilligrams(data.marks.tolerance)}.'
      '${planned == null ? '' : ' Mit Geplantem am Ende etwa '
                '${formatCaffeineMilligrams(rounded(planned))}.'}';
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

/// Höhe einer Beschriftungszeile über und unter der Kurvenfläche.
double caffeineLabelRowHeight(TextStyle style, TextScaler scaler) =>
    _measure('000', style, scaler).height * 1.4;

/// Breite der festen y-Achse links.
double caffeineAxisWidth(TextStyle style, TextScaler scaler) =>
    _measure('000', style, scaler).width + 8;

TextPainter _measure(String text, TextStyle style, TextScaler scaler) =>
    TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: TextDirection.ltr,
      textScaler: scaler,
    )..layout();

/// Werte der drei Gitterlinien (0, Mitte, oben) bei Skala [top].
List<double> _gridValues(double top) => [0, top / 2, top];

/// Feste y-Achse links neben dem Streifen (#774): Beschriftung 0 / Mitte /
/// oben zur gerade gezeichneten Skala [top].
class CaffeineYAxisPainter extends CustomPainter {
  CaffeineYAxisPainter({
    required this.top,
    required this.labelStyle,
    this.textScaler = TextScaler.noScaling,
  }) : super(repaint: top);

  final ValueListenable<double> top;
  final TextStyle labelStyle;
  final TextScaler textScaler;

  @override
  void paint(Canvas canvas, Size size) {
    final row = caffeineLabelRowHeight(labelStyle, textScaler);
    final bottom = size.height - row;
    final height = bottom - row;
    final scale = top.value;
    for (final value in _gridValues(scale)) {
      final label = _measure(
        formatGermanNumber(value.round()),
        labelStyle,
        textScaler,
      );
      final y = bottom - height * value / scale;
      label.paint(
        canvas,
        Offset(size.width - label.width - 6, y - label.height / 2),
      );
    }
  }

  @override
  bool shouldRepaint(covariant CaffeineYAxisPainter old) =>
      old.top != top ||
      old.labelStyle != labelStyle ||
      old.textScaler != textScaler;
}

/// Kurvenfläche des durchgehenden Koffeinverlaufs nach Vorbild der
/// Pulskurve (#752, #774). Liest bei jedem Frame den Beginn [startOf]
/// (Scroll-Position) und die Skala [top] und zeichnet nur den Ausschnitt:
/// Hauptlinie in Textfarbe, „Mit Geplantem“ gestrichelt, Toleranz als
/// waagrechte gestrichelte Linie, Achsbeschriftung an absoluten Zeitpunkten,
/// Tageswechsel, Schlafenszeiten und „Jetzt“ beschriftet, damit Farbe keine
/// Information allein trägt. Solange [ready] für den Ausschnitt falsch ist,
/// fehlen die Linien.
class CaffeineChartPainter extends CustomPainter {
  CaffeineChartPainter({
    required this.timeline,
    required this.window,
    required this.startOf,
    required this.top,
    required this.ready,
    required this.style,
    Listenable? scroll,
  }) : super(repaint: Listenable.merge([?scroll, top]));

  final CaffeineTimeline timeline;

  /// Zoomstufe und Länge; der Beginn kommt aus [startOf].
  final CaffeineWindow window;
  final int Function() startOf;
  final ValueListenable<double> top;
  final bool Function(int from, int to) ready;
  final CaffeineChartStyle style;

  /// Der gerade sichtbare Ausschnitt.
  CaffeineWindow get visible => window.at(startOf());

  /// Linien des gerade sichtbaren Ausschnitts.
  CaffeineChartData get data => caffeineChartData(timeline, visible);

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final row = caffeineLabelRowHeight(style.label, style.scaler);
    final plot = Rect.fromLTRB(0, row, size.width, size.height - row);
    final data = this.data;
    final scale = top.value;
    final painter = _ChartCanvas(
      canvas: canvas,
      style: style,
      data: data,
      scale: (
        plot: plot,
        y: (num milligrams) => plot.bottom - plot.height * milligrams / scale,
        x: (int minute) =>
            plot.left + plot.width * (minute - data.start) / window.length,
      ),
    );
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    painter.paintGrid(_gridValues(scale));
    painter.paintAxis();
    painter.paintTolerance();
    painter.paintBedtimes();
    painter.paintDayChanges();
    painter.paintNow();
    if (ready(data.start, data.end)) {
      painter.paintLine(data.main, dashed: false);
      if (data.planned case final planned?) {
        painter.paintLine(planned, dashed: true);
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant CaffeineChartPainter old) =>
      !identical(old.timeline, timeline) ||
      old.window != window ||
      old.top != top ||
      old.style != style;
}

/// Farben, Schrift und Textgröße der Kurve; gebündelt, damit die Painter
/// wenige Parameter haben.
typedef CaffeineChartStyle = ({
  CaffeineChartColors colors,
  TextStyle label,
  TextScaler scaler,
});

/// Stil aus dem Design.
CaffeineChartStyle caffeineChartStyle(BuildContext context) => (
  colors: caffeineChartColors(context),
  label: GainerTypography.caption.copyWith(
    color: GainerDesign.colorsOf(context).secondaryText,
  ),
  scaler: MediaQuery.textScalerOf(context),
);

/// Maßstab der Kurvenfläche.
typedef _Scale = ({
  Rect plot,
  double Function(num milligrams) y,
  double Function(int minute) x,
});

/// Zeichnet einen Frame der Kurvenfläche.
class _ChartCanvas {
  _ChartCanvas({
    required this.canvas,
    required this.style,
    required this.data,
    required this.scale,
  });

  final Canvas canvas;
  final CaffeineChartStyle style;
  final CaffeineChartData data;
  final _Scale scale;

  static const _day = CaffeineTimeline.minutesPerDay;

  CaffeineChartColors get colors => style.colors;
  Rect get plot => scale.plot;

  /// Rechter Rand der zuletzt gezeichneten Achsbeschriftung; überlappende
  /// fallen weg.
  double _lastLabelRight = double.negativeInfinity;

  /// Erster und letzter Tag, die den Ausschnitt berühren können.
  Iterable<int> get _days sync* {
    final first = (data.start / _day).floor() - 1;
    final last = (data.end / _day).floor();
    for (var day = first; day <= last; day++) {
      yield day;
    }
  }

  TextPainter _text(String text, {Color? color}) => _measure(
    text,
    color == null ? style.label : style.label.copyWith(color: color),
    style.scaler,
  );

  void paintGrid(List<double> values) {
    final grid = Paint()
      ..color = colors.grid
      ..strokeWidth = 0.5;
    for (final value in values) {
      final y = scale.y(value);
      canvas.drawLine(Offset(plot.left, y), Offset(plot.right, y), grid);
    }
  }

  void paintAxis() {
    switch (data.zoom) {
      case CaffeineZoom.day:
        _paintHours();
      case CaffeineZoom.week:
        _paintWeekdays();
      case CaffeineZoom.month:
        _paintMonthDays();
    }
  }

  /// Beschriftung unter der Fläche, mittig an [minute] oder wie in Apple
  /// Health rechts neben der Linie ([centered] falsch), damit sie am
  /// linken Rand ganz sichtbar bleibt.
  void _label(int minute, String text, {bool centered = true}) {
    final label = _text(text);
    final x = centered
        ? scale.x(minute) - label.width / 2
        : scale.x(minute) + 3;
    if (x < _lastLabelRight + 4) return;
    _lastLabelRight = x + label.width;
    label.paint(canvas, Offset(x, plot.bottom + 4));
  }

  /// Uhrzeiten an Vielfachen von 6 h; passen sie bei großer Schrift nicht
  /// nebeneinander, alle 12 h.
  void _paintHours() {
    final length = data.end - data.start;
    final width = _text('00:00').width + 8;
    var step = 360;
    while (step < _day && width * (length ~/ step + 1) > plot.width) {
      step *= 2;
    }
    final first = ((data.start - step) / step).ceil() * step;
    for (var minute = first; minute <= data.end + step; minute += step) {
      _vertical(minute, _thin, top: plot.bottom - 4);
      _label(minute, formatCaffeineMinute(minute % _day), centered: false);
    }
  }

  Paint get _thin => Paint()
    ..color = colors.grid
    ..strokeWidth = 1;

  void _vertical(int minute, Paint paint, {double? top}) {
    final x = scale.x(minute);
    canvas.drawLine(Offset(x, top ?? plot.top), Offset(x, plot.bottom), paint);
  }

  /// Beschriftungen über der Fläche (Schlafenszeit), damit das Datum am
  /// Tageswechsel ihnen ausweicht.
  final _topLabels = <Rect>[];

  /// In „Tag“: Tageswechsel als dünne Linie mit Datum oben rechts daneben;
  /// überdeckt es eine Schlafenszeit-Beschriftung, links daneben, sonst
  /// entfällt es.
  void paintDayChanges() {
    if (data.zoom != CaffeineZoom.day) return;
    for (final day in _days) {
      final midnight = day * _day;
      _vertical(midnight, _thin);
      final label = _text(caffeineDayChangeLabel(day, now: data.now));
      final x = scale.x(midnight);
      final y = plot.top - label.height - 2;
      final place = [x + 4, x - 4 - label.width]
          .map((left) => Offset(left, y) & label.size)
          .where((rect) => !_topLabels.any(rect.overlaps))
          .firstOrNull;
      if (place != null) label.paint(canvas, place.topLeft);
    }
  }

  static const _weekdays = ['Mo', 'Di', 'Mi', 'Do', 'Fr', 'Sa', 'So'];

  /// Wochentage mittig je Tag, dünne Linien beim Tageswechsel.
  void _paintWeekdays() {
    for (final day in _days) {
      _vertical(day * _day, _thin);
      final weekday = caffeineDateOfDay(day).weekday;
      _label(day * _day + _day ~/ 2, _weekdays[weekday - 1]);
    }
  }

  /// „1.“, „8.“, „15.“, „22.“, „29.“ des jeweiligen Kalendermonats mit
  /// dünner Linie am Tagesbeginn.
  void _paintMonthDays() {
    for (final day in _days) {
      final date = caffeineDateOfDay(day);
      if ((date.day - 1) % 7 != 0) continue;
      _vertical(day * _day, _thin);
      _label(day * _day, '${date.day}.', centered: false);
    }
  }

  /// Gestrichelte Toleranzlinie mit „Toleranz 30 mg“ darüber am linken
  /// Rand.
  void paintTolerance() {
    final y = scale.y(data.marks.tolerance);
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

  TextPainter _sleepLabel(int bedtime) =>
      _text('Schlafen ${formatCaffeineMinute(bedtime)}', color: colors.line);

  /// Tag: Schlafenszeit je Tag als Linie mit „Schlafen 23:00“ oben links
  /// daneben. Woche: je Tag eine dünne Markierung oben ohne Text. Monat:
  /// keine.
  void paintBedtimes() {
    if (data.zoom == CaffeineZoom.month) return;
    final marker = Paint()
      ..color = colors.marker
      ..strokeWidth = 1.5;
    final bedtime = data.marks.bedtime;
    for (final day in _days) {
      final minute = day * _day + bedtime;
      final x = scale.x(minute);
      if (data.zoom == CaffeineZoom.week) {
        canvas.drawLine(Offset(x, plot.top), Offset(x, plot.top + 8), marker);
        continue;
      }
      _vertical(minute, marker);
      final label = _sleepLabel(bedtime);
      final offset = Offset(x - 4 - label.width, plot.top - label.height - 2);
      label.paint(canvas, offset);
      _topLabels.add(offset & label.size);
    }
  }

  /// Senkrechte Linie „Jetzt“, wenn jetzt im Ausschnitt liegt; die
  /// Beschriftung steht innen oben, damit sie die Schlafenszeit nicht
  /// verdeckt.
  void paintNow() {
    if (data.now <= data.start || data.now >= data.end) return;
    _vertical(
      data.now,
      Paint()
        ..color = colors.label
        ..strokeWidth = 1,
    );
    final x = scale.x(data.now);
    final label = _text('Jetzt');
    final left = x - 3 - label.width < plot.left ? x + 3 : x - 3 - label.width;
    label.paint(canvas, Offset(left, plot.top + 2));
  }

  void paintLine(List<CaffeineSample> samples, {required bool dashed}) {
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
}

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
