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
    'Timer-Sheet bei laufender Pause: Minimieren und „Pause beenden“',
    (d) async {
      await _startPlanWorkout(d);
      await d.tapSemantics('Timer');
      await d.tapSemantics('Timer auf 01:00');
    },
  ),
  ScreenshotScenario(
    'training-u-reopen',
    'Zwei Sätze per Kreis erfasst; der Haken öffnet sie wieder',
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
    'Beenden mit Fehlwerten: Dialog nennt Übungen und Sätze',
    (d) async {
      await _startPlanWorkout(d);
      await d.tap(_semantics('Satz 1, Vorwert übernehmen').first);
      await d.tapText('Beenden');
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
