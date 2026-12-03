import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/models/api/api_models.dart';
import 'package:gainer_mobile/data/repositories/body/body_repository.dart';
import 'package:gainer_mobile/ui/core/components/components.dart';
import 'package:gainer_mobile/ui/features/body/body_screen.dart';

import '../ui/core/kennung_finder.dart';
import 'screenshot_harness.dart';

/// Szenarien für den Bereich Check-in.
final checkinScenarios = <ScreenshotScenario>[
  ScreenshotScenario(
    'checkin',
    'Tab Check-in oben: Gewichtspanel mit der Kopfzeile „Heute erfasst“ '
        '(Haken-Quadrat, „Bearbeiten“), das Gewicht nur einmal, darunter '
        'Trend und Verlauf',
    (d) async {
      await d.tab('Check-in');
      expect(
        find.text('Heute erfasst'),
        findsOneWidget,
        reason: 'Die Kopfzeile „Heute erfasst“ fehlt.',
      );
    },
  ),
  ScreenshotScenario(
    'checkin-today-empty',
    'Tab Check-in morgens vor dem Wiegen: Panel „Heute noch nicht gewogen“ '
        'mit dem letzten Gewicht und der Signaltaste „Check-in eintragen“ '
        'ganz oben, erst darunter der Verlauf (heutiger Check-in für das '
        'Bild ausgeblendet)',
    (d) async {
      await d.tab('Check-in');
      await _hideTodaysCheckIn(d);
      expect(
        find.byKey(const ValueKey('body-today-empty')),
        findsOneWidget,
        reason: 'Der heutige Check-in ist wieder da.',
      );
    },
  ),
  ScreenshotScenario(
    'checkin-goal-line',
    'Tab Check-in nach dem Sichern von Ziel 82 kg: Ziel nahe am Verlauf '
        'als gestrichelte Linie mit Beschriftung',
    (d) async {
      await d.tab('Check-in');
      await d.scrollToKey('body-open-goal');
      await d.tapKey('body-open-goal');
      await d.enterText(find.byKey(const ValueKey('body-target-weight')), '82');
      await d.tapKey('body-save-goal');
      await d.tapKey('energy-offer-later');
      // Die Bestätigung „Ziel gesichert“ ausblenden lassen.
      await d.tester.pump(const Duration(seconds: 3));
      await d.settle();
      await d.scrollBy(-2000);
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('today-weight-chart-area')),
          matching: find.text('Ziel 82 kg'),
        ),
        findsOneWidget,
        reason: 'Die Ziellinie fehlt im Verlauf.',
      );
    },
  ),
  ScreenshotScenario(
    'checkin-goal-progress',
    'Tab Check-in, Körperziel: Zielzeile, darunter Ziel-Fortschritt „noch '
        '4,4 kg bis 78 kg“, Nebenskala mit „26 % geschafft“, „auf Kurs“ und '
        'die Erklärung mit Trend seit Zielbeginn und nötiger Rate',
    (d) async {
      await d.tab('Check-in');
      await d.scrollToKey('body-goal-progress');
      // Die Zielzeile darüber mit ins Bild.
      await d.scrollBy(-120);
      expect(
        find.text('auf Kurs'),
        findsOneWidget,
        reason: 'Der Ziel-Fortschritt zeigt keine Bewertung.',
      );
    },
  ),
  ScreenshotScenario('checkin-history', 'Check-in weiter unten: Verlauf', (
    d,
  ) async {
    await d.tab('Check-in');
    // Der Kopf „Verlauf“ steht seit R5 als Sans-Titel (findKennung findet
    // auch ihn).
    await d.scrollTo(findKennung('Verlauf'));
    await d.scrollBy(200);
  }),
  ScreenshotScenario(
    'checkin-goal-observed',
    'Tab Check-in, Körperziel mit Ziel-Fortschritt und „Verbrauch '
        '(beobachtet)“ als Ablesung (Wert ohne Server für das Bild gesetzt)',
    (d) async {
      await d.tab('Check-in');
      final model = d.tester
          .widget<BodyScreen>(find.byType(BodyScreen))
          .viewModel;
      // Der Wert kommt sonst nur online vom Server.
      model.observedExpenditureKcal = 2566;
      // Benachrichtigt den Tab; liest dabei nur den Rechner-Hinweis neu.
      await d.tester.runAsync(model.refreshRecalculationHint);
      await d.settle();
      // Das ganze Körperziel ins Bild: vom Wert zurück nach oben, über den
      // Ziel-Fortschritt hinweg bis zum Titel „Körperziel“.
      await d.scrollToKey('body-observed-expenditure');
      await d.scrollBy(-270);
      expect(
        find.byKey(const ValueKey('body-observed-expenditure')),
        findsOneWidget,
        reason: 'Die Ablesung fehlt.',
      );
    },
  ),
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
    'Sheet Check-in: Tippfehler 824 statt 82,4 abgefangen; Hinweis in '
        'Warnfarbe mit „82,4 kg meinen?“ und „824 kg ist richtig“',
    (d) async {
      await d.tab('Check-in');
      await d.tapKey('body-open-checkin');
      await d.enterText(
        find.byKey(const ValueKey('body-checkin-weight')),
        '824',
      );
      await d.tapKey('body-save-checkin');
      expect(
        find.byKey(const ValueKey('body-checkin-outlier-fix')),
        findsOneWidget,
        reason: 'Der Kommavorschlag fehlt.',
      );
    },
  ),
  ScreenshotScenario('checkin-date-picker', 'Datumsauswahl im Check-in', (
    d,
  ) async {
    await d.tab('Check-in');
    await d.tapKey('body-open-checkin');
    await d.tapKey('body-checkin-date');
  }),
  ScreenshotScenario(
    'checkin-sleep-times',
    'Sheet Check-in: Kachel Schlaf aufgeklappt mit Zu Bett, Aufgestanden und '
        'Dauer',
    (d) async {
      await d.tab('Check-in');
      await d.tapKey('body-open-checkin');
      await d.scrollToKey('body-checkin-sleep');
      await d.tapKey('body-checkin-sleep');
      await d.scrollToKey('body-checkin-sleep-duration');
    },
  ),
  ScreenshotScenario(
    'checkin-date-other',
    'Sheet Check-in für einen früheren Tag: Chip „Anderer Tag“ zeigt das '
        'Datum',
    (d) async {
      await d.tab('Check-in');
      await d.tapKey('body-open-checkin');
      await d.tapKey('body-checkin-date');
      final day = DateTime.now().subtract(const Duration(days: 3));
      d.tester
          .widget<GainerCalendar>(find.byType(GainerCalendar))
          .onChanged(DateTime(day.year, day.month, day.day));
      await d.settle();
    },
  ),
  ScreenshotScenario('checkin-time-picker', 'Uhrzeit-Auswahl Schlafenszeit', (
    d,
  ) async {
    await d.tab('Check-in');
    await d.tapKey('body-open-checkin');
    // Die Uhrzeiten liegen unter der Kachel „Schlaf“.
    await d.scrollToKey('body-checkin-sleep');
    await d.tapKey('body-checkin-sleep');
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
  ScreenshotScenario(
    'goal-maintain',
    'Körperziel nach Wechsel zu „Halten“: „Halten bei 82,4 kg“ ohne Pfeil '
        'und Differenz, nur das gehaltene Gewicht mit Herkunft',
    (d) async {
      await d.tab('Check-in');
      await d.scrollToKey('body-open-goal');
      await d.tapKey('body-open-goal');
      await d.tapText('Halten');
    },
  ),
  ScreenshotScenario(
    'goal-mismatch',
    'Körperziel Abnehmen mit Ziel 86 kg über dem Start: ruhiger Hinweis '
        'statt Differenz',
    (d) async {
      await d.tab('Check-in');
      await d.scrollToKey('body-open-goal');
      await d.tapKey('body-open-goal');
      await d.enterText(find.byKey(const ValueKey('body-target-weight')), '86');
    },
  ),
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
    'Körperziel nach Wechsel zu Aufbau mit Ziel 86 kg: „Ab heute mit '
        '82,4 kg starten“ als Aktion in der Gewichtsgruppe',
    (d) async {
      await d.tab('Check-in');
      await d.scrollToKey('body-open-goal');
      await d.tapKey('body-open-goal');
      await d.tapText('Aufbau');
      await d.enterText(find.byKey(const ValueKey('body-target-weight')), '86');
      expect(
        find.byKey(const ValueKey('body-goal-start-today')),
        findsOneWidget,
        reason: '„Ab heute … starten“ fehlt.',
      );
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

/// Zeigt einen Morgen vor dem Wiegen, ohne das Vorschau-Konto zu ändern:
/// Der heutige Check-in verschwindet nur aus dem geladenen Stand des Tabs,
/// und der Gewichtsverlauf endet wie nach einem Abruf von gestern.
Future<void> _hideTodaysCheckIn(ScreenshotDriver d) async {
  final screen = d.tester.widget<BodyScreen>(find.byType(BodyScreen));
  final model = screen.viewModel;
  final snapshot = model.snapshot;
  if (snapshot == null) throw StateError('Check-ins sind nicht geladen.');
  final today = _isoDay(DateTime.now());
  final earlier = [
    for (final item in snapshot.checkIns)
      if (item.value.localDate != today) item,
  ];
  model.snapshot = BodyTrackingSnapshot(
    activeGoal: snapshot.activeGoal,
    goalHistory: snapshot.goalHistory,
    checkIns: earlier,
    pendingResting: snapshot.pendingResting,
  );
  final overview = screen.overview;
  final dashboard = overview?.dashboard;
  if (overview != null && dashboard != null && earlier.isNotEmpty) {
    final latest = earlier.first.value;
    overview.dashboard = ApiDashboardInsights(
      asOfRevision: dashboard.asOfRevision,
      from: dashboard.from,
      through: latest.localDate,
      weightSeries: [
        for (final point in dashboard.weightSeries)
          if (!point.date.startsWith(today)) point,
        ApiWeightPoint(date: latest.localDate, weightKg: latest.weightKg),
      ]..sort((a, b) => a.date.compareTo(b.date)),
      sevenDayWeight: dashboard.sevenDayWeight,
      weight: dashboard.weight,
      nutrition: dashboard.nutrition,
      training: dashboard.training,
      workoutsLast7Days: dashboard.workoutsLast7Days,
      activeGoal: dashboard.activeGoal,
      latestWeight: ApiWeightPoint(
        date: latest.localDate,
        weightKg: latest.weightKg,
      ),
      bodyComposition: dashboard.bodyComposition,
    );
  }
  // Benachrichtigt den Tab; liest dabei nur den Rechner-Hinweis neu.
  await d.tester.runAsync(model.refreshRecalculationHint);
  await d.settle();
}

String _isoDay(DateTime value) =>
    '${value.year.toString().padLeft(4, '0')}-'
    '${value.month.toString().padLeft(2, '0')}-'
    '${value.day.toString().padLeft(2, '0')}';
