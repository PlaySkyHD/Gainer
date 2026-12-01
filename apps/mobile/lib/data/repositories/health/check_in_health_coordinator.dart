import 'package:flutter/foundation.dart';

import '../../../domain/models/body/body_tracking.dart';
import '../../../domain/models/training/training_schedule.dart';
import '../../services/platform/platform_ports.dart';

/// Körperfett (Prozent) und Magermasse (kg) eines Tages; null ohne Messung.
typedef DailyBodyComposition = ({
  double? bodyFatPercent,
  double? leanBodyMassKg,
});

/// Health-Werte für einen Check-in-Tag. Leere Werte heißen „keine Daten oder
/// kein Zugriff“; HealthKit verrät keine Lese-Berechtigung.
class CheckInHealthSnapshot {
  const CheckInHealthSnapshot({
    this.weightKg,
    this.weightChecked = false,
    this.hasForeignWeight = false,
    this.steps,
    this.sleep,
    this.sleepChecked = false,
  });

  static const empty = CheckInHealthSnapshot();

  /// Jüngster Gewichtswert des Tages (beliebige Quelle).
  final double? weightKg;

  /// Das Lesen des Gewichts war erfolgreich; nur dann wird später geschrieben.
  final bool weightChecked;

  /// Für den Tag liegt eine Probe einer anderen Quelle als Gainer vor.
  final bool hasForeignWeight;

  final int? steps;
  final HealthSleepWindow? sleep;
  final bool sleepChecked;

  bool get hasForeignSleep => sleep != null && !sleep!.fromGainer;
}

/// Liest Gewicht, Schritte und Schlaf für den Check-in und schreibt Gewicht und
/// Schlaf nach Apple Health zurück. Fehler blockieren nie das Speichern.
class CheckInHealthCoordinator {
  CheckInHealthCoordinator({
    required this.platform,
    required this.accountId,
    DateTime Function()? clock,
    void Function(Object error)? onError,
  }) : _clock = clock ?? DateTime.now,
       _onError = onError ?? _logError;

  final HealthPlatform platform;
  final String accountId;
  final DateTime Function() _clock;
  final void Function(Object error) _onError;

  /// Tag: lokale Mitternacht bis Mitternacht, heute höchstens bis jetzt.
  /// HealthKit lehnt ein Ende in der Zukunft ab.
  ({DateTime from, DateTime to})? dayWindow(String localDate) {
    final day = DateTime.parse(localDate);
    return _capped(
      DateTime(day.year, day.month, day.day),
      DateTime(day.year, day.month, day.day + 1),
    );
  }

  /// Nacht zum Check-in-Tag: 18:00 des Vortags bis 14:00 des Tags (lokal).
  ({DateTime from, DateTime to})? nightWindow(String localDate) {
    final day = DateTime.parse(localDate);
    return _capped(
      DateTime(day.year, day.month, day.day - 1, 18),
      DateTime(day.year, day.month, day.day, 14),
    );
  }

  ({DateTime from, DateTime to})? _capped(DateTime from, DateTime to) {
    final now = _clock();
    final end = to.isAfter(now) ? now : to;
    if (!end.isAfter(from)) return null;
    return (from: from.toUtc(), to: end.toUtc());
  }

  /// Schritte eines Tages (heute bis jetzt) ohne Berechtigungsdialog. Den
  /// Zugriff fragt nur der Check-in an; ohne ihn, ohne Daten oder bei Fehlern
  /// null. Wirft nie.
  Future<int?> readSteps(String localDate) async {
    final day = dayWindow(localDate);
    if (day == null) return null;
    try {
      if (!await platform.isAvailable()) return null;
      final count = await platform.readStepCount(
        fromUtc: day.from,
        toUtc: day.to,
      );
      return count != null && count > 0 ? count : null;
    } catch (error) {
      _onError(error);
      return null;
    }
  }

  /// Körperfett und Magermasse je Kalendertag (lokal, `JJJJ-MM-TT`) von
  /// [fromLocalDate] bis [toLocalDate], heute bis jetzt. Wie beim Gewicht gilt
  /// je Tag und Messgröße die jüngste Probe; unplausible Werte zählen nicht.
  /// Werte sind auf zwei Nachkommastellen gerundet, wie der Server sie
  /// speichert. Fragt keine Berechtigung an (die fragt der Check-in); ohne
  /// Zugriff oder Daten leer, bei Fehlern null. Wirft nie.
  Future<Map<String, DailyBodyComposition>?> readBodyComposition({
    required String fromLocalDate,
    required String toLocalDate,
  }) async {
    final window = _capped(
      LocalDay.parse(fromLocalDate).toDateTime(),
      LocalDay.parse(toLocalDate).addDays(1).toDateTime(),
    );
    if (window == null) return const {};
    try {
      if (!await platform.isAvailable()) return const {};
      final samples = await platform.readBodyCompositionSamples(
        fromUtc: window.from,
        toUtc: window.to,
      );
      final latest = <(String, BodyCompositionMetric), BodyCompositionSample>{};
      for (final sample in samples) {
        if (sample.measuredAtUtc.isBefore(window.from) ||
            !sample.measuredAtUtc.isBefore(window.to) ||
            !_plausible(sample)) {
          continue;
        }
        final key = (
          LocalDay.of(sample.measuredAtUtc.toLocal()).toIso(),
          sample.metric,
        );
        final current = latest[key];
        if (current == null ||
            !sample.measuredAtUtc.isBefore(current.measuredAtUtc)) {
          latest[key] = sample;
        }
      }
      final result = <String, DailyBodyComposition>{};
      for (final MapEntry(key: (day, metric), value: sample)
          in latest.entries) {
        final prior =
            result[day] ?? (bodyFatPercent: null, leanBodyMassKg: null);
        final value = _twoDecimals(sample.value);
        result[day] = switch (metric) {
          BodyCompositionMetric.bodyFatPercent => (
            bodyFatPercent: value,
            leanBodyMassKg: prior.leanBodyMassKg,
          ),
          BodyCompositionMetric.leanBodyMassKg => (
            bodyFatPercent: prior.bodyFatPercent,
            leanBodyMassKg: value,
          ),
        };
      }
      return result;
    } catch (error) {
      _onError(error);
      return null;
    }
  }

  static bool _plausible(BodyCompositionSample sample) {
    final value = _twoDecimals(sample.value);
    return switch (sample.metric) {
      BodyCompositionMetric.bodyFatPercent => isValidBodyFatPercent(value),
      BodyCompositionMetric.leanBodyMassKg => isValidLeanBodyMassKg(value),
    };
  }

  static double _twoDecimals(double value) =>
      value.isFinite ? (value * 100).roundToDouble() / 100 : value;

  /// Fragt die Berechtigung an und liest die Tageswerte; wirft nie.
  Future<CheckInHealthSnapshot> load(String localDate) async {
    try {
      if (!await platform.isAvailable()) return CheckInHealthSnapshot.empty;
      await platform.requestCheckInAuthorization();
    } catch (error) {
      _onError(error);
      return CheckInHealthSnapshot.empty;
    }
    final day = dayWindow(localDate);
    final night = nightWindow(localDate);

    final weight = day == null ? null : await _readWeight(day);
    final steps = day == null ? null : await _readDaySteps(day);
    final sleep = night == null ? null : await _readNightSleep(night);
    return CheckInHealthSnapshot(
      weightKg: weight?.kilograms,
      weightChecked: weight != null,
      hasForeignWeight: weight?.foreign ?? false,
      steps: steps,
      sleep: sleep?.window,
      sleepChecked: sleep != null,
    );
  }

  /// Gewicht des Tages; null, wenn das Lesen scheiterte (nicht geprüft).
  Future<({double? kilograms, bool foreign})?> _readWeight(
    ({DateTime from, DateTime to}) day,
  ) async {
    try {
      final samples = [
        for (final sample in await platform.readBodyMassSamples(
          fromUtc: day.from,
          toUtc: day.to,
        ))
          if (sample.weightKilograms.isFinite &&
              sample.weightKilograms > 0 &&
              !sample.measuredAtUtc.isBefore(day.from) &&
              sample.measuredAtUtc.isBefore(day.to))
            sample,
      ]..sort((a, b) => a.measuredAtUtc.compareTo(b.measuredAtUtc));
      return (
        kilograms: samples.isEmpty ? null : samples.last.weightKilograms,
        foreign: samples.any((sample) => !sample.isFromGainer),
      );
    } catch (error) {
      _onError(error);
      return null;
    }
  }

  Future<int?> _readDaySteps(({DateTime from, DateTime to}) day) async {
    try {
      final count = await platform.readStepCount(
        fromUtc: day.from,
        toUtc: day.to,
      );
      return count != null && count > 0 ? count : null;
    } catch (error) {
      _onError(error);
      return null;
    }
  }

  /// Schlaffenster der Nacht; null, wenn das Lesen scheiterte (nicht geprüft).
  Future<({HealthSleepWindow? window})?> _readNightSleep(
    ({DateTime from, DateTime to}) night,
  ) async {
    try {
      final window = await platform.readSleep(
        fromUtc: night.from,
        toUtc: night.to,
      );
      return (
        window: window != null && window.wakeUtc.isAfter(window.bedtimeUtc)
            ? window
            : null,
      );
    } catch (error) {
      _onError(error);
      return null;
    }
  }

  /// Schreibt Gewicht und Schlaf nach Health, sofern keine fremde Probe
  /// vorliegt. Fehler und fehlende Berechtigung werden nur protokolliert.
  Future<void> writeBack({
    required String localDate,
    required CheckInHealthSnapshot snapshot,
    required double weightKg,
    DateTime? bedtime,
    DateTime? wake,
  }) async {
    final now = _clock();
    if (snapshot.weightChecked &&
        !snapshot.hasForeignWeight &&
        weightKg.isFinite &&
        weightKg > 0) {
      final day = DateTime.parse(localDate);
      final isToday =
          day.year == now.year && day.month == now.month && day.day == now.day;
      // Heute zählt der Speicherzeitpunkt, frühere Tage mittags.
      final measuredAt = isToday
          ? now
          : DateTime(day.year, day.month, day.day, 12);
      try {
        await platform.writeBodyMass(
          kilograms: weightKg,
          measuredAtUtc: measuredAt.toUtc(),
          syncIdentifier: _syncIdentifier(localDate, 'weight'),
        );
      } catch (error) {
        _onError(error);
      }
    }
    if (snapshot.sleepChecked &&
        !snapshot.hasForeignSleep &&
        bedtime != null &&
        wake != null &&
        wake.isAfter(bedtime) &&
        !wake.isAfter(now)) {
      try {
        await platform.writeSleep(
          bedtimeUtc: bedtime.toUtc(),
          wakeUtc: wake.toUtc(),
          syncIdentifier: _syncIdentifier(localDate, 'sleep'),
        );
      } catch (error) {
        _onError(error);
      }
    }
  }

  String _syncIdentifier(String localDate, String kind) =>
      '$checkInSyncPrefix$accountId-$localDate-$kind';

  static void _logError(Object error) {
    if (kDebugMode) debugPrint('Apple Health (Check-in): $error');
  }
}
