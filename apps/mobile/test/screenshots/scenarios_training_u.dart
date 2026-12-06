import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';

import 'screenshot_harness.dart';

/// Startet das Training aus dem Plan über die Heute-Karte der Übersicht.
Future<void> _startPlanWorkout(ScreenshotDriver d) async {
  await d.tab('Übersicht');
  await d.tapKey('training-today-start');
}

Finder _semantics(String label) => find.byWidgetPredicate(
  (widget) => widget is Semantics && widget.properties.label == label,
);

/// Zustände der Usability-Runde Training (Gym): Abläufe zwischen zwei Sätzen.
final trainingUsabilityScenarios = <ScreenshotScenario>[
  ScreenshotScenario(
    'training-u-rest-sheet',
    'Timer-Sheet im Anzeigefenster bei laufender Pause: Segmentskala, '
        'Minimieren und tonale Taste „Pause beenden“',
    (d) async {
      await _startPlanWorkout(d);
      await d.tapSemantics('Timer');
      await d.tapSemantics('Timer auf 1:00');
    },
  ),
  ScreenshotScenario(
    'training-rest-sheet-progress',
    'Pausen-Sheet nach „−15 s“: Segmentskala bei 0:45 von 1:00, '
        '⏸ als neutrale Fenstertaste',
    (d) async {
      await _startPlanWorkout(d);
      await d.tapSemantics('Timer');
      await d.tapSemantics('Timer auf 1:00');
      await d.tapSemantics('15 Sekunden weniger');
    },
  ),
  ScreenshotScenario(
    'training-rest-new-shortcut',
    'Neuer Pausen-Shortcut im selben Sheet: „3:00“ ohne „Minuten“, '
        'Vorschläge in zwei Reihen zu drei gleich großen Spalten',
    (d) async {
      await _startPlanWorkout(d);
      await d.tapSemantics('Timer');
      await d.tapSemantics('Shortcut hinzufügen');
    },
  ),
  ScreenshotScenario(
    'training-u-reopen',
    'Zwei Sätze per Statusfeld erfasst; das Signalquadrat öffnet sie '
        'wieder',
    (d) async {
      await _startPlanWorkout(d);
      await d.tap(_semantics('Satz 1, Vorwert übernehmen').first);
      await d.tap(_semantics('Satz 2, Vorwert übernehmen').first);
    },
  ),
  ScreenshotScenario(
    'training-u-select',
    'Gefülltes Wdh.-Feld angetippt: Wert markiert',
    (d) async {
      await _startPlanWorkout(d);
      // Satz 1 der ersten Übung übernehmen, dann sein Wdh.-Feld antippen.
      await d.tap(_semantics('Satz 1, Vorwert übernehmen').first);
      await d.tap(find.byType(CupertinoTextField).at(1));
    },
  ),
  ScreenshotScenario(
    'training-u-replace',
    'Übung ersetzen: passende Alternativen mit Gerät zuerst',
    (d) async {
      await _startPlanWorkout(d);
      await d.tap(_semantics('Übungsmenü').first);
      await d.tapText('Ersetzen');
    },
  ),
  ScreenshotScenario(
    'training-u-finish',
    'Beenden mit offenen Sätzen: kurze Frage mit der Zahl, „Mit Vorwerten '
        'beenden“ tonal, „Ohne Werte beenden“ destruktiv',
    (d) async {
      await _startPlanWorkout(d);
      await d.tap(_semantics('Satz 1, Vorwert übernehmen').first);
      await d.tapText('Beenden');
    },
  ),
  ScreenshotScenario(
    'training-rest-suggested',
    'Ein Satz erfasst: „Normal · 3:00“ als Signaltaste neben „Aufwärmen · 2:00“',
    (d) async {
      await _startPlanWorkout(d);
      await d.tap(_semantics('Satz 1, Vorwert übernehmen').first);
      // Das Antippen hat den Satz nach oben gerollt; zurück an den Anfang.
      await d.scrollBy(-2000);
    },
  ),
  ScreenshotScenario(
    'training-rest-paused',
    'Pausenleiste im Anzeigefenster angehalten: Kennung „ANGEHALTEN“, '
        '▶ Fortsetzen neutral',
    (d) async {
      await _startPlanWorkout(d);
      await d.tapSemantics('Timer');
      await d.tapSemantics('Timer auf 1:00');
      await d.tapSemantics('Anhalten');
      // Der Pfeil im Sheet minimiert; die Pause bleibt angehalten.
      await d.tapSemantics('Minimieren');
    },
  ),
  ScreenshotScenario(
    'training-collapsed',
    'Kniebeuge erledigt und nach dem ersten Satz Bankdrücken zugeklappt',
    (d) async {
      await _startPlanWorkout(d);
      for (final set in ['Satz 1', 'Satz 2', 'Satz 3']) {
        await d.tap(_semantics('$set, Vorwert übernehmen').first);
      }
      // Das erste offene Statusfeld gehört jetzt zu Bankdrücken.
      await d.tap(_semantics('Satz 1, Vorwert übernehmen').first);
      await d.scrollBy(-2000);
    },
  ),
  ScreenshotScenario(
    'training-summary',
    'Zusammenfassung nach „Mit Vorwerten beenden“: Panels mit Kennungen, '
        '„Training fortsetzen“ als Verweis, „Fertig“ fest unten',
    (d) async {
      await _startPlanWorkout(d);
      await d.tap(_semantics('Satz 1, Vorwert übernehmen').first);
      // Das Ende muss nach dem Start liegen; die Uhr der Aufnahme läuft echt.
      await d.tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 1100)),
      );
      await d.tapText('Beenden');
      await d.tapText('Mit Vorwerten beenden');
    },
  ),
  ScreenshotScenario(
    'training-day-actions',
    'Trainings-Tab: Tagesaktionen als Pull-down am „…“',
    (d) async {
      await d.tab('Training');
      await d.tapKey('training-today-actions');
    },
  ),
  ScreenshotScenario(
    'training-u-resume',
    'Minimiert und wieder geöffnet: Liste steht an derselben Stelle',
    (d) async {
      await _startPlanWorkout(d);
      await d.scrollBy(500);
      await d.tapSemantics('Minimieren');
      await d.tapKey('compact-training-bar');
    },
  ),
];
