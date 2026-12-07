import 'dart:async';

import 'package:flutter/cupertino.dart';

import '../../../domain/models/nutrition/caffeine_curve.dart';
import '../../../domain/models/nutrition/caffeine_period.dart';
import '../../core/components/components.dart';
import '../../core/german_date_time.dart';
import '../../core/theme.dart';
import 'caffeine_curve_chart.dart';
import 'caffeine_history_view_model.dart';

/// Fehlertext einer Seite, die sich nicht lesen ließ.
const caffeineHistoryError = 'Koffeinverlauf konnte nicht geladen werden.';

/// Dauer von Zoomwechsel und Sprung „Zu …“.
const _transition = Duration(milliseconds: 250);

/// Wischbarer Koffeinverlauf (#752): Segment „Tag | Woche | Monat“,
/// Periodentitel mit „Zu …“, Seiten mit Einrasten und elastischen Rändern,
/// Pinch zum Zoomen und Legende. [selected] ist die Tagessicht des
/// gewählten Tags; ihre Seite liest VoiceOver wie bisher.
class CaffeineHistoryChart extends StatelessWidget {
  const CaffeineHistoryChart({
    required this.history,
    required this.selected,
    this.height = 200,
    super.key,
  });

  final CaffeineHistoryViewModel history;
  final CaffeineCurve selected;
  final double height;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: history,
    builder: (context, _) {
      final timeline = history.timeline();
      final today = DateTime.fromMillisecondsSinceEpoch(
        timeline.today * Duration.millisecondsPerDay,
        isUtc: true,
      );
      final data = history.loadOf(history.period) == CaffeineHistoryLoad.ready
          ? caffeineChartData(timeline, history.period)
          : null;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          GainerSegmentedControl<CaffeineZoom>(
            key: const ValueKey('caffeine-zoom'),
            options: const {
              CaffeineZoom.day: 'Tag',
              CaffeineZoom.week: 'Woche',
              CaffeineZoom.month: 'Monat',
            },
            value: history.zoom,
            semanticsGroupLabel: 'Zeitraum',
            onChanged: history.setZoom,
          ),
          const SizedBox(height: GainerSpacing.s),
          _PeriodHeader(history: history, today: caffeineLocalDate(today)),
          const SizedBox(height: GainerSpacing.xs),
          _Pager(
            history: history,
            selected: selected,
            height: height,
            today: caffeineLocalDate(today),
          ),
          if (data?.planned != null) ...[
            const SizedBox(height: GainerSpacing.s),
            const CaffeineChartLegend(),
          ],
        ],
      );
    },
  );
}

/// Periodentitel und, außerhalb der Periode des gewählten Tags, „Zu …“.
class _PeriodHeader extends StatelessWidget {
  const _PeriodHeader({required this.history, required this.today});

  final CaffeineHistoryViewModel history;
  final DateTime today;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final selectedDate = caffeineLocalDate(history.selectedPeriod.firstDate);
    final target = selectedDate == today
        ? 'Heute'
        : formatGermanDate(
            caffeineLocalDate(
              CaffeinePeriod.containing(
                CaffeineZoom.day,
                history.selectedDay,
              ).firstDate,
            ),
            today: today,
          );
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Text(
            caffeinePeriodTitle(history.period, today: today),
            key: const ValueKey('caffeine-period-title'),
            style: GainerTypography.headline.copyWith(
              color: colors.primaryText,
            ),
          ),
        ),
        if (history.awayFromSelected)
          Flexible(
            child: CupertinoButton(
              key: const ValueKey('caffeine-to-selected'),
              padding: const EdgeInsets.symmetric(horizontal: GainerSpacing.xs),
              minimumSize: const Size(44, 44),
              onPressed: history.showSelected,
              child: Text(
                'Zu $target',
                textAlign: TextAlign.end,
                style: GainerTypography.body.copyWith(color: colors.accent),
              ),
            ),
          ),
      ],
    );
  }
}

/// Legende, nur wenn „Mit Geplantem“ auf der Seite steht; die Linien
/// unterscheiden sich auch ohne Farbe (durchgezogen, gestrichelt).
class CaffeineChartLegend extends StatelessWidget {
  const CaffeineChartLegend({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = caffeineChartColors(context);
    final style = GainerTypography.footnote.copyWith(color: colors.label);
    Widget item(String text, {required bool dashed}) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        CustomPaint(
          size: const Size(24, 12),
          painter: _LegendLinePainter(
            color: dashed ? colors.planned : colors.line,
            dashed: dashed,
          ),
        ),
        const SizedBox(width: GainerSpacing.xs),
        Flexible(child: Text(text, style: style)),
      ],
    );
    return Wrap(
      key: const ValueKey('caffeine-legend'),
      spacing: GainerSpacing.m,
      runSpacing: GainerSpacing.xs,
      children: [
        item('Ohne weiteres Koffein', dashed: false),
        item('Mit Geplantem', dashed: true),
      ],
    );
  }
}

class _LegendLinePainter extends CustomPainter {
  const _LegendLinePainter({required this.color, required this.dashed});

  final Color color;
  final bool dashed;

  @override
  void paint(Canvas canvas, Size size) {
    final y = size.height / 2;
    final path = Path()
      ..moveTo(0, y)
      ..lineTo(size.width, y);
    canvas.drawPath(
      dashed ? caffeineDashed(path) : path,
      Paint()
        ..color = color
        ..strokeWidth = 2
        ..style = PaintingStyle.stroke,
    );
  }

  @override
  bool shouldRepaint(covariant _LegendLinePainter old) =>
      old.color != color || old.dashed != dashed;
}

/// Seiten des Verlaufs. Je Zoomstufe ein eigener [PageView]; der Wechsel
/// blendet über, bei reduzierter Bewegung ohne Übergang.
class _Pager extends StatelessWidget {
  const _Pager({
    required this.history,
    required this.selected,
    required this.height,
    required this.today,
  });

  final CaffeineHistoryViewModel history;
  final CaffeineCurve selected;
  final double height;
  final DateTime today;

  @override
  Widget build(BuildContext context) {
    final scaler = MediaQuery.textScalerOf(context);
    final caption = GainerTypography.caption;
    // Größere Schrift braucht Platz für die Beschriftungen über und unter
    // der Fläche; die Fläche selbst bleibt gleich hoch.
    final labelHeight = scaler.scale(caption.fontSize!) * 1.4;
    final reduced = MediaQuery.disableAnimationsOf(context);
    return SizedBox(
      height: height + 2 * labelHeight,
      child: _PinchZoom(
        history: history,
        child: AnimatedSwitcher(
          duration: reduced ? Duration.zero : _transition,
          switchInCurve: Curves.easeOut,
          switchOutCurve: Curves.easeOut,
          child: !history.boundsLoaded
              ? const Center(child: CupertinoActivityIndicator())
              : _PeriodPages(
                  key: ValueKey(history.zoom),
                  history: history,
                  selected: selected,
                  today: today,
                ),
        ),
      ),
    );
  }
}

/// Pinch mit zwei Fingern: zusammenziehen unter 0,8 → gröbere Stufe,
/// auseinander über 1,25 → feinere, höchstens ein Wechsel je Geste. Liest
/// nur Zeiger und nimmt dem Wischen keine Geste weg.
class _PinchZoom extends StatefulWidget {
  const _PinchZoom({required this.history, required this.child});

  final CaffeineHistoryViewModel history;
  final Widget child;

  @override
  State<_PinchZoom> createState() => _PinchZoomState();
}

class _PinchZoomState extends State<_PinchZoom> {
  final _pointers = <int, Offset>{};
  double? _startDistance;
  bool _changed = false;

  double? get _distance {
    if (_pointers.length != 2) return null;
    final points = _pointers.values.toList();
    return (points[0] - points[1]).distance;
  }

  void _down(PointerDownEvent event) {
    _pointers[event.pointer] = event.position;
    if (_pointers.length == 2) {
      _startDistance = _distance;
      _changed = false;
    }
  }

  void _move(PointerMoveEvent event) {
    if (!_pointers.containsKey(event.pointer)) return;
    _pointers[event.pointer] = event.position;
    final start = _startDistance;
    final distance = _distance;
    if (_changed || start == null || distance == null || start == 0) return;
    final ratio = distance / start;
    final zoom = widget.history.zoom;
    final values = CaffeineZoom.values;
    CaffeineZoom? target;
    if (ratio < 0.8 && zoom.index < values.length - 1) {
      target = values[zoom.index + 1];
    } else if (ratio > 1.25 && zoom.index > 0) {
      target = values[zoom.index - 1];
    }
    if (target == null) return;
    _changed = true;
    GainerHaptics.selection();
    widget.history.setZoom(target);
  }

  void _up(PointerEvent event) {
    _pointers.remove(event.pointer);
    if (_pointers.length < 2) _startDistance = null;
  }

  @override
  Widget build(BuildContext context) => Listener(
    onPointerDown: _down,
    onPointerMove: _move,
    onPointerUp: _up,
    onPointerCancel: _up,
    child: widget.child,
  );
}

/// Ein [PageView] je Zoomstufe. Wischen folgt dem Finger, rastet je
/// Periode ein und federt an den Grenzen zurück. Ändert sich die Periode
/// anders als durch Wischen (Zoom, „Zu …“, VoiceOver), folgt die Seite.
class _PeriodPages extends StatefulWidget {
  const _PeriodPages({
    required this.history,
    required this.selected,
    required this.today,
    super.key,
  });

  final CaffeineHistoryViewModel history;
  final CaffeineCurve selected;
  final DateTime today;

  @override
  State<_PeriodPages> createState() => _PeriodPagesState();
}

class _PeriodPagesState extends State<_PeriodPages> {
  late final PageController _controller = PageController(
    initialPage: widget.history.pageOf(widget.history.period),
  );

  /// Seite, zu der gerade programmatisch gesprungen wird; währenddessen
  /// zählen die überstrichenen Seiten nicht als gewählt.
  int? _target;

  @override
  void didUpdateWidget(covariant _PeriodPages oldWidget) {
    super.didUpdateWidget(oldWidget);
    final page = widget.history.pageOf(widget.history.period);
    if (!_controller.hasClients || _target == page) return;
    final current = _controller.page?.round();
    if (current == page) return;
    WidgetsBinding.instance.addPostFrameCallback((_) => _go(page));
  }

  Future<void> _go(int page) async {
    if (!mounted || !_controller.hasClients) return;
    _target = page;
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.jumpToPage(page);
    } else {
      await _controller.animateToPage(
        page,
        duration: _transition,
        curve: Curves.easeOut,
      );
    }
    if (mounted && _target == page) _target = null;
  }

  void _changed(int page) {
    if (_target != null) return;
    widget.history.showPage(page);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final history = widget.history;
    return PageView.builder(
      key: const ValueKey('caffeine-pages'),
      controller: _controller,
      physics: const BouncingScrollPhysics(),
      itemCount: history.pageCount,
      onPageChanged: _changed,
      itemBuilder: (context, page) => _Page(
        history: history,
        period: history.periodAt(page),
        selected: widget.selected,
        today: widget.today,
      ),
    );
  }
}

/// Inhalt einer Seite je Ladezustand; VoiceOver liest sie als ein Element
/// mit Anpassen-Aktion für die nächste und vorige Periode.
class _Page extends StatelessWidget {
  const _Page({
    required this.history,
    required this.period,
    required this.selected,
    required this.today,
  });

  final CaffeineHistoryViewModel history;
  final CaffeinePeriod period;
  final CaffeineCurve selected;
  final DateTime today;

  @override
  Widget build(BuildContext context) => switch (history.loadOf(period)) {
    CaffeineHistoryLoad.loading => _loading(),
    CaffeineHistoryLoad.failed => _failed(),
    CaffeineHistoryLoad.ready => _chart(),
  };

  Widget _loading() {
    unawaited(Future.microtask(() => history.ensureLoaded(period)));
    return const Center(
      key: ValueKey('caffeine-page-loading'),
      child: CupertinoActivityIndicator(),
    );
  }

  Widget _failed() => Center(
    key: const ValueKey('caffeine-page-error'),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const GainerErrorText(caffeineHistoryError, haptic: false),
        CupertinoButton(
          key: const ValueKey('caffeine-page-retry'),
          onPressed: () => history.retry(period),
          child: const Text('Erneut versuchen'),
        ),
      ],
    ),
  );

  Widget _chart() {
    final data = caffeineChartData(history.timeline(), period);
    final isSelected =
        period.zoom == CaffeineZoom.day &&
        period.containsDay(history.selectedDay);
    final page = history.pageOf(period);
    return Semantics(
      key: isSelected ? const ValueKey('caffeine-chart') : null,
      container: true,
      label: isSelected
          ? caffeineChartLabel(selected)
          : caffeinePeriodLabel(
              data,
              caffeinePeriodTitle(period, today: today),
            ),
      hint: 'Zum Wechseln der Periode nach oben oder unten wischen.',
      onIncrease: page < history.pageCount - 1
          ? () => history.showPage(page + 1)
          : null,
      onDecrease: page > 0 ? () => history.showPage(page - 1) : null,
      excludeSemantics: true,
      child: CaffeinePeriodChart(data: data),
    );
  }
}
