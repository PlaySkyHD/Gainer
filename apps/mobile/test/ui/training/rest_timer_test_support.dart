import 'dart:async';

import 'package:drift/native.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/repositories/sync/local_sync_store.dart';
import 'package:gainer_mobile/data/repositories/timer/rest_timer_store.dart';
import 'package:gainer_mobile/data/repositories/training/training_preferences.dart';
import 'package:gainer_mobile/data/services/local/local_database.dart';
import 'package:gainer_mobile/data/services/native/rest_timer_alert_port.dart';
import 'package:gainer_mobile/data/services/platform/platform_ports.dart';
import 'package:gainer_mobile/domain/models/timer/rest_timer_shortcuts.dart';
import 'package:gainer_mobile/domain/models/timer/rest_timer_state.dart';
import 'package:gainer_mobile/domain/models/timer/training_rest_settings.dart';
import 'package:gainer_mobile/ui/features/training/active_workout_controller.dart';
import 'package:gainer_mobile/ui/features/training/rest_timer_controller.dart';

import 'training_test_support.dart';

const restTimerAccountId = '00000000-0000-4000-8000-000000000011';
const restTimerWorkoutId = '00000000-0000-4000-8000-000000000010';

/// Startzeit der Tests. Die Uhr läuft nur, wenn der Test sie verschiebt.
final restTimerStart = DateTime.utc(2026, 10, 17, 10);

class TestClock {
  TestClock([DateTime? start]) : now = start ?? restTimerStart;

  DateTime now;

  DateTime Function() get read =>
      () => now;
}

/// Speicher im Arbeitsspeicher mit derselben Generation-Regel wie der echte
/// [RestTimerStore]. Verhält sich wie ein Neustart, wenn ein neuer Controller
/// auf denselben Speicher zeigt.
/// Eine gemeinsame Datenbank für alle Fixtures, damit drift nicht warnt.
final _restTimerDatabase = LocalDatabase(NativeDatabase.memory());

class MemoryRestTimerStore extends RestTimerStore {
  MemoryRestTimerStore()
    : super(
        store: LocalSyncStore(
          database: _restTimerDatabase,
          accountId: restTimerAccountId,
        ),
      );

  final _timers = <String, RestTimerState>{};
  RestTimerShortcuts _shortcuts = RestTimerShortcuts.defaults;

  RestTimerShortcuts get shortcutsForTest => _shortcuts;

  RestTimerState? timerFor(String workoutId) => _timers[workoutId];

  @override
  Future<RestTimerState> load(String workoutId, {required DateTime now}) async {
    final timer =
        _timers[workoutId] ?? RestTimerState.ready(workoutId: workoutId);
    return timer.expire(now: now);
  }

  @override
  Future<bool> save(RestTimerState state) async {
    final existing = _timers[state.workoutId];
    if (existing != null && state.generation <= existing.generation) {
      return false;
    }
    _timers[state.workoutId] = state;
    return true;
  }

  @override
  Future<RestTimerShortcuts> loadShortcuts() async => _shortcuts;

  @override
  Future<void> saveShortcuts(RestTimerShortcuts shortcuts) async {
    _shortcuts = shortcuts;
  }
}

/// Pausenvorgaben im Arbeitsspeicher statt des synchronisierten Repositorys.
/// [emit] simuliert eine Änderung aus dem Sync, [failNext] einen Fehler beim
/// nächsten Speichern.
class FakeTrainingRestSettings implements TrainingRestSettingsSource {
  StoredTrainingRestSettings current = StoredTrainingRestSettings.unsaved;
  final _changes = StreamController<StoredTrainingRestSettings>.broadcast();
  final saves = <({int? warmup, int? normal})>[];

  /// Gespeicherte Trainingsvorgaben (Schalter), getrennt von [saves].
  final switchSaves = <({bool? suggestions, bool? hint})>[];
  Object? failNext;

  @override
  Future<StoredTrainingRestSettings> read() async => current;

  @override
  Stream<StoredTrainingRestSettings> watch() async* {
    yield current;
    yield* _changes.stream;
  }

  @override
  Future<StoredTrainingRestSettings> save({
    int? warmupRestSeconds,
    int? normalRestSeconds,
    bool? suggestionsAsPreviousValues,
    bool? showSuggestionHint,
  }) async {
    if (suggestionsAsPreviousValues != null || showSuggestionHint != null) {
      switchSaves.add((
        suggestions: suggestionsAsPreviousValues,
        hint: showSuggestionHint,
      ));
    } else {
      saves.add((warmup: warmupRestSeconds, normal: normalRestSeconds));
    }
    final error = failNext;
    if (error != null) {
      failNext = null;
      throw error;
    }
    _set(
      StoredTrainingRestSettings(
        settings: current.settings.copyWith(
          warmupRestSeconds: warmupRestSeconds,
          normalRestSeconds: normalRestSeconds,
          suggestionsAsPreviousValues: suggestionsAsPreviousValues,
          showSuggestionHint: showSuggestionHint,
        ),
        pending: true,
        saved: true,
      ),
    );
    return current;
  }

  /// Neuer Stand, etwa vom Server eines anderen Geräts.
  void emit(TrainingRestSettings settings, {bool pending = false}) => _set(
    StoredTrainingRestSettings(
      settings: settings,
      pending: pending,
      saved: true,
    ),
  );

  void _set(StoredTrainingRestSettings next) {
    current = next;
    _changes.add(next);
  }
}

class FakeTimerNotifications implements TimerNotificationPlatform {
  bool permission = true;
  int permissionRequests = 0;
  final scheduled =
      <({int generation, DateTime targetAtUtc, String soundId})>[];
  int cancelCount = 0;

  @override
  Future<bool> requestPermission() async {
    permissionRequests++;
    return permission;
  }

  @override
  Future<void> schedule({
    required String workoutId,
    required int generation,
    required DateTime targetAtUtc,
    required String soundId,
  }) async {
    scheduled.add((
      generation: generation,
      targetAtUtc: targetAtUtc,
      soundId: soundId,
    ));
  }

  @override
  Future<void> cancel(String workoutId) async {
    cancelCount++;
  }
}

class FakeHaptics implements HapticsPlatform {
  final intents = <HapticIntent>[];

  @override
  Future<void> perform(HapticIntent intent) async {
    intents.add(intent);
  }
}

class FakeRestTimerAlerts implements RestTimerAlertPort {
  int plays = 0;
  final played = <String>[];

  /// Sound-Ids, deren Wiedergabe scheitert (etwa ohne Audio-Session).
  final failing = <String>{};

  /// Sound-Ids, deren Wiedergabe erst mit diesem Completer endet.
  final pending = <String, Completer<void>>{};

  @override
  Future<void> playSound(String soundId) async {
    plays++;
    played.add(soundId);
    if (failing.contains(soundId)) throw StateError('timer_sound_failed');
    await pending[soundId]?.future;
  }
}

/// Gemeinsame Fakes eines Tests. [controllerFor] baut einen Controller, der
/// denselben Speicher benutzt wie die übrigen Controller dieses Tests.
class RestTimerFixture {
  RestTimerFixture({DateTime? start})
    : clock = TestClock(start),
      store = MemoryRestTimerStore();

  final TestClock clock;
  final MemoryRestTimerStore store;
  final notifications = FakeTimerNotifications();
  final haptics = FakeHaptics();
  final alerts = FakeRestTimerAlerts();
  final restSettings = FakeTrainingRestSettings();

  /// Einstellungen im Arbeitsspeicher; der Controller liest Ton und Auto-Start daraus.
  late final preferences = TrainingPreferences(store: store.store);

  final _controllers = <RestTimerController>[];

  RestTimerController controllerFor({
    bool observeLifecycle = false,
    bool withRestSettings = true,
  }) {
    final controller = RestTimerController(
      workoutId: restTimerWorkoutId,
      store: store,
      notifications: notifications,
      haptics: haptics,
      alerts: alerts,
      preferences: preferences,
      restSettings: withRestSettings ? restSettings : null,
      clock: clock.read,
      observeLifecycle: observeLifecycle,
    );
    _controllers.add(controller);
    return controller;
  }

  /// Gibt alle Controller frei. Nötig, bevor der Test endet, weil ein laufender
  /// Ticker sonst als ausstehender Timer gilt.
  void disposeControllers() {
    for (final controller in _controllers) {
      controller.dispose();
    }
    _controllers.clear();
  }
}

/// Führt einen Test aus und gibt danach alle Controller frei.
Future<void> runRestTimerTest(
  Future<void> Function(RestTimerFixture fixture) body,
) async {
  final fixture = RestTimerFixture();
  try {
    await body(fixture);
  } finally {
    fixture.disposeControllers();
  }
}

/// Verschiebt die Uhr und lässt den Ticker im selben Schritt laufen.
Future<void> advanceRestTimer(
  WidgetTester tester,
  TestClock clock,
  int seconds,
) async {
  clock.now = clock.now.add(Duration(seconds: seconds));
  await tester.pump(Duration(seconds: seconds));
}

/// Hülle für Widget-Tests: Hintergrund in der gewünschten Helligkeit.
Widget restTimerHost({required Widget child}) {
  return Align(alignment: Alignment.bottomCenter, child: child);
}

/// Aktives Training mit Pausentimern aus dem Fixture, so wie der `AccountScope`
/// sie in der App erzeugt.
ActiveWorkoutController activeWorkoutWithTimers(
  TrainingHarness harness,
  RestTimerFixture fixture,
) => ActiveWorkoutController(
  harness.repository,
  restSettings: fixture.restSettings,
  restTimerFactory: (workoutId) => RestTimerController(
    workoutId: workoutId,
    store: fixture.store,
    notifications: fixture.notifications,
    haptics: fixture.haptics,
    alerts: fixture.alerts,
    preferences: harness.repository.preferences,
    restSettings: fixture.restSettings,
    clock: fixture.clock.read,
    observeLifecycle: false,
  ),
);
