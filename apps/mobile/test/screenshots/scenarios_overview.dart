import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'screenshot_harness.dart';

/// Szenarien für den Bereich Übersicht.
final overviewScenarios = <ScreenshotScenario>[
  ScreenshotScenario(
    'overview',
    'Tab Übersicht oben: Jetzt-Panel „Heute · Training“ mit Glow '
        '(Mitternacht), Ernährung mit Kalorienbogen und farbigen Makros',
    (d) async {
      await d.tab('Übersicht');
    },
  ),
  ScreenshotScenario(
    'overview-other-day',
    'Übersicht für gestern: Datum im Tagesnavigator und als Kennung',
    (d) async {
      await d.tab('Übersicht');
      await d.tapSemantics('Vorheriger Tag');
      await d.scrollBy(-3000);
    },
  ),
  ScreenshotScenario(
    'overview-other-day-calendar',
    'Gestern gewählt: „Heute“ am Monatskalender',
    (d) async {
      await d.tab('Übersicht');
      await d.tapSemantics('Vorheriger Tag');
      await d.scrollToKey('calendar-month-grid');
    },
  ),
  ScreenshotScenario(
    'overview-calendar',
    'Übersicht weiter unten: Monatskalender',
    (d) async {
      await d.tab('Übersicht');
      await d.scrollToKey('calendar-month-grid');
    },
  ),
  ScreenshotScenario(
    'overview-weight',
    'Übersicht Mitte: Panel Gewicht mit Anzeige, Trend-Chip, '
        'Ziel-Fortschritt („noch 4,4 kg bis 78 kg“, auf Kurs) und Verlauf',
    (d) async {
      await d.tab('Übersicht');
      await d.scrollToKey('overview-weight');
      // Die Anzeige steht oben am Rand; Kennung und Chip mit ins Bild.
      await d.scrollBy(-90);
      expect(
        find.byKey(const ValueKey('body-goal-progress')),
        findsOneWidget,
        reason: 'Der Ziel-Fortschritt fehlt im Gewichtspanel.',
      );
    },
  ),
  ScreenshotScenario(
    'overview-rest-day',
    'Heute übersprungen: Ernährung rückt nach oben, Training als kompakte '
        'Zeile ohne Taste und ohne Glow, nur der Kalorienbogen in Signal',
    (d) async {
      await d.tab('Übersicht');
      await d.tapKey('training-today-actions');
      await d.tapText('Überspringen');
      await d.scrollBy(-3000);
    },
  ),
  ScreenshotScenario(
    'overview-running',
    'Training läuft minimiert: Die Leiste über der Tableiste zeigt es mit '
        'Zeit; die Übersicht nennt es nur als kurze Zeile „Ganzkörper A · '
        'läuft“ ohne zweite Zeitanzeige, ohne Taste und ohne Glow',
    (d) async {
      await d.tab('Übersicht');
      await d.tapKey('training-today-start');
      await d.tapSemantics('Minimieren');
      await d.tab('Übersicht');
      await d.scrollBy(-3000);
    },
  ),
  ScreenshotScenario('overview-schedule', 'Sheet Trainingsrhythmus', (d) async {
    await d.tab('Übersicht');
    await d.tapKey('calendar-schedule');
  }),
  ScreenshotScenario('overview-day-actions', 'Tagesaktionen über „…“', (
    d,
  ) async {
    await d.tab('Übersicht');
    await d.tapKey('training-today-actions');
  }),
  ScreenshotScenario(
    'overview-day-actions-sheet',
    'Langes Drücken auf „Heute“: Kontext-Sheet mit langem Titel '
        '(Plan · Datum), der bei großer Schrift umbricht statt „…“',
    (d) async {
      await d.tab('Übersicht');
      await d.longPressKey('training-today-card');
    },
  ),
];
