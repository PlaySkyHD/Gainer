import 'dart:async';

import 'package:flutter/cupertino.dart';

import '../../../data/services/platform/platform_ports.dart';
import '../../../data/services/platform/watch_platform.dart';

/// Aktueller Puls im Kopf des laufenden Trainings, etwa „♥ 128 bpm“. Liest
/// im Vordergrund jede Sekunde den Status der Pulsquelle (Apple Watch oder
/// Gurt) ohne Messwerte und zeigt den Puls, solange die Quelle als verbunden
/// gilt. Die Uhr gilt mit ihrem Verbindungsstatus, weil ihre Werte bis zu
/// 60 s spät ankommen (#803, #804). Ein Gurt bleibt per Bluetooth verbunden,
/// auch wenn er ohne Hautkontakt nichts misst; sein Wert zählt deshalb nur
/// [maxAge] lang. Gespeichert wird hier nichts; die Aufzeichnung übernimmt
/// `WorkoutHeartRateRecorder`. Der Stil kommt vom umgebenden
/// `DefaultTextStyle`.
class WorkoutHeartRateText extends StatefulWidget {
  const WorkoutHeartRateText({
    required this.platform,
    this.pollInterval = const Duration(seconds: 1),
    this.maxAge = const Duration(seconds: 10),
    this.now = _systemNow,
    super.key,
  });

  final HeartRatePlatform platform;
  final Duration pollInterval;

  /// Höchstes Alter eines Gurtwerts.
  final Duration maxAge;
  final DateTime Function() now;

  /// Eine Sequenz jenseits aller Werte: Der Status kommt ohne Messwerte.
  static const statusOnly = 1 << 30;

  static DateTime _systemNow() => DateTime.now();

  @override
  State<WorkoutHeartRateText> createState() => _WorkoutHeartRateTextState();
}

class _WorkoutHeartRateTextState extends State<WorkoutHeartRateText> {
  Timer? _timer;
  bool _reading = false;
  int? _bpm;

  @override
  void initState() {
    super.initState();
    unawaited(_read());
    _timer = Timer.periodic(widget.pollInterval, (_) => unawaited(_read()));
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _read() async {
    final lifecycle = WidgetsBinding.instance.lifecycleState;
    if (_reading ||
        (lifecycle != null && lifecycle != AppLifecycleState.resumed)) {
      return;
    }
    _reading = true;
    int? bpm;
    try {
      bpm = _currentBpm(
        await widget.platform.readStatus(WorkoutHeartRateText.statusOnly),
      );
    } on Object {
      bpm = null;
    } finally {
      _reading = false;
    }
    if (mounted && bpm != _bpm) setState(() => _bpm = bpm);
  }

  int? _currentBpm(HeartRateStatus status) {
    if (status.connectionState != HeartRateConnectionState.connected) {
      return null;
    }
    if (status.sensorId == appleWatchSensorId) return status.latestBpm;
    final at = status.latestAtUtc;
    if (at == null ||
        widget.now().toUtc().difference(at.toUtc()) > widget.maxAge) {
      return null;
    }
    return status.latestBpm;
  }

  @override
  Widget build(BuildContext context) {
    final bpm = _bpm;
    if (bpm == null) return const SizedBox.shrink();
    final style = DefaultTextStyle.of(context).style;
    return Semantics(
      label: 'Puls $bpm Schläge pro Minute',
      excludeSemantics: true,
      child: Row(
        key: const ValueKey('workout-heart-rate'),
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            CupertinoIcons.heart_fill,
            size: (style.fontSize ?? 17) * 0.7,
            color: style.color,
          ),
          const SizedBox(width: 4),
          Text('$bpm bpm'),
        ],
      ),
    );
  }
}
