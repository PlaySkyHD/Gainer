import 'package:drift/native.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/models/api/api_models.dart';
import 'package:gainer_mobile/data/repositories/body/body_repository.dart';
import 'package:gainer_mobile/data/repositories/insights/insights_repository.dart';
import 'package:gainer_mobile/data/repositories/sync/local_sync_store.dart';
import 'package:gainer_mobile/data/services/api/api_client.dart';
import 'package:gainer_mobile/data/services/local/local_database.dart';
import 'package:gainer_mobile/domain/models/body/body_tracking.dart';
import 'package:gainer_mobile/ui/core/components/components.dart';
import 'package:gainer_mobile/ui/features/body/body_goal_progress_view.dart';
import 'package:gainer_mobile/ui/features/body/body_screen.dart';
import 'package:gainer_mobile/ui/features/body/body_view_model.dart';
import 'package:gainer_mobile/ui/features/progress/progress_view_model.dart';
import 'package:gainer_mobile/ui/features/progress/today_overview.dart';

import '../core/kennung_finder.dart';
import '../training/training_test_support.dart';
import 'plain_text_finder.dart';

/// Check-in-Tab nach R5: oben der Zustand von heute (E #9), unter
/// „Körperziel“ der Fortschritt (F.2), Abschnittsköpfe als Sans-Titel
/// (E #1).
const _account = '00000000-0000-4000-8000-000000000533';

final _now = DateTime(2026, 12, 3, 7, 30);

String _day(int back) {
  final date = DateTime(_now.year, _now.month, _now.day - back);
  return '${date.year}-${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';
}

class _OfflineApi extends ApiClient {
  _OfflineApi()
    : super(
        configuration: ApiConfiguration(
          apiOrigin: Uri.parse('http://127.0.0.1:5099'),
          allowInsecureLoopbackForDevelopment: true,
        ),
      );
}

ApiDashboardInsights _dashboard(Map<int, double> checkIns) {
  final series = [
    for (final MapEntry(key: back, value: kg) in checkIns.entries)
      ApiWeightPoint(date: _day(back), weightKg: kg),
  ]..sort((a, b) => a.date.compareTo(b.date));
  return ApiDashboardInsights(
    asOfRevision: 1,
    from: _day(29),
    through: _day(0),
    weightSeries: series,
    latestWeight: series.lastOrNull,
    sevenDayWeight: const ApiWeightInsights(
      unit: 'kg',
      expectedDays: 7,
      observedDays: 2,
      coverage: .3,
    ),
    weight: const ApiWeightInsights(
      unit: 'kg',
      expectedDays: 30,
      observedDays: 4,
      coverage: .1,
      trendKgPerWeek: -0.3,
    ),
    nutrition: const ApiNutritionInsights(
      expectedDays: 30,
      observedDays: 0,
      coverage: 0,
      mealDiaryDays: 0,
      legacyCheckInDays: 0,
      caloriesKcal: ApiMetricAverage(observedDays: 0),
      proteinGrams: ApiMetricAverage(observedDays: 0),
      carbohydrateGrams: ApiMetricAverage(observedDays: 0),
      fatGrams: ApiMetricAverage(observedDays: 0),
    ),
    training: const ApiTrainingInsights(
      workoutCount: 0,
      volumeKgRepetitions: 0,
      volumeAlgorithmVersion: 'training-volume-v2',
      estimatedOneRepMaxAlgorithmVersion: 'e1rm-epley-v2',
      volumeUnit: 'kg-repetitions',
      bestSet: null,
      bodyweightMissing: false,
    ),
    workoutsLast7Days: 0,
    activeGoal: const ApiActiveGoalInsight(
      kind: 'Cut',
      startWeightKg: 84,
      targetWeightKg: 78,
      startDate: '2026-10-01',
      targetDate: '2027-02-01',
    ),
  );
}

/// Abnehmen 84 → 78 kg ab 1. Oktober bis 1. Februar mit Check-ins wie
/// `cutOnTrack` der Fixture (alle vier Tage bis heute).
const _onTrack = {
  28: 83.6,
  24: 83.4,
  20: 83.3,
  16: 83.1,
  12: 82.9,
  8: 82.8,
  4: 82.6,
  0: 82.4,
};

Future<void> _pump(
  WidgetTester tester, {
  required Map<int, double> checkIns,
  bool goal = true,
  bool dashboard = false,
  int? steps,
}) async {
  tester.view.physicalSize = const Size(393, 852);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  final database = LocalDatabase(NativeDatabase.memory());
  addTearDown(database.close);
  var id = 900;
  final repository = BodyRepository(
    store: LocalSyncStore(database: database, accountId: _account),
    clock: () => _now,
    ids: () => '00000000-0000-4000-8000-${(id++).toString().padLeft(12, '0')}',
  );
  await tester.runAsync(() async {
    for (final MapEntry(key: back, value: kg) in checkIns.entries) {
      await repository.saveCheckIn(
        DailyCheckInInput(
          localDate: _day(back),
          weightKg: kg,
          steps: back == 0 ? steps : null,
        ),
      );
    }
    if (goal) {
      await repository.activateGoal(
        kind: BodyGoalKind.cut,
        startWeightKg: 84,
        targetWeightKg: 78,
        startDate: '2026-10-01',
        targetDate: '2027-02-01',
      );
    }
  });
  final model = BodyViewModel(repository);
  addTearDown(model.dispose);
  ProgressViewModel? overview;
  if (dashboard) {
    final api = _OfflineApi();
    addTearDown(api.close);
    overview = ProgressViewModel(InsightsRepository(api))
      ..dashboard = _dashboard(checkIns);
    addTearDown(overview.dispose);
  }
  await tester.pumpWidget(
    trainingTestApp(
      home: BodyScreen(viewModel: model, overview: overview, clock: () => _now),
    ),
  );
  await tester.runAsync(model.load);
  await tester.pumpAndSettle();
}

final _panel = find.byKey(const ValueKey('body-today-panel'));
final _empty = find.byKey(const ValueKey('body-today-empty'));
final _edit = find.byKey(const ValueKey('body-today-edit'));
final _plus = find.byKey(const ValueKey('body-open-checkin'));
final _goalRow = find.byKey(const ValueKey('body-open-goal'));
final _progress = find.byKey(BodyGoalProgressView.panelKey);

Finder _sansTitle(String text) => find.descendant(
  of: find.byType(GainerSectionHeader),
  matching: find.text(text),
);

void main() {
  group('ohne Eintrag heute', () {
    testWidgets('das Panel steht ganz oben, erst darunter der Verlauf', (
      tester,
    ) async {
      await _pump(tester, checkIns: {1: 82.5, 4: 82.8}, dashboard: true);

      expect(find.text('Heute noch nicht gewogen'), findsOneWidget);
      expect(find.text('zuletzt 82,5 kg · gestern'), findsOneWidget);
      final panel = tester.getRect(_panel);
      final weight = tester.getRect(
        find.byKey(const ValueKey('overview-weight')),
      );
      expect(panel.bottom, lessThan(weight.top));
      // Kein Abschnittskopf „Heute“ über dem Panel.
      expect(_sansTitle('Heute'), findsNothing);
    });

    testWidgets('die Signaltaste ist das erste fokussierbare Element des '
        'Inhalts (vor ihr nur das „+“ der Leiste)', (tester) async {
      final semantics = tester.ensureSemantics();
      await _pump(tester, checkIns: {1: 82.5});

      final toolbar = tester.getSemantics(_plus);
      final actionable = [
        for (final node in tester.semantics.simulatedAccessibilityTraversal())
          if (node.getSemanticsData().hasAction(SemanticsAction.tap) &&
              node != toolbar)
            node,
      ];
      expect(actionable.first, same(tester.getSemantics(_empty)));
      semantics.dispose();
    });

    testWidgets('ohne Körperziel ebenso oben, mit der lokalen Karte', (
      tester,
    ) async {
      await _pump(tester, checkIns: {1: 82.5}, goal: false);

      expect(_empty, findsOneWidget);
      expect(_progress, findsNothing);
    });
  });

  group('mit Eintrag heute', () {
    testWidgets('„Heute erfasst“ mit Gewicht, „Bearbeiten“ öffnet heute', (
      tester,
    ) async {
      await _pump(tester, checkIns: {0: 82.4, 1: 82.5});

      expect(find.text('Heute erfasst'), findsOneWidget);
      expect(_empty, findsNothing);
      expect(find.byType(GainerSignalSurface), findsNothing);
      // Die Zeile „Check-in bearbeiten“ entfällt, die Taste ersetzt sie.
      expect(find.text('Check-in bearbeiten'), findsNothing);

      await tester.tap(_edit);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('body-save-checkin')), findsOneWidget);
      expect(find.text('Heute'), findsWidgets);
    });

    testWidgets('weitere Werte von heute stehen unter dem Titel „Heute“', (
      tester,
    ) async {
      await _pump(tester, checkIns: {0: 82.4}, steps: 8460);

      expect(_sansTitle('Heute'), findsOneWidget);
      expect(find.text('8.460'), findsOneWidget);
      expect(
        tester.getRect(find.text('Heute erfasst')).bottom,
        lessThan(tester.getRect(_sansTitle('Heute')).top),
      );
    });

    // Council R4 N4: Das Gewicht stand doppelt, im Panel „Heute erfasst“ und
    // im Gewichtspanel darunter. Jetzt ist „Heute erfasst“ mit „Bearbeiten“
    // die Kopfzeile des Gewichtspanels; ein eigenes Panel gibt es nur noch
    // ohne Eintrag.
    for (final dashboard in [true, false]) {
      final label = dashboard ? 'mit Dashboard' : 'ohne Dashboard';
      testWidgets('$label: „Heute erfasst“ ist die Kopfzeile des '
          'Gewichtspanels, das Gewicht steht einmal', (tester) async {
        await _pump(tester, checkIns: {0: 82.4, 1: 82.5}, dashboard: dashboard);

        expect(_panel, findsNothing);
        final weightPanel = dashboard
            ? find.byType(TodayWeightOverview)
            : find.byKey(const ValueKey('body-weight-hero'));
        expect(weightPanel, findsOneWidget);
        final header = find.descendant(
          of: weightPanel,
          matching: find.text('Heute erfasst'),
        );
        expect(header, findsOneWidget);
        expect(
          find.descendant(of: weightPanel, matching: _edit),
          findsOneWidget,
        );
        final readout = find.byWidgetPredicate(
          (widget) => widget is GainerReadout && widget.value == '82,4',
        );
        expect(readout, findsOneWidget);
        // Die Kopfzeile steht über der Anzeige; die Kennung „GEWICHT“
        // entfällt, das Alter „Heute“ unter der Anzeige auch.
        expect(
          tester.getRect(header).bottom,
          lessThanOrEqualTo(tester.getRect(readout).top),
        );
        expect(findKennung('Gewicht'), findsNothing);
        expect(
          find.descendant(of: weightPanel, matching: find.text('Heute')),
          findsNothing,
        );
      });

      testWidgets('$label: VoiceOver liest „Heute erfasst, 82,4 Kilogramm“, '
          'dann „Bearbeiten“, und das Gewicht nicht noch einmal', (
        tester,
      ) async {
        final semantics = tester.ensureSemantics();
        await _pump(tester, checkIns: {0: 82.4, 1: 82.5}, dashboard: dashboard);

        final labels = [
          for (final node in tester.semantics.simulatedAccessibilityTraversal())
            node.label,
        ];
        final summary = labels.indexOf('Heute erfasst, 82,4 Kilogramm');
        expect(summary, isNonNegative, reason: '$labels');
        expect(labels[summary + 1], 'Bearbeiten', reason: '$labels');
        expect(labels, isNot(contains('82,4 Kilogramm')));
        semantics.dispose();
      });
    }
  });

  group('Körperziel', () {
    testWidgets('unter der Zielzeile der Fortschritt aus lokalen Werten', (
      tester,
    ) async {
      await _pump(tester, checkIns: _onTrack);
      await tester.scrollUntilVisible(
        _progress,
        200,
        scrollable: find.byType(Scrollable).first,
      );

      expect(findPlainText('noch 4,4 kg bis 78 kg'), findsOneWidget);
      expect(findPlainText('26 % geschafft'), findsOneWidget);
      expect(find.text('auf Kurs'), findsOneWidget);
      expect(
        findPlainText(
          'Trend seit Zielbeginn −0,29 kg/Woche · nötig −0,51 kg/Woche',
        ),
        findsOneWidget,
      );
      expect(
        tester.getRect(_goalRow).bottom,
        lessThanOrEqualTo(tester.getRect(_progress).top),
      );
    });

    testWidgets('mit der Gewichtskarte der Übersicht steht er nur einmal', (
      tester,
    ) async {
      await _pump(tester, checkIns: _onTrack, dashboard: true);
      await tester.scrollUntilVisible(
        _goalRow,
        200,
        scrollable: find.byType(Scrollable).first,
      );

      expect(find.byKey(BodyGoalProgressView.panelKey), findsOneWidget);
      expect(
        tester.getRect(_goalRow).bottom,
        lessThanOrEqualTo(tester.getRect(_progress).top),
      );
    });

    testWidgets('Abschnittsköpfe sind Sans-Titel und Überschriften', (
      tester,
    ) async {
      await _pump(tester, checkIns: {0: 82.4}, steps: 8460);
      final scroll = find.byType(Scrollable).first;
      for (final title in ['Heute', 'Körperziel', 'Verlauf']) {
        await tester.scrollUntilVisible(
          _sansTitle(title),
          200,
          scrollable: scroll,
        );
        // Der Kopf ist eine Überschrift. Zeilen ohne Aktion verschmelzen
        // in K's `GainerSectionHeader` mit ihr (kein eigener Container),
        // deshalb nur der Anfang der Beschriftung.
        final node = tester.getSemantics(_sansTitle(title));
        expect(node.flagsCollection.isHeader, isTrue, reason: title);
        expect(node.label, startsWith(title));
      }
    });
  });
}
