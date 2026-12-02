import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/repositories/training/training_log_repository.dart';
import 'package:gainer_mobile/domain/models/training/training_plan_model.dart';
import 'package:gainer_mobile/ui/features/training/exercise_statistics_screen.dart';
import 'package:gainer_mobile/ui/features/training/exercise_statistics_view_model.dart';
import 'package:gainer_mobile/ui/features/training/training_analysis_screen.dart';

import '../core/kennung_finder.dart';
import 'exercise_context_test_support.dart';
import 'training_test_support.dart';

/// Pläne sind nicht lesbar: Nur der Kontext darf scheitern.
class _BrokenPlans extends TrainingLogRepository {
  _BrokenPlans(TrainingHarness harness)
    : super(
        store: harness.store,
        catalog: harness.repository.catalog,
        clock: () => harness.now,
      );

  @override
  Future<List<TrainingPlanModel>> readPlans({
    bool includeArchived = false,
  }) async => throw StateError('Pläne nicht lesbar');
}

void main() {
  late TrainingHarness harness;

  setUp(() async {
    harness = await TrainingHarness.create(now: contextNow);
  });

  tearDown(() async {
    await harness.dispose();
  });

  void phoneSize(WidgetTester tester, {double width = 390}) {
    tester.view.physicalSize = Size(width, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  }

  Future<void> pumpContext(
    WidgetTester tester,
    String exerciseId, {
    double textScale = 1,
  }) async {
    await tester.pumpWidget(
      trainingTestApp(
        textScale: textScale,
        home: ExerciseStatisticsScreen(
          repository: harness.repository,
          exerciseId: exerciseId,
          initialTab: ExerciseStatisticsTab.context,
        ),
      ),
    );
    await settle(tester);
  }

  testWidgets('Kontext zeigt Analyse, Ursachen, Muskeln, Anteile, Pläne und '
      'Alternativen', (tester) async {
    phoneSize(tester);
    final scenario = await tester.runAsync(() => seedContextScenario(harness));

    await pumpContext(tester, scenario!.pulldown.id);

    expect(find.text('Entwicklung (3 Monate)'), findsOneWidget);
    expect(find.text('Stagniert'), findsOneWidget);
    expect(find.text('Reiz wechseln'), findsOneWidget);
    await scrollIntoView(tester, find.text('Latissimus: weniger Sätze'));
    expect(
      find.text(
        '−51,1 % Sätze je Woche: 2 → 1 (erste gegen zweite Zeitraumhälfte)',
      ),
      findsOneWidget,
    );
    expect(find.text('Bizeps (Hilfsmuskel): weniger Sätze'), findsOneWidget);
    await scrollIntoView(tester, find.text('Anteil am Wochenvolumen'));
    expect(find.text('100 %'), findsNWidgets(2));
    expect(find.text('1,4 von 1,4 Sätzen je Woche'), findsOneWidget);
    await scrollIntoView(tester, find.text('Zug'));
    expect(find.text('Übung 1 von 1 · 1 Aufwärmsatz'), findsOneWidget);
    expect(find.text('3 Sätze'), findsOneWidget);
    await scrollIntoView(
      tester,
      find.byKey(ValueKey('alternative-${scenario.pullup.id}')),
    );
    expect(find.text('Latissimus, Bizeps · anderes Gerät'), findsOneWidget);
    expect(find.text('5 Punkte'), findsOneWidget);
    expect(find.text('Curls'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Alternative öffnet ihren Kontext ohne Einheiten', (
    tester,
  ) async {
    phoneSize(tester);
    final scenario = await tester.runAsync(() => seedContextScenario(harness));
    await pumpContext(tester, scenario!.pulldown.id);

    final row = find.byKey(ValueKey('alternative-${scenario.pullup.id}'));
    await scrollIntoView(tester, row);
    await tester.tap(row);
    await settle(tester);

    // Ersetzt statt gestapelt: nur eine Übungsstatistik im Navigator.
    expect(
      find.byType(ExerciseStatisticsScreen, skipOffstage: false),
      findsOneWidget,
    );
    expect(find.text('Klimmzug'), findsWidgets);
    expect(find.text('Keine Einheit im Zeitraum'), findsOneWidget);
    expect(findKennung('Mögliche Ursachen'), findsNothing);
    await scrollIntoView(tester, find.text('In keinem aktiven Plan'));
    await scrollIntoView(
      tester,
      find.byKey(ValueKey('alternative-${scenario.pulldown.id}')),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('Fehler im Kontext lässt Graph und Rekorde unberührt', (
    tester,
  ) async {
    phoneSize(tester);
    final scenario = await tester.runAsync(() => seedContextScenario(harness));
    await tester.pumpWidget(
      trainingTestApp(
        home: ExerciseStatisticsScreen(
          repository: _BrokenPlans(harness),
          exerciseId: scenario!.pulldown.id,
        ),
      ),
    );
    await settle(tester);
    expect(find.text('Aufwärmsätze einbeziehen'), findsOneWidget);

    await tester.tap(find.text('Kontext'));
    await settle(tester);
    expect(
      find.text('Der Kontext konnte nicht berechnet werden.'),
      findsOneWidget,
    );
    expect(find.text('Aufwärmsätze einbeziehen'), findsNothing);

    await tester.tap(find.text('Rekorde'));
    await settle(tester);
    expect(find.text('Aktuelle Rekorde'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  test(
    'Kontext lädt erst auf Anfrage und nicht beim Aufwärm-Schalter',
    () async {
      final scenario = await seedContextScenario(harness);
      final model = ExerciseStatisticsViewModel(
        repository: harness.repository,
        exerciseId: scenario.pulldown.id,
      );
      addTearDown(model.dispose);
      await model.load();
      expect(model.hasLoadedContext, isFalse);
      expect(model.exerciseContext, isNull);

      await model.loadContext();
      final context = model.exerciseContext;
      expect(context, isNotNull);
      expect(model.alternatives.single.exerciseId, scenario.pullup.id);

      await model.setIncludeWarmups(true);
      await model.loadContext();
      expect(identical(model.exerciseContext, context), isTrue);
    },
  );

  testWidgets('Unbekannte Übung zeigt einen Hinweis', (tester) async {
    phoneSize(tester);
    await pumpContext(tester, 'unbekannt');

    expect(find.text('Die Übung steht nicht mehr im Katalog.'), findsOneWidget);
  });

  testWidgets('Trainingsanalyse zeigt Ursachen und Alternativen', (
    tester,
  ) async {
    phoneSize(tester);
    final scenario = await tester.runAsync(() => seedContextScenario(harness));
    await tester.pumpWidget(
      trainingTestApp(
        home: TrainingAnalysisScreen(repository: harness.repository),
      ),
    );
    await settle(tester);

    await tester.tap(
      find.byKey(ValueKey('analysis-exercise-${scenario!.pulldown.id}')),
    );
    await settle(tester);

    expect(findKennung('Alternativen'), findsOneWidget);
    expect(
      find.byKey(ValueKey('alternative-${scenario.pullup.id}')),
      findsOneWidget,
    );
    await scrollIntoView(tester, find.text('Latissimus: weniger Sätze'));
    expect(findKennung('Mögliche Ursachen'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  for (final scale in [1.3, 2.0]) {
    testWidgets('Kontext läuft bei Textgröße $scale nicht über', (
      tester,
    ) async {
      phoneSize(tester, width: 320);
      final scenario = await tester.runAsync(
        () => seedContextScenario(harness),
      );
      await pumpContext(tester, scenario!.pulldown.id, textScale: scale);

      for (final text in [
        'Stagniert',
        'Latissimus: weniger Sätze',
        'Bizeps (Hilfsmuskel)',
        'Übung 1 von 1 · 1 Aufwärmsatz',
        'Latissimus, Bizeps · anderes Gerät',
      ]) {
        await scrollIntoView(tester, find.text(text));
        expect(find.text(text), findsOneWidget);
      }
      expect(tester.takeException(), isNull);
    });
  }
}
