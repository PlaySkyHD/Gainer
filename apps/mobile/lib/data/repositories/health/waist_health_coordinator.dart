import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../domain/models/body/body_measurement.dart';
import '../../../domain/models/training/training_schedule.dart' show LocalDay;
import '../../services/local/local_database.dart';
import '../../services/platform/platform_ports.dart';
import '../body/body_measurement_repository.dart';
import 'health_authorization.dart';
import 'health_waist_sync.dart';

/// Was das Löschen einer Taille mit Gainers Wert in Apple Health macht.
enum HealthWaistDelete { ask, delete, keep }

/// Gemerkte Auswahl beim Löschen; je Installation gespeichert.
abstract interface class HealthWaistDeleteSetting {
  Future<HealthWaistDelete> read();
  Future<void> write(HealthWaistDelete choice);
}

class InstallationHealthWaistDeleteSetting implements HealthWaistDeleteSetting {
  InstallationHealthWaistDeleteSetting(this.database);

  static const key = 'health-waist-delete';

  final LocalDatabase database;

  /// Unbekannte Werte gelten als [HealthWaistDelete.ask].
  @override
  Future<HealthWaistDelete> read() async {
    final row = await (database.select(
      database.installationMetadata,
    )..where((table) => table.key.equals(key))).getSingleOrNull();
    return HealthWaistDelete.values.asNameMap()[row?.value] ??
        HealthWaistDelete.ask;
  }

  @override
  Future<void> write(HealthWaistDelete choice) => database
      .into(database.installationMetadata)
      .insertOnConflictUpdate(
        InstallationMetadataCompanion.insert(key: key, value: choice.name),
      );
}

/// Schreibt die in der App gesicherte Taille nach Apple Health und löscht
/// Gainers Wert dort (#1217). Zugriffe laufen nacheinander; Fehler blockieren
/// nie das Sichern in Gainer. Messungen anderer Quellen bleiben unberührt.
class WaistHealthCoordinator {
  WaistHealthCoordinator({
    required this.platform,
    required this.accountId,
    required this.authorization,
    required this.measurements,
    required this.deleteSetting,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  /// So lange wartet das Löschen auf die Antwort von Apple Health.
  static const lookupTimeout = Duration(seconds: 1);

  final HealthPlatform platform;
  final String accountId;
  final HealthAuthorization authorization;
  final BodyMeasurementRepository measurements;
  final HealthWaistDeleteSetting deleteSetting;
  final DateTime Function() _clock;

  Future<void> _queue = Future.value();

  /// Schreibt die eben gesicherte Taille von [localDate], wenn für den Tag
  /// keine fremde Messung vorliegt oder schon ein Gainer-Wert steht. Gilt
  /// [centimeters] inzwischen nicht mehr, schreibt es nichts. Wirft nie.
  Future<void> writeSaved(String localDate, double centimeters) =>
      _serialized(() async {
        try {
          await _write(localDate, centimeters);
        } on Object catch (error) {
          _logError(error);
        }
      });

  Future<void> _write(String localDate, double centimeters) async {
    if (!await authorization.request()) return;
    final samples = await _samplesOf(localDate);
    final day = LocalDay.parse(localDate);
    final hasForeign = samples.any(
      (sample) =>
          !sample.isFromGainer &&
          LocalDay.of(sample.measuredAtUtc.toLocal()).toIso() == localDate &&
          healthWaistCentimeters(sample.centimeters) != null,
    );
    if (hasForeign && !_hasOwn(samples, localDate)) return;
    final stored = await measurements.read(localDate);
    if (stored?[BodyMeasure.waist] != centimeters) return;
    final now = _clock();
    // Heute zählt der Speicherzeitpunkt, frühere Tage mittags.
    final measuredAt = LocalDay.of(now).toIso() == localDate
        ? now
        : DateTime(day.year, day.month, day.day, 12);
    await platform.writeWaist(
      centimeters: centimeters,
      measuredAtUtc: measuredAt.toUtc(),
      syncIdentifier: _syncIdentifier(localDate),
    );
  }

  /// Was beim Löschen der Taille von [localDate] gilt. Steht kein Gainer-Wert
  /// in Apple Health oder ist das nicht rechtzeitig zu erfahren, bleibt Apple
  /// Health unberührt ([HealthWaistDelete.keep]). Fragt nie nach
  /// Berechtigungen und wirft nie.
  Future<HealthWaistDelete> deletionOf(String localDate) async {
    final choice = await rememberedChoice();
    if (choice == HealthWaistDelete.keep) return choice;
    final stands = await _serialized(() => _ownValueStands(localDate))
        .timeout(lookupTimeout, onTimeout: () => false);
    return stands ? choice : HealthWaistDelete.keep;
  }

  Future<bool> _ownValueStands(String localDate) async {
    try {
      return await platform.isAvailable() &&
          _hasOwn(await _samplesOf(localDate), localDate);
    } on Object catch (error) {
      _logError(error);
      return false;
    }
  }

  /// Gemerkte Auswahl; unlesbar gilt sie als [HealthWaistDelete.ask].
  Future<HealthWaistDelete> rememberedChoice() async {
    try {
      return await deleteSetting.read();
    } on Object {
      return HealthWaistDelete.ask;
    }
  }

  /// Merkt sich die bestätigte Auswahl. Scheitert das, fragt die App wieder.
  Future<void> remember(HealthWaistDelete choice) async {
    try {
      await deleteSetting.write(choice);
    } on Object catch (error) {
      _logError(error);
    }
  }

  /// Löscht Gainers Wert von [localDate] in Apple Health; false bei einem
  /// Fehler.
  Future<bool> deleteOwnValue(String localDate) => _serialized(() async {
    try {
      await platform.deleteWaist(_syncIdentifier(localDate));
      return true;
    } on Object catch (error) {
      _logError(error);
      return false;
    }
  });

  /// Messungen um den lokalen Tag, höchstens bis jetzt: HealthKit lehnt ein
  /// Ende in der Zukunft ab. Zwei Tage Rand, weil Gainers Wert dieses Tages
  /// nach einem Zeitzonenwechsel auf einen Nachbartag fallen kann.
  Future<List<WaistSample>> _samplesOf(String localDate) async {
    final day = LocalDay.parse(localDate);
    final from = day.addDays(-2).toDateTime();
    final to = day.addDays(3).toDateTime();
    final now = _clock();
    final end = to.isAfter(now) ? now : to;
    if (!end.isAfter(from)) return const [];
    return platform.readWaistSamples(fromUtc: from.toUtc(), toUtc: end.toUtc());
  }

  bool _hasOwn(List<WaistSample> samples, String localDate) => samples.any(
    (sample) => sample.syncIdentifier == _syncIdentifier(localDate),
  );

  String _syncIdentifier(String localDate) =>
      '$checkInSyncPrefix$accountId-$localDate-waist';

  Future<R> _serialized<R>(Future<R> Function() action) {
    final result = _queue.then((_) => action());
    _queue = result.then((_) {}, onError: (_) {});
    return result;
  }

  static void _logError(Object error) {
    if (kDebugMode) debugPrint('Apple Health (Taille): $error');
  }
}
