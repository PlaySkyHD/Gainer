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
/// Öffnen des Kontos und nach jeder Rückkehr in die App ([onPullCompleted])
/// sowie wenn Kalender oder Körper-Tab laden ([run]).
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

  /// Ein Lauf; liefert die Zahl geänderter Check-ins. Läuft schon einer,
  /// liefert dies dessen Ergebnis. Wirft nie.
  Future<int> run() {
    final running = _running;
    if (running != null) return running;
    final next = _run();
    _running = next;
    return next.whenComplete(() {
      if (identical(_running, next)) _running = null;
    });
  }

  /// Schaltet die Übernahme um. Einschalten ist eine Nutzeraktion: Gainer
  /// fragt dann den Gewicht-Lesezugriff an (HealthKit zeigt den Dialog nur
  /// für noch nicht entschiedene Typen) und übernimmt sofort.
  Future<int> setEnabled(bool value) async {
    _switchedOff = !value;
    await setting.setEnabled(value);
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

  Future<int> _run() async {
    if (!_canWrite || !_pulled) return 0;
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
      // Ein ausgeschalteter Schalter beendet auch einen laufenden Lauf.
      if (_canWrite && await setting.isEnabled()) {
        changed = await body.autoImportHealthWeights(
          days,
          sessionGuard: () => _canWrite,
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
