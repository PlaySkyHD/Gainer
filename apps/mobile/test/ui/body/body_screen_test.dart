import 'dart:async';

import 'package:drift/native.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/models/api/api_models.dart';
import 'package:gainer_mobile/data/repositories/body/body_repository.dart';
import 'package:gainer_mobile/data/repositories/insights/insights_repository.dart';
import 'package:gainer_mobile/data/repositories/insights/observed_expenditure_source.dart';
import 'package:gainer_mobile/data/repositories/nutrition/nutrition_repository.dart';
import 'package:gainer_mobile/data/repositories/sync/local_sync_store.dart';
import 'package:gainer_mobile/data/repositories/training/training_preferences.dart';
import 'package:gainer_mobile/data/services/api/api_client.dart';
import 'package:gainer_mobile/data/services/local/local_database.dart';
import 'package:gainer_mobile/domain/models/body/body_tracking.dart';
import 'package:gainer_mobile/domain/models/nutrition/energy_calculator.dart';
import 'package:gainer_mobile/domain/models/nutrition/energy_derivation_record.dart';
import 'package:gainer_mobile/domain/models/nutrition/nutrition.dart';
import 'package:gainer_mobile/domain/models/nutrition/observed_expenditure.dart';
import 'package:gainer_mobile/domain/models/nutrition/recalculation_hint.dart';
import 'package:gainer_mobile/domain/models/training/workout_input.dart';
import 'package:gainer_mobile/ui/core/components/components.dart';
import 'package:gainer_mobile/ui/core/german_date_time.dart';
import 'package:gainer_mobile/ui/core/theme.dart';
import 'package:gainer_mobile/ui/features/body/body_screen.dart';
import 'package:gainer_mobile/ui/features/body/body_view_model.dart';
import 'package:gainer_mobile/ui/features/nutrition/energy_calculator_sheet.dart';
import 'package:gainer_mobile/ui/features/nutrition/energy_calculator_view_model.dart';
import 'package:gainer_mobile/ui/features/progress/progress_view_model.dart';
import 'package:gainer_mobile/ui/features/progress/today_overview.dart';

import '../../support/legacy_preferences.dart';
import '../../support/personal_data_support.dart';
import '../core/kennung_finder.dart';
import '../feedback_test_support.dart';

const accountId = '00000000-0000-4000-8000-000000000003';

/// Feste Uhr (mittags, fern von Mitternacht und Zeitumstellung).
final _fixedNow = DateTime(2026, 10, 14, 12);

void main() {
  for (final brightness in [Brightness.light, Brightness.dark]) {
    testWidgets('check-in screen matches golden in ${brightness.name} mode', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final database = LocalDatabase(NativeDatabase.memory());
      addTearDown(database.close);
      final repository = BodyRepository(
        store: LocalSyncStore(database: database, accountId: accountId),
      );
      await repository.activateGoal(
        kind: BodyGoalKind.cut,
        startWeightKg: 82,
        targetWeightKg: 76,
        startDate: '2026-10-01',
        targetDate: null,
      );
      final model = BodyViewModel(repository);
      addTearDown(model.dispose);

      await tester.pumpWidget(
        CupertinoApp(
          debugShowCheckedModeBanner: false,
          theme: GainerTheme.forBrightness(brightness),
          home: BodyScreen(viewModel: model),
        ),
      );
      await tester.pumpAndSettle();

      await expectLater(
        find.byType(BodyScreen),
        matchesGoldenFile('goldens/body_screen_${brightness.name}.png'),
      );
      expect(tester.takeException(), isNull);
    }, tags: ['golden']);
  }

  testWidgets('Ruhepuls und HRV: Verlauf, heutige Zeilen und wartender Wert', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final database = LocalDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    final now = _fixedNow;
    String day(int back) {
      final date = DateTime(now.year, now.month, now.day - back);
      return '${date.year}-${date.month.toString().padLeft(2, '0')}-'
          '${date.day.toString().padLeft(2, '0')}';
    }

    var id = 700;
    final repository = BodyRepository(
      store: LocalSyncStore(database: database, accountId: accountId),
      clock: () => _fixedNow,
      ids: () =>
          '00000000-0000-4000-8000-${(id++).toString().padLeft(12, '0')}',
    );
    await tester.runAsync(() async {
      for (final (back, rate, hrv) in [(6, 60, 45), (3, 58, 50), (0, 57, 55)]) {
        await repository.saveCheckIn(
          DailyCheckInInput(
            localDate: day(back),
            weightKg: 71,
            caloriesKcal: null,
            proteinGrams: null,
            carbohydrateGrams: null,
            fatGrams: null,
            steps: null,
            sleepMinutes: null,
            restingHeartRateBpm: rate,
            restingHrvMs: hrv,
          ),
        );
      }
    });
    final model = BodyViewModel(repository);
    addTearDown(model.dispose);
    await tester.pumpWidget(
      CupertinoApp(
        theme: GainerTheme.forBrightness(Brightness.light),
        home: BodyScreen(viewModel: model, clock: () => _fixedNow),
      ),
    );
    await tester.pumpAndSettle();
    await tester.runAsync(model.load);
    await tester.pumpAndSettle();

    expect(findKennung('Ruhewerte'), findsOneWidget);
    expect(find.byKey(const ValueKey('resting-history')), findsOneWidget);
    expect(find.text('HRV 55 ms'), findsOneWidget);
    expect(find.text('Ruhepuls 57 bpm'), findsOneWidget);
    // Heute-Zeilen mit Beschriftung.
    expect(find.text('Ruhepuls'), findsOneWidget);
    expect(find.text('57 bpm'), findsOneWidget);
    expect(find.text('HRV (RMSSD)'), findsOneWidget);
    expect(find.text('55 ms'), findsOneWidget);
    // Ohne Gurt-Funktion kein Einstieg in die Messung.
    expect(find.byKey(const ValueKey('body-open-hrv')), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('wartender Ruhewert erscheint als „wartet auf Check-in“', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final database = LocalDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    final repository = BodyRepository(
      store: LocalSyncStore(database: database, accountId: accountId),
      clock: () => _fixedNow,
    );
    final now = _fixedNow;
    final today =
        '${now.year}-${now.month.toString().padLeft(2, '0')}-'
        '${now.day.toString().padLeft(2, '0')}';
    await tester.runAsync(
      () => repository.recordRestingMeasurement(
        localDate: today,
        restingHeartRateBpm: 59,
        restingHrvMs: 47,
      ),
    );
    final model = BodyViewModel(repository);
    addTearDown(model.dispose);
    await tester.pumpWidget(
      CupertinoApp(
        theme: GainerTheme.forBrightness(Brightness.light),
        home: BodyScreen(viewModel: model, clock: () => _fixedNow),
      ),
    );
    await tester.pumpAndSettle();
    await tester.runAsync(model.load);
    await tester.pumpAndSettle();

    expect(find.text('Check-in eintragen'), findsOneWidget);
    expect(find.byKey(const ValueKey('body-pending-resting')), findsOneWidget);
    expect(find.text('wartet auf Check-in'), findsWidgets);
    expect(find.text('59 bpm · 47 ms'), findsOneWidget);
  });

  test(
    'BodyViewModel does not notify after disposal during a pending read',
    () async {
      final database = LocalDatabase(NativeDatabase.memory());
      addTearDown(database.close);
      final pendingRead = Completer<BodyTrackingSnapshot>();
      final repository = _PendingBodyRepository(
        store: LocalSyncStore(database: database, accountId: accountId),
        pendingRead: pendingRead,
      );
      final model = BodyViewModel(repository);
      var notifications = 0;
      model.addListener(() => notifications++);

      final load = model.load();
      expect(notifications, 1);
      model.dispose();
      pendingRead.complete(
        const BodyTrackingSnapshot(
          activeGoal: null,
          goalHistory: [],
          checkIns: [],
        ),
      );
      await load;

      expect(notifications, 1);
    },
  );

  testWidgets(
    'Body screen renders persisted active goal and validation errors',
    (tester) async {
      final database = LocalDatabase(NativeDatabase.memory());
      addTearDown(database.close);
      final repository = BodyRepository(
        store: LocalSyncStore(database: database, accountId: accountId),
      );
      await repository.activateGoal(
        kind: BodyGoalKind.cut,
        startWeightKg: 82,
        targetWeightKg: 76,
        startDate: '2026-10-01',
        targetDate: null,
      );
      final model = BodyViewModel(repository);
      await tester.pumpWidget(CupertinoApp(home: BodyScreen(viewModel: model)));
      await tester.pumpAndSettle();

      expect(find.text('Abnehmen'), findsOneWidget);
      expect(find.text('82 → 76 kg'), findsOneWidget);
      expect(find.byKey(const ValueKey('body-save-goal')), findsNothing);
      await tester.tap(find.byKey(const ValueKey('body-open-checkin')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('body-save-checkin')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('body-save-checkin')));
      await tester.pumpAndSettle();
      // Feldfehler stehen nur an der Zeile, nicht als roher Text auf dem Screen.
      expect(model.errorMessage, isNull);
      expect(model.fieldErrors, contains('weightKg'));
      // Ein leeres Gewicht erklärt die Zeile erst nach dem Sichern.
      expect(find.text('Gewicht ist erforderlich.'), findsOneWidget);
      expect(
        find.textContaining('BodyTrackingValidationException'),
        findsNothing,
      );
      await tester.tap(find.byIcon(CupertinoIcons.xmark).last);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('body-save-checkin')), findsNothing);
      expect(find.byKey(const ValueKey('body-open-checkin')), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('body-open-goal')));
      await tester.pumpAndSettle();
      TextEditingController fieldController(String key) => tester
          .widget<CupertinoTextField>(find.byKey(ValueKey(key)))
          .controller!;
      expect(fieldController('body-start-weight').text, '82,0');
      expect(fieldController('body-target-weight').text, '76,0');
      // Kein eigener kg/lbs-Umschalter: das Ziel gilt in der Kontoeinheit.
      expect(find.byKey(const ValueKey('body-goal-weight-unit')), findsNothing);
      expect(find.text('lbs'), findsNothing);
      await tester.tap(find.byIcon(CupertinoIcons.xmark).last);
      await tester.pumpAndSettle();
    },
  );

  testWidgets(
    'selecting a prior check-in date pre-fills that day and cancel keeps it',
    (tester) async {
      final database = LocalDatabase(NativeDatabase.memory());
      addTearDown(database.close);
      final repository = BodyRepository(
        store: LocalSyncStore(database: database, accountId: accountId),
        clock: () => _fixedNow,
      );
      final today = _fixedNow;
      final priorDate = today.subtract(const Duration(days: 1));
      String dateOnly(DateTime date) =>
          '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
      await repository.saveCheckIn(
        DailyCheckInInput(
          localDate: dateOnly(priorDate),
          weightKg: 77.2,
          caloriesKcal: 1980,
          proteinGrams: null,
          carbohydrateGrams: null,
          fatGrams: null,
          steps: null,
          sleepMinutes: null,
        ),
      );
      final model = BodyViewModel(repository);
      await tester.pumpWidget(
        CupertinoApp(
          home: BodyScreen(viewModel: model, clock: () => _fixedNow),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('body-open-checkin')));
      await tester.pumpAndSettle();

      // Tage als Chips: „Heute“ · „Gestern“ · „Anderer Tag“.
      final otherDay = find.byKey(const ValueKey('body-checkin-date'));
      bool selected(String key) =>
          tester.widget<GainerChoiceChip>(find.byKey(ValueKey(key))).selected ??
          false;
      String weight() =>
          tester
              .widget<CupertinoTextField>(
                find.byKey(const ValueKey('body-checkin-weight')),
              )
              .controller
              ?.text ??
          '';
      expect(selected('body-checkin-date-today'), isTrue);
      expect(
        find.descendant(of: otherDay, matching: find.text('Anderer Tag')),
        findsOneWidget,
      );

      await tester.tap(
        find.byKey(const ValueKey('body-checkin-date-yesterday')),
      );
      await tester.pumpAndSettle();
      expect(selected('body-checkin-date-yesterday'), isTrue);
      expect(selected('body-checkin-date-today'), isFalse);
      expect(find.byType(CupertinoTextField), findsOneWidget);
      expect(weight(), '77,2');

      // „Anderer Tag“ klappt den Kalender auf; ein Tag übernimmt und klappt zu.
      final calendar = find.byType(GainerCalendar);
      await tester.tap(otherDay);
      await tester.pumpAndSettle();
      expect(calendar, findsOneWidget);
      final emptyDate = priorDate.subtract(const Duration(days: 1));
      tester.widget<GainerCalendar>(calendar).onChanged(emptyDate);
      await tester.pumpAndSettle();
      expect(calendar, findsNothing);
      final otherLabel = find.descendant(
        of: otherDay,
        matching: find.text(formatGermanWeekdayDate(emptyDate, today: today)),
      );
      expect(otherLabel, findsOneWidget);
      expect(selected('body-checkin-date'), isTrue);
      expect(selected('body-checkin-date-yesterday'), isFalse);
      expect(weight(), isEmpty);

      // Auf- und wieder zuklappen, ohne einen Tag zu wählen, behält ihn.
      await tester.tap(otherDay);
      await tester.pumpAndSettle();
      expect(calendar, findsOneWidget);
      await tester.tap(otherDay);
      await tester.pumpAndSettle();
      expect(calendar, findsNothing);
      expect(otherLabel, findsOneWidget);
    },
  );

  testWidgets('editing another value preserves fractional check-in data', (
    tester,
  ) async {
    final database = LocalDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    final repository = BodyRepository(
      store: LocalSyncStore(database: database, accountId: accountId),
      clock: () => _fixedNow,
    );
    final today = _fixedNow;
    final localDate =
        '${today.year.toString().padLeft(4, '0')}-${today.month.toString().padLeft(2, '0')}-${today.day.toString().padLeft(2, '0')}';
    await repository.saveCheckIn(
      DailyCheckInInput(
        localDate: localDate,
        weightKg: 77.25,
        caloriesKcal: 1980.5,
        proteinGrams: 148.5,
        carbohydrateGrams: 211.25,
        fatGrams: 62.75,
        steps: 9000,
        sleepMinutes: 450,
      ),
    );
    final model = BodyViewModel(repository);
    await tester.pumpWidget(
      CupertinoApp(
        home: BodyScreen(viewModel: model, clock: () => _fixedNow),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('body-open-checkin')));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<CupertinoTextField>(
            find.byKey(const ValueKey('body-checkin-weight')),
          )
          .controller
          ?.text,
      '77,25',
    );
    await tester.enterText(
      find.byKey(const ValueKey('body-checkin-weight')),
      '77,5',
    );
    await tester.tap(find.byKey(const ValueKey('body-save-checkin')));
    await tester.pumpAndSettle();

    final saved = (await repository.read()).checkIns
        .singleWhere((entry) => entry.value.localDate == localDate)
        .value;
    expect(saved.weightKg, 77.5);
    expect(saved.caloriesKcal, 1980.5);
    expect(saved.steps, 9000);
    expect(saved.sleepMinutes, 450);
    expect(saved.proteinGrams, 148.5);
    expect(saved.carbohydrateGrams, 211.25);
    expect(saved.fatGrams, 62.75);
  });

  testWidgets('German comma decimals save as canonical numbers', (
    tester,
  ) async {
    final database = LocalDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    final repository = BodyRepository(
      store: LocalSyncStore(database: database, accountId: accountId),
    );
    final model = BodyViewModel(repository);
    await tester.pumpWidget(CupertinoApp(home: BodyScreen(viewModel: model)));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('body-open-checkin')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('body-checkin-weight')),
      '82,4',
    );
    await tester.tap(find.byKey(const ValueKey('body-save-checkin')));
    await tester.pumpAndSettle();

    final saved = (await repository.read()).checkIns.single.value;
    expect(saved.weightKg, 82.4);
    expect(saved.caloriesKcal, isNull);
  });

  testWidgets(
    'body overview remains scrollable at compact width and large text',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 568);
      tester.view.viewPadding = const FakeViewPadding(top: 48, bottom: 24);
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetViewPadding);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

      final database = LocalDatabase(NativeDatabase.memory());
      addTearDown(database.close);
      final model = BodyViewModel(
        BodyRepository(
          store: LocalSyncStore(database: database, accountId: accountId),
        ),
      );
      await tester.pumpWidget(CupertinoApp(home: BodyScreen(viewModel: model)));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        findKennung('Verlauf'),
        180,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -40));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('body-open-checkin')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('body-open-checkin')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('body-save-checkin')), findsOneWidget);
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('body-checkin-weight')),
        120,
        scrollable: find.byType(Scrollable).last,
      );
      final layoutError = tester.takeException();
      expect(layoutError, isNull, reason: layoutError?.toStringDeep());
    },
  );

  for (final scale in [1.3, 2.0]) {
    testWidgets('goal sheet does not overflow at text scale $scale', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 844);
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final database = LocalDatabase(NativeDatabase.memory());
      addTearDown(database.close);
      final repository = BodyRepository(
        store: LocalSyncStore(database: database, accountId: accountId),
      );
      await repository.activateGoal(
        kind: BodyGoalKind.cut,
        startWeightKg: 84,
        targetWeightKg: 78,
        startDate: '2026-10-01',
        targetDate: null,
      );
      final model = BodyViewModel(repository);
      await tester.pumpWidget(CupertinoApp(home: BodyScreen(viewModel: model)));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('body-open-goal')),
        120,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.byKey(const ValueKey('body-open-goal')));
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('body-goal-summary')), findsOneWidget);
      for (final key in ['body-goal-kind', 'body-target-date']) {
        await tester.scrollUntilVisible(
          find.byKey(ValueKey(key)),
          120,
          scrollable: find.byType(Scrollable).last,
        );
        expect(find.byKey(ValueKey(key)), findsOneWidget);
      }
      final layoutError = tester.takeException();
      expect(layoutError, isNull, reason: layoutError?.toStringDeep());
    });
  }

  testWidgets('the dashboard weight card replaces the local card on arrival', (
    tester,
  ) async {
    final database = LocalDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    final repository = BodyRepository(
      store: LocalSyncStore(database: database, accountId: accountId),
      clock: () => _fixedNow,
    );
    await repository.saveCheckIn(
      DailyCheckInInput(
        localDate: _localDate(_fixedNow),
        weightKg: 81.5,
        bodyFatPercent: 15,
      ),
    );
    final arrived = Completer<ApiDashboardInsights>();
    final api = _DashboardApi(() => arrived.future);
    addTearDown(api.close);
    final overview = ProgressViewModel(InsightsRepository(api));
    addTearDown(overview.dispose);
    final model = BodyViewModel(repository);
    await tester.pumpWidget(
      CupertinoApp(
        home: BodyScreen(
          viewModel: model,
          overview: overview,
          clock: () => _fixedNow,
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Ohne Dashboard die Karte aus den Check-ins, Körperfett unter „Heute“.
    expect(api.calls, 1);
    expect(find.byKey(const ValueKey('body-weight-hero')), findsOneWidget);
    expect(find.byType(TodayWeightOverview), findsNothing);
    expect(find.text('15 %'), findsOneWidget);

    arrived.complete(_dashboard());
    await tester.pumpAndSettle();

    // Nur das Dashboard hat sich gemeldet, nicht das Check-in-Modell.
    expect(find.byType(TodayWeightOverview), findsOneWidget);
    expect(find.byKey(const ValueKey('body-weight-hero')), findsNothing);
    // Die Dashboard-Karte zeigt die Waagenwerte selbst.
    expect(
      find.descendant(
        of: find.byType(GainerGroupedSection),
        matching: find.text('15 %'),
      ),
      findsNothing,
    );
  });

  testWidgets('der Verlauf zeigt das lokal gesicherte Ziel als Linie', (
    tester,
  ) async {
    final database = LocalDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    final repository = BodyRepository(
      store: LocalSyncStore(database: database, accountId: accountId),
      clock: () => _fixedNow,
    );
    // Das Dashboard kennt das Ziel noch nicht (vor dem nächsten Sync).
    await repository.activateGoal(
      kind: BodyGoalKind.cut,
      startWeightKg: 84,
      targetWeightKg: 81,
      startDate: '2026-09-01',
      targetDate: null,
    );
    final api = _DashboardApi(() async => _dashboard());
    addTearDown(api.close);
    final overview = ProgressViewModel(InsightsRepository(api));
    addTearDown(overview.dispose);
    final model = BodyViewModel(repository);
    await tester.pumpWidget(
      CupertinoApp(
        home: BodyScreen(
          viewModel: model,
          overview: overview,
          clock: () => _fixedNow,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.descendant(
        of: find.byKey(const ValueKey('today-weight-chart-area')),
        matching: find.text('Ziel 81 kg'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('the required-weight hint disappears once the weight changes', (
    tester,
  ) async {
    final database = LocalDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    final model = BodyViewModel(
      BodyRepository(
        store: LocalSyncStore(database: database, accountId: accountId),
      ),
    );
    await tester.pumpWidget(CupertinoApp(home: BodyScreen(viewModel: model)));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('body-open-checkin')));
    await tester.pumpAndSettle();

    // Vor dem Sichern kein Pflichthinweis.
    expect(find.text('Gewicht ist erforderlich.'), findsNothing);
    await tester.tap(find.byKey(const ValueKey('body-save-checkin')));
    await tester.pumpAndSettle();
    expect(find.text('Gewicht ist erforderlich.'), findsOneWidget);

    await tester.enterText(
      find.byKey(const ValueKey('body-checkin-weight')),
      '82',
    );
    await tester.pump();
    expect(find.text('Gewicht ist erforderlich.'), findsNothing);
    expect(find.textContaining('Das Gewicht muss positiv sein'), findsNothing);
  });

  testWidgets('today summary and history list the saved check-in', (
    tester,
  ) async {
    final database = LocalDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    final repository = BodyRepository(
      store: LocalSyncStore(database: database, accountId: accountId),
      clock: () => _fixedNow,
    );
    final today = _fixedNow;
    await repository.saveCheckIn(
      DailyCheckInInput(
        localDate: _localDate(today),
        weightKg: 77.2,
        caloriesKcal: 1980,
        proteinGrams: null,
        carbohydrateGrams: null,
        fatGrams: null,
        steps: 8000,
        sleepMinutes: null,
      ),
    );
    final model = BodyViewModel(repository);
    await tester.pumpWidget(
      CupertinoApp(
        home: BodyScreen(viewModel: model, clock: () => _fixedNow),
      ),
    );
    await tester.pumpAndSettle();

    // Gewichtskarte mit der Kopfzeile „Heute erfasst“ (gelesen als „Heute
    // erfasst, 77,2 Kilogramm“; die Anzeige darunter liest es nicht noch
    // einmal) und Verlaufszeile zeigen dasselbe Gewicht.
    expect(
      find.bySemanticsLabel('Heute erfasst, 77,2 Kilogramm'),
      findsOneWidget,
    );
    expect(find.bySemanticsLabel('77,2 Kilogramm'), findsNothing);
    expect(
      find.byWidgetPredicate(
        (widget) => widget is GainerReadout && widget.value == '77,2',
      ),
      findsOneWidget,
    );
    final scroll = find.byType(Scrollable).first;
    await tester.scrollUntilVisible(
      find.text('8.000'),
      200,
      scrollable: scroll,
    );
    expect(find.text('1.980 kcal'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('77,2 kg'),
      200,
      scrollable: scroll,
    );
    expect(find.text(_historyDay(today, today: _fixedNow)), findsOneWidget);
    // Der Verlauf ist eine Liste: Wochentag zum Datum („Mi., 14. Okt.“).
    expect(find.text('Mi., 14. Okt.'), findsOneWidget);
    expect(findKennung('Verlauf'), findsOneWidget);
  });

  testWidgets('goal sheet names today as start date like other date rows', (
    tester,
  ) async {
    final database = LocalDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    final model = BodyViewModel(
      BodyRepository(
        store: LocalSyncStore(database: database, accountId: accountId),
      ),
    );
    await tester.pumpWidget(
      CupertinoApp(
        home: BodyScreen(viewModel: model, clock: () => _fixedNow),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('body-open-goal')));
    await tester.pumpAndSettle();
    await _chooseGoalKind(tester, 'Abnehmen');

    // Wie Check-in-Datum und Startzeit: heute heißt „Heute“, nicht „14. Okt.“.
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('body-start-date')),
        matching: find.text('Heute'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('goal sheet saves a target date picked in the date row', (
    tester,
  ) async {
    final database = LocalDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    final repository = BodyRepository(
      store: LocalSyncStore(database: database, accountId: accountId),
    );
    final model = BodyViewModel(repository);
    await tester.pumpWidget(CupertinoApp(home: BodyScreen(viewModel: model)));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('body-open-goal')));
    await tester.pumpAndSettle();
    // Das erste Ziel steht auf „Halten“; Start und Ziel gibt es bei Abnehmen.
    await _chooseGoalKind(tester, 'Abnehmen');
    await tester.enterText(
      find.byKey(const ValueKey('body-start-weight')),
      '82',
    );
    await tester.enterText(
      find.byKey(const ValueKey('body-target-weight')),
      '76',
    );
    expect(find.text('Optional'), findsOneWidget);
    // Ein Tipp klappt den Kalender mit Schnellwahl auf, ohne zweites Sheet.
    await tester.tap(_rowHeader('body-target-date'));
    await tester.pumpAndSettle();
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    expect(find.byType(GainerSheetFrame), findsOneWidget);
    expect(find.text('Optional'), findsOneWidget);
    await tester.tap(
      find.byKey(const ValueKey('gainer-date-shortcut-In 8 Wochen')),
    );
    await tester.pumpAndSettle();
    final target = today.add(const Duration(days: 56));
    expect(find.text(_prettyDay(target)), findsOneWidget);
    expect(find.text('8 Wochen'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('body-save-goal')));
    await tester.pumpAndSettle();

    final goal = (await repository.read()).activeGoal!.value;
    expect(goal.startWeightKg, closeTo(82, 0.001));
    expect(goal.targetWeightKg, closeTo(76, 0.001));
    expect(goal.targetDate, _localDate(target));
  });

  testWidgets('body sheets size to their content, not the full screen', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final database = LocalDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    final model = BodyViewModel(
      BodyRepository(
        store: LocalSyncStore(database: database, accountId: accountId),
      ),
    );
    await tester.pumpWidget(CupertinoApp(home: BodyScreen(viewModel: model)));
    await tester.pumpAndSettle();
    final screenHeight = tester.view.physicalSize.height;
    double sheetHeight() => tester
        .getSize(
          find
              .descendant(
                of: find.byType(GainerSheetFrame),
                matching: find.byType(Container),
              )
              .first,
        )
        .height;

    await tester.tap(find.byKey(const ValueKey('body-open-goal')));
    await tester.pumpAndSettle();
    expect(sheetHeight(), lessThan(screenHeight * .8));
    expect(find.text('Sichern'), findsOneWidget);
    expect(
      tester.getSize(find.byKey(const ValueKey('body-save-goal'))).height,
      lessThan(60),
    );
    await tester.tap(find.byIcon(CupertinoIcons.xmark).last);
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('body-open-checkin')));
    await tester.pumpAndSettle();
    // Mit Körperfett und fettfreier Masse füllt der Check-in fast die Höhe;
    // das Sheet bleibt scrollbar und bedeckt nicht den ganzen Bildschirm.
    expect(sheetHeight(), lessThan(screenHeight));
  });

  testWidgets('„Zieldatum entfernen“ ist sichtbar und entfernt es', (
    tester,
  ) async {
    final database = LocalDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    final repository = BodyRepository(
      store: LocalSyncStore(database: database, accountId: accountId),
    );
    final model = BodyViewModel(repository);
    await tester.pumpWidget(CupertinoApp(home: BodyScreen(viewModel: model)));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('body-open-goal')));
    await tester.pumpAndSettle();
    await _chooseGoalKind(tester, 'Abnehmen');
    await tester.enterText(
      find.byKey(const ValueKey('body-start-weight')),
      '82',
    );
    await tester.enterText(
      find.byKey(const ValueKey('body-target-weight')),
      '76',
    );
    final now = DateTime.now();
    final target = DateTime(now.year, now.month, now.day + 84);
    await tester.tap(_rowHeader('body-target-date'));
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(const ValueKey('gainer-date-shortcut-In 12 Wochen')),
    );
    await tester.pumpAndSettle();
    expect(find.text(_prettyDay(target)), findsOneWidget);

    // Ohne Datum gibt es nichts zu entfernen; mit Datum eine rote Zeile.
    final remove = find.byKey(const ValueKey('body-target-date-remove'));
    expect(remove, findsOneWidget);
    expect(tester.widget<GainerListRow>(remove).isDestructive, isTrue);
    await tester.tap(remove);
    await tester.pumpAndSettle();
    expect(find.text('Optional'), findsOneWidget);
    expect(remove, findsNothing);

    await tester.tap(find.byKey(const ValueKey('body-save-goal')));
    await tester.pumpAndSettle();
    final goal = (await repository.read()).activeGoal!.value;
    expect(goal.targetDate, isNull);
  });

  testWidgets(
    'dismissing while a check-in save is pending cannot pop the tab',
    (tester) async {
      // Phone-Höhe: Das Sheet lässt oben Platz für den Hintergrund-Tap.
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final database = LocalDatabase(NativeDatabase.memory());
      addTearDown(database.close);
      final completion = Completer<String>();
      final model = BodyViewModel(
        _DeferredSaveBodyRepository(
          store: LocalSyncStore(database: database, accountId: accountId),
          completion: completion,
        ),
      );
      await tester.pumpWidget(CupertinoApp(home: BodyScreen(viewModel: model)));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('body-open-checkin')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('body-checkin-weight')),
        '82,4',
      );
      await tester.tap(find.byKey(const ValueKey('body-save-checkin')));
      await tester.pump();
      expect(model.isSaving, isTrue);

      await tester.tapAt(const Offset(4, 4));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('body-save-checkin')), findsNothing);
      completion.complete('fixture-check-in');
      await tester.pumpAndSettle();

      expect(find.byType(GainerScaffold), findsOneWidget);
      expect(find.text('Check-in'), findsWidgets);
      expect(tester.takeException(), isNull);
      model.dispose();
    },
  );

  testWidgets('a check-in requested by the calendar opens that day', (
    tester,
  ) async {
    final database = LocalDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    final model = BodyViewModel(
      BodyRepository(
        store: LocalSyncStore(database: database, accountId: accountId),
      ),
    );
    await tester.pumpWidget(CupertinoApp(home: BodyScreen(viewModel: model)));
    await tester.pumpAndSettle();

    model.requestCheckIn('2026-10-18');
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('body-save-checkin')), findsOneWidget);
    // Ein Tag vor gestern steht im Chip „Anderer Tag“.
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('body-checkin-date')),
        matching: find.text(formatGermanWeekdayDate(DateTime(2026, 10, 18))),
      ),
      findsOneWidget,
    );
    expect(model.requestedCheckInDate, isNull);
  });

  testWidgets('a request made before the screen exists opens on first frame', (
    tester,
  ) async {
    final database = LocalDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    final model = BodyViewModel(
      BodyRepository(
        store: LocalSyncStore(database: database, accountId: accountId),
      ),
    )..requestCheckIn('2026-10-17');
    await tester.pumpWidget(CupertinoApp(home: BodyScreen(viewModel: model)));
    await tester.pumpAndSettle();

    expect(
      find.descendant(
        of: find.byKey(const ValueKey('body-checkin-date')),
        matching: find.text(formatGermanWeekdayDate(DateTime(2026, 10, 17))),
      ),
      findsOneWidget,
    );
  });

  testWidgets('Gewicht folgt der Kontoeinheit lbs', (tester) async {
    final database = LocalDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    final store = LocalSyncStore(database: database, accountId: accountId);
    final repository = BodyRepository(store: store, clock: () => _fixedNow);
    await repository.saveCheckIn(
      DailyCheckInInput(
        localDate: _localDate(_fixedNow),
        weightKg: 80,
        caloriesKcal: null,
        proteinGrams: null,
        carbohydrateGrams: null,
        fatGrams: null,
        steps: null,
        sleepMinutes: null,
      ),
    );
    final preferences = TrainingPreferences(store: store);
    await seedTrainingPreferences(
      preferences,
      const TrainingPreferenceValues(weightUnit: WeightUnit.lbs),
    );
    final model = BodyViewModel(repository, trainingPreferences: preferences);
    await tester.pumpWidget(
      CupertinoApp(
        home: BodyScreen(viewModel: model, clock: () => _fixedNow),
      ),
    );
    await tester.pumpAndSettle();

    // 80 kg = 176,4 lbs in Gewichtskarte (Kopfzeile „Heute erfasst“) und
    // Verlauf, ohne „kg“.
    expect(find.bySemanticsLabel('Heute erfasst, 176,4 Pfund'), findsOneWidget);
    expect(find.text('176,4 lbs'), findsOneWidget);
    expect(find.textContaining(' kg'), findsNothing);

    // Der Check-in-Editor startet in der Kontoeinheit.
    await tester.tap(find.byKey(const ValueKey('body-open-checkin')));
    await tester.pumpAndSettle();
    expect(find.text('lbs'), findsWidgets);
    await tester.tap(find.byIcon(CupertinoIcons.xmark).last);
    await tester.pumpAndSettle();

    // Das Körperziel nutzt dieselbe Einheit ohne eigenen Umschalter.
    await tester.ensureVisible(find.byKey(const ValueKey('body-open-goal')));
    await tester.tap(find.byKey(const ValueKey('body-open-goal')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('body-goal-weight-unit')), findsNothing);
    expect(find.text('kg'), findsNothing);
    expect(find.text('lbs'), findsWidgets);
  });

  testWidgets('fettfreie Masse folgt der Kontoeinheit lbs', (tester) async {
    final database = LocalDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    final store = LocalSyncStore(database: database, accountId: accountId);
    final repository = BodyRepository(store: store, clock: () => _fixedNow);
    await repository.saveCheckIn(
      DailyCheckInInput(
        localDate: _localDate(_fixedNow),
        weightKg: 80,
        leanBodyMassKg: 68,
      ),
    );
    final preferences = TrainingPreferences(store: store);
    await seedTrainingPreferences(
      preferences,
      const TrainingPreferenceValues(weightUnit: WeightUnit.lbs),
    );
    final model = BodyViewModel(repository, trainingPreferences: preferences);
    await tester.pumpWidget(
      CupertinoApp(
        home: BodyScreen(viewModel: model, clock: () => _fixedNow),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('149,9 lbs'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('body-open-checkin')));
    await tester.pumpAndSettle();
    final lean = find.byKey(const ValueKey('body-checkin-lean-mass'));
    expect(tester.widget<CupertinoTextField>(lean).controller!.text, '149,91');
    // Speichern ohne Änderung lässt die fettfreie Masse in kg stehen.
    await tester.tap(find.byKey(const ValueKey('body-save-checkin')));
    await tester.pumpAndSettle();
    final saved = (await repository.read()).checkIns.single.value;
    expect(saved.leanBodyMassKg, closeTo(68, 0.01));
  });

  testWidgets('Verlaufszeile öffnet den Check-in dieses Tages', (tester) async {
    final database = LocalDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    final repository = BodyRepository(
      store: LocalSyncStore(database: database, accountId: accountId),
      clock: () => _fixedNow,
    );
    final earlier = _fixedNow.subtract(const Duration(days: 3));
    await repository.saveCheckIn(
      DailyCheckInInput(
        localDate: _localDate(earlier),
        weightKg: 79.5,
        caloriesKcal: null,
        proteinGrams: null,
        carbohydrateGrams: null,
        fatGrams: null,
        steps: null,
        sleepMinutes: null,
      ),
    );
    final model = BodyViewModel(repository);
    await tester.pumpWidget(
      CupertinoApp(
        home: BodyScreen(viewModel: model, clock: () => _fixedNow),
      ),
    );
    await tester.pumpAndSettle();

    final row = find.byKey(ValueKey('body-history-${_localDate(earlier)}'));
    await tester.scrollUntilVisible(row, 200);
    await tester.tap(row);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('body-save-checkin')), findsOneWidget);
    expect(
      tester
          .widget<CupertinoTextField>(
            find.byKey(const ValueKey('body-checkin-weight')),
          )
          .controller!
          .text,
      '79,5',
    );
  });

  testWidgets('Sichern des Check-ins gibt Haptik und schließt das Sheet', (
    tester,
  ) async {
    final haptics = recordHaptics(tester);
    final database = LocalDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    final repository = BodyRepository(
      store: LocalSyncStore(database: database, accountId: accountId),
      clock: () => _fixedNow,
    );
    final model = BodyViewModel(repository);
    await tester.pumpWidget(
      CupertinoApp(
        home: BodyScreen(viewModel: model, clock: () => _fixedNow),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('body-open-checkin')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('body-checkin-weight')),
      '78,4',
    );
    await tester.tap(find.byKey(const ValueKey('body-save-checkin')));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('body-save-checkin')), findsNothing);
    expect(find.text('Check-in gesichert'), findsOneWidget);
    expect(haptics, contains(hapticConfirm));
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
  });

  group('Bedarfsrechner am Körperziel', () {
    /// Mit [calculatedDaysAgo] gibt es eine berechnete Zielphase für das
    /// Körperziel, die so viele Tage vor heute begann.
    Future<void> pumpWithCalculator(
      WidgetTester tester, {
      required bool goal,
      int? calculatedDaysAgo,
      Future<ObservedExpenditure> Function()? observed,
      double textScale = 1,
    }) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final database = LocalDatabase(NativeDatabase.memory());
      addTearDown(database.close);
      final store = LocalSyncStore(database: database, accountId: accountId);
      final repository = BodyRepository(store: store, clock: () => _fixedNow);
      if (goal) {
        await repository.activateGoal(
          kind: BodyGoalKind.bulk,
          startWeightKg: 80,
          targetWeightKg: 85,
          startDate: '2026-10-01',
          targetDate: null,
        );
      }
      var now = _fixedNow;
      final nutrition = NutritionRepository(store: store, clock: () => now);
      if (calculatedDaysAgo != null) {
        now = _fixedNow.subtract(Duration(days: calculatedDaysAgo));
        await _saveCalculatedTarget(nutrition, repository, now);
        now = _fixedNow;
      }
      final personalData = personalDataFor(store, now: _fixedNow);
      addTearDown(personalData.dispose);
      final model = BodyViewModel(
        repository,
        energyCalculator: EnergyCalculatorFeature(
          nutrition: nutrition,
          body: repository,
          personalData: personalData,
          observed: observed == null
              ? null
              : ObservedExpenditureSource(
                  load: observed,
                  clock: () => _fixedNow,
                ),
        ),
      );
      addTearDown(model.dispose);
      // Textgröße auf den Daten der Ansicht: Ein leeres MediaQueryData hätte
      // die Größe null, und Dialoge im sicheren Bereich lägen außerhalb.
      await tester.pumpWidget(
        CupertinoApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(textScale)),
            child: child!,
          ),
          home: BodyScreen(viewModel: model, clock: () => _fixedNow),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('mit Hinweis zur Neuberechnung fragt die Zeile und öffnet den '
        'Rechner als Neuberechnung', (tester) async {
      await pumpWithCalculator(tester, goal: true, calculatedDaysAgo: 28);

      final row = find.byKey(const ValueKey('body-calculate-energy'));
      for (final text in [
        'Kalorienziel neu berechnen?',
        'Letzte Berechnung vor 4 Wochen.',
      ]) {
        expect(
          find.descendant(of: row, matching: find.text(text)),
          findsOneWidget,
        );
      }

      await tester.tap(row);
      await tester.pumpAndSettle();

      final sheet = tester.widget<EnergyCalculatorSheet>(
        find.byType(EnergyCalculatorSheet),
      );
      expect(sheet.recalculation?.reason, RecalculationReason.age);
    });

    testWidgets('eine junge berechnete Zielphase zeigt keinen Hinweis', (
      tester,
    ) async {
      await pumpWithCalculator(tester, goal: true, calculatedDaysAgo: 27);

      final row = find.byKey(const ValueKey('body-calculate-energy'));
      expect(
        find.descendant(of: row, matching: find.text('Kalorienziel berechnen')),
        findsOneWidget,
      );
    });

    ObservedExpenditureWindow window({int? observedKcal = 2566}) =>
        ObservedExpenditureWindow(
          algorithmVersion: 'tdee-observed-v1',
          windowFrom: '2026-10-01',
          windowThrough: '2026-10-28',
          completeDays: observedKcal == null ? 11 : 26,
          weighIns: 24,
          trendKgPerWeek: 0.31,
          observedTdeeKcal: observedKcal,
          formulaTdeeKcal: 2587,
          observedWeight: observedKcal == null ? null : 0.69,
          reasons: observedKcal == null
              ? const ['notEnoughCompleteDays']
              : const [],
        );
    final observedRow = find.byKey(const ValueKey('body-observed-expenditure'));

    for (final scale in const [1.0, 2.0]) {
      testWidgets('Textgröße $scale: „Verbrauch (beobachtet)“ auf 10 kcal', (
        tester,
      ) async {
        await pumpWithCalculator(
          tester,
          goal: true,
          textScale: scale,
          observed: () async =>
              ObservedExpenditure(current: window(), previousWeek: window()),
        );

        expect(
          find.descendant(
            of: observedRow,
            matching: find.text('Verbrauch (beobachtet)'),
          ),
          findsOneWidget,
        );
        // Ablesung statt Listenwert: „2.570 kcal“ als Anzeige (Geist Mono)
        // mit kleiner Einheit, darunter die Herkunft.
        final readout = tester.widget<GainerReadout>(
          find.descendant(
            of: observedRow,
            matching: find.byType(GainerReadout),
          ),
        );
        expect(readout.value, '2.570');
        expect(readout.unit, 'kcal');
        expect(readout.size, GainerReadoutSize.m);
        expect(
          find.descendant(
            of: observedRow,
            matching: find.text('aus Gewichtsverlauf und Essen'),
          ),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('„Verbrauch (beobachtet)“ liest VoiceOver als ein Element', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await pumpWithCalculator(
        tester,
        goal: true,
        observed: () async =>
            ObservedExpenditure(current: window(), previousWeek: window()),
      );

      expect(
        tester.getSemantics(observedRow),
        matchesSemantics(
          label:
              'Verbrauch (beobachtet), 2.570 Kilokalorien, '
              'aus Gewichtsverlauf und Essen',
        ),
      );
      handle.dispose();
    });

    testWidgets('ohne beobachteten Wert oder offline keine Zeile', (
      tester,
    ) async {
      await pumpWithCalculator(
        tester,
        goal: true,
        observed: () async => ObservedExpenditure(
          current: window(observedKcal: null),
          previousWeek: window(observedKcal: null),
        ),
      );
      expect(observedRow, findsNothing);

      await pumpWithCalculator(
        tester,
        goal: true,
        observed: () async => throw StateError('offline'),
      );
      expect(observedRow, findsNothing);
      expect(find.byKey(const ValueKey('body-error')), findsNothing);
    });

    testWidgets('ohne aktives Körperziel gibt es keine Zeile', (tester) async {
      await pumpWithCalculator(tester, goal: false);

      expect(find.text('Körperziel festlegen'), findsOneWidget);
      expect(find.byKey(const ValueKey('body-calculate-energy')), findsNothing);
    });

    testWidgets('die Zeile „Kalorienziel berechnen“ öffnet den Rechner', (
      tester,
    ) async {
      await pumpWithCalculator(tester, goal: true);

      await tester.tap(find.byKey(const ValueKey('body-calculate-energy')));
      await tester.pumpAndSettle();

      expect(find.byType(EnergyCalculatorSheet), findsOneWidget);
      // Ohne persönliche Daten führt der Rechner zuerst dorthin.
      expect(find.text('Profil vervollständigen'), findsOneWidget);
    });

    testWidgets('nach dem Sichern des Körperziels: „Kalorienziel berechnen?“', (
      tester,
    ) async {
      await pumpWithCalculator(tester, goal: true);

      Future<void> saveGoal() async {
        await tester.tap(find.byKey(const ValueKey('body-open-goal')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('body-save-goal')));
        await tester.pumpAndSettle();
        expect(find.text('Kalorienziel berechnen?'), findsOneWidget);
      }

      await saveGoal();
      await tester.tap(find.byKey(const ValueKey('energy-offer-later')));
      await tester.pumpAndSettle();
      expect(find.text('Kalorienziel berechnen?'), findsNothing);
      expect(find.byType(EnergyCalculatorSheet), findsNothing);

      await saveGoal();
      await tester.tap(find.byKey(const ValueKey('energy-offer-calculate')));
      await tester.pumpAndSettle();
      expect(find.byType(EnergyCalculatorSheet), findsOneWidget);
      await tester.pump(const Duration(seconds: 2));
      await tester.pumpAndSettle();
    });
  });
}

/// Speichert ab [day] eine berechnete Zielphase für das aktive Körperziel:
/// 22 Jahre, 180,9 cm, 80,47 kg, überwiegend sitzend, 2 × 75 min Kraft.
Future<void> _saveCalculatedTarget(
  NutritionRepository nutrition,
  BodyRepository body,
  DateTime day,
) async {
  final goal = (await body.read()).activeGoal!;
  final record = EnergyDerivationRecord.create(
    derivation: EnergyCalculator.calculate(
      EnergyCalculatorInput(
        person: EnergyPersonInput(
          sex: EnergySex.male,
          birthDate: DateTime(2004, 3, 10),
          onDate: day,
          heightCm: 180.9,
          weightKg: 80.47,
        ),
        activity: const EnergyActivityInput(
          mode: EnergyMode.detailed,
          dailyActivityLevel: EnergyDailyActivityLevel.sedentary,
          sessions: [
            EnergySession(
              kind: EnergyActivityKinds.strength,
              perWeek: 2,
              minutes: 75,
              intensity: EnergyIntensity.moderate,
            ),
          ],
        ),
        target: const EnergyTargetInput(
          goal: EnergyGoal.gain,
          rate: EnergyRate.moderate,
        ),
      ),
    ),
    bodyGoal: RecalculationHints.goalSnapshot(goal.id, goal.value),
    origins: const EnergyInputOrigins(
      weightKg: EnergyValueOrigin.checkIn,
      dailyActivityLevel: EnergyValueOrigin.manual,
      sessions: [EnergyValueOrigin.suggested],
    ),
  );
  NutritionDayTarget target(EnergyDayValues values) => NutritionDayTarget(
    inputMode: NutritionTargetInputMode.grams,
    kilocalories: values.kilocalories,
    proteinGrams: values.proteinG,
    carbohydrateGrams: values.carbsG,
    fatGrams: values.fatG,
  );
  await nutrition.saveCalculatedTargets(
    training: target(record.targets.trainingDay),
    restDay: target(record.targets.restDay!),
    saltGrams: null,
    fiberGrams: null,
    calculation: NutritionTargetCalculation(
      algorithmVersion: record.formula.algorithmVersion,
      reason: record.reason,
      derivation: record.toJson(),
      bodyGoalId: goal.id,
    ),
  );
}

String _localDate(DateTime date) =>
    '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';

/// Datum wie in Sheets: „14. Okt.“, Jahr nur außerhalb des laufenden Jahres.
String _prettyDay(DateTime date, {DateTime? today}) =>
    formatGermanDate(date, today: today);

/// Datum im Verlauf mit Wochentag: „Mi., 14. Okt.“.
String _historyDay(DateTime date, {DateTime? today}) =>
    formatGermanWeekdayDate(date, today: today);

/// Kopfzeile einer Datumszeile; ihre Mitte liegt bei offener Auswahl im
/// Kalender.
Finder _rowHeader(String key) => find
    .descendant(
      of: find.byKey(ValueKey(key)),
      matching: find.byType(GainerListRow),
      matchRoot: true,
    )
    .first;

/// Wählt im Ziel-Editor die Art, etwa „Abnehmen“.
Future<void> _chooseGoalKind(WidgetTester tester, String label) async {
  await tester.tap(
    find.descendant(
      of: find.byKey(const ValueKey('body-goal-kind')),
      matching: find.text(label),
    ),
  );
  await tester.pumpAndSettle();
}

class _DashboardApi extends ApiClient {
  _DashboardApi(this.onLoad)
    : super(
        configuration: ApiConfiguration(
          apiOrigin: Uri.parse('http://127.0.0.1:5099'),
          allowInsecureLoopbackForDevelopment: true,
        ),
      );

  final Future<ApiDashboardInsights> Function() onLoad;
  int calls = 0;

  @override
  Future<ApiDashboardInsights> getDashboardInsights({
    int days = 30,
    DateTime? through,
  }) {
    calls++;
    return onLoad();
  }
}

/// Dashboard mit kurzem Gewichtsverlauf, sonst leer.
ApiDashboardInsights _dashboard() => const ApiDashboardInsights(
  asOfRevision: 1,
  from: '2026-09-15',
  through: '2026-10-14',
  weightSeries: [
    ApiWeightPoint(date: '2026-10-10', weightKg: 82.4),
    ApiWeightPoint(date: '2026-10-14', weightKg: 81.5),
  ],
  latestWeight: ApiWeightPoint(date: '2026-10-14', weightKg: 81.5),
  sevenDayWeight: ApiWeightInsights(
    unit: 'kg',
    expectedDays: 7,
    observedDays: 2,
    coverage: .29,
  ),
  weight: ApiWeightInsights(
    unit: 'kg',
    expectedDays: 30,
    observedDays: 2,
    coverage: .07,
    trendKgPerWeek: -0.4,
  ),
  nutrition: ApiNutritionInsights(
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
  training: ApiTrainingInsights(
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

class _PendingBodyRepository extends BodyRepository {
  _PendingBodyRepository({required super.store, required this.pendingRead});

  final Completer<BodyTrackingSnapshot> pendingRead;

  @override
  Future<BodyTrackingSnapshot> read() => pendingRead.future;
}

class _DeferredSaveBodyRepository extends BodyRepository {
  _DeferredSaveBodyRepository({required super.store, required this.completion});

  final Completer<String> completion;

  @override
  Future<String> saveCheckIn(DailyCheckInInput input) => completion.future;
}
