import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../domain/models/training/workout_input.dart';
import '../../core/components/gainer_haptics.dart';

/// Stoppuhr eines Satzes auf Zeit (#1189). Sie zählt hoch, meldet einmal das
/// erreichte Ziel und lebt nur, solange ihr Sheet offen ist. Gerechnet wird mit
/// der Uhrzeit, damit die Zeit auch nach dem Hintergrund stimmt.
class SetStopwatchController extends ChangeNotifier {
  SetStopwatchController({
    this.targetSeconds,
    DateTime Function()? clock,
    Future<void> Function()? onTarget,
  }) : _clock = clock ?? DateTime.now,
       _onTarget = onTarget ?? GainerHaptics.success;

  /// Zieldauer in Sekunden; ohne sie zählt die Uhr nur.
  final int? targetSeconds;
  final DateTime Function() _clock;
  final Future<void> Function() _onTarget;

  Duration _before = Duration.zero;
  DateTime? _startedAt;
  bool _signalled = false;
  Timer? _ticker;

  bool get isRunning => _startedAt != null;

  /// Volle vergangene Sekunden, höchstens [maxSetDurationSeconds].
  int get elapsedSeconds =>
      _elapsed.inSeconds.clamp(0, maxSetDurationSeconds).toInt();

  bool get isTargetReached {
    final target = targetSeconds;
    return target != null && elapsedSeconds >= target;
  }

  Duration get _elapsed {
    final startedAt = _startedAt;
    if (startedAt == null) return _before;
    final running = _clock().difference(startedAt);
    // Eine zurückgestellte Uhr nimmt keine Zeit weg.
    return running.isNegative ? _before : _before + running;
  }

  void start() {
    if (isRunning) return;
    _startedAt = _clock();
    _ticker = Timer.periodic(const Duration(milliseconds: 250), (_) => tick());
    notifyListeners();
  }

  void pause() {
    if (!isRunning) return;
    _before = _elapsed;
    _startedAt = null;
    _ticker?.cancel();
    _ticker = null;
    notifyListeners();
  }

  /// Prüft das Ziel; läuft viermal je Sekunde und ist für Tests sichtbar.
  @visibleForTesting
  void tick() {
    if (isTargetReached && !_signalled) {
      _signalled = true;
      unawaited(_onTarget().catchError((Object _) {}));
    }
    notifyListeners();
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }
}
