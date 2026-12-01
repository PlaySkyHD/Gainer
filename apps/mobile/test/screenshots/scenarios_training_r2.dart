import 'package:flutter/cupertino.dart';

import 'scenarios_contrast.dart';
import 'scenarios_training_u.dart';
import 'screenshot_harness.dart';

/// Startet das Training aus dem Plan über die Heute-Karte der Übersicht.
Future<void> _startPlanWorkout(ScreenshotDriver d) async {
  await d.tab('Übersicht');
  await d.tapKey('training-today-start');
}

/// Zusätzliche Zustände der Redesign-Runde 2 im Bereich Training.
final trainingR2Scenarios = <ScreenshotScenario>[
  // Usability-Runde Gym, eigene Datei; hier eingehängt, damit die Liste in
  // screenshot_scenarios.dart unverändert bleibt.
  ...trainingUsabilityScenarios,
  // Kontrast-Nacharbeit (Runde 3b), ebenfalls eigene Datei.
  ...contrastScenarios,
  ScreenshotScenario(
    'training-active-rest',
    'Laufendes Training mit laufender Pause',
    (d) async {
      await _startPlanWorkout(d);
      await d.tapSemantics('Timer');
      await d.tapSemantics('Timer auf 1:00');
      await d.tester.tapAt(const Offset(200, 120));
      await d.settle();
    },
  ),
  ScreenshotScenario(
    'training-plans-menu',
    'Training: Plus-Pull-down auf „Pläne“',
    (d) async {
      await d.tab('Training');
      await d.tapText('Pläne');
      await d.tapSemantics('Training hinzufügen');
    },
  ),
  ScreenshotScenario(
    'overview-schedule-end',
    'Rhythmus-Sheet bis „Rhythmus löschen“ gescrollt',
    (d) async {
      await d.tab('Übersicht');
      await d.tapKey('calendar-schedule');
      await d.scrollToKey('schedule-delete');
    },
  ),
  ScreenshotScenario(
    'training-plan-editor-end',
    'Plan bearbeiten: Ende mit „Training beginnen“',
    (d) async {
      await d.tab('Training');
      await d.tapText('Pläne');
      await d.tapKey('training-plan-00000000-0000-4000-8000-000000000006');
      await d.scrollToKey('plan-editor-start');
    },
  ),
];
