import 'dart:math' as math;

import 'package:flutter/cupertino.dart';

import '../../../domain/models/cardio/cardio_session.dart';
import '../../../domain/models/german_number_format.dart';
import '../../core/components/components.dart';
import '../../core/theme.dart';
import '../training/unit_energy_text.dart';
import 'cardio_format.dart';
import 'cardio_metric_grid.dart';
import 'cardio_track_map_data.dart';
import 'gainer_track_map.dart';

/// Hinweis statt der Karte, wenn die Strecke weder lokal noch abrufbar ist.
const cardioTrackUnavailable = 'Strecke ohne Verbindung nicht verfügbar';

/// Hinweis unter der Karte.
const cardioTrackMeasured = 'Distanz gemessen per GPS';

/// Kennzahlen im Kopf einer Einheit mit Strecke (#823): Distanz „· GPS“,
/// aktive Zeit, Ø-Tempo (Rad km/h), Anstieg, Ø-Puls und Energie mit
/// Herkunft.
class CardioTrackHeadMetrics extends StatelessWidget {
  const CardioTrackHeadMetrics({
    required this.session,
    required this.averageBpm,
    this.energyOrigin,
    super.key,
  });

  final CardioSession session;
  final double? averageBpm;

  /// Herkunft der Energie oder der Grund, warum sie fehlt.
  final String? energyOrigin;

  static const _dash = '–';
  static const _noValue = 'kein Wert';

  @override
  Widget build(BuildContext context) => CardioMetricGrid(
    key: const ValueKey('cardio-detail-track-metrics'),
    columns: 3,
    metrics: [
      _distance(),
      CardioMetric(
        key: const ValueKey('cardio-detail-track-time'),
        label: 'Aktive Zeit',
        value: formatClockDuration(session.duration),
        spoken: formatClockDuration(session.duration),
      ),
      _tempo(),
      _ascent(),
      _pulse(),
      _energy(context),
    ],
  );

  CardioMetric _distance() {
    final km = formatDistanceKm(session.distanceKm ?? 0);
    return CardioMetric(
      key: const ValueKey('cardio-detail-track-distance'),
      label: 'km · GPS',
      value: km,
      spokenLabel: 'Distanz',
      spoken: '$km Kilometer, gemessen per GPS',
    );
  }

  CardioMetric _tempo() {
    final cycling = session.activityType.isCycling;
    final tempo = trackTempoOf(
      meters: (session.distanceKm ?? 0) * 1000,
      seconds: session.duration.inSeconds.toDouble(),
      cycling: cycling,
    );
    return CardioMetric(
      key: const ValueKey('cardio-detail-track-tempo'),
      label: cycling ? 'Ø km/h' : 'Ø /km',
      spokenLabel: 'Durchschnittliches Tempo',
      value: tempo == null ? _dash : formatTrackTempo(tempo, cycling: cycling),
      spoken: tempo == null
          ? _noValue
          : spokenTrackTempo(tempo, cycling: cycling),
    );
  }

  CardioMetric _ascent() {
    final gain = session.elevationGainM;
    return CardioMetric(
      key: const ValueKey('cardio-detail-track-ascent'),
      label: 'Anstieg',
      value: gain == null ? _dash : formatGermanNumber(gain),
      unit: gain == null ? null : 'm',
      spoken: gain == null ? _noValue : '${formatGermanNumber(gain)} Meter',
    );
  }

  CardioMetric _pulse() {
    final average = averageBpm;
    return CardioMetric(
      label: 'Ø Puls',
      value: average == null ? _dash : formatGermanNumber(average),
      unit: average == null ? null : 'bpm',
      spoken: average == null ? _noValue : formatAverageBpm(average),
    );
  }

  CardioMetric _energy(BuildContext context) {
    final energy = session.energy;
    final kcal = energy.energyKcal;
    final origin = energyOrigin;
    final approximately = energy.isEstimate ? '≈ ' : '';
    return CardioMetric(
      key: const ValueKey('cardio-detail-track-energy'),
      label: 'Energie',
      value: kcal == null
          ? _dash
          : '$approximately${UnitEnergyText.number(kcal)}',
      unit: kcal == null ? null : 'kcal',
      spoken: UnitEnergyText.spoken(energy) ?? _noValue,
      below: origin == null
          ? null
          : Text(
              origin,
              style: GainerTypography.caption.copyWith(
                color: GainerDesign.colorsOf(context).secondaryText,
              ),
            ),
      spokenBelow: origin,
    );
  }
}

/// Karte einer gespeicherten Strecke mit Legende und Hinweis; antippen
/// öffnet das Vollbild. Lädt die Strecke noch, steht ein Platzhalter; ist
/// sie nicht verfügbar, der Hinweis [cardioTrackUnavailable].
class CardioTrackMapCard extends StatelessWidget {
  const CardioTrackMapCard({
    required this.loading,
    required this.data,
    super.key,
  });

  final bool loading;

  /// Null, solange geladen wird oder ohne Strecke.
  final CardioTrackMapData? data;

  static const aspectRatio = 4 / 3;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final data = this.data;
    if (loading) {
      return const GainerCard(
        key: ValueKey('cardio-detail-map-loading'),
        child: AspectRatio(
          aspectRatio: aspectRatio,
          child: Center(child: CupertinoActivityIndicator()),
        ),
      );
    }
    if (data == null || data.points.isEmpty) {
      return GainerCard(
        key: const ValueKey('cardio-detail-map-unavailable'),
        child: Text(
          cardioTrackUnavailable,
          style: GainerTypography.body.copyWith(color: colors.secondaryText),
        ),
      );
    }
    return GainerCard(
      key: const ValueKey('cardio-detail-map'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Stack(
            children: [
              GainerTrackMap(
                mode: GainerTrackMapMode.detail,
                points: data.points,
                segmentStarts: data.segmentStarts,
                tempo: data.tempo,
                markers: data.markers,
                aspectRatio: aspectRatio,
                semanticsLabel: 'Karte der Strecke, im Vollbild öffnen',
                onTap: () => openCardioTrackFullscreen(context, data),
              ),
              // Zeigt, dass die Karte groß aufgeht; das Antippen gilt der
              // ganzen Karte.
              Positioned(
                top: GainerSpacing.xs,
                right: GainerSpacing.xs,
                child: IgnorePointer(child: _ExpandBadge(colors: colors)),
              ),
            ],
          ),
          const SizedBox(height: GainerSpacing.s),
          const GainerTrackTempoLegend(),
          const SizedBox(height: GainerSpacing.xs),
          Text(
            cardioTrackMeasured,
            key: const ValueKey('cardio-detail-map-gps'),
            style: GainerTypography.footnote.copyWith(
              color: colors.secondaryText,
            ),
          ),
        ],
      ),
    );
  }
}

class _ExpandBadge extends StatelessWidget {
  const _ExpandBadge({required this.colors});

  final GainerColors colors;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: DecoratedBox(
      decoration: BoxDecoration(
        color: colors.surface,
        shape: BoxShape.circle,
        border: Border.all(color: colors.edge),
      ),
      child: Padding(
        padding: const EdgeInsets.all(6),
        child: Icon(
          CupertinoIcons.arrow_up_left_arrow_down_right,
          size: GainerDesign.glyph(context, 15),
          color: colors.primaryText,
        ),
      ),
    ),
  );
}

/// Öffnet die Karte im Vollbild: verschieben und zoomen, Legende unten.
Future<void> openCardioTrackFullscreen(
  BuildContext context,
  CardioTrackMapData data,
) => Navigator.of(context).push<void>(
  CupertinoPageRoute<void>(
    fullscreenDialog: true,
    builder: (_) => CardioTrackFullscreen(data: data),
  ),
);

class CardioTrackFullscreen extends StatelessWidget {
  const CardioTrackFullscreen({required this.data, super.key});

  final CardioTrackMapData data;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    return CupertinoPageScaffold(
      key: const ValueKey('cardio-track-fullscreen'),
      backgroundColor: colors.background,
      child: Stack(
        children: [
          Positioned.fill(
            child: GainerTrackMap(
              mode: GainerTrackMapMode.detail,
              points: data.points,
              segmentStarts: data.segmentStarts,
              tempo: data.tempo,
              markers: data.markers,
              interactive: true,
            ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(GainerSpacing.m),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Align(
                    alignment: Alignment.topLeft,
                    child: _CloseButton(colors: colors),
                  ),
                  const Spacer(),
                  const GainerCard(child: GainerTrackTempoLegend()),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CloseButton extends StatelessWidget {
  const _CloseButton({required this.colors});

  final GainerColors colors;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: colors.surface,
      shape: BoxShape.circle,
      border: Border.all(color: colors.edge),
    ),
    child: GainerToolbarButton(
      key: const ValueKey('cardio-track-fullscreen-close'),
      icon: CupertinoIcons.xmark,
      semanticLabel: 'Schließen',
      onPressed: () => Navigator.of(context).pop(),
    ),
  );
}

/// Splits je vollem Kilometer plus Rest: Kilometer, Tempo, Balken, Puls,
/// Anstieg. Der schnellste volle Kilometer ist hervorgehoben.
class CardioSplitsCard extends StatelessWidget {
  const CardioSplitsCard({
    required this.splits,
    required this.cycling,
    super.key,
  });

  final List<CardioSplit> splits;
  final bool cycling;

  /// Index des schnellsten vollen Kilometers; bei Gleichstand der erste.
  static int? fastestIndex(List<CardioSplit> splits) {
    CardioSplit? fastest;
    for (final split in splits) {
      if (split.distanceM != 1000 || split.activeSeconds <= 0) continue;
      if (fastest == null || split.activeSeconds < fastest.activeSeconds) {
        fastest = split;
      }
    }
    return fastest?.index;
  }

  @override
  Widget build(BuildContext context) {
    final fastest = fastestIndex(splits);
    final speeds = [for (final split in splits) _speedOf(split)];
    final top = speeds.fold<double>(0, math.max);
    final rows = [
      for (var i = 0; i < splits.length; i++)
        _SplitRow(
          split: splits[i],
          cycling: cycling,
          fastest: splits[i].index == fastest,
          share: top <= 0 ? 0 : speeds[i] / top,
        ),
    ];
    return GainerCard(
      key: const ValueKey('cardio-detail-splits'),
      header: const GainerPanelHeader(kennung: 'Splits'),
      child: CardioMetricGrid.stackedIn(context)
          ? _stacked(rows)
          : _table(context, rows),
    );
  }

  static double _speedOf(CardioSplit split) =>
      split.activeSeconds <= 0 ? 0 : split.distanceM / split.activeSeconds;

  Widget _stacked(List<_SplitRow> rows) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (var i = 0; i < rows.length; i++) ...[
        if (i > 0) const SizedBox(height: GainerSpacing.m),
        rows[i].stacked(),
      ],
    ],
  );

  Widget _table(BuildContext context, List<_SplitRow> rows) {
    const gap = EdgeInsets.only(right: GainerSpacing.s);
    Widget head(String text, {bool end = false}) => Padding(
      padding: gap,
      child: GainerKennung(text, textAlign: end ? TextAlign.end : null),
    );
    return Table(
      defaultVerticalAlignment: TableCellVerticalAlignment.middle,
      columnWidths: const {
        0: IntrinsicColumnWidth(),
        1: IntrinsicColumnWidth(),
        2: FlexColumnWidth(),
        3: IntrinsicColumnWidth(),
        4: IntrinsicColumnWidth(),
      },
      children: [
        TableRow(
          children: [
            head('km'),
            head(cycling ? 'km/h' : 'Tempo'),
            const SizedBox.shrink(),
            head('Puls', end: true),
            const GainerKennung('Anstieg', textAlign: TextAlign.end),
          ],
        ),
        for (final row in rows) row.tableRow(context),
      ],
    );
  }
}

/// Werte einer Zeile der Splits.
class _SplitRow {
  const _SplitRow({
    required this.split,
    required this.cycling,
    required this.fastest,
    required this.share,
  });

  final CardioSplit split;
  final bool cycling;
  final bool fastest;

  /// Geschwindigkeit relativ zum schnellsten Abschnitt (Balkenlänge).
  final double share;

  bool get _full => split.distanceM == 1000;

  String get _km => _full
      ? '${split.index}'
      : formatGermanNumber(split.distanceM / 1000, maxDecimals: 2);

  double? get _tempo => trackTempoOf(
    meters: split.distanceM.toDouble(),
    seconds: split.activeSeconds.toDouble(),
    cycling: cycling,
  );

  String get _tempoText {
    final tempo = _tempo;
    return tempo == null ? '–' : formatTrackTempo(tempo, cycling: cycling);
  }

  String get _pulse => split.averageHeartRateBpm?.toString() ?? '–';

  String get _ascent {
    final gain = split.elevationGainM;
    return gain == null ? '–' : '${formatGermanNumber(gain)} m';
  }

  String get _spoken {
    final tempo = _tempo;
    final pulse = split.averageHeartRateBpm;
    final gain = split.elevationGainM;
    return [
      if (_full) 'Kilometer ${split.index}' else 'Rest $_km Kilometer',
      if (tempo != null) spokenTrackTempo(tempo, cycling: cycling),
      if (pulse != null) 'Puls $pulse',
      if (gain != null) 'Anstieg ${formatGermanNumber(gain)} Meter',
      if (fastest) 'schnellster Kilometer',
    ].join(', ');
  }

  TextStyle _style(GainerColors colors) => GainerTypography.value.copyWith(
    fontSize: 15,
    color: colors.primaryText,
    fontWeight: fastest ? FontWeight.w700 : FontWeight.w400,
  );

  Widget _semantics({required Widget child}) => Semantics(
    key: ValueKey('cardio-split-${split.index}'),
    container: true,
    label: _spoken,
    excludeSemantics: true,
    child: child,
  );

  TableRow tableRow(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final style = _style(colors);
    const gap = EdgeInsets.only(right: GainerSpacing.s);
    Widget cell(String text, {bool end = false}) => Padding(
      padding: const EdgeInsets.symmetric(vertical: GainerSpacing.xxs),
      child: Text(
        text,
        textAlign: end ? TextAlign.end : TextAlign.start,
        style: style,
      ),
    );
    return TableRow(
      children: [
        _semantics(
          child: Padding(padding: gap, child: cell(_km)),
        ),
        ExcludeSemantics(
          child: Padding(padding: gap, child: cell(_tempoText)),
        ),
        ExcludeSemantics(
          child: Padding(padding: gap, child: _bar(colors)),
        ),
        ExcludeSemantics(
          child: Padding(padding: gap, child: cell(_pulse, end: true)),
        ),
        ExcludeSemantics(child: cell(_ascent, end: true)),
      ],
    );
  }

  /// Große Schrift: Kilometer und Tempo oben, Balken, darunter Puls und
  /// Anstieg.
  Widget stacked() => Builder(
    builder: (context) {
      final colors = GainerDesign.colorsOf(context);
      final style = _style(colors);
      final meta = GainerTypography.label.copyWith(color: colors.secondaryText);
      return _semantics(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              '${_full ? 'km ${split.index}' : 'Rest $_km km'} · '
              // Einheit mit geschütztem Leerzeichen, damit sie nicht allein
              // umbricht.
              '$_tempoText${cycling ? '\u00a0km/h' : '\u00a0/km'}',
              style: style,
            ),
            const SizedBox(height: GainerSpacing.xxs),
            _bar(colors),
            const SizedBox(height: GainerSpacing.xxs),
            Text('Puls $_pulse · Anstieg $_ascent', style: meta),
          ],
        ),
      );
    },
  );

  Widget _bar(GainerColors colors) => Align(
    alignment: Alignment.centerLeft,
    child: FractionallySizedBox(
      widthFactor: share.clamp(0.06, 1.0),
      child: Container(
        height: 8,
        decoration: BoxDecoration(
          color: fastest ? colors.primaryText : colors.control,
          borderRadius: BorderRadius.circular(4),
        ),
      ),
    ),
  );
}

/// Höhenprofil: Höhe über der Distanz mit „Anstieg N m · Abstieg N m“.
/// Ohne Höhen der Strecke (nicht geladen) steht nur die Zeile.
class CardioElevationCard extends StatelessWidget {
  const CardioElevationCard({
    required this.gainM,
    required this.lossM,
    this.distanceMeters,
    this.altitudeMeters,
    super.key,
  });

  final int gainM;
  final int lossM;

  /// Distanz je Punkt (x) und geglättete Höhe je Punkt (y); null ohne
  /// geladene Strecke.
  final List<double>? distanceMeters;
  final List<double>? altitudeMeters;

  static const chartHeight = 96.0;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final x = distanceMeters;
    final y = altitudeMeters;
    final hasProfile =
        x != null && y != null && x.length == y.length && x.length > 1;
    final gain = formatGermanNumber(gainM);
    final loss = formatGermanNumber(lossM);
    return GainerCard(
      key: const ValueKey('cardio-detail-elevation'),
      header: const GainerPanelHeader(kennung: 'Höhenprofil'),
      child: Semantics(
        container: true,
        label: 'Höhenprofil, Anstieg $gain Meter, Abstieg $loss Meter',
        excludeSemantics: true,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (hasProfile) ...[
              SizedBox(
                height: chartHeight,
                child: CustomPaint(
                  painter: CardioElevationPainter(
                    distanceMeters: x,
                    altitudeMeters: y,
                    line: colors.primaryText,
                    fill: colors.primaryText.withValues(alpha: 0.12),
                  ),
                ),
              ),
              const SizedBox(height: GainerSpacing.s),
            ],
            Text(
              'Anstieg $gain m · Abstieg $loss m',
              key: const ValueKey('cardio-detail-elevation-total'),
              style: GainerTypography.meta.copyWith(color: colors.primaryText),
            ),
          ],
        ),
      ),
    );
  }
}

/// Höhe über der Distanz als Linie mit Fläche; die Höhenachse beginnt beim
/// tiefsten Punkt, mindestens 20 m hoch, damit flache Strecken flach
/// aussehen.
class CardioElevationPainter extends CustomPainter {
  CardioElevationPainter({
    required this.distanceMeters,
    required this.altitudeMeters,
    required this.line,
    required this.fill,
  });

  final List<double> distanceMeters;
  final List<double> altitudeMeters;
  final Color line;
  final Color fill;

  static const minSpanMeters = 20.0;

  @override
  void paint(Canvas canvas, Size size) {
    final count = math.min(distanceMeters.length, altitudeMeters.length);
    if (count < 2) return;
    final total = distanceMeters[count - 1];
    if (total <= 0) return;
    final low = altitudeMeters.take(count).reduce(math.min);
    final high = altitudeMeters.take(count).reduce(math.max);
    final span = math.max(high - low, minSpanMeters);
    Offset at(int i) => Offset(
      distanceMeters[i] / total * size.width,
      size.height - (altitudeMeters[i] - low) / span * (size.height - 2) - 1,
    );
    final path = Path()..moveTo(at(0).dx, at(0).dy);
    for (var i = 1; i < count; i++) {
      final point = at(i);
      path.lineTo(point.dx, point.dy);
    }
    final area = Path.from(path)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas
      ..drawPath(area, Paint()..color = fill)
      ..drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..strokeJoin = StrokeJoin.round
          ..color = line,
      );
  }

  @override
  bool shouldRepaint(CardioElevationPainter old) =>
      !identical(old.distanceMeters, distanceMeters) ||
      !identical(old.altitudeMeters, altitudeMeters) ||
      old.line != line ||
      old.fill != fill;
}

/// Bestzeiten der Einheit: „5 km · 24:58“, schneller als jede frühere
/// derselben Sportart mit „Neue Bestzeit“.
class CardioBestEffortsSection extends StatelessWidget {
  const CardioBestEffortsSection({
    required this.efforts,
    required this.earlier,
    super.key,
  });

  final List<CardioBestEffort> efforts;

  /// Bestzeiten früher gestarteter Einheiten derselben Sportart; null,
  /// solange sie nicht gelesen sind (dann ohne „Neue Bestzeit“).
  final List<CardioBestEffort>? earlier;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final earlier = this.earlier;
    return GainerGroupedSection(
      key: const ValueKey('cardio-detail-best-efforts'),
      header: 'Bestzeiten',
      children: [
        for (final effort in efforts)
          GainerListRow(
            key: ValueKey('cardio-best-effort-${effort.distanceM}'),
            title:
                '${formatBestEffortDistance(effort.distanceM)} · '
                '${formatClockDuration(Duration(seconds: effort.seconds))}',
            value: earlier != null && effort.isPersonalBest(earlier)
                ? 'Neue Bestzeit'
                : null,
            valueColor: colors.accentText,
          ),
      ],
    );
  }
}
