import 'screenshot_harness.dart';

/// Szenarien für den Bereich Übersicht.
final overviewScenarios = <ScreenshotScenario>[
  ScreenshotScenario('overview', 'Tab Übersicht oben: Tag, Plan, Ernährung', (
    d,
  ) async {
    await d.tab('Übersicht');
  }),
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
    'Übersicht Mitte: Panel Gewicht mit Anzeige, Trend-Chip und Verlauf, '
        'darunter die Kacheln',
    (d) async {
      await d.tab('Übersicht');
      await d.scrollToKey('overview-weight');
      // Die Anzeige steht oben am Rand; Kennung und Chip mit ins Bild.
      await d.scrollBy(-90);
    },
  ),
  ScreenshotScenario(
    'overview-rest-day',
    'Heute übersprungen: Ernährung rückt nach oben, Training als kompakte '
        'Zeile ohne Taste, nur die Kalorienskala in Signal',
    (d) async {
      await d.tab('Übersicht');
      await d.tapKey('training-today-actions');
      await d.tapText('Überspringen');
      await d.scrollBy(-3000);
    },
  ),
  ScreenshotScenario(
    'overview-running',
    'Training läuft minimiert: Panel mit „Fortsetzen“ und Trainingszeit',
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
