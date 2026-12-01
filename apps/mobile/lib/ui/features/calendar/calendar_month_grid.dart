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
                    math.max(32 * scale, 28.0),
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

  /// Monatstitel mit Pfeilen; „Heute“ steht daneben, bei großer Schrift in
  /// eigener Zeile darunter, damit der Monatsname ganz bleibt.
  List<Widget> _header(BuildContext context, GainerColors colors) {
    final large = MediaQuery.textScalerOf(context).scale(1) > 1.3;
    final today = switch (onToday) {
      final toToday? => CupertinoButton(
        key: const ValueKey('calendar-today'),
        padding: const EdgeInsets.symmetric(horizontal: GainerSpacing.xs),
        minimumSize: const Size(44, 44),
        onPressed: toToday,
        child: Text(
          'Heute',
          maxLines: 1,
          style: GainerTypography.body.copyWith(
            color: colors.accent,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      null => null,
    };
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
                  style: GainerTypography.cardTitle.copyWith(
                    color: colors.primaryText,
                  ),
                ),
              ),
            ),
          ),
          if (today != null && !large) today,
          _MonthButton(
            icon: CupertinoIcons.chevron_left,
            label: 'Vorheriger Monat',
            onPressed: () => onChangeMonth(-1),
          ),
          _MonthButton(
            icon: CupertinoIcons.chevron_right,
            label: 'Nächster Monat',
            onPressed: () => onChangeMonth(1),
          ),
        ],
      ),
      if (today != null && large)
        Align(alignment: Alignment.centerLeft, child: today),
    ];
  }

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

class _MonthButton extends StatelessWidget {
  const _MonthButton({
    required this.icon,
    required this.label,
    required this.onPressed,
  });

  final IconData icon;
  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      child: CupertinoButton(
        padding: EdgeInsets.zero,
        minimumSize: const Size(44, 44),
        onPressed: onPressed,
        child: Icon(icon, size: 20, color: colors.accent),
      ),
    );
  }
}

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
  final double diameter;
  final bool inMonth;
  final bool isToday;
  final bool isSelected;
  final List<CalendarMarker> markers;
  final VoidCallback onTap;

  FontWeight get _weight =>
      isToday || isSelected ? FontWeight.w600 : FontWeight.w400;

  Color? _fillColor(GainerColors colors) {
    if (!isSelected) return null;
    return isToday ? colors.accent : colors.primaryText;
  }

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final Color textColor;
    if (isSelected) {
      textColor = colors.onAccent;
    } else if (isToday) {
      textColor = colors.accent;
    } else if (inMonth) {
      textColor = colors.primaryText;
    } else {
      textColor = colors.placeholderText;
    }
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
            Container(
              width: diameter,
              height: diameter,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: _fillColor(colors),
              ),
              child: Text(
                '${day.day}',
                maxLines: 1,
                style: GainerTypography.body.copyWith(
                  color: isSelected && !isToday ? colors.background : textColor,
                  fontWeight: _weight,
                ),
              ),
            ),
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

/// Punkt einer Markierung in Raster und Legende, in Farbe und Form
/// ([calendarMarkerShape]).
class CalendarMarkerDot extends StatelessWidget {
  const CalendarMarkerDot({required this.marker, super.key});

  final CalendarMarker marker;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final brightness = CupertinoTheme.brightnessOf(context);
    final color = switch (marker) {
      CalendarMarker.strength => colors.accent,
      CalendarMarker.cardio => GainerStatusColors.cardio(brightness),
      CalendarMarker.checkIn => colors.secondaryText,
      CalendarMarker.planned => colors.accent,
      CalendarMarker.missed => colors.warning,
    };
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
    final fill = Paint()
      ..color = color
      ..isAntiAlias = true;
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
