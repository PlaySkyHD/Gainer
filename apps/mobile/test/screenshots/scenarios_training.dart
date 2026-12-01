import 'screenshot_harness.dart';

/// Szenarien für den Bereich Training und Cardio.
final trainingScenarios = <ScreenshotScenario>[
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
  ScreenshotScenario('training-rest-timer', 'Pausentimer im Training', (
    d,
  ) async {
    await d.tab('Übersicht');
    await d.tapKey('training-today-start');
    await d.tapSemantics('Timer');
  }),
  ScreenshotScenario(
    'training-rest-timer-add',
    'Pausentimer: Dauer für neuen Shortcut wählen',
    (d) async {
      await d.tab('Übersicht');
      await d.tapKey('training-today-start');
      await d.tapSemantics('Timer');
      await d.tapSemantics('Shortcut hinzufügen');
    },
  ),
  ScreenshotScenario(
    'training-workout-time',
    'Startzeit des Trainings ändern',
    (d) async {
      await d.tab('Übersicht');
      await d.tapKey('training-today-start');
      await d.tapText('Startzeit');
      await d.tapKey('workout-time-clock');
    },
  ),
];
