import 'package:drift/native.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/repositories/body/body_repository.dart';
import 'package:gainer_mobile/data/repositories/health/health_authorization.dart';
import 'package:gainer_mobile/data/repositories/health/health_review_coordinator.dart';
import 'package:gainer_mobile/data/repositories/sync/local_sync_store.dart';
import 'package:gainer_mobile/data/repositories/training/training_preferences.dart';
import 'package:gainer_mobile/data/services/local/local_database.dart';
import 'package:gainer_mobile/data/services/platform/platform_ports.dart';
import 'package:gainer_mobile/domain/models/body/body_tracking.dart';
import 'package:gainer_mobile/domain/models/training/workout_input.dart';
import 'package:gainer_mobile/ui/core/components/components.dart';
import 'package:gainer_mobile/ui/core/german_date_time.dart';
import 'package:gainer_mobile/ui/core/theme.dart';
import 'package:gainer_mobile/ui/features/body/health/health_review_screen.dart';
import 'package:gainer_mobile/ui/features/body/health/health_review_view_model.dart';

import '../../support/fake_health_platform.dart';
import '../../support/legacy_preferences.dart';

const accountId = '00000000-0000-4000-8000-000000000006';

class _HealthFake extends FakeHealthPlatform {
  DateTime? lastFromUtc;
  List<BodyMassSample> samples = const [];

  @override
  Future<bool> isAvailable() async => true;

  @override
  Future<List<BodyMassSample>> readBodyMassSamples({
    required DateTime fromUtc,
    required DateTime toUtc,
  }) async {
    lastFromUtc = fromUtc;
    return samples;
  }

  @override
  Future<WorkoutExportReceipt> exportCompletedWorkout(
    CompletedWorkoutHealthExport workout,
  ) async => const WorkoutExportReceipt(
    status: HealthExportStatus.saved,
    syncIdentifier: 'health-workout-id',
    syncVersion: 1,
  );
}

void main() {
  for (final brightness in [Brightness.light, Brightness.dark]) {
    testWidgets('health review matches golden in ${brightness.name} mode', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final database = LocalDatabase(NativeDatabase.memory());
      addTearDown(database.close);
      final store = LocalSyncStore(database: database, accountId: accountId);
      final health = _HealthFake();
      final authorization = HealthAuthorization(platform: health);
      final coordinator = HealthReviewCoordinator(
        store: store,
        bodyRepository: BodyRepository(store: store, clock: () => _goldenNow),
        platform: health,
        authorization: authorization,
        accountId: accountId,
        currentSessionIdentity: () =>
            const HealthSessionIdentity(accountId: accountId, generation: 1),
        clock: () => _goldenNow,
      );
      final viewModel = HealthReviewViewModel(
        coordinator,
        trainingPreferences: TrainingPreferences(store: store),
      );
      await tester.pumpWidget(
        CupertinoApp(
          debugShowCheckedModeBanner: false,
          theme: GainerTheme.forBrightness(brightness),
          home: HealthReviewScreen(
            viewModel: viewModel,
            clock: () => _goldenNow,
            authorization: authorization,
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('health-load')));
      await tester.pumpAndSettle();

      await expectLater(
        find.byType(HealthReviewScreen),
        matchesGoldenFile(
          'goldens/health_review_screen_${brightness.name}.png',
        ),
      );
      expect(tester.takeException(), isNull);
    }, tags: ['golden']);
  }

  testWidgets('Health screen explains empty results after an explicit query', (
    tester,
  ) async {
    final database = LocalDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    final store = LocalSyncStore(database: database, accountId: accountId);
    final health = _HealthFake();
    final coordinator = HealthReviewCoordinator(
      store: store,
      bodyRepository: BodyRepository(store: store),
      platform: health,
      authorization: HealthAuthorization(platform: health),
      accountId: accountId,
      currentSessionIdentity: () =>
          const HealthSessionIdentity(accountId: accountId, generation: 1),
    );
    final viewModel = HealthReviewViewModel(
      coordinator,
      trainingPreferences: TrainingPreferences(store: store),
    );
    await tester.pumpWidget(
      CupertinoApp(
        theme: const CupertinoThemeData(brightness: Brightness.dark),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: const TextScaler.linear(1.8)),
          child: child!,
        ),
        home: HealthReviewScreen(viewModel: viewModel),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('health-load')));
    await tester.pumpAndSettle();

    expect(health.healthAuthorizationRequests, 1);
    expect(viewModel.review, isNotNull);
    await tester.scrollUntilVisible(
      find.text('Keine Werte im Zeitraum gefunden.'),
      240,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Keine Werte im Zeitraum gefunden.'), findsOneWidget);
    expect(
      find.text('Das heißt nicht, dass der Zugriff verweigert wurde.'),
      findsOneWidget,
    );
  });

  testWidgets('Health-Werte erscheinen in der gespeicherten Kontoeinheit', (
    tester,
  ) async {
    final database = LocalDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    final store = LocalSyncStore(database: database, accountId: accountId);
    // Gespeichert ist lbs, die frische Instanz kennt das noch nicht.
    await tester.runAsync(
      () => seedTrainingPreferences(
        TrainingPreferences(store: store),
        const TrainingPreferenceValues(weightUnit: WeightUnit.lbs),
      ),
    );
    final preferences = TrainingPreferences(store: store);
    expect(preferences.weightUnit.value, WeightUnit.kg);
    final health = _HealthFake()
      ..samples = [
        BodyMassSample(
          uuid: 'health-probe-lbs',
          measuredAtUtc: _fixedNow.subtract(const Duration(hours: 1)).toUtc(),
          weightKilograms: 71.5,
          sourceName: 'Test Apple Watch',
        ),
      ];
    final viewModel = HealthReviewViewModel(
      HealthReviewCoordinator(
        store: store,
        bodyRepository: BodyRepository(store: store, clock: () => _fixedNow),
        platform: health,
        authorization: HealthAuthorization(platform: health),
        accountId: accountId,
        currentSessionIdentity: () =>
            const HealthSessionIdentity(accountId: accountId, generation: 1),
        clock: () => _fixedNow,
      ),
      trainingPreferences: preferences,
    );
    await tester.pumpWidget(
      CupertinoApp(
        home: HealthReviewScreen(viewModel: viewModel, clock: () => _fixedNow),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('health-load')));
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.text('157,6 lbs'),
      240,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('157,6 lbs'), findsOneWidget);
    expect(find.textContaining(' kg'), findsNothing);
    // Messzeit nach der Datumsregel: heute mit Uhrzeit, nicht „14.10.2026“.
    expect(find.text('Heute, 11:00 · Test Apple Watch'), findsOneWidget);
  });

  testWidgets(
    'Health conflict choice and server sync confirmation use Cupertino dialogs and controls',
    (tester) async {
      final database = LocalDatabase(NativeDatabase.memory());
      addTearDown(database.close);
      final store = LocalSyncStore(database: database, accountId: accountId);
      final body = BodyRepository(store: store, clock: () => _fixedNow);
      await body.saveCheckIn(
        DailyCheckInInput(
          localDate: _today(),
          weightKg: 70,
          caloriesKcal: 2100,
          proteinGrams: 120,
          carbohydrateGrams: null,
          fatGrams: null,
          steps: null,
          sleepMinutes: null,
        ),
      );
      final health = _HealthFake()
        ..samples = [
          BodyMassSample(
            uuid: 'health-probe-test',
            // Das Ende des Abfragefensters ist „jetzt“ und schließt es aus.
            measuredAtUtc: _fixedNow.subtract(const Duration(hours: 1)).toUtc(),
            weightKilograms: 71.5,
            sourceName: 'Test Apple Watch',
          ),
        ];
      final coordinator = HealthReviewCoordinator(
        store: store,
        bodyRepository: body,
        platform: health,
        authorization: HealthAuthorization(platform: health),
        accountId: accountId,
        currentSessionIdentity: () =>
            const HealthSessionIdentity(accountId: accountId, generation: 3),
        clock: () => _fixedNow,
      );
      final viewModel = HealthReviewViewModel(
        coordinator,
        trainingPreferences: TrainingPreferences(store: store),
      );
      await tester.pumpWidget(
        CupertinoApp(
          home: HealthReviewScreen(
            viewModel: viewModel,
            clock: () => _fixedNow,
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('health-load')));
      await tester.pumpAndSettle();
      expect(viewModel.review, isNotNull);
      await tester.scrollUntilVisible(
        find.text('71,5 kg'),
        240,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('71,5 kg'), findsOneWidget);
      final switches = find.byType(CupertinoSwitch);
      expect(switches, findsNWidgets(2));
      await tester.tap(switches.at(1));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Auswahl übernehmen'),
        240,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.text('Auswahl übernehmen'));
      await tester.pumpAndSettle();

      expect(find.byType(GainerStackedDialog<bool>), findsOneWidget);
      expect(find.text('Check-in an diesem Tag vorhanden'), findsOneWidget);
      await tester.tap(find.text('Überspringen'));
      await tester.pumpAndSettle();
      expect(
        viewModel.lastResults.single.status,
        HealthImportReviewStatus.skipped,
      );
    },
  );

  testWidgets(
    'picking the Von date row sends that local day as the review start',
    (tester) async {
      final database = LocalDatabase(NativeDatabase.memory());
      addTearDown(database.close);
      final store = LocalSyncStore(database: database, accountId: accountId);
      final health = _HealthFake();
      final coordinator = HealthReviewCoordinator(
        store: store,
        bodyRepository: BodyRepository(store: store, clock: () => _fixedNow),
        platform: health,
        authorization: HealthAuthorization(platform: health),
        accountId: accountId,
        currentSessionIdentity: () =>
            const HealthSessionIdentity(accountId: accountId, generation: 1),
        clock: () => _fixedNow,
      );
      final viewModel = HealthReviewViewModel(
        coordinator,
        trainingPreferences: TrainingPreferences(store: store),
      );
      await tester.pumpWidget(
        CupertinoApp(
          home: HealthReviewScreen(
            viewModel: viewModel,
            clock: () => _fixedNow,
          ),
        ),
      );
      await tester.pumpAndSettle();

      final today = _fixedNow;
      final threeDaysAgo = DateTime(today.year, today.month, today.day - 3);
      await tester.tap(find.byKey(const ValueKey('health-from')));
      await tester.pumpAndSettle();
      // Der Kalender klappt direkt unter der Zeile auf, ohne zweites Sheet.
      tester
          .widget<GainerCalendar>(find.byType(GainerCalendar))
          .onChanged(threeDaysAgo);
      await tester.pumpAndSettle();
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('health-from')),
          matching: find.text(_displayDate(threeDaysAgo, _fixedNow)),
        ),
        findsOneWidget,
      );

      await tester.tap(find.byKey(const ValueKey('health-load')));
      await tester.pumpAndSettle();
      expect(health.lastFromUtc, threeDaysAgo.toUtc());
    },
  );

  testWidgets(
    'the default range starts six calendar days back across the spring DST switch',
    (tester) async {
      // Kurz nach Mitternacht am Tag nach der Umstellung: „− 6 × 24 h“ landete
      // unter TZ=Europe/Berlin am 22. statt am 23. März.
      final now = DateTime(2027, 3, 29, 0, 30);
      final database = LocalDatabase(NativeDatabase.memory());
      addTearDown(database.close);
      final store = LocalSyncStore(database: database, accountId: accountId);
      final health = _HealthFake();
      final coordinator = HealthReviewCoordinator(
        store: store,
        bodyRepository: BodyRepository(store: store),
        platform: health,
        authorization: HealthAuthorization(platform: health),
        accountId: accountId,
        currentSessionIdentity: () =>
            const HealthSessionIdentity(accountId: accountId, generation: 1),
        clock: () => now,
      );
      final viewModel = HealthReviewViewModel(
        coordinator,
        trainingPreferences: TrainingPreferences(store: store),
      );
      await tester.pumpWidget(
        CupertinoApp(
          home: HealthReviewScreen(viewModel: viewModel, clock: () => now),
        ),
      );
      await tester.pumpAndSettle();

      final start = DateTime(2027, 3, 23);
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('health-from')),
          matching: find.text(_displayDate(start, now)),
        ),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const ValueKey('health-load')));
      await tester.pumpAndSettle();
      expect(health.lastFromUtc, start.toUtc());
    },
  );
}

String _formatDate(DateTime value) =>
    '${value.year.toString().padLeft(4, '0')}-${value.month.toString().padLeft(2, '0')}-${value.day.toString().padLeft(2, '0')}';

/// Wie die Datumszeilen: „Heute“, „Gestern“, sonst „11. Okt.“.
String _displayDate(DateTime value, DateTime today) =>
    formatGermanRelativeDate(value, today: today);

/// Feste Uhr (mittags, fern von Mitternacht und Zeitumstellung).
final _fixedNow = DateTime(2026, 10, 14, 12);

/// Fester Tag der Golden-Referenzen. Mit der echten Uhr ändert sich die Länge
/// der Startbeschriftung („30. Nov.“ → „1. Dez.“) und das Golden kippt.
final _goldenNow = DateTime(2026, 12, 3, 12);

String _today() => _formatDate(_fixedNow);
