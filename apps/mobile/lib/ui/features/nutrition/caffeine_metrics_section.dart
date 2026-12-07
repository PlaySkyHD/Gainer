import 'package:flutter/cupertino.dart';

import '../../../domain/models/german_number_format.dart';
import '../../../domain/models/nutrition/caffeine_metrics.dart';
import '../../core/components/components.dart';
import '../../core/theme.dart';
import 'caffeine_curve_chart.dart';
import 'caffeine_history_view_model.dart';

/// Fußnote unter den Kennzahlen.
const caffeineMetricsNote =
    'Durchschnitt über den Zeitraum bis jetzt, geschätzt aus geloggten '
    'Einträgen ohne Geplantes. Keine medizinische Aussage.';

/// Gruppe „Kennzahlen“ unter der Kurve (#753), nur in Woche und Monat für
/// die eingerastete Periode bis jetzt. Wechselt mit der Periode; ohne
/// Kennzahlen ([CaffeineHistoryViewModel.metrics] null) bleibt sie leer.
/// Keine eigene Animation: Der Inhalt folgt dem Seitenwechsel.
class CaffeineMetricsSection extends StatelessWidget {
  const CaffeineMetricsSection({required this.history, super.key});

  final CaffeineHistoryViewModel history;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: history,
    builder: (context, _) {
      final metrics = history.metrics();
      if (metrics == null) return const SizedBox.shrink();
      final today = DateTime.fromMillisecondsSinceEpoch(
        history.timeline().today * Duration.millisecondsPerDay,
        isUtc: true,
      );
      final title = caffeinePeriodTitle(
        history.period,
        today: caffeineLocalDate(today),
      );
      return Padding(
        padding: const EdgeInsets.only(top: GainerSpacing.m),
        child: GainerGroupedSection(
          key: const ValueKey('caffeine-metrics'),
          header: 'Kennzahlen · $title',
          footer: caffeineMetricsNote,
          children: caffeineMetricsRows(metrics),
        ),
      );
    },
  );
}

/// Zeilen der Kennzahlen; „Nächte“ und „Tage“ entfallen, solange noch
/// keine Nacht bzw. kein Tag zählt.
List<Widget> caffeineMetricsRows(CaffeineMetrics metrics) {
  final level = '~${formatCaffeineMilligrams(metrics.averageLevelMilligrams)}';
  return [
    _Spoken(
      label: 'Durchschnittlicher Koffeinspiegel, etwa ${_spokenMg(level)}',
      child: GainerListRow(
        key: const ValueKey('caffeine-metrics-level'),
        title: 'Ø Koffeinspiegel',
        value: level,
      ),
    ),
    if (metrics.nightsCounted > 0)
      GainerListRow(
        key: const ValueKey('caffeine-metrics-nights'),
        title: 'Nächte über Toleranz',
        value: _ratio(metrics.nightsOverTolerance, metrics.nightsCounted),
      ),
    if (metrics.daysCounted > 0)
      GainerListRow(
        key: const ValueKey('caffeine-metrics-days'),
        title: 'Tage nie bei 0 mg',
        value: _ratio(metrics.daysNeverZero, metrics.daysCounted),
      ),
    _dailyTotal(metrics),
  ];
}

Widget _dailyTotal(CaffeineMetrics metrics) {
  final average = metrics.averageDailyTotalMilligrams;
  if (average == null) {
    return const _Spoken(
      label: 'Durchschnittliche Tagessumme, kein Koffein',
      child: GainerListRow(
        key: ValueKey('caffeine-metrics-daily-total'),
        title: 'Ø Tagessumme',
        value: 'Kein Koffein',
      ),
    );
  }
  final days = metrics.daysWithCaffeine;
  final subtitle = days == 1
      ? 'an 1 Tag mit Koffein'
      : 'an ${formatGermanNumber(days)} Tagen mit Koffein';
  final value = formatCaffeineMilligrams(average);
  return _Spoken(
    label: 'Durchschnittliche Tagessumme, ${_spokenMg(value)}, $subtitle',
    child: GainerListRow(
      key: const ValueKey('caffeine-metrics-daily-total'),
      title: 'Ø Tagessumme',
      subtitle: subtitle,
      value: value,
    ),
  );
}

String _ratio(int count, int of) =>
    '${formatGermanNumber(count)} von ${formatGermanNumber(of)}';

/// „~48 mg“ für die Ansage: ohne Tilde, „mg“ ausgeschrieben.
String _spokenMg(String value) =>
    value.replaceFirst('~', '').replaceFirst(' mg', ' Milligramm');

/// VoiceOver liest „Ø“ nicht verständlich; die Zeile bekommt eine
/// ausgeschriebene Ansage.
class _Spoken extends StatelessWidget {
  const _Spoken({required this.label, required this.child});

  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    label: label,
    excludeSemantics: true,
    child: child,
  );
}
