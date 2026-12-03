import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/models/api/api_models.dart';
import 'package:gainer_mobile/data/repositories/insights/insights_repository.dart';
import 'package:gainer_mobile/data/services/api/api_client.dart';
import 'package:gainer_mobile/domain/models/training/workout_input.dart';
import 'package:gainer_mobile/ui/features/body/body_goal_progress_view.dart';
import 'package:gainer_mobile/ui/features/progress/progress_view_model.dart';
import 'package:gainer_mobile/ui/features/progress/today_overview.dart';

import '../body/plain_text_finder.dart';
import '../training/training_test_support.dart';

/// Ziel-Fortschritt im Gewichtspanel der Übersicht (R5 F.2, `overview`):
/// unter Anzeige und Alter, vor dem Verlauf, aus dem Ziel und dem Verlauf
/// des Dashboards plus dem lokal gesicherten Gewicht von heute.
final _today = DateTime(2026, 12, 3);

/// Abnehmen 84 → 78 kg wie `cutOnTrack` der Fixture, aber ohne Zieldatum.
const _cut = ApiActiveGoalInsight(
  kind: 'Cut',
  startWeightKg: 84,
  targetWeightKg: 78,
  startDate: '2026-10-01',
);

/// Alle vier Tage von 83,6 auf 82,4 kg bis heute.
const _series = [
  ApiWeightPoint(date: '2026-11-05', weightKg: 83.6),
  ApiWeightPoint(date: '2026-11-09', weightKg: 83.4),
  ApiWeightPoint(date: '2026-11-13', weightKg: 83.3),
  ApiWeightPoint(date: '2026-11-17', weightKg: 83.1),
  ApiWeightPoint(date: '2026-11-21', weightKg: 82.9),
  ApiWeightPoint(date: '2026-11-25', weightKg: 82.8),
  ApiWeightPoint(date: '2026-11-29', weightKg: 82.6),
  ApiWeightPoint(date: '2026-12-03', weightKg: 82.4),
];

ApiDashboardInsights _insights({
  ApiActiveGoalInsight? goal = _cut,
  List<ApiWeightPoint> series = _series,
}) => ApiDashboardInsights(
  asOfRevision: 3,
  from: '2026-11-04',
  through: '2026-12-03',
  weightSeries: series,
  latestWeight: series.last,
  sevenDayWeight: const ApiWeightInsights(
    unit: 'kg',
    expectedDays: 7,
    observedDays: 2,
    coverage: .29,
  ),
  weight: const ApiWeightInsights(
    unit: 'kg',
    expectedDays: 30,
    observedDays: 8,
    coverage: .27,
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
  activeGoal: goal,
);

/// Ohne Netz; die Tests setzen das Dashboard direkt.
class _OfflineApi extends ApiClient {
  _OfflineApi()
    : super(
        configuration: ApiConfiguration(
          apiOrigin: Uri.parse('http://127.0.0.1:5099'),
          allowInsecureLoopbackForDevelopment: true,
        ),
      );
}

Future<void> _pump(
  WidgetTester tester,
  ApiDashboardInsights insights, {
  double? todayWeightKg,
  double? goalWeightKg,
  bool showGoalProgress = true,
  WeightUnit unit = WeightUnit.kg,
}) async {
  tester.view.physicalSize = const Size(393, 1400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  final api = _OfflineApi();
  addTearDown(api.close);
  final model = ProgressViewModel(InsightsRepository(api))
    ..dashboard = insights;
  addTearDown(model.dispose);
  await tester.pumpWidget(
    trainingTestApp(
      home: CupertinoPageScaffold(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: TodayWeightOverview(
            viewModel: model,
            today: _today,
            todayWeightKg: todayWeightKg,
            goalWeightKg: goalWeightKg,
            weightUnit: unit,
            showGoalProgress: showGoalProgress,
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

final _progress = find.byKey(BodyGoalProgressView.panelKey);

void main() {
  testWidgets('steht unter Anzeige und Alter, vor dem Verlauf', (tester) async {
    await _pump(tester, _insights());

    expect(findPlainText('noch 4,4 kg bis 78 kg'), findsOneWidget);
    expect(findPlainText('26 % geschafft'), findsOneWidget);
    expect(find.text('auf Kurs'), findsOneWidget);
    expect(
      findPlainText('Trend seit Zielbeginn −0,29 kg/Woche'),
      findsOneWidget,
    );

    final readout = tester.getRect(
      find.byKey(const ValueKey('overview-weight')),
    );
    final age = tester.getRect(find.text('Heute'));
    final progress = tester.getRect(_progress);
    final chart = tester.getRect(
      find.byKey(const ValueKey('today-weight-chart-area')),
    );
    expect(readout.bottom, lessThanOrEqualTo(age.top));
    expect(age.bottom, lessThanOrEqualTo(progress.top));
    expect(progress.bottom, lessThanOrEqualTo(chart.top));
  });

  testWidgets('das lokal gesicherte Gewicht von heute ersetzt den Wert des '
      'Dashboards, auch wenn es niedriger ist', (tester) async {
    await _pump(tester, _insights(), todayWeightKg: 82);

    expect(findPlainText('noch 4 kg bis 78 kg'), findsOneWidget);
    expect(findPlainText('33 % geschafft'), findsOneWidget);
  });

  testWidgets('ein lokal geändertes Ziel blendet den Fortschritt bis zum '
      'nächsten Abruf aus', (tester) async {
    await _pump(tester, _insights(), goalWeightKg: 80);

    expect(_progress, findsNothing);
  });

  testWidgets('das gleiche lokale Ziel zeigt den Fortschritt', (tester) async {
    await _pump(tester, _insights(), goalWeightKg: 78);

    expect(_progress, findsOneWidget);
  });

  testWidgets('im Check-in steht er im Abschnitt „Körperziel“, nicht hier', (
    tester,
  ) async {
    await _pump(tester, _insights(), showGoalProgress: false);

    expect(_progress, findsNothing);
  });

  testWidgets('ohne aktives Ziel kein Fortschritt', (tester) async {
    await _pump(tester, _insights(goal: null));

    expect(_progress, findsNothing);
  });

  testWidgets('Halten aus dem Dashboard („maintain“ in Kleinschreibung)', (
    tester,
  ) async {
    await _pump(
      tester,
      _insights(
        goal: const ApiActiveGoalInsight(
          kind: 'maintain',
          startWeightKg: 82,
          targetWeightKg: 82,
          startDate: '2026-09-01',
        ),
      ),
    );

    expect(findPlainText('0,4 kg über 82 kg'), findsOneWidget);
    // Über dem Haltegewicht und fallend: zurück zum Ziel.
    expect(find.text('stabil'), findsOneWidget);
  });

  testWidgets('Kontoeinheit lbs', (tester) async {
    await _pump(tester, _insights(), unit: WeightUnit.lbs);

    expect(findPlainText('noch 9,7 lbs bis 172 lbs'), findsOneWidget);
  });
}
