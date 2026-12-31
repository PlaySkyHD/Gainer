import 'package:drift/native.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:gainer_mobile/data/models/api/ai_consent_api_models.dart';
import 'package:gainer_mobile/data/models/api/api_models.dart';
import 'package:gainer_mobile/data/models/api/health_consent_api_models.dart';
import 'package:gainer_mobile/data/models/api/strava_api_models.dart';
import 'package:gainer_mobile/data/repositories/body/body_repository.dart';
import 'package:gainer_mobile/data/repositories/cardio/cardio_repository.dart';
import 'package:gainer_mobile/data/repositories/health/cardio_health_exporter.dart';
import 'package:gainer_mobile/data/repositories/health/health_authorization.dart';
import 'package:gainer_mobile/data/repositories/health/health_review_coordinator.dart';
import 'package:gainer_mobile/data/repositories/insights/insights_repository.dart';
import 'package:gainer_mobile/data/repositories/insights/week_review_source.dart';
import 'package:gainer_mobile/data/repositories/nutrition/api_nutrition_online_provider.dart';
import 'package:gainer_mobile/data/repositories/nutrition/bls_food_catalog.dart';
import 'package:gainer_mobile/data/repositories/nutrition/nutrition_repository.dart';
import 'package:gainer_mobile/data/repositories/privacy/ai_consent_repository.dart';
import 'package:gainer_mobile/data/repositories/privacy/health_consent_repository.dart';
import 'package:gainer_mobile/data/repositories/profile/personal_data.dart';
import 'package:gainer_mobile/data/repositories/profile/profile_repository.dart';
import 'package:gainer_mobile/data/repositories/reminders/reminder_repository.dart';
import 'package:gainer_mobile/data/repositories/sync/local_sync_store.dart';
import 'package:gainer_mobile/data/repositories/sync/sync_repository.dart';
import 'package:gainer_mobile/data/repositories/timer/rest_timer_store.dart';
import 'package:gainer_mobile/data/repositories/timer/training_rest_settings_repository.dart';
import 'package:gainer_mobile/data/repositories/training/api_exercise_catalog_provider.dart';
import 'package:gainer_mobile/data/repositories/training/mobility_catalog_provider.dart';
import 'package:gainer_mobile/data/repositories/training/training_log_repository.dart';
import 'package:gainer_mobile/data/services/api/api_client.dart';
import 'package:gainer_mobile/data/services/auth/mobile_auth_controller.dart';
import 'package:gainer_mobile/data/services/auth/sync_foreground_scheduler.dart';
import 'package:gainer_mobile/data/services/local/local_database.dart';
import 'package:gainer_mobile/data/services/native/native_feature_lifecycle_coordinator.dart';
import 'package:gainer_mobile/data/services/native/reminder_scheduler.dart';
import 'package:gainer_mobile/data/services/native/rest_timer_alert_port.dart';
import 'package:gainer_mobile/data/services/native/today_widget_publisher.dart';
import 'package:gainer_mobile/data/services/native/training_live_activity_coordinator.dart';
import 'package:gainer_mobile/data/services/platform/pigeon_native_features_platform.dart';
import 'package:gainer_mobile/data/services/platform/platform_ports.dart';
import 'package:gainer_mobile/domain/models/body/body_tracking.dart';
import 'package:gainer_mobile/domain/models/body/user_profile.dart';
import 'package:gainer_mobile/domain/models/insights/week_review.dart';
import 'package:gainer_mobile/domain/models/nutrition/nutrition.dart';
import 'package:gainer_mobile/domain/models/reminders/reminder_plan.dart';
import 'package:gainer_mobile/domain/models/training/exercise_catalog_model.dart';
import 'package:gainer_mobile/domain/models/training/mobility_exercise.dart';
import 'package:gainer_mobile/domain/models/training/training_plan_model.dart';
import 'package:gainer_mobile/domain/models/training/training_schedule.dart';
import 'package:gainer_mobile/domain/models/training/workout_model.dart';
import 'package:gainer_mobile/domain/models/widget/today_widget_snapshot.dart';
import 'package:gainer_mobile/ui/core/shell/mobile_shell.dart';
import 'package:gainer_mobile/ui/features/body/body_view_model.dart';
import 'package:gainer_mobile/ui/features/body/health/health_review_view_model.dart';
import 'package:gainer_mobile/ui/features/cardio/cardio_session_controller.dart';
import 'package:gainer_mobile/ui/features/nutrition/energy_calculator_view_model.dart';
import 'package:gainer_mobile/ui/features/nutrition/nutrition_view_model.dart';
import 'package:gainer_mobile/ui/features/progress/progress_view_model.dart';
import 'package:gainer_mobile/ui/features/training/active_workout_controller.dart';
import 'package:gainer_mobile/ui/features/training/rest_timer_controller.dart';

import 'ui_screenshot_seed.dart';

const _accountId = '00000000-0000-4000-8000-000000000003';

/// Puls des Brustgurts im Fixture ohne Szenario-Wunsch: im Zielbereich
/// 120–140 bpm.
const fixtureDefaultHeartRateBpm = 132;

/// Puls, den der Brustgurt im Fixture meldet. Jedes neue Fixture beginnt mit
/// [fixtureDefaultHeartRateBpm]; ein Szenario setzt ihn danach, etwa über
/// den Zielbereich für „Zu hoch“.
int fixtureHeartRateBpm = fixtureDefaultHeartRateBpm;

/// Creates the same offline, populated account used by the native screenshot
/// gate. Native feature ports are inert fakes; screenshots only exercise UI.
/// Without [completePersonalData] the profile is empty and the one-time
/// prompt is still due (widget tests of #424). [richData] adds a realistic
/// history (weights, meals, targets, finished workouts) for the screenshot
/// tool; existing flows keep the sparse default. Unless [showWeekReview],
/// the previous week counts as seen, so the card „Deine Woche“ does not push
/// the overview of the existing scenarios down.
Future<UiDesignFixture> createUiDesignFixture({
  bool completePersonalData = true,
  bool richData = false,
  bool showWeekReview = false,
}) async {
  fixtureHeartRateBpm = fixtureDefaultHeartRateBpm;
  final database = LocalDatabase(NativeDatabase.memory());
  final store = LocalSyncStore(database: database, accountId: _accountId);
  if (!showWeekReview) {
    final today = LocalDay.of(DateTime.now());
    await store.writeSyncMetadata(
      weekReviewSeenWeekKey,
      mondayOf(today).addDays(-7).toIso(),
    );
  }
  final api = _FixtureApi(rich: richData);
  final native = _FixtureNativeFeatures();
  const session = ApiSession(
    userId: _accountId,
    email: 'gainer@example.test',
    isAccountOperator: false,
  );
  bool isActive() => true;

  final bodyRepository = BodyRepository(store: store);
  // Mit richData läuft das Ziel seit vier Wochen mit Zieldatum, damit der
  // Ziel-Fortschritt (R5 F.2) einen Trend und eine nötige Rate zeigt.
  await bodyRepository.activateGoal(
    kind: BodyGoalKind.cut,
    startWeightKg: 84,
    targetWeightKg: 78,
    startDate: richData ? _richGoal.startDate : _date(DateTime.now()),
    targetDate: richData ? _richGoal.targetDate : null,
  );
  await bodyRepository.saveCheckIn(
    DailyCheckInInput(
      localDate: _date(DateTime.now()),
      weightKg: 82.4,
      // Altwerte früherer Check-ins; mit richData kommen Kalorien aus dem
      // Ernährungstagebuch.
      caloriesKcal: richData ? null : 2130,
      proteinGrams: richData ? null : 148,
      carbohydrateGrams: richData ? null : 220,
      fatGrams: richData ? null : 66,
      steps: 8460,
      sleepMinutes: 438,
    ),
  );

  // Vollständige, synthetische Angaben: Die Seite zeigt Werte, und der
  // einmalige Hinweis bleibt aus.
  final personalData = PersonalData(
    store: store,
    profiles: ProfileRepository(
      store: store,
      ids: newUuidV4,
      clock: DateTime.now,
    ),
  );
  if (completePersonalData) {
    await personalData.save(
      const UserProfile(
        birthDate: '1990-05-14',
        heightCm: 178,
        sex: ProfileSex.male,
        maxHeartRateBpm: 190,
      ),
      {
        UserProfileField.birthDate,
        UserProfileField.heightCm,
        UserProfileField.sex,
        UserProfileField.maxHeartRateBpm,
      },
    );
    await personalData.markPromptShown();
  }

  final trainingLog = TrainingLogRepository(
    store: store,
    catalog: _FixtureExerciseCatalog(rich: richData),
    personalData: personalData,
    // Wie in der App mit Katalog: Im aktiven Training erscheint der Block
    // „Dehnen & Mobilität“.
    mobilityCatalog: richData ? const _FixtureMobilityCatalog() : null,
  );
  final plan = await trainingLog.createPlan(
    TrainingPlanModel(
      planId: '00000000-0000-4000-8000-000000000006',
      name: 'Ganzkörper A',
      previousValueSource: PreviousValueSource.exercise,
      entries: [
        const PlanEntry(
          entryId: 'plan-entry-1',
          exerciseId: '00000000-0000-4000-8000-000000000004',
          workingSets: 3,
        ),
      ],
    ),
  );
  await trainingLog.schedule.saveRhythm(
    mode: TrainingScheduleMode.cycle,
    slots: [
      TrainingScheduleSlot(planId: plan.planId),
      const TrainingScheduleSlot.rest(),
    ],
  );
  // Mit richData wie in der App: Online-Suche, BLS-Katalog und Rechner.
  final nutritionRepository = richData
      ? NutritionRepository(
          store: store,
          online: ApiNutritionOnlineProvider(api),
          capture: native,
          scheduleProjection: trainingLog.readScheduleProjection,
          localFoods: BlsFoodCatalog(),
        )
      : NutritionRepository(store: store);
  if (richData) {
    // Katalog vorab laden: Im Widget-Test läuft die Suche in simulierter
    // Zeit, das Asset käme dort nie an.
    await nutritionRepository.searchLocalFoods('Hafer');
  }
  final energyCalculator = richData
      ? EnergyCalculatorFeature(
          nutrition: nutritionRepository,
          body: bodyRepository,
          personalData: personalData,
        )
      : null;
  final today = _date(DateTime.now());
  await nutritionRepository.saveEntry(
    today,
    NutritionEntry(
      entryId: 'food-entry-1',
      meal: NutritionMeal.breakfast,
      position: 1,
      productName: 'Haferflocken mit Joghurt',
      brand: null,
      amountGrams: 250,
      per100Grams: const NutritionTotals(
        kilocalories: 152,
        proteinGrams: 7.5,
        carbohydrateGrams: 21,
        fatGrams: 4,
      ),
      source: null,
    ),
  );

  if (richData) {
    await seedRichScreenshotData(
      store: store,
      body: bodyRepository,
      nutrition: nutritionRepository,
      personalData: personalData,
      catalog: _FixtureExerciseCatalog(rich: true),
      planId: plan.planId,
    );
  }

  // Wie in der App: Die Einheit des Check-ins kommt aus „Persönliche Daten“.
  final body = BodyViewModel(
    bodyRepository,
    trainingPreferences: trainingLog.preferences,
    energyCalculator: energyCalculator,
  );
  final nutrition = NutritionViewModel(
    repository: nutritionRepository,
    localDate: today,
    energyCalculator: energyCalculator,
  );
  final progress = ProgressViewModel(InsightsRepository(api, store: store));
  final sync = SyncRepository(
    store: store,
    api: api,
    installationIdentity: InstallationIdentityStore(database),
    displayName: 'iOS review fixture',
  );
  final scheduler = SyncForegroundScheduler(
    synchronize: () async => const SyncRunReport(
      state: SyncRunState.idle,
      pushed: 0,
      pulledBatches: 0,
    ),
    isActive: isActive,
    observeLifecycle: false,
  );
  // Ohne Apple Health: der Abschnitt „Verbindung“ fehlt, nichts fragt.
  final healthAuthorization = HealthAuthorization(platform: native);
  final health = HealthReviewViewModel(
    HealthReviewCoordinator(
      store: store,
      bodyRepository: bodyRepository,
      platform: native,
      authorization: healthAuthorization,
      accountId: _accountId,
      currentSessionIdentity: () =>
          const HealthSessionIdentity(accountId: _accountId, generation: 1),
    ),
    trainingPreferences: trainingLog.preferences,
  );
  // Mit richData wie in der App mit Pausentimer, damit „Timer“ bedienbar ist.
  final restTimerStore = RestTimerStore(store: store);
  final restSettings = TrainingRestSettingsRepository(
    store: store,
    ids: newUuidV4,
    clock: DateTime.now,
  );
  final activeWorkout = richData
      ? ActiveWorkoutController(
          trainingLog,
          restTimerFactory: (workoutId) => RestTimerController(
            workoutId: workoutId,
            store: restTimerStore,
            notifications: native,
            haptics: native,
            alerts: native,
            preferences: trainingLog.preferences,
            restSettings: restSettings,
          ),
        )
      : ActiveWorkoutController(trainingLog);
  final cardioRepository = CardioRepository(
    store: store,
    personalData: personalData,
  );
  final cardioNative = PigeonNativeFeaturesPlatform();
  final account = AccountScope(
    session: session,
    generation: 1,
    api: api,
    database: database,
    store: store,
    sync: sync,
    syncScheduler: scheduler,
    isSessionActive: isActive,
    online: richData,
    // Wie nach erteilter Zustimmung: Screenshots zeigen keinen Dialog.
    aiConsent: AiConsentRepository(
      service: FixtureAiConsentService(),
      online: richData,
      openPrivacyPolicy: () async {},
    ),
    // Wie nach erteilter Einwilligung: Screenshots zeigen die App.
    healthConsent: HealthConsentRepository(
      service: FixtureHealthConsentService(),
      online: richData,
      openPrivacyPolicy: () async {},
    ),
    healthAuthorization: healthAuthorization,
    personalData: personalData,
    bodyViewModel: body,
    training: trainingLog,
    restSettings: restSettings,
    activeWorkout: activeWorkout,
    cardio: cardioRepository,
    cardioSession: CardioSessionController(
      repository: cardioRepository,
      // Ohne Gerät antwortet der Pigeon-Kanal nicht; die Screenshots zeigen
      // stattdessen einen verbundenen Brustgurt.
      platform: richData ? _FixtureHeartRate() : cardioNative,
      notifications: native,
      trainingPreferences: trainingLog.preferences,
      autoPoll: false,
    ),
    cardioHealth: CardioHealthExporter(
      store: store,
      repository: cardioRepository,
      platform: cardioNative,
      authorization: healthAuthorization,
    ),
    nutritionViewModel: nutrition,
    healthViewModel: health,
    progressViewModel: progress,
    trainingLiveActivity: TrainingLiveActivityCoordinator(
      activeWorkout: activeWorkout,
      platform: native,
      preferences: trainingLog.preferences,
      isSessionActive: isActive,
    ),
    nativeLifecycle: NativeFeatureLifecycleCoordinator(
      installationDatabase: database,
      body: body,
      nutrition: nutrition,
      snapshots: native,
      haptics: native,
      isSessionActive: isActive,
      todayWidget: TodayWidgetPublisher(
        training: trainingLog,
        nutrition: nutritionRepository,
      ),
    ),
  );
  account.reminders = ReminderScheduler(
    platform: _FixtureReminders(),
    repository: ReminderRepository(
      training: trainingLog,
      weekReview: LocalWeekReviewSource(training: trainingLog),
      yearReview: account.yearReview,
    ),
    isActive: isActive,
    workoutChanges: activeWorkout,
    activeWorkoutId: () => activeWorkout.active?.workoutId,
  );
  await account.syncStatusLoaded;
  final controller = MobileAuthController(
    configuration: MobileAppConfiguration(
      api: Uri.parse('https://api.gainer.example'),
    ),
  );
  return UiDesignFixture(account: account, controller: controller);
}

class UiDesignFixture {
  const UiDesignFixture({required this.account, required this.controller});

  final AccountScope account;
  final MobileAuthController controller;

  CupertinoApp app(CupertinoThemeData theme) => CupertinoApp(
    debugShowCheckedModeBanner: false,
    theme: theme,
    supportedLocales: const [Locale('de')],
    localizationsDelegates: const [
      GlobalWidgetsLocalizations.delegate,
      GlobalMaterialLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
    ],
    home: MobileShell(
      key: ValueKey('${account.session.userId}:${account.generation}'),
      controller: controller,
      account: account,
    ),
  );

  Future<void> dispose() async {
    await account.dispose();
    controller.dispose();
  }
}

/// Mitteilungen sind erlaubt; geplant wird im Fixture nichts.
class _FixtureReminders implements ReminderPlatform {
  @override
  Future<NotificationPermission> permission() async =>
      NotificationPermission.authorized;

  @override
  Future<bool> requestPermission() async => true;

  @override
  Future<void> openSettings() async {}

  @override
  Future<int> beginSession() async => 1;

  @override
  Future<void> replaceAll({
    required int generation,
    required ReminderPlan plan,
  }) async {}

  @override
  Future<void> clearAll({required int generation}) async {}
}

DateTime _today() {
  final now = DateTime.now();
  return DateTime(now.year, now.month, now.day);
}

/// Körperziel der reichen Daten: seit 28 Tagen, Zieldatum in 12 Wochen;
/// lokal und im Dashboard gleich.
({String startDate, String targetDate}) get _richGoal => (
  startDate: _date(_today().subtract(const Duration(days: 28))),
  targetDate: _date(_today().add(const Duration(days: 84))),
);

String _date(DateTime value) =>
    '${value.year.toString().padLeft(4, '0')}-${value.month.toString().padLeft(2, '0')}-${value.day.toString().padLeft(2, '0')}';

class _FixtureApi extends ApiClient {
  _FixtureApi({this.rich = false})
    : super(
        configuration: ApiConfiguration(
          apiOrigin: Uri.parse('https://api.gainer.example'),
        ),
      );

  /// Mit richData endet der Gewichtsverlauf heute, passend zu den Check-ins
  /// aus `seedRichScreenshotData`.
  final bool rich;

  @override
  Future<ApiStravaStatus> getStravaStatus() async => const ApiStravaStatus(
    configured: true,
    connected: false,
    needsReconnect: false,
    athleteName: null,
    exportCardio: true,
    exportStrength: false,
  );

  @override
  Future<ApiDashboardInsights> getDashboardInsights({
    int days = 30,
    DateTime? through,
  }) async => ApiDashboardInsights(
    asOfRevision: 1,
    from: rich
        ? _date(_today().subtract(const Duration(days: 29)))
        : '2026-09-15',
    through: rich ? _date(_today()) : '2026-10-14',
    weightSeries: rich
        ? richScreenshotWeightSeries(_today())
        : const [
            ApiWeightPoint(date: '2026-10-01', weightKg: 83.4),
            ApiWeightPoint(date: '2026-10-06', weightKg: 82.9),
            ApiWeightPoint(date: '2026-10-10', weightKg: 82.7),
            ApiWeightPoint(date: '2026-10-14', weightKg: 82.4),
          ],
    sevenDayWeight: const ApiWeightInsights(
      unit: 'kg',
      expectedDays: 7,
      observedDays: 4,
      coverage: .57,
      averageKg: 82.7,
      trendKgPerWeek: -.3,
    ),
    weight: const ApiWeightInsights(
      unit: 'kg',
      expectedDays: 30,
      observedDays: 11,
      coverage: .36,
      averageKg: 82.9,
      trendKgPerWeek: -.4,
    ),
    nutrition: const ApiNutritionInsights(
      expectedDays: 30,
      observedDays: 9,
      coverage: .3,
      mealDiaryDays: 9,
      legacyCheckInDays: 4,
      caloriesKcal: ApiMetricAverage(observedDays: 8, value: 2130),
      proteinGrams: ApiMetricAverage(observedDays: 8, value: 148),
      carbohydrateGrams: ApiMetricAverage(observedDays: 8, value: 220),
      fatGrams: ApiMetricAverage(observedDays: 8, value: 66),
    ),
    training: const ApiTrainingInsights(
      workoutCount: 6,
      volumeKgRepetitions: 12480,
      volumeAlgorithmVersion: 'training-volume-v2',
      estimatedOneRepMaxAlgorithmVersion: 'e1rm-epley-v2',
      volumeUnit: 'kg-repetitions',
      bestSet: null,
      bodyweightMissing: false,
    ),
    workoutsLast7Days: 3,
    activeGoal: rich
        ? ApiActiveGoalInsight(
            kind: 'Cut',
            startWeightKg: 84,
            targetWeightKg: 78,
            startDate: _richGoal.startDate,
            targetDate: _richGoal.targetDate,
          )
        : const ApiActiveGoalInsight(
            kind: 'cut',
            startWeightKg: 84,
            targetWeightKg: 78,
            startDate: '2026-09-15',
          ),
    latestWeight: const ApiWeightPoint(date: '2026-10-14', weightKg: 82.4),
  );

  @override
  Future<ApiExerciseProgress> getExerciseProgress({
    required String exerciseId,
    required String window,
    String timeZone = 'Europe/Berlin',
  }) async {
    final now = DateTime.now().toUtc();
    final days = window == 'all' ? 90 : int.parse(window);
    final points = [
      for (final (index, day) in [days, (days / 2).round(), 0].indexed)
        ApiExerciseProgressPoint(
          workoutId:
              '00000000-0000-4000-8000-${(index + 6).toString().padLeft(12, '0')}',
          completedAtUtc: now.subtract(Duration(days: day)),
          volumeKgRepetitions: 5400 + (index * 360),
          bodyweightMissing: false,
          maxWeightKg: 90 + (index * 2),
          maxRepetitions: 8,
          estimatedOneRepMaxKg: 114 + (index * 3),
        ),
    ];
    final last = points.last;
    return ApiExerciseProgress(
      asOfRevision: 1,
      exerciseId: exerciseId,
      windowDays: window == 'all' ? null : days,
      fromUtc: now.subtract(Duration(days: days)),
      throughUtc: now,
      points: points,
      volumeAlgorithmVersion: 'training-volume-v2',
      estimatedOneRepMaxAlgorithmVersion: 'e1rm-epley-v2',
      records: const ApiExerciseRecords(
        maxWeightKg: null,
        estimatedOneRepMaxKg: null,
        volumeKgRepetitions: null,
        maxRepetitions: null,
        repetitionRecords: [],
      ),
      bestSet: ApiBestSetInsight(
        workoutId: last.workoutId,
        exerciseId: exerciseId,
        completedAtUtc: last.completedAtUtc,
        effectiveWeightKg: last.maxWeightKg!,
        repetitions: last.maxRepetitions,
        estimatedOneRepMaxKg: last.estimatedOneRepMaxKg!,
      ),
    );
  }
}

/// KI-Zustimmung im Speicher, ohne Server.
class FixtureAiConsentService implements AiConsentService {
  FixtureAiConsentService({this.granted = true});

  bool granted;

  ApiAiConsent get _current => ApiAiConsent(
    granted: granted,
    currentVersion: 1,
    version: granted ? 1 : null,
  );

  @override
  Future<ApiAiConsent> status() async => _current;

  @override
  Future<ApiAiConsent> grant(int version) async {
    granted = true;
    return _current;
  }

  @override
  Future<void> revoke() async => granted = false;
}

/// Einwilligung in die Verarbeitung von Gesundheitsdaten im Speicher, ohne
/// Server; erteilt.
class FixtureHealthConsentService implements HealthConsentService {
  final _current = ApiHealthConsent(
    granted: true,
    currentVersion: 1,
    version: 1,
    grantedAt: DateTime.utc(2026, 12, 1, 9),
  );

  @override
  Future<ApiHealthConsent> status() async => _current;

  @override
  Future<ApiHealthConsent> grant(int version) async => _current;
}

class _FixtureExerciseCatalog implements ExerciseCatalogProvider {
  _FixtureExerciseCatalog({this.rich = false});

  final bool rich;

  @override
  bool get lastLoadWasStale => false;

  @override
  Future<BaseCatalog> loadBaseCatalog() async => BaseCatalog(
    exercises: rich
        ? richScreenshotExercises
        : const [
            CatalogExercise(
              id: '00000000-0000-4000-8000-000000000004',
              name: 'Kniebeuge',
              exerciseType: ExerciseKind.strength,
              isBase: true,
            ),
            CatalogExercise(
              id: '00000000-0000-4000-8000-000000000005',
              name: 'Rudern',
              exerciseType: ExerciseKind.strength,
              isBase: true,
            ),
          ],
  );
}

/// Kleiner Katalog für Dehnen und Mobilität mit je einer Übung pro Art.
class _FixtureMobilityCatalog implements MobilityCatalogProvider {
  const _FixtureMobilityCatalog();

  static const _version = '2026.12.1-mobility';

  static const _exercises = [
    MobilityExercise(
      id: 'fixture-mobility-hamstring',
      name: 'Beinbeuger-Dehnung',
      instructions: 'Beuge dich mit geradem Rücken nach vorn.',
      kind: MobilityKind.stretch,
      regions: ['legs'],
      equipment: 'none',
      perSide: true,
      defaultDurationSeconds: 30,
      catalogVersion: _version,
    ),
    MobilityExercise(
      id: 'fixture-mobility-thoracic',
      name: 'Brustwirbelsäule rotieren',
      instructions: 'Im Vierfüßlerstand den Oberkörper aufdrehen.',
      kind: MobilityKind.mobility,
      regions: ['back'],
      equipment: 'none',
      perSide: true,
      defaultDurationSeconds: 45,
      catalogVersion: _version,
    ),
    MobilityExercise(
      id: 'fixture-mobility-quads-roll',
      name: 'Oberschenkel rollen',
      instructions: 'Die Vorderseite langsam über die Rolle führen.',
      kind: MobilityKind.foamRoll,
      regions: ['legs'],
      equipment: 'foamRoller',
      perSide: false,
      defaultDurationSeconds: 60,
      catalogVersion: _version,
    ),
  ];

  @override
  bool get lastLoadWasStale => false;

  @override
  Future<List<MobilityExercise>?> readCachedCatalog() async => _exercises;

  @override
  Future<List<MobilityExercise>> loadCatalog() async => _exercises;
}

class _FixtureHeartRate implements HeartRatePlatform {
  @override
  Future<HeartRateStatus> readStatus(int afterSequence) async =>
      HeartRateStatus(
        bluetoothState: HeartRateBluetoothState.poweredOn,
        connectionState: HeartRateConnectionState.connected,
        sensorId: 'fixture-strap',
        sensorName: 'Brustgurt',
        batteryPercent: 80,
        latestBpm: fixtureHeartRateBpm,
      );

  @override
  Future<List<HeartRateSensor>> scan(Duration duration) async => const [
    HeartRateSensor(id: 'fixture-strap', name: 'Brustgurt', isConnected: true),
  ];

  @override
  Future<bool> connect(String sensorId) async => true;

  @override
  Future<void> disconnect() async {}

  @override
  Future<void> startMonitoring(HeartRateMonitoringConfig config) async {}

  @override
  Future<void> updateMonitoring(HeartRateMonitoringConfig config) async {}

  @override
  Future<void> stopMonitoring(String sessionId) async {}
}

class _FixtureNativeFeatures
    implements
        RestTimerAlertPort,
        CapturePlatform,
        TimerNotificationPlatform,
        HapticsPlatform,
        HealthPlatform,
        ExtensionSnapshotPlatform,
        LiveActivityPlatform {
  @override
  Future<void> playSound(String soundId) async {}

  @override
  Future<String?> scanBarcode() async => null;

  @override
  Future<CapturedImage?> capturePhoto() async => null;

  @override
  Future<CapturedImage?> chooseImage() async => null;

  @override
  Future<void> perform(HapticIntent intent) async {}

  @override
  Future<bool> requestPermission() async => false;

  @override
  Future<void> schedule({
    required String workoutId,
    required int generation,
    required DateTime targetAtUtc,
    required String soundId,
  }) async {}

  @override
  Future<void> cancel(String workoutId) async {}

  @override
  Future<bool> isAvailable() async => false;

  @override
  Future<bool> healthAuthorizationPending() async => false;

  @override
  Future<void> requestHealthAuthorization() async {}

  @override
  Future<List<BodyCompositionSample>> readBodyFatPercentSamples({
    required DateTime fromUtc,
    required DateTime toUtc,
  }) async => const [];

  @override
  Future<List<BodyCompositionSample>> readLeanBodyMassSamples({
    required DateTime fromUtc,
    required DateTime toUtc,
  }) async => const [];

  @override
  Future<List<BodyMassSample>> readBodyMassSamples({
    required DateTime fromUtc,
    required DateTime toUtc,
  }) async => const [];

  @override
  Future<List<WaistSample>> readWaistSamples({
    required DateTime fromUtc,
    required DateTime toUtc,
  }) async => const [];

  @override
  Future<HealthWriteStatus> writeWaist({
    required double centimeters,
    required DateTime measuredAtUtc,
    required String syncIdentifier,
  }) async => HealthWriteStatus.notAuthorized;

  @override
  Future<bool> deleteWaist(String syncIdentifier) async => false;

  @override
  Future<int?> readStepCount({
    required DateTime fromUtc,
    required DateTime toUtc,
  }) async => null;

  @override
  Future<HealthSleepWindow?> readSleep({
    required DateTime fromUtc,
    required DateTime toUtc,
  }) async => null;

  @override
  Future<HealthWriteStatus> writeBodyMass({
    required double kilograms,
    required DateTime measuredAtUtc,
    required String syncIdentifier,
  }) async => HealthWriteStatus.notAuthorized;

  @override
  Future<HealthWriteStatus> writeBodyFatPercent({
    required double percent,
    required DateTime measuredAtUtc,
    required String syncIdentifier,
  }) async => HealthWriteStatus.notAuthorized;

  @override
  Future<HealthWriteStatus> writeLeanBodyMass({
    required double kilograms,
    required DateTime measuredAtUtc,
    required String syncIdentifier,
  }) async => HealthWriteStatus.notAuthorized;

  @override
  Future<HealthWriteStatus> writeSleep({
    required DateTime bedtimeUtc,
    required DateTime wakeUtc,
    required String syncIdentifier,
  }) async => HealthWriteStatus.notAuthorized;

  @override
  Future<WorkoutExportReceipt> exportCompletedWorkout(
    CompletedWorkoutHealthExport workout,
  ) async => const WorkoutExportReceipt(
    status: HealthExportStatus.saved,
    syncIdentifier: 'fixture',
    syncVersion: 1,
  );

  @override
  Future<void> publishToday(
    TodayWidgetSnapshot snapshot, {
    required int generation,
    required DateTime updatedAtUtc,
  }) async {}

  @override
  Future<void> publish(NeutralExtensionSnapshot snapshot) async {}

  @override
  Future<void> clear({required int minimumGeneration}) async {}

  @override
  Future<void> clearWithoutSession({required int minimumGeneration}) async {}

  @override
  Future<bool> start({required LiveActivityState state}) async => false;

  @override
  Future<bool> update({required LiveActivityState state}) async => false;

  @override
  Future<void> end(String sessionId) async {}

  @override
  Future<void> endAll() async {}

  @override
  Future<bool> isEnabled() async => true;

  @override
  Future<void> openSettings() async {}
}
