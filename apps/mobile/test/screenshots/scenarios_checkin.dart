import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'screenshot_harness.dart';

/// Szenarien für den Bereich Check-in.
final checkinScenarios = <ScreenshotScenario>[
  ScreenshotScenario('checkin', 'Tab Check-in oben: Ziel und heute', (d) async {
    await d.tab('Check-in');
  }),
  ScreenshotScenario('checkin-history', 'Check-in weiter unten: Verlauf', (
    d,
  ) async {
    await d.tab('Check-in');
    await d.scrollToText('Verlauf');
    await d.scrollBy(200);
  }),
  ScreenshotScenario('checkin-sheet', 'Sheet Check-in erfassen', (d) async {
    await d.tab('Check-in');
    await d.tapKey('body-open-checkin');
  }),
  ScreenshotScenario(
    'checkin-sheet-lower',
    'Sheet Check-in, unterer Teil (Schlaf, Körperzusammensetzung)',
    (d) async {
      await d.tab('Check-in');
      await d.tapKey('body-open-checkin');
      await d.scrollToKey('body-checkin-steps');
      await d.scrollBy(300);
    },
  ),
  ScreenshotScenario(
    'checkin-sheet-more',
    'Sheet Check-in, weitere Messwerte aufgeklappt',
    (d) async {
      await d.tab('Check-in');
      await d.tapKey('body-open-checkin');
      await d.tapKey('body-checkin-more');
    },
  ),
  ScreenshotScenario(
    'checkin-sheet-required',
    'Sheet Check-in nach Sichern ohne Gewicht',
    (d) async {
      await d.tab('Check-in');
      await d.tapKey('body-open-checkin');
      await d.enterText(find.byKey(const ValueKey('body-checkin-weight')), '');
      await d.tapKey('body-save-checkin');
    },
  ),
  ScreenshotScenario(
    'checkin-placeholder',
    'Sheet Check-in, leeres Gewicht mit Vorwert „zuletzt 82,5“',
    (d) async {
      await d.tab('Check-in');
      await d.tapKey('body-open-checkin');
      await d.enterText(find.byKey(const ValueKey('body-checkin-weight')), '');
    },
  ),
  ScreenshotScenario(
    'checkin-outlier',
    'Sheet Check-in: Tippfehler 824 statt 82,4 vor dem Sichern abgefangen',
    (d) async {
      await d.tab('Check-in');
      await d.tapKey('body-open-checkin');
      await d.enterText(
        find.byKey(const ValueKey('body-checkin-weight')),
        '824',
      );
      await d.tapKey('body-save-checkin');
    },
  ),
  ScreenshotScenario('checkin-date-picker', 'Datumsauswahl im Check-in', (
    d,
  ) async {
    await d.tab('Check-in');
    await d.tapKey('body-open-checkin');
    await d.tapKey('body-checkin-date');
  }),
  ScreenshotScenario('checkin-time-picker', 'Uhrzeit-Auswahl Schlafenszeit', (
    d,
  ) async {
    await d.tab('Check-in');
    await d.tapKey('body-open-checkin');
    await d.scrollToKey('body-checkin-bedtime');
    // Das erste Antippen übernimmt 23:00, das zweite klappt die Zeit auf.
    await d.tapKey('body-checkin-bedtime');
    await d.tapKey('body-checkin-bedtime');
  }),
  ScreenshotScenario('goal-sheet', 'Sheet Körperziel', (d) async {
    await d.tab('Check-in');
    await d.scrollToKey('body-open-goal');
    await d.tapKey('body-open-goal');
  }),
  ScreenshotScenario('goal-start-date', 'Körperziel: Startdatum wählen', (
    d,
  ) async {
    await d.tab('Check-in');
    await d.scrollToKey('body-open-goal');
    await d.tapKey('body-open-goal');
    await d.tapKey('body-start-date');
  }),
  ScreenshotScenario('goal-target-date', 'Körperziel: Zieldatum wählen', (
    d,
  ) async {
    await d.tab('Check-in');
    await d.scrollToKey('body-open-goal');
    await d.tapKey('body-open-goal');
    // Ein Tipp klappt den Kalender mit Schnellwahl auf.
    await d.tapKey('body-target-date');
  }),
  ScreenshotScenario(
    'goal-start-today',
    'Körperziel nach Wechsel der Art: „Ab heute starten“',
    (d) async {
      await d.tab('Check-in');
      await d.scrollToKey('body-open-goal');
      await d.tapKey('body-open-goal');
      await d.tapText('Halten');
    },
  ),
  ScreenshotScenario('energy-calculator', 'Kalorienziel berechnen, oben', (
    d,
  ) async {
    await d.tab('Check-in');
    await d.scrollToKey('body-calculate-energy');
    await d.tapKey('body-calculate-energy');
  }),
  ScreenshotScenario(
    'energy-calculator-result',
    'Kalorienziel berechnen, Ergebnis unten',
    (d) async {
      await d.tab('Check-in');
      await d.scrollToKey('body-calculate-energy');
      await d.tapKey('body-calculate-energy');
      await d.scrollToKey('energy-adopt');
    },
  ),
];
