import 'screenshot_harness.dart';

/// Szenarien für den Bereich Mehr und Einstellungen.
final moreScenarios = <ScreenshotScenario>[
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
