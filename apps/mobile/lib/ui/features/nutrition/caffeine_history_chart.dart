import 'dart:async';

import 'package:flutter/cupertino.dart';

import '../../../domain/models/nutrition/caffeine_curve.dart';
import '../../../domain/models/nutrition/caffeine_window.dart';
import '../../core/components/components.dart';
import '../../core/german_date_time.dart';
import '../../core/theme.dart';
import 'caffeine_curve_chart.dart';
import 'caffeine_history_view_model.dart';

/// Fehlertext eines Ausschnitts, der sich nicht lesen ließ.
const caffeineHistoryError = 'Koffeinverlauf konnte nicht geladen werden.';

/// Dauer von Zoomwechsel, Sprung „Zu …“ und Skalenanpassung.
const _transition = Duration(milliseconds: 250);

/// Durchgehender Koffeinverlauf (#752, #774): Segment „Tag | Woche |
/// Monat“, Titel mit „Zu …“, ein frei wischbarer Streifen mit fester
/// y-Achse, Pinch zum Zoomen und Legende. [selected] ist die Tagessicht des
/// gewählten Tags; ihren Ausschnitt liest VoiceOver wie bisher.
class CaffeineHistoryChart extends StatefulWidget {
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
  State<CaffeineHistoryChart> createState() => _CaffeineHistoryChartState();
}

class _CaffeineHistoryChartState extends State<CaffeineHistoryChart> {
  /// Tag in der Bildmitte, auch während des Wischens; meldet nur Wechsel.
  late final _middleDay = ValueNotifier<int>(widget.history.window.middleDay);

  @override
  void dispose() {
    _middleDay.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.history,
    builder: (context, _) {
      final history = widget.history;
      final timeline = history.timeline();
      final today = caffeineDateOfDay(timeline.today);
      final window = history.window;
      final planned =
          history.windowLoad == CaffeineHistoryLoad.ready &&
          caffeineChartData(timeline, window).planned != null;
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
          ValueListenableBuilder<int>(
            valueListenable: _middleDay,
            builder: (context, middleDay, _) => _WindowHeader(
              history: history,
              today: today,
              middleDay: middleDay,
            ),
          ),
          const SizedBox(height: GainerSpacing.xs),
          _Pager(
            history: history,
            selected: widget.selected,
            height: widget.height,
            today: today,
            middleDay: _middleDay,
          ),
          if (planned) ...[
            const SizedBox(height: GainerSpacing.s),
            const CaffeineChartLegend(),
          ],
        ],
      );
    },
  );
}

/// Titel des Ausschnitts und, wenn der gewählte Tag nicht im Blick ist,
/// „Zu …“.
class _WindowHeader extends StatelessWidget {
  const _WindowHeader({
    required this.history,
    required this.today,
    required this.middleDay,
  });

  final CaffeineHistoryViewModel history;
  final DateTime today;
  final int middleDay;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final selectedDate = caffeineDateOfDay(history.selectedDay);
    final target = selectedDate == today
        ? 'Heute'
        : formatGermanDate(selectedDate, today: today);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Text(
            caffeineWindowTitle(
              history.window,
              today: today,
              middleDay: middleDay,
            ),
            key: const ValueKey('caffeine-period-title'),
            style: GainerTypography.headline.copyWith(
              color: colors.primaryText,
            ),
          ),
        ),
        if (history.awayFromSelected(middleDay: middleDay))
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

/// Legende, nur wenn „Mit Geplantem“ im Ausschnitt steht; die Linien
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

/// Streifen des Verlaufs. Je Zoomstufe ein eigener [_TimelineStrip]; der
/// Wechsel blendet über, bei reduzierter Bewegung ohne Übergang.
class _Pager extends StatelessWidget {
  const _Pager({
    required this.history,
    required this.selected,
    required this.height,
    required this.today,
    required this.middleDay,
  });

  final CaffeineHistoryViewModel history;
  final CaffeineCurve selected;
  final double height;
  final DateTime today;
  final ValueNotifier<int> middleDay;

  @override
  Widget build(BuildContext context) {
    final scaler = MediaQuery.textScalerOf(context);
    const caption = GainerTypography.caption;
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
              : _TimelineStrip(
                  // Eindeutig je Wechsel: Beim schnellen Zurückwechseln darf der
                  // noch ausblendende Streifen derselben Stufe nicht
                  // weiterverwendet werden.
                  key: ValueKey(history.layouts),
                  history: history,
                  selected: selected,
                  today: today,
                  middleDay: middleDay,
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
    const values = CaffeineZoom.values;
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

/// Ein durchgehender Streifen je Zoomstufe (#774): feste y-Achse links,
/// rechts ein horizontaler Scrollbereich über die ganze Verlaufslänge mit
/// iOS-Schwung ohne Einrasten, der nur die Geste liefert; die Kurve zeichnet
/// [CaffeineChartPainter] am Scroll-Offset. Die Skala bleibt während Ziehen
/// und Ausrollen stehen und passt sich danach in 250 ms vom aktuellen Wert
/// an. Ändert sich der Ausschnitt anders als durch Wischen (Zoom, „Zu …“,
/// VoiceOver), fährt der Streifen dorthin.
class _TimelineStrip extends StatefulWidget {
  const _TimelineStrip({
    required this.history,
    required this.selected,
    required this.today,
    required this.middleDay,
    super.key,
  });

  final CaffeineHistoryViewModel history;
  final CaffeineCurve selected;
  final DateTime today;
  final ValueNotifier<int> middleDay;

  @override
  State<_TimelineStrip> createState() => _TimelineStripState();
}

class _TimelineStripState extends State<_TimelineStrip>
    with SingleTickerProviderStateMixin {
  ScrollController? _controller;

  /// Pixel je Minute; 0, solange nicht gemessen.
  double _pixelsPerMinute = 0;

  /// Zuletzt übernommener Ausschnitt des ViewModels.
  late CaffeineWindow _synced = widget.history.window;

  /// Gerade gezeichnete Skala; null, bis der Ausschnitt geladen ist.
  final _top = ValueNotifier<double>(50);
  bool _hasTop = false;
  double _from = 50;
  double _to = 50;
  late final _scale = AnimationController(vsync: this, duration: _transition)
    ..addListener(_animateTop);

  /// Zuletzt gefolgter Sprung ([CaffeineHistoryViewModel.jumps]).
  late int _jumps = widget.history.jumps;

  CaffeineHistoryViewModel get history => widget.history;

  /// Nur der zuletzt angemeldete Streifen ist aktiv; ein ausblendender
  /// reagiert auf nichts mehr, auch nach schnellem Zoom hin und zurück.
  bool get _current => history.isVisibleStart(_visibleStart);

  /// Blöcke, die der gerade sichtbare Ausschnitt berührt; die Lade- und
  /// Fehleranzeige folgt jedem Wechsel.
  late final _blocks = ValueNotifier<(int, int)>(_blocksOf(_synced.start));

  (int, int) _blocksOf(int start) {
    int block(int minute) =>
        (minute /
                CaffeineTimeline.minutesPerDay /
                CaffeineHistoryViewModel.blockDays)
            .floor();
    final from = start.clamp(_minStart, _maxStart);
    return (block(from), block(from + _synced.length - 1));
  }

  /// Meldet dem ViewModel den sichtbaren Beginn.
  int _visibleStart() => _start;

  /// Erlaubte Startwerte dieses Streifens.
  int get _minStart => _synced.minStart(history.left, history.right);
  int get _maxStart => _synced.maxStart(history.left, history.right);

  @override
  void initState() {
    super.initState();
    history.attachVisibleStart(_visibleStart);
    // Beim Zoomwechsel steht die Skala des neuen Ausschnitts sofort fest.
    if (history.windowLoad == CaffeineHistoryLoad.ready) {
      final top = caffeineWindowTop(
        caffeineChartData(history.timeline(), history.window),
      ).toDouble();
      _hasTop = true;
      _from = _to = _top.value = top;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.middleDay.value = history.window.middleDay;
    });
  }

  @override
  void dispose() {
    history.detachVisibleStart(_visibleStart);
    _controller?.dispose();
    _blocks.dispose();
    _scale.dispose();
    _top.dispose();
    super.dispose();
  }

  void _animateTop() {
    final t = Curves.easeOut.transform(_scale.value);
    _top.value = _from + (_to - _from) * t;
  }

  double _offsetOf(int start) => (start - _minStart) * _pixelsPerMinute;

  /// Beginn des gerade sichtbaren Ausschnitts aus dem Scroll-Offset; beim
  /// Zurückfedern auch außerhalb der Grenzen.
  int get _start {
    final controller = _controller;
    if (controller == null || !controller.hasClients || _pixelsPerMinute == 0) {
      return _synced.start;
    }
    return _minStart + (controller.offset / _pixelsPerMinute).round();
  }

  bool get _reduced => MediaQuery.disableAnimationsOf(context);

  /// Passt die Skala an den Ausschnitt des ViewModels an, wenn er geladen
  /// ist: beim ersten Mal und bei reduzierter Bewegung sofort, sonst
  /// animiert vom aktuellen Wert.
  void _fitScale() {
    if (!mounted ||
        !_current ||
        history.windowLoad != CaffeineHistoryLoad.ready) {
      return;
    }
    final target = caffeineWindowTop(
      caffeineChartData(history.timeline(), history.window),
    ).toDouble();
    // Gleiches Ziel: nur weiter, wenn ein Ziehen die Anpassung angehalten
    // hat.
    if (_hasTop &&
        target == _to &&
        (_scale.isAnimating || _top.value == target)) {
      return;
    }
    if (!_hasTop || _reduced) {
      _scale.stop();
      _hasTop = true;
      _from = _to = target;
      _top.value = target;
      return;
    }
    _from = _top.value;
    _to = target;
    unawaited(_scale.forward(from: 0));
  }

  bool get _scrolling =>
      _controller?.hasClients == true &&
      _controller!.position.isScrollingNotifier.value;

  /// Fährt zum Ausschnitt des ViewModels, wenn er sich seit dem letzten
  /// Mal geändert hat.
  void _follow() {
    if (!_current || history.jumps == _jumps) return;
    _jumps = history.jumps;
    final window = history.window;
    _synced = window;
    WidgetsBinding.instance.addPostFrameCallback((_) => _moveTo(window.start));
  }

  Future<void> _moveTo(int start) async {
    final controller = _controller;
    if (!mounted || controller == null || !controller.hasClients) return;
    final offset = _offsetOf(start);
    if ((controller.offset - offset).abs() < 0.5) {
      _fitScale();
      return;
    }
    if (_reduced) {
      controller.jumpTo(offset);
    } else {
      await controller.animateTo(
        offset,
        duration: _transition,
        curve: Curves.easeOut,
      );
    }
  }

  bool _onScroll(ScrollNotification notification) {
    if (notification.depth != 0 || !_current) return false;
    switch (notification) {
      case ScrollStartNotification():
        // Die Skala bleibt auf dem gerade gezeichneten Wert stehen.
        _scale.stop();
      case ScrollUpdateNotification():
        _blocks.value = _blocksOf(_start);
        final middle = _synced.at(_start).middleDay;
        if (middle != widget.middleDay.value) {
          widget.middleDay.value = middle;
          history.prefetch(_start);
        }
      case ScrollEndNotification():
        _settled();
    }
    return false;
  }

  /// Nach dem Ausrollen: Ausschnitt übernehmen, dann die Skala anpassen.
  void _settled() {
    final start = _start.clamp(_minStart, _maxStart);
    history.settle(start);
    _synced = history.window;
    widget.middleDay.value = history.window.middleDay;
    _fitScale();
  }

  @override
  Widget build(BuildContext context) {
    _follow();
    if (!_scrolling) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!_scrolling) _fitScale();
      });
    }
    final style = caffeineChartStyle(context);
    final axisWidth = caffeineAxisWidth(style.label, style.scaler);
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth - axisWidth - 2;
        _measure(width);
        return Row(
          children: [
            SizedBox(
              width: axisWidth,
              child: CustomPaint(
                size: Size.infinite,
                painter: CaffeineYAxisPainter(
                  top: _top,
                  labelStyle: style.label,
                  textScaler: style.scaler,
                ),
              ),
            ),
            Expanded(child: _semantics(_area(style, width))),
            const SizedBox(width: 2),
          ],
        );
      },
    );
  }

  /// Misst die Breite; bei neuer Breite bleibt der sichtbare Beginn.
  void _measure(double width) {
    final perMinute = width / _synced.length;
    if (perMinute == _pixelsPerMinute) return;
    final start = _start;
    final first = _pixelsPerMinute == 0;
    _pixelsPerMinute = perMinute;
    if (first) {
      _controller = ScrollController(
        initialScrollOffset: _offsetOf(history.window.start),
      );
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final controller = _controller;
      if (mounted && controller != null && controller.hasClients) {
        controller.jumpTo(_offsetOf(start));
      }
    });
  }

  Widget _area(CaffeineChartStyle style, double width) {
    final extent = (_maxStart - _minStart) * _pixelsPerMinute;
    return Stack(
      fit: StackFit.expand,
      children: [
        CustomPaint(
          painter: CaffeineChartPainter(
            timeline: history.timeline(),
            window: _synced,
            startOf: () => _start,
            top: _top,
            ready: (from, to) =>
                history.loadOf(from, to) == CaffeineHistoryLoad.ready,
            style: style,
            scroll: _controller,
          ),
        ),
        NotificationListener<ScrollNotification>(
          onNotification: _onScroll,
          child: SingleChildScrollView(
            key: const ValueKey('caffeine-strip'),
            scrollDirection: Axis.horizontal,
            controller: _controller,
            physics: const BouncingScrollPhysics(
              parent: AlwaysScrollableScrollPhysics(),
            ),
            child: SizedBox(width: width + extent),
          ),
        ),
        _overlay(),
      ],
    );
  }

  /// Aktivitätsanzeige bzw. Fehler über der Fläche, solange der gerade
  /// sichtbare Ausschnitt nicht geladen ist; neu bewertet bei jedem
  /// Wechsel der berührten Blöcke und jeder Meldung des ViewModels.
  Widget _overlay() => ValueListenableBuilder<(int, int)>(
    valueListenable: _blocks,
    builder: (context, _, _) {
      final from = _start.clamp(_minStart, _maxStart);
      final to = from + _synced.length;
      return switch (history.loadOf(from, to)) {
        CaffeineHistoryLoad.ready => const SizedBox.shrink(),
        CaffeineHistoryLoad.loading => _loading(from, to),
        CaffeineHistoryLoad.failed => _failed(from, to),
      };
    },
  );

  Widget _loading(int from, int to) {
    unawaited(Future.microtask(() => history.ensureLoaded(from, to)));
    return const IgnorePointer(
      child: Center(
        key: ValueKey('caffeine-window-loading'),
        child: CupertinoActivityIndicator(),
      ),
    );
  }

  Widget _failed(int from, int to) => Center(
    key: const ValueKey('caffeine-window-error'),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const GainerErrorText(caffeineHistoryError, haptic: false),
        CupertinoButton(
          key: const ValueKey('caffeine-window-retry'),
          onPressed: () => history.retry(from, to),
          child: const Text('Erneut versuchen'),
        ),
      ],
    ),
  );

  /// VoiceOver liest den Streifen als ein Element; Anpassen verschiebt um
  /// eine Ausschnittslänge, an einer Grenze fehlt die Richtung.
  Widget _semantics(Widget child) {
    final window = history.window;
    final isSelected =
        window.zoom == CaffeineZoom.day &&
        window.middleDay == history.selectedDay;
    final ready = history.windowLoad == CaffeineHistoryLoad.ready;
    final String? label;
    if (isSelected) {
      label = caffeineChartLabel(widget.selected);
    } else if (ready) {
      label = caffeineWindowLabel(
        caffeineChartData(history.timeline(), window),
        caffeineWindowTitle(window, today: widget.today),
      );
    } else {
      label = null;
    }
    final start = window.start;
    return Semantics(
      key: const ValueKey('caffeine-chart'),
      container: true,
      label: label,
      hint: 'Zum Verschieben nach oben oder unten wischen.',
      onIncrease: history.canStep(1, from: start)
          ? () => history.step(1)
          : null,
      onDecrease: history.canStep(-1, from: start)
          ? () => history.step(-1)
          : null,
      // Den Fehler mit „Erneut versuchen“ liest VoiceOver einzeln.
      excludeSemantics: history.windowLoad != CaffeineHistoryLoad.failed,
      child: child,
    );
  }
}
