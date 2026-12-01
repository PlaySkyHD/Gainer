import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'screenshot_harness.dart';

/// Alle Zustände, die `tool/screenshots.sh` aufnimmt. Jeder Ablauf beginnt
/// frisch in der App mit dem Fixture-Konto (richData). Neue Screens hier
/// ergänzen; die ID wird zum Dateinamen.
final screenshotScenarios = <ScreenshotScenario>[
  // Übersicht
  ScreenshotScenario('overview', 'Tab Übersicht oben: Tag, Plan, Ernährung', (
    d,
  ) async {
    await d.tab('Übersicht');
  }),
  ScreenshotScenario(
    'overview-calendar',
    'Übersicht weiter unten: Monatskalender',
    (d) async {
      await d.tab('Übersicht');
      await d.scrollToKey('calendar-month-grid');
    },
  ),
  ScreenshotScenario('overview-schedule', 'Sheet Trainingsrhythmus', (d) async {
    await d.tab('Übersicht');
    await d.tapKey('calendar-schedule');
  }),
  ScreenshotScenario('overview-day-actions', 'Tagesaktionen per langem Druck', (
    d,
  ) async {
    await d.tab('Übersicht');
    await d.longPressKey('training-today-card');
  }),

  // Check-in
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
    await d.tapKey('body-target-date');
  }),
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

  // Essen
  ScreenshotScenario('nutrition', 'Tab Essen oben: Tagesziel und Mahlzeiten', (
    d,
  ) async {
    await d.tab('Essen');
  }),
  ScreenshotScenario('nutrition-lower', 'Tab Essen weiter unten', (d) async {
    await d.tab('Essen');
    await d.scrollBy(650);
  }),
  ScreenshotScenario('nutrition-add', 'Sheet Hinzufügen (Auswahl)', (d) async {
    await d.tab('Essen');
    await d.tapKey('nutrition-add-food');
  }),
  ScreenshotScenario(
    'nutrition-add-lower',
    'Sheet Hinzufügen bis unten gescrollt',
    (d) async {
      await d.tab('Essen');
      await d.tapKey('nutrition-add-food');
      await d.scrollBy(600);
    },
  ),
  ScreenshotScenario('nutrition-search', 'Lebensmittel suchen mit Treffern', (
    d,
  ) async {
    await d.tab('Essen');
    await d.tapKey('nutrition-add-food');
    await d.tapKey('nutrition-mode-search');
    await d.enterText(
      find.byKey(const ValueKey('nutrition-entry-search')),
      'Hafer',
    );
    await d.tester.pump(const Duration(seconds: 1));
    await d.settle();
  }),
  ScreenshotScenario('nutrition-recent', 'Zuletzt verwendet', (d) async {
    await d.tab('Essen');
    await d.tapKey('nutrition-add-food');
    await d.tapKey('nutrition-mode-recent');
  }),
  ScreenshotScenario('nutrition-saved-meals', 'Gespeicherte Gerichte', (
    d,
  ) async {
    await d.tab('Essen');
    await d.tapKey('nutrition-add-food');
    await d.tapKey('nutrition-mode-meals');
  }),
  ScreenshotScenario('nutrition-manual', 'Manuell erfassen', (d) async {
    await d.tab('Essen');
    await d.tapKey('nutrition-add-food');
    await d.tapKey('nutrition-mode-manual');
  }),
  ScreenshotScenario('nutrition-estimate', 'Mahlzeit mit KI schätzen', (
    d,
  ) async {
    await d.tab('Essen');
    await d.tapKey('nutrition-add-food');
    await d.tapKey('nutrition-mode-estimate');
  }),
  ScreenshotScenario('nutrition-salt', 'Salz hinzufügen', (d) async {
    await d.tab('Essen');
    await d.tapKey('nutrition-add-food');
    await d.tapKey('nutrition-mode-salt');
  }),
  ScreenshotScenario('nutrition-entry', 'Eintrag bearbeiten', (d) async {
    await d.tab('Essen');
    await d.scrollToKey('nutrition-entry-food-entry-1');
    await d.tapKey('nutrition-entry-food-entry-1');
  }),
  ScreenshotScenario('nutrition-targets', 'Ernährungsziele', (d) async {
    await d.tab('Essen');
    await d.tapKey('nutrition-target-card');
  }),
  ScreenshotScenario('nutrition-menu', 'Menü „Mehr“ im Essen-Tab', (d) async {
    await d.tab('Essen');
    await d.tapKey('nutrition-more-menu');
  }),
  ScreenshotScenario('nutrition-planning', 'Gerichte und Vorlagen', (d) async {
    await d.tab('Essen');
    await d.tapKey('nutrition-more-menu');
    await d.tapText('Gerichte und Vorlagen verwalten');
  }),
  ScreenshotScenario('nutrition-settings', 'Einstellungen Ernährung', (
    d,
  ) async {
    await d.tab('Essen');
    await d.tapKey('nutrition-more-menu');
    await d.tapText('Einstellungen');
  }),
  ScreenshotScenario('nutrition-averages', 'Durchschnitte', (d) async {
    await d.tab('Essen');
    await d.scrollToKey('nutrition-averages-entry');
    await d.tapKey('nutrition-averages-entry');
  }),

  // Training
  ScreenshotScenario('training', 'Tab Training: Tagebuch', (d) async {
    await d.tab('Training');
  }),
  ScreenshotScenario('training-plans', 'Training: Pläne', (d) async {
    await d.tab('Training');
    await d.tapText('Pläne');
  }),
  ScreenshotScenario('training-statistics', 'Training: Statistik', (d) async {
    await d.tab('Training');
    await d.tapText('Statistik');
  }),
  ScreenshotScenario('training-plan-editor', 'Plan bearbeiten', (d) async {
    await d.tab('Training');
    await d.tapText('Pläne');
    await d.tapKey('training-plan-00000000-0000-4000-8000-000000000006');
  }),
  ScreenshotScenario('training-exercises', 'Übungsbibliothek', (d) async {
    await d.tab('Training');
    await d.tapText('Pläne');
    await d.scrollToKey('training-plans-exercises');
    await d.tapKey('training-plans-exercises');
  }),
  ScreenshotScenario('training-workout-detail', 'Beendetes Training', (
    d,
  ) async {
    await d.tab('Training');
    await d.tapText('Ganzkörper A');
  }),
  ScreenshotScenario('training-active', 'Laufendes Training aus dem Plan', (
    d,
  ) async {
    await d.tab('Übersicht');
    await d.tapKey('training-today-start');
  }),
  ScreenshotScenario('training-active-menu', 'Laufendes Training: Menü', (
    d,
  ) async {
    await d.tab('Übersicht');
    await d.tapKey('training-today-start');
    await d.tapSemantics('Weitere Aktionen');
  }),
  ScreenshotScenario(
    'training-exercise-picker',
    'Laufendes Training: Übung hinzufügen',
    (d) async {
      await d.tab('Training');
      await d.tapSemantics('Leeres Training starten');
      await d.tapText('Übung hinzufügen');
    },
  ),
  ScreenshotScenario('training-minimized', 'Minimiertes Training über Tabs', (
    d,
  ) async {
    await d.tab('Übersicht');
    await d.tapKey('training-today-start');
    await d.tapSemantics('Minimieren');
  }),
  ScreenshotScenario('training-muscles', 'Statistik: Muskelkarte', (d) async {
    await d.tab('Training');
    await d.tapText('Statistik');
    await d.scrollToKey('statistics-muscles');
    await d.tapKey('statistics-muscles');
  }),
  ScreenshotScenario('training-analysis', 'Statistik: Analyse', (d) async {
    await d.tab('Training');
    await d.tapText('Statistik');
    await d.scrollToKey('statistics-analysis');
    await d.tapKey('statistics-analysis');
  }),
  ScreenshotScenario('cardio-start', 'Cardio starten (Sheet)', (d) async {
    await d.tab('Training');
    await d.tapSemantics('Cardio starten');
  }),
  ScreenshotScenario('cardio-live', 'Laufende Cardio-Einheit', (d) async {
    await d.tab('Training');
    await d.tapSemantics('Cardio starten');
    await d.tapKey('cardio-start');
  }),

  // Mehr
  ScreenshotScenario('more', 'Tab Mehr oben', (d) async {
    await d.tab('Mehr');
  }),
  ScreenshotScenario('more-lower', 'Tab Mehr unten', (d) async {
    await d.tab('Mehr');
    await d.scrollBy(700);
  }),
  ScreenshotScenario('personal-data', 'Persönliche Daten', (d) async {
    await d.tab('Mehr');
    await d.tapKey('more-account-card');
  }),
  ScreenshotScenario('sync', 'Sync & Gerätewechsel', (d) async {
    await d.tab('Mehr');
    await d.tapText('Sync & Gerätewechsel');
  }),
  ScreenshotScenario('cardio-settings', 'Cardio-Einstellungen', (d) async {
    await d.tab('Mehr');
    await d.scrollToText('Cardio');
    await d.tapText('Cardio');
  }),
  ScreenshotScenario('apple-health', 'Apple Health', (d) async {
    await d.tab('Mehr');
    await d.scrollToText('Apple Health');
    await d.tapText('Apple Health');
  }),
  ScreenshotScenario('strava', 'Strava', (d) async {
    await d.tab('Mehr');
    await d.scrollToText('Strava');
    await d.tapText('Strava');
  }),
];
