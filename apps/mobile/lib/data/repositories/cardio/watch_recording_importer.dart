import 'dart:async';
import 'dart:convert';

import 'package:flutter/widgets.dart';

import '../../../domain/models/cardio/watch_recording.dart';
import '../../services/platform/watch_platform.dart';
import '../../services/platform/watch_recording_platform.dart';
import 'cardio_repository.dart';

/// Legt Aufzeichnungen der Apple Watch (#845) als Cardio-Einheiten an: beim
/// Start, bei jeder Rückkehr in die App und nach dem Empfang. Eine bekannte
/// oder gelöschte Einheit wird nur bestätigt, eine unlesbare bleibt liegen.
/// Übernommene IDs merkt sich das Konto wie der Health-Import, damit auch eine
/// vor dem Sync gelöschte Einheit bei erneuter Zustellung nicht zurückkommt.
class WatchRecordingImporter {
  WatchRecordingImporter({
    required this.platform,
    required this.cardio,
    this.onImported,
    bool Function()? isActive,
  }) : _isActive = isActive ?? _always;

  final WatchRecordingPlatform platform;
  final CardioRepository cardio;

  /// Nach jeder neu angelegten Einheit (automatisches Sichern in Apple
  /// Health, ohne Berechtigungsanfrage).
  final Future<void> Function()? onImported;
  final bool Function() _isActive;

  Future<int>? _running;
  bool _again = false;
  StreamSubscription<void>? _available;
  AppLifecycleListener? _lifecycle;
  bool _activated = false;
  bool _disposed = false;

  static bool _always() => true;

  static String importedKey(String id) =>
      'watch-recording:imported:${id.toLowerCase()}';

  bool get _canRun => !_disposed && _isActive();

  void activate() {
    if (_disposed || _activated) return;
    _activated = true;
    _available = platform.recordingsAvailable.listen((_) => unawaited(run()));
    _lifecycle = AppLifecycleListener(onResume: () => unawaited(run()));
    unawaited(run());
  }

  /// Ein Lauf; läuft schon einer, merkt er einen Nachlauf vor (eine Datei kann
  /// nach dessen Lesen angekommen sein) und liefert dessen Ergebnis: die Zahl
  /// neu angelegter Einheiten. Wirft nie; der nächste Auslöser versucht es
  /// erneut.
  Future<int> run() {
    final running = _running;
    if (running != null) {
      _again = true;
      return running;
    }
    final next = _runUntilSettled();
    _running = next;
    return next.whenComplete(() {
      if (identical(_running, next)) _running = null;
    });
  }

  Future<int> _runUntilSettled() async {
    var imported = 0;
    do {
      _again = false;
      imported += await _run().catchError((Object _) => 0);
    } while (_again && _canRun);
    return imported;
  }

  Future<void> dispose() async {
    _disposed = true;
    await _available?.cancel();
    _available = null;
    _lifecycle?.dispose();
    _lifecycle = null;
    await _running;
  }

  Future<int> _run() async {
    if (!_canRun) return 0;
    var imported = 0;
    for (final json in await platform.takeRecordings()) {
      if (!_canRun) break;
      try {
        if (await _import(json)) imported++;
      } on Object {
        // Diese Datei bleibt im Eingang; die übrigen laufen weiter.
      }
    }
    return imported;
  }

  /// True, wenn eine Einheit neu entstand.
  Future<bool> _import(String json) async {
    final Object? decoded;
    try {
      decoded = jsonDecode(json);
    } on FormatException {
      return false;
    }
    final id = WatchRecording.idOf(decoded);
    if (id == null) return false;
    if (await _isKnown(id)) {
      await platform.confirm(id);
      return false;
    }
    final recording = WatchRecording.tryParse(decoded);
    if (recording == null) return false;
    final (:saved, :track) = recording.toSession(
      sensorName: appleWatchSensorName,
    );
    try {
      await cardio.saveFinished(saved, track: track);
    } on CardioSessionExistsException {
      await platform.confirm(id);
      return false;
    }
    await cardio.store.writeSyncMetadata(importedKey(id), true);
    await platform.confirm(id);
    final callback = onImported;
    if (callback != null) {
      unawaited(Future<void>.sync(callback).catchError((Object _) {}));
    }
    return true;
  }

  Future<bool> _isKnown(String id) async =>
      await cardio.hasSession(id) ||
      await cardio.store.hasTombstone('CardioSession', id) ||
      await cardio.store.readSyncMetadata(importedKey(id)) == true;
}
