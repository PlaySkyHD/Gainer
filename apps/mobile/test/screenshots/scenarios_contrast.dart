import 'package:flutter_test/flutter_test.dart';

import 'screenshot_harness.dart';

/// Zustände der Kontrast-Nacharbeit (Runde 3b), die sonst kein Szenario
/// zeigt. Diagramme, Heatmap, Muskelkarte und Kalender zeigen die
/// bestehenden Szenarien (training-statistics, training-muscles,
/// nutrition-averages, overview-calendar).
final contrastScenarios = <ScreenshotScenario>[
  ScreenshotScenario(
    'contrast-picker-superset',
    'Übungsauswahl im Superset-Modus: leere Auswahlkreise mit 3:1',
    (d) async {
      await d.tab('Training');
      await d.tapSemantics('Training hinzufügen');
      await d.tapText('Leeres Training starten');
      // Das erste „Übung hinzufügen“ gehört zum Training, nicht zum Block
      // „Dehnen & Mobilität“.
      await d.tap(find.text('Übung hinzufügen').first);
      await d.tapText('Superset');
    },
  ),
  ScreenshotScenario(
    'contrast-averages-chart',
    'Kalorien je Tag über 30 Tage: Zielstriche und Tage ohne Eintrag',
    (d) async {
      await d.tab('Essen');
      await d.scrollToKey('nutrition-averages-entry');
      await d.tapKey('nutrition-averages-entry');
      await d.tapText('30 Tage');
      await d.scrollToKey('nutrition-averages-chart');
    },
  ),
];
