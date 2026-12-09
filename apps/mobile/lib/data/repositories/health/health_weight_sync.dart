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
/// automatisch in die Check-ins: beim Öffnen des Kontos ([activate]), bei
/// jeder Rückkehr in die App und wenn Kalender oder Körper-Tab laden ([run]).
///
/// Gelesen werden die letzten [recentDays] Tage einschließlich heute; je
/// lokalem Tag gilt die jüngste Messung fremder Quellen, eigene Gainer-Proben
/// nie. Die Konfliktregel („Eingabe behalten“) und das Proben-Ledger liegen in
/// [BodyRepository.autoImportHealthWeight]. Ein Lauf auf einmal; weitere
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

  static bool _always() => true;

  bool get _canRun => !_disposed && _isActive();

  /// Meldet jeden Lauf, der mindestens einen Check-in angelegt oder geändert
  /// hat; Kalender und Körper-Tab laden dann neu.
  Listenable get changes => _changes;

  /// Ob der Schalter „Gewicht automatisch übernehmen“ an ist.
  Future<bool> get enabled => setting.isEnabled();

  /// Ob der Gewicht-Lesezugriff schon einmal angefragt wurde.
  Future<bool> get accessRequested => authorizationFlag.wasRequested();

  /// Startet den ersten Lauf und danach einen bei jeder Rückkehr in die App.
  void activate() {
    if (_disposed || _activated) return;
    _activated = true;
    _lifecycle = AppLifecycleListener(onResume: () => unawaited(run()));
    unawaited(run());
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
    if (!_canRun) return 0;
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
      for (final day in await _latestForeignByDay()) {
        if (!_canRun) break;
        if (await _importDay(day)) changed++;
      }
    } on Object {
      // Ohne Zugriff oder bei gesperrtem Gerät: der nächste Lauf liest neu.
    }
    if (changed > 0 && !_disposed) _changes.value++;
    return changed;
  }

  /// Jüngste fremde Messung je lokalem Tag und alle fremden Werte des Tages
  /// (gerundet), ältester Tag zuerst.
  Future<List<_Day>> _latestForeignByDay() async {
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
    final days = <String, _Day>{};
    for (final sample in foreign) {
      final localDate = LocalDay.of(sample.measuredAtUtc.toLocal()).toIso();
      final value = BodyRepository.healthWeightKey(sample.weightKilograms);
      days[localDate] = (
        localDate: localDate,
        latest: sample,
        values: {...?days[localDate]?.values, value},
      );
    }
    return days.values.toList()
      ..sort((a, b) => a.localDate.compareTo(b.localDate));
  }

  /// Übernimmt die jüngste Messung eines Tages; true, wenn sich der Check-in
  /// geändert hat. Ein Fehler betrifft nur diesen Tag.
  Future<bool> _importDay(_Day day) async {
    try {
      final result = await body.autoImportHealthWeight(
        probeId: day.latest.uuid,
        localDate: day.localDate,
        weightKg: day.latest.weightKilograms,
        healthValuesOfDay: day.values,
        sessionGuard: () => _canRun,
      );
      return result.status == HealthCheckInCommitStatus.imported;
    } on Object {
      return false;
    }
  }
}

typedef _Day = ({String localDate, BodyMassSample latest, Set<double> values});
