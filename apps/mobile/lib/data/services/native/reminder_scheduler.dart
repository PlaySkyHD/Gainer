import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../../../domain/models/reminders/reminder_plan.dart';
import '../../../domain/models/reminders/reminder_preferences.dart';
import '../../../domain/models/training/training_schedule.dart';
import '../../repositories/reminders/reminder_repository.dart';
import '../platform/platform_ports.dart';

/// Einstellungen und Sperre von „Training“ für „Mehr“ und die Seite
/// „Erinnerungen“.
@immutable
class ReminderState {
  const ReminderState({
    required this.preferences,
    this.training,
    this.permission,
  });

  final ReminderPreferences preferences;

  /// Null, solange der Rhythmus nicht gelesen ist.
  final ReminderTrainingAvailability? training;

  /// Null, solange die Erlaubnis nicht gelesen ist.
  final NotificationPermission? permission;

  bool get trainingLocked =>
      training != null && training != ReminderTrainingAvailability.available;

  /// Eingeschaltet und nicht durch den Rhythmus gesperrt.
  bool isActive(ReminderKind kind) =>
      preferences[kind].enabled &&
      !(kind == ReminderKind.training && trainingLocked);

  /// Hat iOS den Nutzer noch nie gefragt, kommt keine Erinnerung; solange das
  /// nicht gelesen ist, zählt ebenfalls keine.
  int get activeCount =>
      permission == null || permission == NotificationPermission.notDetermined
      ? 0
      : ReminderKind.values.where(isActive).length;
}

/// Hält die geplanten Mitteilungen eines Kontos aktuell. Auslöser sammelt er
/// kurz, vor dem Hintergrund plant er sofort; Läufe folgen aufeinander. Ist
/// alles aus, liest er keine Fachdaten und startet keine Timer.
class ReminderScheduler with WidgetsBindingObserver {
  ReminderScheduler({
    required this.platform,
    required this.repository,
    required this.isActive,
    required this.workoutChanges,
    required this.activeWorkoutId,
    this.clock = DateTime.now,
  });

  static const collectDelay = Duration(seconds: 2);
  static const _clockCheckInterval = Duration(minutes: 1);

  final ReminderPlatform platform;
  final ReminderRepository repository;
  final bool Function() isActive;

  /// Meldet jede Änderung am laufenden Training; nur ein anderes
  /// [activeWorkoutId] löst neu aus.
  final Listenable workoutChanges;
  final String? Function() activeWorkoutId;
  final DateTime Function() clock;

  final ValueNotifier<ReminderState> _state = ValueNotifier(
    ReminderState(preferences: ReminderPreferences.defaults),
  );

  ValueListenable<ReminderState> get state => _state;

  StreamSubscription<Object?>? _changes;
  Future<void>? _loading;
  Future<int>? _session;
  Future<void>? _running;
  Future<void> _saving = Future.value();
  Timer? _collect;
  Timer? _clockCheck;
  int _pages = 0;
  String? _workoutId;
  bool _again = false;
  bool _loaded = false;
  bool _foreground = true;
  bool _activated = false;
  bool _disposed = false;

  /// Alles aus und nativ nachweislich leer.
  bool _cleared = false;

  /// Ortstag und UTC-Versatz des letzten gelungenen Laufs.
  (LocalDay, Duration)? _plannedFor;

  bool get _alive => _activated && !_disposed && isActive();

  /// Beginnt die Generation dieses Kontos und plant sofort. Vorher plant kein
  /// Auslöser, weil noch offen ist, ob ein Training läuft.
  Future<void> activate() {
    if (_activated || _disposed) return Future.value();
    _activated = true;
    WidgetsBinding.instance.addObserver(this);
    final lifecycle = WidgetsBinding.instance.lifecycleState;
    _foreground = lifecycle == null || lifecycle == AppLifecycleState.resumed;
    _workoutId = activeWorkoutId();
    workoutChanges.addListener(_onWorkoutChanged);
    _changes = repository.changes.listen((_) => requestRefresh());
    return _runNow();
  }

  void _onWorkoutChanged() {
    final id = activeWorkoutId();
    if (id == _workoutId) return;
    _workoutId = id;
    requestRefresh();
  }

  /// Ein Anlass kann sich geändert haben.
  void requestRefresh() {
    if (!_alive) return;
    // Auch wenn alles aus ist: Die offene Seite sperrt „Training“ nach dem
    // Rhythmus.
    if (_pages > 0) unawaited(_refreshTraining());
    if (_loaded && !_state.value.preferences.anyEnabled) {
      if (!_cleared) unawaited(_runNow());
      return;
    }
    if (!_loaded || !_foreground) {
      unawaited(_runNow());
      return;
    }
    _collect ??= Timer(collectDelay, () => unawaited(_runNow()));
  }

  /// Solange die Seite offen ist, folgt [state] auch bei ausgeschalteten
  /// Erinnerungen dem Rhythmus.
  void pageOpened() => _pages++;

  void pageClosed() => _pages--;

  Future<void> _refreshTraining() async {
    try {
      await _readTraining();
    } on Object {
      // Der nächste Auslöser liest erneut.
    }
  }

  /// Liest Einstellungen und Rhythmus für die Seite.
  Future<void> refreshState() async {
    await _load();
    await _readTraining();
  }

  /// Speichert eine Änderung und plant danach neu. Wirft, wenn das Speichern
  /// scheitert; der Stand bleibt dann unverändert.
  Future<void> change(ReminderKind kind, {bool? enabled, int? minuteOfDay}) {
    final saved = _saving.then((_) async {
      await _load();
      final next = _state.value.preferences.change(
        kind,
        enabled: enabled,
        minuteOfDay: minuteOfDay,
      );
      await repository.savePreferences(next);
      _cleared = false;
      _show(preferences: next);
      _updateClockCheck();
      requestRefresh();
    });
    _saving = saved.then<void>((_) {}, onError: (Object _) {});
    return saved;
  }

  void _show({
    ReminderPreferences? preferences,
    ReminderTrainingAvailability? training,
    NotificationPermission? permission,
  }) {
    if (_disposed) return;
    _state.value = ReminderState(
      preferences: preferences ?? _state.value.preferences,
      training: training ?? _state.value.training,
      permission: permission ?? _state.value.permission,
    );
  }

  /// Liest die Einstellungen einmal; nach einem Fehler beim nächsten Aufruf
  /// erneut.
  Future<void> _load() => _loading ??= _readPreferences();

  Future<void> _readPreferences() async {
    try {
      final preferences = await repository.readPreferences();
      _loaded = true;
      _show(preferences: preferences);
      _updateClockCheck();
    } on Object {
      _loading = null;
      rethrow;
    }
  }

  Future<void> _readTraining() async =>
      _show(training: await repository.readTrainingAvailability());

  /// Liest die Erlaubnis, ohne zu fragen.
  Future<NotificationPermission> readPermission() async {
    final permission = await platform.permission();
    _show(permission: permission);
    return permission;
  }

  /// Fragt über iOS, falls das noch nie geschah.
  Future<NotificationPermission> requestPermission() async {
    final permission = await platform.requestPermission()
        ? NotificationPermission.authorized
        : NotificationPermission.denied;
    _show(permission: permission);
    return permission;
  }

  Future<int> _generation() async {
    final session = _session ??= platform.beginSession();
    try {
      return await session;
    } on Object {
      if (identical(_session, session)) _session = null;
      rethrow;
    }
  }

  Future<void> _runNow() {
    _collect?.cancel();
    _collect = null;
    final running = _running;
    if (running != null) {
      _again = true;
      return running;
    }
    return _running = _runAll();
  }

  Future<void> _runAll() async {
    do {
      _again = false;
      try {
        await _run();
      } on Object catch (error) {
        // Der nächste Auslöser versucht es erneut.
        if (kDebugMode && _alive) {
          debugPrint('Erinnerungen: ${error.runtimeType}');
        }
      }
    } while (_again && _alive);
    // Ohne Lücke nach der Prüfung von [_again], sonst ginge ein Auslöser
    // dazwischen verloren.
    _running = null;
  }

  Future<void> _run() async {
    if (!_alive) return;
    final generation = await _generation();
    await _load();
    // Las die Seite schon vor [activate], fehlt die Prüfung noch.
    _updateClockCheck();
    final preferences = _state.value.preferences;
    if (!preferences.anyEnabled) {
      if (!_alive) return;
      await _replaceAll(generation, ReminderPlan.empty, clock());
      if (!_state.value.preferences.anyEnabled) _cleared = true;
      return;
    }
    await _readTraining();
    final now = clock();
    final plan = await readPermission() == NotificationPermission.authorized
        ? await _plan(preferences, now)
        // Nach erneuter Freigabe käme sonst eine überholte Erinnerung.
        : ReminderPlan.empty;
    if (!_alive) return;
    await _replaceAll(generation, plan, now);
    _plannedFor = _clockKey(now);
  }

  /// Merkt sich den Termin zum Jahresrückblick erst nach dem Planen: Scheitert
  /// es, gilt weiter der Termin, der nativ noch geplant ist, und ohne einen
  /// holt der nächste Lauf es nach.
  Future<void> _replaceAll(
    int generation,
    ReminderPlan plan,
    DateTime now,
  ) async {
    await platform.replaceAll(generation: generation, plan: plan);
    if (!_alive) return;
    await repository.saveYearReviewTime(plan.yearReviewTime, now: now);
  }

  Future<ReminderPlan> _plan(
    ReminderPreferences preferences,
    DateTime now,
  ) async => planReminders(
    preferences: preferences,
    facts: await repository.readFacts(
      preferences,
      today: LocalDay.of(now),
      workoutRunning: activeWorkoutId() != null,
    ),
    now: now,
  );

  static (LocalDay, Duration) _clockKey(DateTime now) =>
      (LocalDay.of(now), now.timeZoneOffset);

  /// Läuft nur im Vordergrund und nur, wenn etwas eingeschaltet ist.
  void _updateClockCheck() {
    final needed = _alive && _foreground && _state.value.preferences.anyEnabled;
    if (!needed) {
      _clockCheck?.cancel();
      _clockCheck = null;
      return;
    }
    _clockCheck ??= Timer.periodic(_clockCheckInterval, (_) {
      if (_plannedFor != _clockKey(clock())) requestRefresh();
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    _updateClockCheck();
    if (_foreground) {
      requestRefresh();
    } else if (_collect != null) {
      unawaited(_runNow());
    }
  }

  /// Ende der Sitzung: Zuerst wird die Generation ungültig, damit ein noch
  /// laufender Aufruf nichts mehr plant.
  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    WidgetsBinding.instance.removeObserver(this);
    workoutChanges.removeListener(_onWorkoutChanged);
    _collect?.cancel();
    _clockCheck?.cancel();
    await _changes?.cancel();
    try {
      await platform.clearAll(generation: await _generation());
    } on Object {
      // Der nächste Start ohne Konto oder das nächste Konto räumt auf.
    }
    await _running;
    try {
      // Die entfernte Mitteilung kommt nicht mehr; nach dem nächsten Anmelden
      // darf die App sie nachholen.
      await repository.saveYearReviewTime(null, now: clock());
    } on Object {
      // Ohne lesbaren Speicher bleibt es beim bisherigen Termin.
    }
    _state.dispose();
  }

  /// Start ohne Konto: Endete die Sitzung, während die App nicht lief, gibt
  /// es kein Konto, das seine Erinnerungen entfernt.
  static Future<void> clearWithoutAccount(ReminderPlatform platform) async {
    try {
      await platform.clearAll(generation: await platform.beginSession());
    } on Object {
      // Der nächste Start versucht es erneut.
    }
  }
}
