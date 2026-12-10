import 'package:flutter/cupertino.dart';
import 'package:flutter/rendering.dart';

import '../../../data/services/platform/platform_ports.dart';
import '../../../domain/models/cardio/gps_track.dart';
import '../../core/components/components.dart';
import '../../core/theme.dart';
import 'cardio_format.dart';
import 'cardio_metric_grid.dart';
import 'cardio_session_controller.dart';
import 'cardio_zone_bar.dart';
import 'gainer_track_map.dart';

/// Hinweis der Live-Karte ohne geladene Karte (#823).
const cardioLiveMapOffline =
    'Karte ohne Verbindung. Die Aufzeichnung läuft weiter.';

/// GPS-Zustand oben rechts (#823): Symbol und Wort, damit er nicht nur an
/// der Farbe hängt. Wie die Einträge der Navigationsleiste wächst er nur
/// bis [maxTextScale] mit der Textgröße.
class CardioGpsStatus extends StatelessWidget {
  const CardioGpsStatus({required this.signal, super.key});

  final GpsSignal signal;

  static const maxTextScale = 1.3;

  @override
  Widget build(BuildContext context) => MediaQuery.withClampedTextScaling(
    maxScaleFactor: maxTextScale,
    child: Builder(builder: _status),
  );

  Widget _status(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final color = signal == GpsSignal.good
        ? colors.primaryText
        : colors.secondaryText;
    final style = GainerTypography.label.copyWith(color: color);
    return Semantics(
      key: const ValueKey('cardio-gps-status'),
      container: true,
      label: signal.label,
      excludeSemantics: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            switch (signal) {
              GpsSignal.good => CupertinoIcons.location_fill,
              GpsSignal.weak => CupertinoIcons.location,
              GpsSignal.searching => CupertinoIcons.location_slash,
            },
            size: GainerDesign.glyph(context, 15),
            color: color,
          ),
          const SizedBox(width: GainerSpacing.xxs),
          Text(signal.label, style: style),
        ],
      ),
    );
  }
}

/// Seiten „Werte“ und „Karte“ einer laufenden Einheit mit Strecke (#823)
/// mit Seitenpunkten. [details] steht auf „Werte“ unter den Kacheln (Phase,
/// Ziel, Energie, Gurt).
class CardioLiveTrackPages extends StatefulWidget {
  const CardioLiveTrackPages({
    required this.session,
    this.details = const [],
    super.key,
  });

  final CardioSessionController session;
  final List<Widget> details;

  static const pageNames = ['Werte', 'Karte'];

  @override
  State<CardioLiveTrackPages> createState() => _CardioLiveTrackPagesState();
}

class _CardioLiveTrackPagesState extends State<CardioLiveTrackPages> {
  /// Kopie der gezeichneten Punkte; wächst um die neuen Punkte jeder
  /// Abfrage, statt die ganze Strecke jede Sekunde zu kopieren.
  final _mapPoints = <GpsTrackPoint>[];

  void _catchUp(CardioTrackLive? live) {
    final count = live?.pointCount ?? 0;
    if (count < _mapPoints.length) _mapPoints.clear();
    if (count > _mapPoints.length) {
      _mapPoints.addAll(widget.session.liveTrackPoints(_mapPoints.length));
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = widget.session;
    final live = session.liveTrack;
    _catchUp(live);
    return CardioLivePager(
      names: CardioLiveTrackPages.pageNames,
      pages: [
        _ValuesPage(session: session, live: live, details: widget.details),
        _MapPage(
          session: session,
          live: live,
          points: _mapPoints,
          segmentStarts: session.liveTrackSegmentStarts,
        ),
      ],
    );
  }
}

/// Werte der Seiten aus Controller und Strecke.
class _LiveTrackValues {
  _LiveTrackValues(this.session, this.live)
    : cycling = live?.isCycling ?? session.active!.activityType.isCycling;

  final CardioSessionController session;
  final CardioTrackLive? live;
  final bool cycling;

  CardioMetric distance() {
    final meters = live?.distanceMeters ?? 0;
    return CardioMetric(
      key: const ValueKey('cardio-track-distance'),
      label: 'Distanz',
      value: formatTrackKm(meters),
      unit: 'km',
      spoken: spokenTrackKm(meters),
    );
  }

  /// Tempo aktuell; in der Pause, im Stand und zu Fuß vor 200 m „–“.
  CardioMetric current() => _tempo(
    key: const ValueKey('cardio-track-tempo'),
    label: cycling ? 'km/h' : 'Tempo',
    spokenLabel: 'Tempo',
    value: live?.current,
  );

  CardioMetric average() => _tempo(
    key: const ValueKey('cardio-track-average'),
    label: cycling ? 'Ø km/h' : 'Ø Tempo',
    spokenLabel: 'Durchschnittliches Tempo',
    value: live?.average,
  );

  CardioMetric _tempo({
    required Key key,
    required String label,
    required String spokenLabel,
    required double? value,
  }) {
    if (value == null) {
      return CardioMetric(
        key: key,
        label: label,
        spokenLabel: spokenLabel,
        value: '–',
        spoken: 'kein Wert',
      );
    }
    return CardioMetric(
      key: key,
      label: label,
      spokenLabel: spokenLabel,
      value: formatTrackTempo(value, cycling: cycling),
      unit: cycling ? 'km/h' : '/km',
      spoken: spokenTrackTempo(value, cycling: cycling),
    );
  }

  CardioMetric pulse(BuildContext context, {bool withZone = true}) {
    final bpm = session.liveBpm;
    final state = session.zoneState;
    final outside =
        state == HeartRateZoneState.above || state == HeartRateZoneState.below;
    final zoneLabel = cardioZoneLabel(
      state,
      hasSensor: session.sensorId != null,
    );
    return CardioMetric(
      key: const ValueKey('cardio-track-pulse'),
      label: 'Puls',
      value: bpm?.toString() ?? '–',
      unit: bpm == null ? null : 'bpm',
      spoken: bpm == null ? 'kein Wert' : formatBpm(bpm),
      color: outside ? GainerDesign.colorsOf(context).warning : null,
      below: withZone
          ? CardioZoneStatus(
              state: state,
              hasSensor: session.sensorId != null,
              style: GainerTypography.label,
            )
          : null,
      spokenBelow: withZone ? zoneLabel : null,
    );
  }
}

/// Seite „Werte“: Dauer groß, vier Kacheln, Zonenband, letzter Kilometer
/// und darunter [details].
class _ValuesPage extends StatelessWidget {
  const _ValuesPage({
    required this.session,
    required this.live,
    required this.details,
  });

  final CardioSessionController session;
  final CardioTrackLive? live;
  final List<Widget> details;

  @override
  Widget build(BuildContext context) {
    final values = _LiveTrackValues(session, live);
    final zone = session.currentZone;
    final lastKilometer = live?.lastKilometer;
    return Column(
      key: const ValueKey('cardio-track-values'),
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _DurationPanel(elapsed: session.elapsed, paused: session.isPaused),
        const SizedBox(height: GainerSpacing.m),
        GainerCard(
          key: const ValueKey('cardio-track-tiles'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              CardioMetricGrid(
                metrics: [
                  values.distance(),
                  values.current(),
                  values.average(),
                  values.pulse(context),
                ],
              ),
              if (zone != null) ...[
                const SizedBox(height: GainerSpacing.m),
                CardioZoneBar(zone: zone, bpm: session.liveBpm),
              ],
              if (lastKilometer != null) ...[
                const SizedBox(height: GainerSpacing.m),
                _LastKilometer(lastKilometer, cycling: values.cycling),
              ],
            ],
          ),
        ),
        for (final detail in details) ...[
          const SizedBox(height: GainerSpacing.l),
          detail,
        ],
      ],
    );
  }
}

/// „Letzter Kilometer · km 4 · 5:02“, auf dem Rad „· 28 km/h“.
class _LastKilometer extends StatelessWidget {
  const _LastKilometer(this.kilometer, {required this.cycling});

  final CardioLastKilometer kilometer;
  final bool cycling;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final speed = kilometer.speedKmh;
    final String value;
    final String spoken;
    if (cycling && speed != null) {
      value = '${speed.round()} km/h';
      spoken = '${speed.round()} Kilometer pro Stunde';
    } else {
      value = formatPace(kilometer.seconds.toDouble());
      spoken = spokenPace(kilometer.seconds.toDouble());
    }
    return Semantics(
      container: true,
      label: 'Letzter Kilometer, Kilometer ${kilometer.kilometer}, $spoken',
      excludeSemantics: true,
      child: Text(
        'Letzter Kilometer · km ${kilometer.kilometer} · $value',
        key: const ValueKey('cardio-track-last-km'),
        style: GainerTypography.meta.copyWith(color: colors.primaryText),
      ),
    );
  }
}

/// Dauer groß als Jetzt-Karte; in der Pause ausgegraut.
class _DurationPanel extends StatelessWidget {
  const _DurationPanel({required this.elapsed, required this.paused});

  final Duration elapsed;
  final bool paused;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final text = formatClockDuration(elapsed);
    return Container(
      key: const ValueKey('cardio-track-duration'),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(GainerRadii.panel),
        border: Border.all(color: colors.edge),
      ),
      child: GainerGlow(
        child: Padding(
          padding: GainerSpacing.panelPadding,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const GainerKennung('Dauer', kicker: true),
              const SizedBox(height: GainerSpacing.xs),
              GainerReadout(
                value: text,
                size: GainerReadoutSize.hero,
                semanticsLabel: paused
                    ? 'Dauer $text, pausiert'
                    : 'Dauer $text',
                align: TextAlign.center,
                // Die Dauer wechselt jede Sekunde wie ein Timer.
                animate: false,
                color: paused ? colors.secondaryText : colors.accentText,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Seite „Karte“: Linie mit Position, ohne Karte die Zeichnung mit Hinweis,
/// darunter Distanz, Tempo und Puls.
class _MapPage extends StatelessWidget {
  const _MapPage({
    required this.session,
    required this.live,
    required this.points,
    required this.segmentStarts,
  });

  final CardioSessionController session;
  final CardioTrackLive? live;
  final List<GpsTrackPoint> points;
  final List<int> segmentStarts;

  @override
  Widget build(BuildContext context) {
    final values = _LiveTrackValues(session, live);
    final first = points.isEmpty ? null : points.first;
    return Column(
      key: const ValueKey('cardio-track-map-page'),
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        GainerTrackMap(
          key: const ValueKey('cardio-live-map'),
          mode: GainerTrackMapMode.live,
          points: points,
          segmentStarts: segmentStarts,
          markers: [
            if (first != null)
              GainerTrackMapMarker(
                latitudeE6: first.latitudeE6,
                longitudeE6: first.longitudeE6,
                label: GainerTrackMapMarker.startLabel,
              ),
          ],
          interactive: true,
          aspectRatio: 1,
          fallbackNotice: cardioLiveMapOffline,
        ),
        const SizedBox(height: GainerSpacing.m),
        GainerCard(
          child: CardioMetricGrid(
            columns: 3,
            metrics: [
              values.distance(),
              values.current(),
              values.pulse(context, withZone: false),
            ],
          ),
        ),
      ],
    );
  }
}

/// Seiten nebeneinander zum Wischen, darunter Seitenpunkte. Die Höhe folgt
/// der sichtbaren Seite und geht beim Wischen fließend in die der nächsten
/// über; jede Seite misst sich dafür selbst.
class CardioLivePager extends StatefulWidget {
  const CardioLivePager({required this.names, required this.pages, super.key});

  /// Name je Seite für die Seitenpunkte und VoiceOver.
  final List<String> names;
  final List<Widget> pages;

  @override
  State<CardioLivePager> createState() => _CardioLivePagerState();
}

class _CardioLivePagerState extends State<CardioLivePager> {
  final _controller = PageController();
  final _heights = <int, double>{};
  int _page = 0;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _measured(int index, double height) {
    if (!mounted || _heights[index] == height) return;
    setState(() => _heights[index] = height);
  }

  double get _position {
    if (_controller.hasClients && _controller.position.haveDimensions) {
      return _controller.page ?? _page.toDouble();
    }
    return _page.toDouble();
  }

  /// Höhe zwischen den beiden Seiten, die gerade sichtbar sind; eine noch
  /// nicht gemessene Seite gilt so hoch wie die aktuelle.
  double _height() {
    final position = _position.clamp(0.0, widget.pages.length - 1.0);
    final lower = position.floor();
    final upper = position.ceil();
    final current = _heights[_page] ?? 0;
    final from = _heights[lower] ?? current;
    final to = _heights[upper] ?? from;
    return from + (to - from) * (position - lower);
  }

  void _show(int page) {
    if (page == _page) return;
    final reduce = MediaQuery.disableAnimationsOf(context);
    if (reduce) {
      _controller.jumpToPage(page);
    } else {
      _controller.animateToPage(
        page,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOut,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AnimatedBuilder(
          animation: _controller,
          builder: (context, child) =>
              SizedBox(height: _height(), child: child),
          child: PageView(
            key: const ValueKey('cardio-live-pages'),
            controller: _controller,
            onPageChanged: (page) => setState(() => _page = page),
            children: [
              for (var i = 0; i < widget.pages.length; i++)
                _MeasuredPage(
                  onHeight: (height) => _measured(i, height),
                  child: widget.pages[i],
                ),
            ],
          ),
        ),
        const SizedBox(height: GainerSpacing.s),
        _PageDots(names: widget.names, current: _page, onSelect: _show),
      ],
    );
  }
}

/// Lässt die Seite ihre natürliche Höhe annehmen (oben ausgerichtet) und
/// meldet sie nach dem Layout.
class _MeasuredPage extends StatelessWidget {
  const _MeasuredPage({required this.onHeight, required this.child});

  final ValueChanged<double> onHeight;
  final Widget child;

  @override
  Widget build(BuildContext context) => OverflowBox(
    minHeight: 0,
    maxHeight: double.infinity,
    alignment: Alignment.topCenter,
    child: _SizeReporter(onHeight: onHeight, child: child),
  );
}

class _SizeReporter extends SingleChildRenderObjectWidget {
  const _SizeReporter({required this.onHeight, required super.child});

  final ValueChanged<double> onHeight;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderSizeReporter(onHeight);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderSizeReporter renderObject,
  ) {
    renderObject.onHeight = onHeight;
  }
}

class _RenderSizeReporter extends RenderProxyBox {
  _RenderSizeReporter(this.onHeight);

  ValueChanged<double> onHeight;
  double? _reported;

  @override
  void performLayout() {
    super.performLayout();
    final height = size.height;
    if (height == _reported) return;
    _reported = height;
    // Nach dem Frame: Die Höhe ändert das Layout des Pagers.
    WidgetsBinding.instance.addPostFrameCallback((_) => onHeight(height));
  }
}

/// Seitenpunkte; jeder Punkt springt zu seiner Seite. VoiceOver liest den
/// Namen und ob die Seite gewählt ist.
class _PageDots extends StatelessWidget {
  const _PageDots({
    required this.names,
    required this.current,
    required this.onSelect,
  });

  final List<String> names;
  final int current;
  final ValueChanged<int> onSelect;

  static const dot = 8.0;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    return Row(
      key: const ValueKey('cardio-live-page-dots'),
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        for (var i = 0; i < names.length; i++)
          Semantics(
            key: ValueKey('cardio-live-page-${names[i]}'),
            button: true,
            selected: i == current,
            label: 'Seite ${names[i]}, ${i + 1} von ${names.length}',
            onTap: () => onSelect(i),
            excludeSemantics: true,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => onSelect(i),
              child: SizedBox(
                width: 44,
                height: 28,
                child: Center(
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    curve: Curves.easeOut,
                    width: dot,
                    height: dot,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: i == current ? colors.primaryText : colors.control,
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
