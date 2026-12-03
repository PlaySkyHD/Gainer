import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../integration_test/ui_design_fixture.dart';
import 'screenshot_harness.dart';

/// Öffnet den Pausentimer über den „Timer“-Knopf des laufenden Trainings.
Future<void> _openRestTimer(ScreenshotDriver d) => d.tapSemantics('Timer');

/// Startet das Training aus dem Plan über die Heute-Karte der Übersicht.
Future<void> _startPlanWorkout(ScreenshotDriver d) async {
  await d.tab('Übersicht');
  await d.tapKey('training-today-start');
}

/// Semantik-Element mit diesem Label, etwa ein Haken.
Finder _semantics(String label) => find.byWidgetPredicate(
  (widget) => widget is Semantics && widget.properties.label == label,
);

/// Szenarien für den Bereich Training und Cardio.
final trainingScenarios = <ScreenshotScenario>[
  ScreenshotScenario('training', 'Tab Training: Tagebuch', (d) async {
    await d.tab('Training');
  }),
  ScreenshotScenario('training-start-menu', 'Training: Plus-Pull-down', (
    d,
  ) async {
    await d.tab('Training');
    await d.tapSemantics('Training hinzufügen');
  }),
  ScreenshotScenario('training-plans', 'Training: Pläne', (d) async {
    await d.tab('Training');
    await d.tapText('Pläne');
  }),
  ScreenshotScenario(
    'training-plans-active',
    'Pläne mit laufendem Training: kurze Zeile „Läuft: Ganzkörper A“ ohne '
        'Zeit',
    (d) async {
      await _startPlanWorkout(d);
      await d.tapSemantics('Minimieren');
      await d.tab('Training');
      await d.tapText('Pläne');
    },
  ),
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
    await _startPlanWorkout(d);
  }),
  ScreenshotScenario(
    'training-active-filled',
    'Laufendes Training: Sätze übernommen und Notiz',
    (d) async {
      await _startPlanWorkout(d);
      // Satz 1 und 2 der ersten Übung per Haken: Sie stehen erledigt auf
      // der Tönung, Satz 3 zeigt den Entwurf (R5 E #4).
      await d.tap(_semantics('Satz 1, Vorwert übernehmen').first);
      await d.tap(_semantics('Satz 2, Vorwert übernehmen').first);
      // Notiz zu Satz 3 der ersten Übung über das Satzmenü.
      await d.tap(
        find
            .byWidgetPredicate(
              (widget) =>
                  widget is Semantics &&
                  widget.properties.label == 'Satzmenü' &&
                  (widget.properties.hint ?? '').startsWith('Satz 3:'),
            )
            .first,
      );
      await d.tapText('Notiz zum Satz');
      await d.enterText(
        find.byType(CupertinoTextField),
        'Letzte Wdh. mit Hilfe',
      );
      await d.tapText('Fertig');
      // Die Jetzt-Karte ganz ins Bild: Kicker, erledigte Sätze und Entwurf.
      await d.ensureVisible(find.text('SATZ 3 VON 3').first);
    },
  ),
  ScreenshotScenario('training-active-menu', 'Laufendes Training: Menü', (
    d,
  ) async {
    await _startPlanWorkout(d);
    await d.tapSemantics('Weitere Aktionen');
  }),
  ScreenshotScenario('training-set-menu', 'Laufendes Training: Satzmenü', (
    d,
  ) async {
    await _startPlanWorkout(d);
    await d.tap(
      find
          .byWidgetPredicate(
            (widget) =>
                widget is Semantics && widget.properties.label == 'Satzmenü',
          )
          .first,
    );
  }),
  ScreenshotScenario(
    'training-exercise-picker',
    'Laufendes Training: Übung hinzufügen',
    (d) async {
      await d.tab('Training');
      await d.tapSemantics('Training hinzufügen');
      await d.tapText('Leeres Training starten');
      // Das erste „Übung hinzufügen“ gehört zum Training, das zweite zum
      // Block „Dehnen & Mobilität“ darunter.
      await d.tap(find.text('Übung hinzufügen').first);
    },
  ),
  ScreenshotScenario(
    'training-minimized',
    'Minimiertes Training über Tabs mit dem nächsten offenen Satz',
    (d) async {
      await _startPlanWorkout(d);
      // Satz 1 der Kniebeuge erfassen: Die Leiste nennt dann Satz 2.
      await d.tap(
        find
            .byWidgetPredicate(
              (widget) =>
                  widget is Semantics &&
                  widget.properties.label == 'Satz 1, Vorwert übernehmen',
            )
            .first,
      );
      await d.tapSemantics('Minimieren');
    },
  ),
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
    await d.tapSemantics('Training hinzufügen');
    await d.tapText('Cardio starten');
  }),
  ScreenshotScenario('cardio-live', 'Laufende Cardio-Einheit', (d) async {
    await d.tab('Training');
    await d.tapSemantics('Training hinzufügen');
    await d.tapText('Cardio starten');
    await d.tapKey('cardio-start');
  }),
  ScreenshotScenario(
    'cardio-live-high',
    'Laufende Cardio-Einheit: Puls über dem Zielbereich',
    (d) async {
      // Zielbereich 120–140 bpm.
      fixtureHeartRateBpm = 152;
      await d.tab('Training');
      await d.tapSemantics('Training hinzufügen');
      await d.tapText('Cardio starten');
      await d.tapKey('cardio-start');
    },
  ),
  ScreenshotScenario(
    'training-mobility',
    'Training: Block „Dehnen & Mobilität“ mit zwei Einträgen',
    (d) async {
      await _startPlanWorkout(d);
      for (final id in [
        'fixture-mobility-hamstring',
        'fixture-mobility-thoracic',
      ]) {
        await d.scrollToKey('mobility-add');
        await d.tapKey('mobility-add');
        await d.tapKey('mobility-row-$id');
      }
      await d.scrollToKey('mobility-add');
    },
  ),
  ScreenshotScenario('training-rest-timer', 'Pausentimer im Training', (
    d,
  ) async {
    await _startPlanWorkout(d);
    await _openRestTimer(d);
  }),
  ScreenshotScenario(
    'training-rest-timer-add',
    'Pausentimer: Dauer für neuen Shortcut wählen',
    (d) async {
      await _startPlanWorkout(d);
      await _openRestTimer(d);
      await d.tapSemantics('Shortcut hinzufügen');
    },
  ),
  ScreenshotScenario(
    'training-workout-time',
    'Startzeit des Trainings ändern',
    (d) async {
      await _startPlanWorkout(d);
      // Im laufenden Training steht „Startzeit ändern“ im Menü „…“.
      await d.tapSemantics('Weitere Aktionen');
      await d.tapKey('workout-menu-start-time');
      await d.tapKey('workout-time-clock');
    },
  ),
];
