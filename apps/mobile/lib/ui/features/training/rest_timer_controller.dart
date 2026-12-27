import 'dart:async';

import 'package:flutter/widgets.dart';

import '../../../data/repositories/timer/rest_timer_store.dart';
import '../../../data/repositories/training/training_preferences.dart';
import '../../../data/services/native/rest_timer_alert_port.dart';
import '../../../data/services/platform/platform_ports.dart';
import '../../../domain/models/timer/rest_timer_shortcuts.dart';
import '../../../domain/models/timer/rest_timer_sound.dart';
import '../../../domain/models/timer/rest_timer_state.dart';
import '../../../domain/models/timer/training_rest_settings.dart';

/// Pausentimer eines aktiven Trainings. Der Zustand liegt im Speicher und wird
/// bei jeder Änderung über [RestTimerStore] gesichert. Die Restzeit wird immer
/// aus dem Zielzeitpunkt berechnet, nie hochgezählt.
///
/// Lebt so lange wie das aktive Training; [endForWorkout] beim Beenden oder
/// Löschen, [dispose] beim Abmelden oder Kontowechsel.
class RestTimerController extends ChangeNotifier with WidgetsBindingObserver {
  RestTimerController({
    required this.workoutId,
    required this.store,
    required this.notifications,
    required this.haptics,
    required this.alerts,
    this.preferences,
    this.restSettings,
    DateTime Function()? clock,
    bool observeLifecycle = true,
  }) : _clock = clock ?? DateTime.now {
    _state = RestTimerState.ready(workoutId: workoutId);
    _observingLifecycle = observeLifecycle;
    if (observeLifecycle) WidgetsBinding.instance.addObserver(this);
  }

  final String workoutId;
  final RestTimerStore store;
  final TimerNotificationPlatform notifications;
  final HapticsPlatform haptics;
  final RestTimerAlertPort alerts;

  /// Timerton und automatischer Start. Ohne Einstellungen gelten die Standardwerte.
  final TrainingPreferences? preferences;

  /// Synchronisierte Pausenvorgaben Aufwärmen/Normal. Ohne Quelle (oder vor
  /// ihrem ersten Wert) gelten die Standardwerte; der Timer schreibt sie nie.
  final TrainingRestSettingsSource? restSettings;
  final DateTime Function() _clock;

  late RestTimerState _state;
  RestTimerShortcuts _shortcuts = RestTimerShortcuts.defaults;
  bool _observingLifecycle = false;
  bool _ended = false;

  /// Anders als `_ended` (Training beendet, Controller lebt und meldet weiter)
  /// heißt `_disposed`: Der Controller ist freigegeben und darf nichts mehr
  /// melden. Läuft ein `await` darüber hinaus, ignoriert [notifyListeners] das.
  bool _disposed = false;
  bool _foreground = true;
  bool? _permissionGranted;
  bool _notificationsUnavailable = false;
  Timer? _ticker;
  Future<void> _notificationQueue = Future<void>.value();
  StoredTrainingRestSettings _storedRestSettings =
      StoredTrainingRestSettings.unsaved;
  StreamSubscription<StoredTrainingRestSettings>? _restSettingsSubscription;

  RestTimerState get state => _state;
  RestTimerPhase get phase => _state.phase;
  RestTimerShortcuts get shortcuts => _shortcuts;
  DateTime get now => _clock();

  /// Aktuelle Pausenvorgaben samt Sync-Zustand für Schnellstarts und Editor.
  StoredTrainingRestSettings get storedRestSettings => _storedRestSettings;

  /// Art der nächsten Pause; bestimmt die Dauer im Bereit-Zustand.
  RestKind get nextKind => _state.nextKind;

  /// Vorgabe für [kind] aus den Pausenvorgaben.
  int presetSeconds(RestKind kind) =>
      _storedRestSettings.settings.secondsFor(kind);

  /// Gewählter Ablaufton für Benachrichtigung und Ton der geöffneten App.
  String get soundId =>
      RestTimerSound.resolveId(preferences?.timerSoundId.value);

  bool get autoStartEnabled => preferences?.autoStartRestTimer.value ?? false;

  /// Verweigerte Benachrichtigungen. Der Timer läuft trotzdem; die Oberfläche
  /// zeigt daraufhin nur einen dezenten Hinweis.
  bool get notificationsUnavailable => _notificationsUnavailable;

  int get remainingSeconds => _state.remainingSecondsAt(_clock());

  /// Anteil der Restzeit an der Ausgangsdauer, 0 bis 1, für die Segmentskala.
  double get progress {
    final base = _state.baseDurationSeconds;
    if (base == 0) return 0;
    return (remainingSeconds / base).clamp(0, 1).toDouble();
  }

  /// Lädt den gespeicherten Zustand, die Shortcuts und die Pausenvorgaben
  /// und beobachtet danach deren Änderungen. Ein laufender Timer wird nicht
  /// neu geplant: die Benachrichtigung existiert bereits.
  Future<void> load() => _loading = _load();

  Future<void>? _loading;

  /// Endet mit dem laufenden [load]; ein Fehler darin gilt als Ende.
  Future<void> get loaded async {
    try {
      await _loading;
    } catch (_) {
      // Ohne gespeicherten Stand gilt der aktuelle.
    }
  }

  Future<void> _load() async {
    final loaded = await store.load(workoutId, now: _clock());
    try {
      _shortcuts = await store.loadShortcuts();
    } on FormatException {
      _shortcuts = RestTimerShortcuts.defaults;
    }
    if (_ended) return;
    _adopt(loaded);
    notifyListeners();
    await _loadRestSettings();
  }

  /// Startet aus Bereit (Bereit-Dauer), aus Pause (Restzeit) oder nach Ablauf
  /// mit der Vorgabe der nächsten Pausenart.
  Future<void> start() async {
    if (_ended || _state.phase == RestTimerPhase.running) return;
    await _commit(_fresh().start(now: _clock()));
  }

  Future<void> stop() async {
    if (_ended || _state.phase != RestTimerPhase.running) return;
    await _commit(_state.stop(now: _clock()));
  }

  /// Verlängert oder verkürzt die Ausgangsdauer (bereit) bzw. die Restzeit
  /// (laufend, pausiert). Ein abgelaufener Timer nimmt keine Anpassung an.
  Future<void> adjust(int deltaSeconds) async {
    if (_ended || _state.phase == RestTimerPhase.expired) return;
    final next = _state.adjust(deltaSeconds, now: _clock());
    if (identical(next, _state)) return;
    await _commit(next);
  }

  /// Beendet den Timer; bereit steht danach die Vorgabe der nächsten
  /// Pausenart, nicht die zuletzt gestartete Dauer.
  Future<void> close() async {
    if (_ended) return;
    final next = _state.close(readySeconds: presetSeconds(_state.nextKind));
    if (identical(next, _state)) return;
    await _commit(next);
  }

  /// Schnellstart „Aufwärmen“ oder „Normal“: merkt die Art und startet sofort
  /// mit ihrer Vorgabe. Pausiert ersetzt er die angehaltene Pause; eine
  /// laufende Pause bleibt unverändert.
  Future<void> startRest(RestKind kind) async {
    if (_ended || _state.phase == RestTimerPhase.running) return;
    final ready = _state.close(readySeconds: presetSeconds(kind));
    final next = ready.selectNextKind(kind, readySeconds: presetSeconds(kind));
    await _commit(next.start(now: _clock()));
  }

  /// Wählt die Art der nächsten Pause nach einem neu erfassten Satz. Bereit
  /// steht danach ihre Vorgabe; laufende, angehaltene und abgelaufene Pausen
  /// behalten Restzeit und Benachrichtigung.
  Future<void> selectNextKind(RestKind kind) async {
    if (_ended) return;
    final next = _state.selectNextKind(kind, readySeconds: presetSeconds(kind));
    if (identical(next, _state)) return;
    await _commitKeepingNotification(next);
  }

  /// Speichert geänderte Pausenvorgaben über [restSettings] und übernimmt das
  /// Ergebnis sofort. Wirft [TrainingRestSettingsSaveException] bei Fehlern.
  Future<StoredTrainingRestSettings> saveRestSettings({
    int? warmupRestSeconds,
    int? normalRestSeconds,
  }) async {
    final source = restSettings;
    if (source == null) {
      throw StateError('No rest settings source configured.');
    }
    final saved = await source.save(
      warmupRestSeconds: warmupRestSeconds,
      normalRestSeconds: normalRestSeconds,
    );
    await _applyRestSettings(saved);
    return saved;
  }

  /// Startet den Timer sofort mit der Dauer des Shortcuts. Nur im Bereit- oder
  /// Abgelaufen-Zustand möglich.
  Future<void> startShortcut(int seconds) async {
    if (_ended || _state.phase == RestTimerPhase.running) return;
    final now = _clock();
    // Pausiert ersetzt der Shortcut die angehaltene Pause durch eine neue.
    final base = _state.phase == RestTimerPhase.paused
        ? _state.close(readySeconds: presetSeconds(_state.nextKind))
        : _state;
    await _commit(base.selectShortcut(seconds, now: now).start(now: now));
  }

  /// Startet den Timer mit der Bereit-Dauer (der Vorgabe der vorgewählten
  /// Pausenart), wenn er bereit oder abgelaufen ist. Ein laufender oder
  /// pausierter Timer bleibt unverändert.
  Future<void> autoStart() async {
    if (_ended) return;
    _expireIfReached();
    if (!_canStartFresh) return;
    await _commit(_fresh().start(now: _clock()));
  }

  /// Nach Ablauf beginnt eine neue Pause mit der Vorgabe der nächsten Art.
  RestTimerState _fresh() => _state.acknowledgeNextSetRecorded(
    readySeconds: presetSeconds(_state.nextKind),
  );

  bool get _canStartFresh =>
      _state.phase == RestTimerPhase.ready ||
      _state.phase == RestTimerPhase.expired;

  Future<void> addShortcut(int seconds) async {
    if (_ended) return;
    final next = _shortcuts.add(seconds);
    if (next == _shortcuts) return;
    await _saveShortcuts(next);
  }

  Future<void> moveShortcut(int oldIndex, int newIndex) async {
    if (_ended) return;
    final next = _shortcuts.move(oldIndex, newIndex);
    if (next == _shortcuts) return;
    await _saveShortcuts(next);
  }

  Future<void> removeShortcut(int seconds) async {
    if (_ended) return;
    final next = _shortcuts.remove(seconds);
    if (next == _shortcuts) return;
    await _saveShortcuts(next);
  }

  /// Wählt den Timerton, spielt ihn zur Probe und merkt ihn sich. Ein laufender
  /// Timer plant seine Benachrichtigung mit dem neuen Ton neu.
  Future<void> selectSound(String id) async {
    if (_ended) return;
    final resolved = RestTimerSound.resolveId(id);
    unawaited(alerts.playSound(resolved).catchError((Object _) {}));
    final preferences = this.preferences;
    if (preferences == null || resolved == soundId) return;
    try {
      await preferences.update((v) => v.copyWith(timerSoundId: resolved));
    } catch (_) {
      return;
    }
    notifyListeners();
    if (_state.phase == RestTimerPhase.running) {
      await _enqueueSchedule(_state);
    }
  }

  Future<void> setAutoStart(bool enabled) async {
    if (_ended || enabled == autoStartEnabled) return;
    try {
      await preferences?.update((v) => v.copyWith(autoStartRestTimer: enabled));
    } catch (_) {
      return;
    }
    notifyListeners();
  }

  /// Aufrufen, sobald ein Satz vollständig erfasst ist. Erst dann verlässt ein
  /// abgelaufener Timer die 0:00-Anzeige (zur Vorgabe der nächsten
  /// Pausenart); Teileingaben tun das nicht. Lief die Pause ab, während iOS die
  /// App angehalten hatte, stand der Sekundentakt still; der Ablauf gilt dann
  /// ab hier (#1188).
  Future<void> onSetRecorded() async {
    if (_ended) return;
    _expireIfReached();
    if (_state.phase != RestTimerPhase.expired) return;
    await _commit(_fresh());
  }

  /// Räumt Zustand und Benachrichtigung beim Beenden oder Löschen des
  /// Trainings ab. Danach nimmt der Controller keine Aktionen mehr an.
  Future<void> endForWorkout() async {
    if (_ended) return;
    _ended = true;
    unawaited(_restSettingsSubscription?.cancel());
    _restSettingsSubscription = null;
    _ticker?.cancel();
    _ticker = null;
    _state = RestTimerState.ready(
      workoutId: workoutId,
      generation: _state.generation + 1,
    );
    notifyListeners();
    await Future.wait([_persist(_state), _enqueueCancel()]);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (_ended) return;
    // Ein bis jetzt erreichtes Ende gilt vor jedem Wechsel als abgelaufen, mit
    // dem bisherigen `_foreground`: Aus dem Hintergrund bleibt es still, die
    // Benachrichtigung hat schon getönt; war die App geöffnet (auch inaktiv),
    // signalisiert sie selbst, bevor sie in den Hintergrund geht.
    if (state != AppLifecycleState.inactive) _expireIfReached();
    if (state == AppLifecycleState.resumed) {
      _foreground = true;
      // Berechtigungen können in den Systemeinstellungen geändert worden sein.
      _permissionGranted = null;
      unawaited(_reloadFromStore());
    } else if (state != AppLifecycleState.inactive) {
      // Inaktiv (Kontrollzentrum, Systemdialog) bleibt die App sichtbar; iOS
      // zeigt die Benachrichtigung dann ohne Ton, also spielt die App ihn.
      _foreground = false;
    }
  }

  void _expireIfReached() {
    if (_state.phase != RestTimerPhase.running) return;
    final now = _clock();
    if (_state.isExpiredAt(now)) _expire(now);
  }

  @override
  void notifyListeners() {
    if (_disposed) return;
    super.notifyListeners();
  }

  @override
  void dispose() {
    _ended = true;
    _disposed = true;
    unawaited(_restSettingsSubscription?.cancel());
    _restSettingsSubscription = null;
    _ticker?.cancel();
    _ticker = null;
    if (_observingLifecycle) WidgetsBinding.instance.removeObserver(this);
    unawaited(_enqueueCancel());
    super.dispose();
  }

  Future<void> _reloadFromStore() async {
    final loaded = await store.load(workoutId, now: _clock());
    if (_ended) return;
    _adopt(loaded);
    notifyListeners();
  }

  /// Übernimmt einen gespeicherten Zustand nur, wenn er neuer ist. Ohne
  /// Generation könnte ein verspäteter Lesevorgang eine neuere Pause überschreiben.
  void _adopt(RestTimerState loaded) {
    if (loaded.generation <= _state.generation) return;
    _state = loaded;
    _syncTicker();
  }

  Future<void> _commit(RestTimerState next) {
    _state = next;
    _syncTicker();
    notifyListeners();
    final running = next.phase == RestTimerPhase.running;
    return Future.wait([
      _persist(next),
      running ? _enqueueSchedule(next) : _enqueueCancel(),
    ]);
  }

  /// Ändert nur Pausenart oder Bereit-Dauer: Phase und Zielzeit bleiben, also
  /// auch die geplante Benachrichtigung.
  Future<void> _commitKeepingNotification(RestTimerState next) {
    _state = next;
    notifyListeners();
    return _persist(next);
  }

  /// Liest die Vorgaben einmal (damit sie nach [load] feststehen) und
  /// beobachtet danach Änderungen, lokal wie aus dem Sync.
  Future<void> _loadRestSettings() async {
    final source = restSettings;
    if (source == null || _restSettingsSubscription != null) return;
    try {
      await _applyRestSettings(await source.read(), resetReady: true);
    } catch (_) {
      // Ohne lesbare Vorgaben gelten die Standardwerte.
    }
    if (_ended || _restSettingsSubscription != null) return;
    _restSettingsSubscription = source.watch().listen(
      (stored) => unawaited(_applyRestSettings(stored)),
      onError: (Object _) {},
    );
  }

  /// Übernimmt neue Vorgaben. Nur im Bereit-Zustand ersetzt eine geänderte
  /// Vorgabe der nächsten Art die Bereit-Dauer ([resetReady]: auch ohne
  /// Änderung, beim Laden); alle anderen Phasen bleiben unverändert.
  Future<void> _applyRestSettings(
    StoredTrainingRestSettings stored, {
    bool resetReady = false,
  }) async {
    if (_disposed) return;
    final previous = _storedRestSettings.settings;
    _storedRestSettings = stored;
    final kind = _state.nextKind;
    final preset = stored.settings.secondsFor(kind);
    final changed = resetReady || previous.secondsFor(kind) != preset;
    final next = changed && !_ended ? _state.withReadyDuration(preset) : _state;
    if (identical(next, _state)) {
      notifyListeners();
      return;
    }
    await _commitKeepingNotification(next);
  }

  Future<void> _saveShortcuts(RestTimerShortcuts next) async {
    _shortcuts = next;
    notifyListeners();
    try {
      await store.saveShortcuts(next);
    } catch (_) {
      // Shortcuts sind Komfort; ein Speicherfehler darf den Timer nicht blockieren.
    }
  }

  Future<void> _persist(RestTimerState next) async {
    try {
      await store.save(next);
    } catch (_) {
      // Der Zustand bleibt im Speicher gültig. Ein Fehler beim Sichern darf
      // das Training nicht unterbrechen.
    }
  }

  void _syncTicker() {
    final running = _state.phase == RestTimerPhase.running;
    if (running && _ticker == null) {
      _ticker = Timer.periodic(const Duration(seconds: 1), (_) => _onTick());
    } else if (!running) {
      _ticker?.cancel();
      _ticker = null;
    }
  }

  void _onTick() {
    if (_ended) return;
    final at = _clock();
    if (_state.phase == RestTimerPhase.running && _state.isExpiredAt(at)) {
      _expire(at);
      return;
    }
    notifyListeners();
  }

  /// Ablauf: Die geplante Benachrichtigung bleibt bestehen. Im Hintergrund ist
  /// sie das Tonsignal. Bei geöffneter App erscheint sie ohne eigenen Ton; die
  /// App spielt den gewählten Ton selbst, damit er auch im Stummmodus und bei
  /// vorgelesenen Mitteilungen zu hören ist, und gibt eine Haptik.
  void _expire(DateTime at) {
    _state = _state.expire(now: at);
    _syncTicker();
    notifyListeners();
    unawaited(_persist(_state));
    if (!_foreground) return;
    unawaited(_playExpirySound());
    unawaited(
      haptics.perform(HapticIntent.timerComplete).catchError((Object _) {}),
    );
  }

  /// Die Benachrichtigung kommt im Vordergrund ohne Ton. Scheitert der gewählte
  /// Ton (etwa ohne Audio-Session während eines Anrufs), ertönt der iOS-Standardton.
  Future<void> _playExpirySound() async {
    final selected = soundId;
    try {
      await alerts.playSound(selected);
    } catch (_) {
      if (_ended || !_foreground || selected == RestTimerSound.systemId) {
        return;
      }
      await alerts.playSound(RestTimerSound.systemId).catchError((Object _) {});
    }
  }

  Future<void> _enqueueSchedule(RestTimerState timer) {
    return _enqueueNotification(() async {
      // Eine neuere Änderung hat diese Planung bereits überholt.
      if (_ended || _state.generation != timer.generation) return;
      if (_state.phase != RestTimerPhase.running) return;
      if (!await _notificationsAllowed()) return;
      await notifications.schedule(
        workoutId: workoutId,
        generation: timer.generation,
        targetAtUtc: timer.targetAtUtc!,
        soundId: soundId,
      );
    });
  }

  Future<void> _enqueueCancel() {
    return _enqueueNotification(() => notifications.cancel(workoutId));
  }

  /// Benachrichtigungen laufen strikt nacheinander, damit ein Stopp nicht von
  /// einer noch ausstehenden Planung überholt wird.
  Future<void> _enqueueNotification(Future<void> Function() action) {
    final next = _notificationQueue.then((_) async {
      try {
        await action();
      } catch (_) {
        // Benachrichtigungen sind optional; der In-App-Timer bleibt gültig.
      }
    });
    _notificationQueue = next;
    return next;
  }

  Future<bool> _notificationsAllowed() async {
    var granted = _permissionGranted;
    if (granted == null) {
      try {
        granted = await notifications.requestPermission();
      } catch (_) {
        granted = false;
      }
      _permissionGranted = granted;
    }
    final unavailable = !granted;
    if (_notificationsUnavailable != unavailable) {
      _notificationsUnavailable = unavailable;
      notifyListeners();
    }
    return granted;
  }
}
