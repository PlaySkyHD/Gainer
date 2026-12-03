import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../domain/models/timer/rest_timer_state.dart';
import '../../core/components/gainer_haptics.dart';

/// Countdown eines Mobilitätseintrags. Er nutzt die Zustandslogik des
/// Pausentimers ([RestTimerState]), aber ohne dessen Speicher,
/// Benachrichtigung und Live Activity: Er lebt nur, solange sein Sheet offen
/// ist, und ändert den Pausentimer des Trainings nicht.
///
/// Bei „je Seite“ laufen zwei Phasen gleicher Dauer; beim Seitenwechsel gibt
/// es eine Haptik und die zweite Phase startet von selbst.
class MobilityTimerController extends ChangeNotifier {
  MobilityTimerController({
    required this.durationSeconds,
    required this.perSide,
    DateTime Function()? clock,
    Future<void> Function()? onSideSwitch,
    Future<void> Function()? onFinished,
  }) : _clock = clock ?? DateTime.now,
       _onSideSwitch = onSideSwitch ?? GainerHaptics.confirm,
       _onFinished = onFinished ?? GainerHaptics.success {
    _state = _readyState();
  }

  /// Dauer einer Phase in Sekunden (bei „je Seite“ je Seite).
  final int durationSeconds;
  final bool perSide;
  final DateTime Function() _clock;
  final Future<void> Function() _onSideSwitch;
  final Future<void> Function() _onFinished;

  late RestTimerState _state;
  int _side = 1;
  Timer? _ticker;
  bool _disposed = false;

  /// Anzahl der Phasen: zwei bei „je Seite“, sonst eine.
  int get phaseCount => perSide ? 2 : 1;

  /// Laufende Phase, ab 1.
  int get currentPhase => _side;

  /// Zustand der laufenden Phase, z. B. für den Knopf ⏸/▶.
  RestTimerPhase get phase => _state.phase;

  bool get isRunning => _state.phase == RestTimerPhase.running;

  /// Alle Phasen sind abgelaufen.
  bool get isFinished => _state.phase == RestTimerPhase.expired;

  int get remainingSeconds => _state.remainingSecondsAt(_clock());

  /// Anteil der Restzeit der laufenden Phase, 0 bis 1, für die Segmentskala.
  double get progress =>
      (remainingSeconds / durationSeconds).clamp(0, 1).toDouble();

  /// Beschriftung der Phase, z. B. „Seite 1 von 2“; null ohne Seiten.
  String? get phaseLabel => perSide ? 'Seite $_side von $phaseCount' : null;

  /// Startet, setzt nach einer Pause fort oder beginnt nach dem Ende neu.
  void start() {
    if (_disposed || isRunning) return;
    if (isFinished) {
      _side = 1;
      _state = _readyState();
    }
    _state = _state.start(now: _clock());
    _syncTicker();
    notifyListeners();
  }

  /// Hält an und behält die Restzeit.
  void pause() {
    if (_disposed || !isRunning) return;
    _state = _state.stop(now: _clock());
    if (isFinished) {
      _completePhase();
      return;
    }
    _syncTicker();
    notifyListeners();
  }

  /// Prüft den Ablauf; läuft jede Sekunde und ist für Tests sichtbar.
  @visibleForTesting
  void tick() {
    if (_disposed || !isRunning) return;
    final now = _clock();
    if (_state.isExpiredAt(now)) {
      _state = _state.expire(now: now);
      _completePhase();
      return;
    }
    notifyListeners();
  }

  /// Ende einer Phase: zur nächsten Seite wechseln oder fertig.
  void _completePhase() {
    if (_side < phaseCount) {
      _side++;
      unawaited(_onSideSwitch().catchError((Object _) {}));
      // Die zweite Seite beginnt, wo die erste endete, nicht erst beim Tick.
      _state = _readyState().start(now: _state.targetAtUtc ?? _clock());
    } else {
      unawaited(_onFinished().catchError((Object _) {}));
    }
    _syncTicker();
    notifyListeners();
  }

  RestTimerState _readyState() => RestTimerState.ready(
    workoutId: 'mobility',
    baseDurationSeconds: durationSeconds.clamp(
      restTimerMinSeconds,
      restTimerMaxSeconds,
    ),
  );

  void _syncTicker() {
    if (isRunning && _ticker == null) {
      _ticker = Timer.periodic(
        const Duration(milliseconds: 250),
        (_) => tick(),
      );
    } else if (!isRunning) {
      _ticker?.cancel();
      _ticker = null;
    }
  }

  @override
  void notifyListeners() {
    if (_disposed) return;
    super.notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _ticker?.cancel();
    _ticker = null;
    super.dispose();
  }
}
