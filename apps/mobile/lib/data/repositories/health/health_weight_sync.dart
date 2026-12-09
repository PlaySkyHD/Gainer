import 'dart:async';

import 'package:flutter/widgets.dart';

import '../../../domain/models/training/training_schedule.dart' show LocalDay;
import '../../services/local/local_database.dart';
import '../../services/platform/platform_ports.dart';
import '../body/body_repository.dart';
import 'health_activity_importer.dart' show HealthImportAuthorizationFlag;

/// Schalter „Gewicht automatisch übernehmen“; je Installation gespeichert.
abstract interface class HealthWeightAutoImportSetting {
  /// Standard ist an, solange der Nutzer nichts gewählt hat.
  Future<bool> isEnabled();
  Future<void> setEnabled(bool enabled);
}

/// Schalter in den Installations-Metadaten: gilt wie die HealthKit-Rechte
/// für die App auf diesem Gerät, nicht je Konto.
class InstallationHealthWeightAutoImportSetting
    implements HealthWeightAutoImportSetting {
  InstallationHealthWeightAutoImportSetting(this.database);

  static const key = 'health-weight-auto-import';

  final LocalDatabase database;

  @override
  Future<bool> isEnabled() async {
    final row = await (database.select(
      database.installationMetadata,
    )..where((table) => table.key.equals(key))).getSingleOrNull();
    return row?.value != 'false';
  }

  @override
  Future<void> setEnabled(bool enabled) => database
      .into(database.installationMetadata)
      .insertOnConflictUpdate(
        InstallationMetadataCompanion.insert(key: key, value: '$enabled'),
      );
}

/// Übernimmt Gewichtsmessungen aus Apple Health (etwa von einer Waage)
/// automatisch in die Check-ins: nach dem ersten vollständigen Pull beim
/// Öffnen des Kontos und nach jeder Rückkehr in die App ([onPullCompleted]).
/// Laden Kalender oder Körper-Tab ([runIfDue]), läuft nur dann ein Lauf, wenn
/// in dieser Vordergrundphase noch keiner Apple Health gelesen hat, etwa weil
/// die Freigabe erst danach kam. Sonst läse jeder Sync 90 Tage neu.
///
/// Jeder Lauf setzt einen vollständigen Pull in der aktuellen
/// Vordergrundphase voraus: Erst dann kennt die App die Check-ins anderer
/// Geräte und des KI-Assistenten, und „Eingabe behalten“ gilt auch für sie.
/// Ein lokal angelegter Check-in würde sonst beim Pull einen von Hand
/// eingegebenen Server-Check-in desselben Tages überschreiben. Ohne Pull
/// übernimmt der Lauf nichts; der nächste Auslöser versucht es erneut.
///
/// Gelesen werden die letzten [recentDays] Tage einschließlich heute; je
/// lokalem Tag gilt die jüngste Messung fremder Quellen, eigene Gainer-Proben
/// nie. Die Konfliktregel („Eingabe behalten“) und das Proben-Ledger liegen in
/// [BodyRepository.autoImportHealthWeights]. Ein Lauf auf einmal; weitere
/// Auslöser schließen sich dem laufenden an.
///
/// Ein Lauf schreibt nur, solange seine Vordergrundphase gilt: Verlässt der
/// Nutzer die App währenddessen, endet er ohne weitere Check-ins, und der
/// Pull der neuen Phase startet danach einen eigenen.
///
/// Fragt nie selbst nach Berechtigungen: Ein Lauf startet erst, wenn der
/// Gewicht-Lesezugriff auf diesem Gerät schon einmal nach einer Nutzeraktion
/// angefragt wurde ([authorizationFlag]) und der Schalter an ist. Fehler
/// werden still übersprungen; der nächste Auslöser versucht es erneut.
class HealthWeightSync {
  HealthWeightSync({
    required this.platform,
    required this.body,
    required this.authorizationFlag,
    required this.setting,
    DateTime Function()? clock,
    bool Function()? isActive,
  }) : _clock = clock ?? DateTime.now,
       _isActive = isActive ?? _always;

  /// Kalendertage je Lauf, heute eingeschlossen.
  static const recentDays = 90;

  final HealthPlatform platform;
  final BodyRepository body;
  final HealthImportAuthorizationFlag authorizationFlag;
  final HealthWeightAutoImportSetting setting;
  final DateTime Function() _clock;
  final bool Function() _isActive;

  final _changes = ValueNotifier<int>(0);
  Future<int>? _running;

  /// Vordergrundphase, in der [_running] begann.
  int _runningPhase = 0;

  /// Lauf der aktuellen Phase, der auf einen alten [_running] wartet.
  Future<int>? _followUp;

  /// Vordergrundphase, in der zuletzt ein Lauf Apple Health gelesen hat.
  int? _readPhase;
  AppLifecycleListener? _lifecycle;
  bool _activated = false;
  bool _disposed = false;

  /// Ein vollständiger Pull, der in der aktuellen Vordergrundphase begann,
  /// ist abgeschlossen.
  bool _pulled = false;

  /// Zählt die Vordergrundphasen; jedes Verlassen der App beginnt eine neue.
  int _phase = 0;

  /// Der Nutzer hat den Schalter gerade ausgeschaltet; gilt sofort, auch
  /// bevor der Schalter gespeichert ist.
  bool _switchedOff = false;

  static bool _always() => true;

  bool get _canRun => !_disposed && _isActive();

  bool get _canWrite => _canRun && !_switchedOff;

  /// Meldet jeden Lauf, der mindestens einen Check-in angelegt oder geändert
  /// hat; Kalender und Körper-Tab laden dann neu.
  Listenable get changes => _changes;

  /// Ob der Schalter „Gewicht automatisch übernehmen“ an ist.
  Future<bool> get enabled => setting.isEnabled();

  /// Ob der Gewicht-Lesezugriff schon einmal angefragt wurde.
  Future<bool> get accessRequested => authorizationFlag.wasRequested();

  /// Beendet beim Verlassen der App die Vordergrundphase: Nach der Rückkehr
  /// wartet die Übernahme wieder auf einen vollständigen Pull.
  void activate() {
    if (_disposed || _activated) return;
    _activated = true;
    _lifecycle = AppLifecycleListener(onHide: _endForegroundPhase);
  }

  void _endForegroundPhase() {
    _phase++;
    _pulled = false;
  }

  /// Die aktuelle Vordergrundphase. Ein Sync merkt sie sich bei seinem Start
  /// und gibt sie an [onPullCompleted] weiter.
  int get foregroundPhase => _phase;

  /// Meldet einen vollständigen Pull, der in [startedInPhase] begann. Der
  /// erste der aktuellen Vordergrundphase startet einen Lauf; weitere (etwa
  /// nach jeder lokalen Änderung) nicht, damit Apple Health nicht bei jedem
  /// Sync gelesen wird. Ein Pull, der vor dem Verlassen der App begann und
  /// erst danach endet, zählt nicht: Er kennt die Änderungen anderer Geräte
  /// während der Abwesenheit nicht.
  Future<int> onPullCompleted(int startedInPhase) {
    if (_disposed || _pulled || startedInPhase != _phase) {
      return Future.value(0);
    }
    _pulled = true;
    return run();
  }

  /// Ein Lauf; liefert die Zahl geänderter Check-ins. Läuft schon einer der
  /// aktuellen Vordergrundphase, liefert dies dessen Ergebnis. Einer aus einer
  /// früheren Phase schreibt nichts mehr; nach ihm folgt ein eigener Lauf.
  /// Wirft nie.
  Future<int> run() {
    final running = _running;
    if (running == null) return _start();
    if (_runningPhase == _phase) return running;
    return _followUp ??= running.then((_) {
      _followUp = null;
      return run();
    });
  }

  /// Wie [run], aber nur, wenn in der aktuellen Vordergrundphase noch kein
  /// Lauf Apple Health gelesen hat. Für das Laden von Kalender und Körper-Tab,
  /// das nach jedem Sync folgt.
  Future<int> runIfDue() {
    if (_readPhase == _phase && _running == null) return Future.value(0);
    return run();
  }

  Future<int> _start() {
    final phase = _phase;
    final next = _run(phase);
    _running = next;
    _runningPhase = phase;
    return next.whenComplete(() {
      if (identical(_running, next)) _running = null;
    });
  }

  /// Schaltet die Übernahme um. Einschalten ist eine Nutzeraktion: Gainer
  /// fragt dann den Gewicht-Lesezugriff an (HealthKit zeigt den Dialog nur
  /// für noch nicht entschiedene Typen) und übernimmt sofort.
  Future<int> setEnabled(bool value) async {
    final switchedOff = _switchedOff;
    _switchedOff = !value;
    try {
      await setting.setEnabled(value);
    } on Object {
      // Der gespeicherte und angezeigte Wert gilt weiter.
      _switchedOff = switchedOff;
      rethrow;
    }
    if (!value || !_canRun) return 0;
    try {
      if (!await platform.isAvailable()) return 0;
      await platform.requestBodyMassReadAuthorization();
      await authorizationFlag.markRequested();
    } on Object {
      // Ohne beantworteten Dialog nichts lesen; der Schalter bleibt an.
      return 0;
    }
    return run();
  }

  Future<void> dispose() async {
    _disposed = true;
    _lifecycle?.dispose();
    _lifecycle = null;
    await _running;
    // [changes] bleibt bestehen: Zuhörer wie das Körper-ViewModel melden sich
    // erst bei ihrem eigenen dispose ab, das auch danach laufen kann.
  }

  /// Ob ein Lauf aus [phase] noch schreiben darf.
  bool _current(int phase) => _canWrite && _pulled && _phase == phase;

  Future<int> _run(int phase) async {
    if (!_current(phase)) return 0;
    try {
      // Automatische Läufe fragen nie selbst an.
      if (!await setting.isEnabled() ||
          !await authorizationFlag.wasRequested() ||
          !await platform.isAvailable()) {
        return 0;
      }
    } on Object {
      return 0;
    }
    var changed = 0;
    try {
      final days = await _latestForeignByDay();
      _readPhase = phase;
      // Ein ausgeschalteter Schalter oder das Verlassen der App beendet auch
      // einen laufenden Lauf, vor jedem einzelnen Check-in.
      if (_current(phase) && await setting.isEnabled()) {
        changed = await body.autoImportHealthWeights(
          days,
          sessionGuard: () => _current(phase),
        );
      }
    } on Object {
      // Ohne Zugriff oder bei gesperrtem Gerät: der nächste Lauf liest neu.
    }
    if (changed > 0 && !_disposed) _changes.value++;
    return changed;
  }

  /// Jüngste fremde Messung je lokalem Tag und alle fremden Werte des Tages
  /// (gerundet), ältester Tag zuerst.
  Future<List<HealthWeightCandidate>> _latestForeignByDay() async {
    final now = _clock();
    final from = LocalDay.of(now).addDays(1 - recentDays).toDateTime();
    final fromUtc = from.toUtc();
    final toUtc = now.toUtc();
    final samples = await platform.readBodyMassSamples(
      fromUtc: fromUtc,
      toUtc: toUtc,
    );
    final foreign = [
      for (final sample in samples)
        if (!sample.isFromGainer &&
            sample.weightKilograms.isFinite &&
            sample.weightKilograms > 0 &&
            !sample.measuredAtUtc.toUtc().isBefore(fromUtc) &&
            !sample.measuredAtUtc.toUtc().isAfter(toUtc))
          sample,
    ]..sort((a, b) => a.measuredAtUtc.compareTo(b.measuredAtUtc));
    final days = <String, HealthWeightCandidate>{};
    for (final sample in foreign) {
      final localDate = LocalDay.of(sample.measuredAtUtc.toLocal()).toIso();
      final value = BodyRepository.healthWeightKey(sample.weightKilograms);
      days[localDate] = (
        probeId: sample.uuid,
        localDate: localDate,
        weightKg: sample.weightKilograms,
        healthValuesOfDay: {...?days[localDate]?.healthValuesOfDay, value},
      );
    }
    return days.values.toList()
      ..sort((a, b) => a.localDate.compareTo(b.localDate));
  }
}
