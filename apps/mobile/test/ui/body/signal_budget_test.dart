import 'package:drift/native.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/models/api/api_models.dart';
import 'package:gainer_mobile/data/repositories/body/body_repository.dart';
import 'package:gainer_mobile/data/repositories/insights/insights_repository.dart';
import 'package:gainer_mobile/data/repositories/sync/local_sync_store.dart';
import 'package:gainer_mobile/data/services/api/api_client.dart';
import 'package:gainer_mobile/data/services/local/local_database.dart';
import 'package:gainer_mobile/domain/models/body/body_tracking.dart';
import 'package:gainer_mobile/ui/core/components/components.dart';
import 'package:gainer_mobile/ui/core/theme.dart';
import 'package:gainer_mobile/ui/features/body/body_screen.dart';
import 'package:gainer_mobile/ui/features/body/body_view_model.dart';
import 'package:gainer_mobile/ui/features/progress/progress_view_model.dart';

import '../core/signal_budget.dart';

/// Signal-Zählung im Check-in (Spec 12.1, Punkt 4; 9.2): Der Tab zeigt
/// höchstens eine Signaltaste, das Sheet nur „Sichern“.
const _account = '00000000-0000-4000-8000-000000000032';

final _now = DateTime(2026, 10, 14, 7, 30);

String _day(int back) {
  final date = DateTime(_now.year, _now.month, _now.day - back);
  return '${date.year}-${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';
}

Future<void> _pump(
  WidgetTester tester, {
  required Map<int, double> checkIns,
  bool dashboard = false,
  GainerColorWorld world = GainerColorWorlds.standard,
  Brightness brightness = Brightness.light,
}) async {
  tester.view.physicalSize = const Size(393, 852);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  final database = LocalDatabase(NativeDatabase.memory());
  addTearDown(database.close);
  var id = 500;
  final repository = BodyRepository(
    store: LocalSyncStore(database: database, accountId: _account),
    clock: () => _now,
    ids: () => '00000000-0000-4000-8000-${(id++).toString().padLeft(12, '0')}',
  );
  for (final MapEntry(key: back, value: kg) in checkIns.entries) {
    await repository.saveCheckIn(
      DailyCheckInInput(localDate: _day(back), weightKg: kg),
    );
  }
  await repository.activateGoal(
    kind: BodyGoalKind.cut,
    startWeightKg: 84,
    targetWeightKg: 80,
    startDate: '2026-09-01',
    targetDate: null,
  );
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
    CupertinoApp(
      theme: GainerTheme.forBrightness(brightness),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(platformBrightness: brightness),
        child: GainerDesign(colorWorld: world, child: child!),
      ),
      home: BodyScreen(viewModel: model, overview: overview, clock: () => _now),
    ),
  );
  await tester.pumpAndSettle();
}

/// Signalflächen im offenen Sheet. Der Tab darunter bleibt hinter der
/// Abdunklung sichtbar und zählt dort, nicht hier.
SignalBudget _inSheet(WidgetTester tester) {
  final counts = <GainerSignalKind, int>{};
  for (final element
      in find
          .descendant(
            of: find.byType(GainerSheetFrame),
            matching: find.byType(GainerSignalSurface),
          )
          .evaluate()) {
    final kind = (element.widget as GainerSignalSurface).kind;
    counts.update(kind, (count) => count + 1, ifAbsent: () => 1);
  }
  return SignalBudget(counts);
}

void main() {
  testWidgets('morgens ohne Check-in: eine Signaltaste „Check-in eintragen“', (
    tester,
  ) async {
    await _pump(tester, checkIns: {1: 82.5});

    final budget = countSignalSurfaces(tester);
    expect(budget.keys, 1, reason: '$budget');
    expectSignalBudget(tester);
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('body-today-empty')),
        matching: find.byType(GainerSignalSurface),
      ),
      findsOneWidget,
    );
  });

  testWidgets('mit Check-in von heute: kein Signal im Tab', (tester) async {
    await _pump(tester, checkIns: {0: 82.4, 1: 82.5});

    expect(countSignalSurfaces(tester).groups, 0);
  });

  // R5 H.1 Punkt 4: in Graphit und Mitternacht dunkel dasselbe Budget; der
  // Check-in hat kein Jetzt-Panel und damit keinen Glow.
  for (final (name, world, brightness) in [
    ('Graphit', GainerColorWorlds.standard, Brightness.light),
    ('Mitternacht dunkel', GainerColorWorlds.mitternacht, Brightness.dark),
  ]) {
    testWidgets('$name: höchstens eine Signaltaste, kein Glow', (tester) async {
      await _pump(
        tester,
        checkIns: {1: 82.5, 5: 83.0, 9: 83.2},
        dashboard: true,
        world: world,
        brightness: brightness,
      );

      expect(
        GainerDesign.worldOf(tester.element(find.byType(BodyScreen))),
        same(world),
      );
      expect(countSignalSurfaces(tester).keys, 1);
      expectSignalBudget(tester);
      expect(countGlows(tester), 0);
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('body-open-goal')),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expectSignalBudget(tester, reason: 'beim Körperziel');
      expect(countGlows(tester), 0);
    });
  }

  testWidgets('mit Gewichtskarte der Übersicht bleibt es eine Signaltaste', (
    tester,
  ) async {
    await _pump(tester, checkIns: {1: 82.5}, dashboard: true);

    expect(find.byKey(const ValueKey('body-weight-hero')), findsNothing);
    expectSignalBudget(tester);
  });

  testWidgets('im Check-in-Sheet ist „Sichern“ das einzige Signal', (
    tester,
  ) async {
    await _pump(tester, checkIns: {1: 82.5});
    await tester.tap(find.byKey(const ValueKey('body-open-checkin')));
    await tester.pumpAndSettle();

    var budget = _inSheet(tester);
    expect(budget.keys, 1, reason: '$budget');
    expect(budget.groups, 1, reason: '$budget');
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('body-save-checkin')),
        matching: find.byType(GainerSignalSurface),
      ),
      findsOneWidget,
    );

    // Auch mit Ausreißer-Rückfrage: beide Wege sind tonal.
    await tester.enterText(
      find.byKey(const ValueKey('body-checkin-weight')),
      '824',
    );
    await tester.tap(find.byKey(const ValueKey('body-save-checkin')));
    await tester.pumpAndSettle();
    budget = _inSheet(tester);
    expect(budget.groups, 1, reason: '$budget');
    for (final key in [
      'body-checkin-outlier-fix',
      'body-checkin-outlier-confirm',
    ]) {
      expect(
        tester.widget<GainerPillButton>(find.byKey(ValueKey(key))).variant,
        GainerPillVariant.tonal,
      );
    }
  });
}

class _OfflineApi extends ApiClient {
  _OfflineApi()
    : super(
        configuration: ApiConfiguration(
          apiOrigin: Uri.parse('http://127.0.0.1:5099'),
          allowInsecureLoopbackForDevelopment: true,
        ),
      );

  @override
  Future<ApiDashboardInsights> getDashboardInsights({
    int days = 30,
    DateTime? through,
  }) async => throw StateError('offline');
}

/// Dashboard mit den Check-ins als Gewichtsverlauf.
ApiDashboardInsights _dashboard(Map<int, double> checkIns) {
  final points = [
    for (final MapEntry(key: back, value: kg) in checkIns.entries)
      ApiWeightPoint(date: _day(back), weightKg: kg),
  ]..sort((a, b) => a.date.compareTo(b.date));
  return ApiDashboardInsights(
    asOfRevision: 1,
    from: '2026-09-15',
    through: _day(0),
    weightSeries: points,
    latestWeight: points.last,
    sevenDayWeight: const ApiWeightInsights(
      unit: 'kg',
      expectedDays: 7,
      observedDays: 1,
      coverage: .14,
    ),
    weight: const ApiWeightInsights(
      unit: 'kg',
      expectedDays: 30,
      observedDays: 1,
      coverage: .03,
      trendKgPerWeek: -0.4,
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
  );
}
