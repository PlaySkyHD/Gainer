import 'package:flutter/cupertino.dart';

import '../../core/components/components.dart';
import '../../core/theme.dart';

/// Ein Kennwert einer Einheit mit Strecke (#823): Kennung, Anzeige mit
/// Einheit und was VoiceOver liest.
class CardioMetric {
  const CardioMetric({
    required this.label,
    required this.value,
    required this.spoken,
    this.unit,
    this.spokenLabel,
    this.color,
    this.below,
    this.spokenBelow,
    this.key,
  });

  /// Kennung, etwa „Tempo“ oder „Ø /km“.
  final String label;

  /// Schon formatierter Wert („5:12“); „–“ ohne Wert.
  final String value;
  final String? unit;

  /// Wert für VoiceOver, etwa „5 Minuten 12 pro Kilometer“.
  final String spoken;

  /// Gesprochene Kennung, wenn [label] eine Einheit ist („km/h“ → „Tempo“).
  final String? spokenLabel;

  /// Farbe der Anzeige, etwa ausgegraut in der Pause.
  final Color? color;

  /// Zeile unter dem Wert, etwa der Zonenstatus oder die Herkunft der
  /// Energie.
  final Widget? below;

  /// Gesprochene Fassung von [below].
  final String? spokenBelow;
  final Key? key;

  /// „Tempo 5 Minuten 12 pro Kilometer“, dahinter [spokenBelow].
  String get semanticsLabel =>
      ['${spokenLabel ?? label} $spoken', ?spokenBelow].join(', ');

  Widget readout({TextAlign align = TextAlign.start}) => GainerReadout(
    value: value,
    unit: unit,
    size: GainerReadoutSize.m,
    semanticsLabel: spoken,
    align: align,
    color: color,
    // Live wechseln die Werte jede Sekunde; Überblenden zöge sie nach.
    animate: false,
  );
}

/// Kennwerte als Kacheln in [columns] Spalten, Kennung über dem Wert. Ab
/// Textgröße 1,3 oder auf schmalen Geräten stehen sie untereinander,
/// Kennung links und Wert rechts.
class CardioMetricGrid extends StatelessWidget {
  const CardioMetricGrid({required this.metrics, this.columns = 2, super.key});

  final List<CardioMetric> metrics;
  final int columns;

  /// Ab dieser Textgröße stehen die Kacheln untereinander.
  static const stackScale = 1.3;

  static bool stackedIn(BuildContext context) =>
      MediaQuery.textScalerOf(context).scale(1) >= stackScale ||
      MediaQuery.sizeOf(context).width < 360;

  @override
  Widget build(BuildContext context) {
    if (stackedIn(context)) return _stacked();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var row = 0; row * columns < metrics.length; row++) ...[
          if (row > 0) const SizedBox(height: GainerSpacing.m),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (var col = 0; col < columns; col++) ...[
                if (col > 0) const SizedBox(width: GainerSpacing.s),
                Expanded(
                  child: row * columns + col < metrics.length
                      ? _CardioMetricTile(metrics[row * columns + col])
                      : const SizedBox.shrink(),
                ),
              ],
            ],
          ),
        ],
      ],
    );
  }

  Widget _stacked() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (var i = 0; i < metrics.length; i++) ...[
        if (i > 0) const SizedBox(height: GainerSpacing.s),
        _CardioMetricLine(metrics[i]),
      ],
    ],
  );
}

class _CardioMetricTile extends StatelessWidget {
  const _CardioMetricTile(this.metric);

  final CardioMetric metric;

  @override
  Widget build(BuildContext context) {
    final below = metric.below;
    return Semantics(
      key: metric.key,
      container: true,
      label: metric.semanticsLabel,
      excludeSemantics: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          GainerKennung(metric.label),
          const SizedBox(height: GainerSpacing.xxs),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: metric.readout(),
          ),
          if (below != null) ...[
            const SizedBox(height: GainerSpacing.xxs),
            below,
          ],
        ],
      ),
    );
  }
}

/// Kennung links, Wert rechts; die Zeile darunter rechtsbündig.
class _CardioMetricLine extends StatelessWidget {
  const _CardioMetricLine(this.metric);

  final CardioMetric metric;

  @override
  Widget build(BuildContext context) {
    final below = metric.below;
    return Semantics(
      key: metric.key,
      container: true,
      label: metric.semanticsLabel,
      excludeSemantics: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(child: GainerKennung(metric.label)),
              const SizedBox(width: GainerSpacing.s),
              // Ein zu breiter Wert schrumpft, statt die Kennung zu
              // verdrängen.
              Flexible(
                child: Align(
                  alignment: Alignment.centerRight,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerRight,
                    child: metric.readout(align: TextAlign.end),
                  ),
                ),
              ),
            ],
          ),
          if (below != null)
            Align(alignment: Alignment.centerRight, child: below),
        ],
      ),
    );
  }
}
