import 'dart:math' as math;

import 'package:flutter/cupertino.dart';

import '../../../domain/models/training/training_schedule.dart';
import '../../core/components/components.dart';
import '../../core/theme.dart';
import '../training/training_schedule_format.dart';
import 'calendar_format.dart';
import 'calendar_view_model.dart';

/// Monatsraster ab Montag mit Markierungen je Tag. Wischen nach links oder
/// rechts wechselt den Monat; die Pfeile tun dasselbe für VoiceOver.
class CalendarMonthGrid extends StatelessWidget {
  const CalendarMonthGrid({
    required this.month,
    required this.today,
    required this.selected,
    required this.markersOf,
    required this.onSelect,
    required this.onChangeMonth,
    this.onToday,
    this.onShare,
    super.key,
  });

  /// Erster Tag des angezeigten Monats.
  final LocalDay month;
  final LocalDay today;
  final LocalDay selected;
  final List<CalendarMarker> Function(LocalDay day) markersOf;
  final ValueChanged<LocalDay> onSelect;

  /// −1 für den Vormonat, +1 für den nächsten Monat.
  final ValueChanged<int> onChangeMonth;

  /// Springt zu heute; null, solange heute gewählt und sein Monat sichtbar ist.
  final VoidCallback? onToday;

  /// Teilt den angezeigten Monat als Link; null für den laufenden Monat oder
  /// ohne Teilen-Links.
  final VoidCallback? onShare;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final days = CalendarViewModel.visibleDaysOf(month);
    return GestureDetector(
      key: const ValueKey('calendar-month-grid'),
      behavior: HitTestBehavior.opaque,
      onHorizontalDragEnd: (details) {
        final velocity = details.primaryVelocity ?? 0;
        if (velocity.abs() < 200) return;
        onChangeMonth(velocity < 0 ? 1 : -1);
      },
      child: GainerCard(
        padding: const EdgeInsets.fromLTRB(
          GainerSpacing.s,
          GainerSpacing.xs,
          GainerSpacing.s,
          GainerSpacing.s,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ..._header(context, colors),
            const SizedBox(height: GainerSpacing.xxs),
            // Das Raster wächst nur begrenzt mit der Textgröße, damit sieben
            // Spalten auch bei Textgröße 2 ohne Überlauf passen.
            MediaQuery.withClampedTextScaling(
              maxScaleFactor: 1.4,
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final width = constraints.maxWidth / 7;
                  final scale = MediaQuery.textScalerOf(context).scale(1);
                  // Wunschgröße mit Untergrenze 28, aber nie breiter als die
                  // Spalte, auch wenn sie schmaler als 30 pt ist.
                  final diameter = math.min(
                    math.max(36 * scale, 28.0),
                    math.max(width - 2, 0.0),
                  );
                  return Column(
                    children: [
                      ExcludeSemantics(
                        child: Row(
                          children: [
                            for (final day in days.take(7))
                              SizedBox(
                                width: width,
                                child: Text(
                                  scheduleWeekdayShort(day),
                                  textAlign: TextAlign.center,
                                  maxLines: 1,
                                  overflow: TextOverflow.clip,
                                  style: GainerTypography.caption.copyWith(
                                    color: colors.secondaryText,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(height: GainerSpacing.xxs),
                      for (var week = 0; week < days.length ~/ 7; week++)
                        Row(
                          children: [
                            for (final day in days.skip(week * 7).take(7))
                              SizedBox(
                                width: width,
                                child: _DayCell(
                                  day: day,
                                  diameter: diameter,
                                  inMonth: day.month == month.month,
                                  isToday: day == today,
                                  isSelected: day == selected,
                                  markers: markersOf(day),
                                  onTap: () => onSelect(day),
                                ),
                              ),
                          ],
                        ),
                    ],
                  );
                },
              ),
            ),
            if (_legendMarkers(days) case final legend
                when legend.isNotEmpty) ...[
              const SizedBox(height: GainerSpacing.xs),
              _MarkerLegend(markers: legend),
            ],
          ],
        ),
      ),
    );
  }

  /// Monatstitel mit Pfeilen als Werkzeugtasten; „Heute“ steht als tonale
  /// Kopftaste daneben, bei großer Schrift in eigener Zeile darunter, damit
  /// der Monatsname ganz bleibt. Mit der Teilen-Taste steht „Heute“ immer
  /// darunter und bei großer Schrift auch sie, damit der Titel nie weniger
  /// Platz hat als ohne sie.
  List<Widget> _header(BuildContext context, GainerColors colors) {
    final large = MediaQuery.textScalerOf(context).scale(1) > 1.3;
    final actions = _headerActions(large: large);
    return [
      Row(
        children: [
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(left: GainerSpacing.xxs),
              child: Semantics(
                header: true,
                child: Text(
                  calendarMonthTitle(month),
                  key: const ValueKey('calendar-month-title'),
                  style: GainerTypography.headline.copyWith(
                    color: colors.primaryText,
                  ),
                ),
              ),
            ),
          ),
          ...actions.inline,
          GainerToolbarButton(
            icon: CupertinoIcons.chevron_left,
            semanticLabel: 'Vorheriger Monat',
            compact: true,
            onPressed: () => onChangeMonth(-1),
          ),
          const SizedBox(width: GainerSpacing.xxs),
          GainerToolbarButton(
            icon: CupertinoIcons.chevron_right,
            semanticLabel: 'Nächster Monat',
            compact: true,
            onPressed: () => onChangeMonth(1),
          ),
        ],
      ),
      ..._belowHeader(actions.below),
    ];
  }

  /// „Heute“ und Teilen neben dem Titel ([inline], mit Abstand) oder in der
  /// Zeile darunter ([below]).
  ({List<Widget> inline, List<Widget> below}) _headerActions({
    required bool large,
  }) {
    final today = _todayButton();
    final share = _shareButton();
    final stacked = large || share != null;
    return (
      inline: [
        if (today != null && !stacked) ...[
          today,
          const SizedBox(width: GainerSpacing.xs),
        ],
        if (share != null && !large) ...[
          share,
          const SizedBox(width: GainerSpacing.xxs),
        ],
      ],
      below: [
        if (today != null && stacked) today,
        if (share != null && large) share,
      ],
    );
  }

  Widget? _todayButton() => switch (onToday) {
    final toToday? => GainerHeaderActionScope(
      child: GainerPillButton(
        key: const ValueKey('calendar-today'),
        label: 'Heute',
        variant: GainerPillVariant.tonal,
        onPressed: toToday,
      ),
    ),
    null => null,
  };

  Widget? _shareButton() => switch (onShare) {
    final toShare? => GainerToolbarButton(
      key: const ValueKey('calendar-month-share'),
      icon: CupertinoIcons.square_arrow_up,
      semanticLabel: 'Monat als Link teilen',
      compact: true,
      onPressed: toShare,
    ),
    null => null,
  };

  /// Zeile unter dem Titel, linksbündig; ohne Tasten nichts.
  static List<Widget> _belowHeader(List<Widget> actions) => [
    if (actions.isNotEmpty) ...[
      const SizedBox(height: GainerSpacing.xxs),
      Row(
        children: [
          for (final (index, action) in actions.indexed) ...[
            if (index > 0) const SizedBox(width: GainerSpacing.xs),
            action,
          ],
        ],
      ),
    ],
  ];

  /// Markierungen, die im sichtbaren Raster vorkommen, in fester Reihenfolge.
  List<CalendarMarker> _legendMarkers(List<LocalDay> days) {
    final shown = {for (final day in days) ...markersOf(day)};
    return [
      for (final marker in CalendarMarker.values)
        if (shown.contains(marker)) marker,
    ];
  }
}

/// Kurze Legende unter dem Raster. Die Tageszellen nennen ihre
/// Markierungen VoiceOver selbst, daher ohne eigene Semantik.
class _MarkerLegend extends StatelessWidget {
  const _MarkerLegend({required this.markers});

  final List<CalendarMarker> markers;

  static String _label(CalendarMarker marker) => switch (marker) {
    CalendarMarker.strength => 'Kraft',
    CalendarMarker.cardio => 'Cardio',
    CalendarMarker.checkIn => 'Check-in',
    CalendarMarker.planned => 'Geplant',
    CalendarMarker.missed => 'Verpasst',
  };

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    return ExcludeSemantics(
      child: Padding(
        key: const ValueKey('calendar-legend'),
        padding: const EdgeInsets.symmetric(horizontal: GainerSpacing.xs),
        child: Wrap(
          alignment: WrapAlignment.center,
          spacing: GainerSpacing.m,
          runSpacing: GainerSpacing.xxs,
          children: [
            for (final marker in markers)
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CalendarMarkerDot(marker: marker),
                  const SizedBox(width: GainerSpacing.xxs + 2),
                  Text(
                    _label(marker),
                    style: GainerTypography.caption.copyWith(
                      color: colors.secondaryText,
                    ),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

/// Rahmen der Auswahl und Abstand der Umkehrung darin (Spec 3.4).
const double _frame = 1.5;
const double _frameGap = 2;

class _DayCell extends StatelessWidget {
  const _DayCell({
    required this.day,
    required this.diameter,
    required this.inMonth,
    required this.isToday,
    required this.isSelected,
    required this.markers,
    required this.onTap,
  });

  final LocalDay day;

  /// Seitenlänge des quadratischen Felds.
  final double diameter;
  final bool inMonth;
  final bool isToday;
  final bool isSelected;
  final List<CalendarMarker> markers;
  final VoidCallback onTap;

  FontWeight get _weight =>
      isToday || isSelected ? FontWeight.w600 : FontWeight.w400;

  Color _textColor(GainerColors colors) {
    if (isToday) return colors.onAccent;
    if (inMonth) return colors.primaryText;
    return colors.placeholderText;
  }

  /// Heute ist eine Umkehrung; gewählt trägt einen Rahmen in Textfarbe.
  /// Heute und gewählt: Umkehrung im Rahmen, 2 pt Abstand (Spec 3.4).
  Widget _face(GainerColors colors) {
    final number = Text(
      '${day.day}',
      maxLines: 1,
      style: GainerTypography.body.copyWith(
        color: _textColor(colors),
        fontWeight: _weight,
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
    );
    final radius = BorderRadius.circular(GainerRadii.chip);
    final inverted = isToday && isSelected
        ? Container(
            key: const ValueKey('calendar-today-fill'),
            margin: const EdgeInsets.all(_frameGap),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: colors.accent,
              borderRadius: BorderRadius.circular(
                GainerRadii.chip - _frame - _frameGap,
              ),
            ),
            child: number,
          )
        : number;
    return Container(
      width: diameter,
      height: diameter,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: isToday && !isSelected ? colors.accent : null,
        borderRadius: radius,
        border: isSelected
            ? Border.all(color: colors.primaryText, width: _frame)
            : null,
      ),
      child: inverted,
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final label = [
      if (isToday) 'Heute',
      calendarDayLabel(day),
      for (final marker in markers) marker.label,
    ].join(', ');
    return GainerPressable(
      key: ValueKey('calendar-day-${day.toIso()}'),
      selected: isSelected,
      semanticLabel: label,
      effect: GainerPressEffect.dim,
      // Die Spalte bestimmt die Breite; bei sieben Spalten ist sie ab 375 pt
      // Bildschirmbreite mindestens 44 pt, die Höhe ebenso.
      minSize: 0,
      onTap: () {
        GainerHaptics.selection();
        onTap();
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _face(colors),
            const SizedBox(height: 3),
            SizedBox(
              height: _dotSize,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (var i = 0; i < markers.length; i++) ...[
                    if (i > 0) const SizedBox(width: 2),
                    CalendarMarkerDot(marker: markers[i]),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

const double _dotSize = 6;

/// Form eines Kalenderpunkts. Sie trägt die Bedeutung zusätzlich zur Farbe
/// (WCAG 1.4.1): Erledigtes ist gefüllt (Kraft rund, Cardio als Raute,
/// Check-in eckig), Geplantes ein Ring, Verpasstes ein Kreuz.
enum CalendarMarkerShape { circle, diamond, square, ring, cross }

CalendarMarkerShape calendarMarkerShape(CalendarMarker marker) =>
    switch (marker) {
      CalendarMarker.strength => CalendarMarkerShape.circle,
      CalendarMarker.cardio => CalendarMarkerShape.diamond,
      CalendarMarker.checkIn => CalendarMarkerShape.square,
      CalendarMarker.planned => CalendarMarkerShape.ring,
      CalendarMarker.missed => CalendarMarkerShape.cross,
    };

/// Farbe einer Markierung (Spec 3.4): Die Form trägt die Bedeutung, Farbe
/// hat nur „verpasst“ (Warnfarbe).
Color calendarMarkerColor(CalendarMarker marker, GainerColors colors) =>
    switch (marker) {
      CalendarMarker.strength || CalendarMarker.cardio => colors.primaryText,
      CalendarMarker.checkIn => colors.secondaryText,
      CalendarMarker.planned => colors.control,
      CalendarMarker.missed => colors.warning,
    };

/// Punkt einer Markierung in Raster und Legende, in Form
/// ([calendarMarkerShape]) und Farbe ([calendarMarkerColor]).
class CalendarMarkerDot extends StatelessWidget {
  const CalendarMarkerDot({required this.marker, super.key});

  final CalendarMarker marker;

  @override
  Widget build(BuildContext context) {
    final color = calendarMarkerColor(marker, GainerDesign.colorsOf(context));
    return SizedBox.square(
      dimension: _dotSize,
      child: CustomPaint(
        painter: _MarkerPainter(
          shape: calendarMarkerShape(marker),
          color: color,
        ),
      ),
    );
  }
}

class _MarkerPainter extends CustomPainter {
  const _MarkerPainter({required this.shape, required this.color});

  final CalendarMarkerShape shape;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final bounds = Offset.zero & size;
    final center = bounds.center;
    final fill = Paint()..color = color;
    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    switch (shape) {
      case CalendarMarkerShape.circle:
        canvas.drawCircle(center, size.shortestSide / 2, fill);
      case CalendarMarkerShape.diamond:
        canvas.drawPath(
          Path()
            ..moveTo(center.dx, bounds.top)
            ..lineTo(bounds.right, center.dy)
            ..lineTo(center.dx, bounds.bottom)
            ..lineTo(bounds.left, center.dy)
            ..close(),
          fill,
        );
      case CalendarMarkerShape.square:
        canvas.drawRRect(
          RRect.fromRectAndRadius(bounds, const Radius.circular(1.2)),
          fill,
        );
      case CalendarMarkerShape.ring:
        canvas.drawCircle(center, (size.shortestSide - 1.5) / 2, stroke);
      case CalendarMarkerShape.cross:
        // Ein Kreuz statt eines durchgestrichenen Rings: Bei 6 pt liefe
        // „⊘“ zu einem vollen Punkt zu.
        final inner = bounds.deflate(.75);
        stroke.strokeCap = StrokeCap.round;
        canvas
          ..drawLine(inner.topLeft, inner.bottomRight, stroke)
          ..drawLine(inner.bottomLeft, inner.topRight, stroke);
    }
  }

  @override
  bool shouldRepaint(_MarkerPainter old) =>
      old.shape != shape || old.color != color;
}
