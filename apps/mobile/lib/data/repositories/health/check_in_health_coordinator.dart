import 'package:flutter/foundation.dart';

import '../../../domain/models/training/training_schedule.dart';
import '../../services/platform/platform_ports.dart';
import 'health_activity_importer.dart' show HealthImportAuthorizationFlag;

/// Körperfett (Prozent) und fettfreie Masse (kg) eines Tages aus Apple
/// Health: die jüngste Messung je Größe (null ohne Messung) und alle
/// gemessenen Werte des Tages. Letztere zeigen, ob ein gespeicherter Wert aus
/// Health stammt oder eingegeben wurde.
typedef DailyBodyComposition = ({
  double? bodyFatPercent,
  double? leanBodyMassKg,
  Set<double> bodyFatValues,
  Set<double> leanBodyMassValues,
});

/// Health-Werte für einen Check-in-Tag. Leere Werte heißen „keine Daten oder
/// kein Zugriff“; HealthKit verrät keine Lese-Berechtigung.
class CheckInHealthSnapshot {
  const CheckInHealthSnapshot({
    this.weightKg,
    this.weightChecked = false,
    this.hasForeignWeight = false,
    this.bodyFatPercent,
    this.leanBodyMassKg,
    this.bodyFatChecked = false,
    this.leanBodyMassChecked = false,
    this.hasForeignBodyFat = false,
    this.hasForeignLeanBodyMass = false,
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

  /// Jüngster plausibler Wert des Tages: Körperfett 2–70 %, fettfreie Masse > 0.
  final double? bodyFatPercent;
  final double? leanBodyMassKg;

  /// Das Lesen war erfolgreich; nur dann wird später geschrieben.
  final bool bodyFatChecked;
  final bool leanBodyMassChecked;

  /// Für den Tag liegt eine Probe einer anderen Quelle als Gainer vor.
  final bool hasForeignBodyFat;
  final bool hasForeignLeanBodyMass;

  final int? steps;
  final HealthSleepWindow? sleep;
  final bool sleepChecked;

  bool get hasForeignSleep => sleep != null && !sleep!.fromGainer;
}

/// Liest Gewicht, Körperfett, fettfreie Masse, Schritte und Schlaf für den Check-in und schreibt Gewicht und
/// Schlaf nach Apple Health zurück. Fehler blockieren nie das Speichern.
class CheckInHealthCoordinator {
  CheckInHealthCoordinator({
    required this.platform,
    required this.accountId,
    this.weightReadRequested,
    DateTime Function()? clock,
    void Function(Object error)? onError,
  }) : _clock = clock ?? DateTime.now,
       _onError = onError ?? _logError;

  final HealthPlatform platform;
  final String accountId;

  /// Merkt, dass der Health-Dialog des Check-ins (er enthält den
  /// Gewicht-Lesezugriff) angefragt wurde; danach darf `HealthWeightSync`
  /// automatisch übernehmen.
  final HealthImportAuthorizationFlag? weightReadRequested;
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

  /// Körperfett und fettfreie Masse je Kalendertag (lokal, `JJJJ-MM-TT`) von
  /// [fromLocalDate] bis [toLocalDate], heute bis jetzt. Wie beim Gewicht gilt
  /// je Tag und Messgröße die jüngste Probe; unplausible Werte (wie im
  /// Formular) zählen nicht. Werte sind auf zwei Nachkommastellen gerundet, wie
  /// der Server sie speichert. Fragt keine Berechtigung an (die fragt der
  /// Check-in); ohne Zugriff oder Daten leer, bei Fehlern null. Wirft nie.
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
      final fat = _byDay(
        await platform.readBodyFatPercentSamples(
          fromUtc: window.from,
          toUtc: window.to,
        ),
        window,
        (value) => value >= 2 && value <= 70,
      );
      final lean = _byDay(
        await platform.readLeanBodyMassSamples(
          fromUtc: window.from,
          toUtc: window.to,
        ),
        window,
        (value) => value > 0,
      );
      return {
        for (final day in {...fat.keys, ...lean.keys})
          day: (
            bodyFatPercent: fat[day]?.latest,
            leanBodyMassKg: lean[day]?.latest,
            bodyFatValues: fat[day]?.values ?? const {},
            leanBodyMassValues: lean[day]?.values ?? const {},
          ),
      };
    } catch (error) {
      _onError(error);
      return null;
    }
  }

  /// Jüngster Wert und alle Werte je lokalem Tag, auf zwei Stellen gerundet.
  static Map<String, ({double latest, Set<double> values})> _byDay(
    List<BodyCompositionSample> samples,
    ({DateTime from, DateTime to}) window,
    bool Function(double value) isPlausible,
  ) {
    final valid = [
      for (final sample in samples)
        if (sample.value.isFinite &&
            isPlausible(_twoDecimals(sample.value)) &&
            !sample.measuredAtUtc.isBefore(window.from) &&
            sample.measuredAtUtc.isBefore(window.to))
          sample,
    ]..sort((a, b) => a.measuredAtUtc.compareTo(b.measuredAtUtc));
    final result = <String, ({double latest, Set<double> values})>{};
    for (final sample in valid) {
      final day = LocalDay.of(sample.measuredAtUtc.toLocal()).toIso();
      final value = _twoDecimals(sample.value);
      result[day] = (latest: value, values: {...?result[day]?.values, value});
    }
    return result;
  }

  static double _twoDecimals(double value) =>
      (value * 100).roundToDouble() / 100;

  /// Fragt die Berechtigung an und liest die Tageswerte; wirft nie.
  Future<CheckInHealthSnapshot> load(String localDate) async {
    try {
      if (!await platform.isAvailable()) return CheckInHealthSnapshot.empty;
      await platform.requestCheckInAuthorization();
    } catch (error) {
      _onError(error);
      return CheckInHealthSnapshot.empty;
    }
    await _markWeightReadRequested();
    final day = dayWindow(localDate);
    final night = nightWindow(localDate);

    final weight = day == null ? null : await _readWeight(day);
    final bodyFat = day == null ? null : await _readBodyFat(day);
    final lean = day == null ? null : await _readLeanBodyMass(day);
    final steps = day == null ? null : await _readDaySteps(day);
    final sleep = night == null ? null : await _readNightSleep(night);
    return CheckInHealthSnapshot(
      weightKg: weight?.kilograms,
      weightChecked: weight != null,
      hasForeignWeight: weight?.foreign ?? false,
      bodyFatPercent: bodyFat?.value,
      leanBodyMassKg: lean?.value,
      bodyFatChecked: bodyFat != null,
      leanBodyMassChecked: lean != null,
      hasForeignBodyFat: bodyFat?.foreign ?? false,
      hasForeignLeanBodyMass: lean?.foreign ?? false,
      steps: steps,
      sleep: sleep?.window,
      sleepChecked: sleep != null,
    );
  }

  /// Ein Fehler beim Merken verhindert nur die automatische Übernahme.
  Future<void> _markWeightReadRequested() async {
    try {
      await weightReadRequested?.markRequested();
    } catch (error) {
      _onError(error);
    }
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

  Future<({double? value, bool foreign})?> _readBodyFat(
    ({DateTime from, DateTime to}) day,
  ) async {
    try {
      return _latest(
        await platform.readBodyFatPercentSamples(
          fromUtc: day.from,
          toUtc: day.to,
        ),
        day,
        (value) => value >= 2 && value <= 70,
      );
    } catch (error) {
      _onError(error);
      return null;
    }
  }

  Future<({double? value, bool foreign})?> _readLeanBodyMass(
    ({DateTime from, DateTime to}) day,
  ) async {
    try {
      return _latest(
        await platform.readLeanBodyMassSamples(
          fromUtc: day.from,
          toUtc: day.to,
        ),
        day,
        (value) => value > 0,
      );
    } catch (error) {
      _onError(error);
      return null;
    }
  }

  /// Jüngster gültiger Wert innerhalb des Tagesfensters und ob eine Probe
  /// einer anderen Quelle als Gainer vorliegt.
  ({double? value, bool foreign}) _latest(
    List<BodyCompositionSample> samples,
    ({DateTime from, DateTime to}) day,
    bool Function(double value) isPlausible,
  ) {
    final valid = [
      for (final sample in samples)
        if (sample.value.isFinite &&
            isPlausible(sample.value) &&
            !sample.measuredAtUtc.isBefore(day.from) &&
            sample.measuredAtUtc.isBefore(day.to))
          sample,
    ]..sort((a, b) => a.measuredAtUtc.compareTo(b.measuredAtUtc));
    return (
      value: valid.isEmpty ? null : valid.last.value,
      foreign: valid.any((sample) => !sample.isFromGainer),
    );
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

  /// Schreibt Gewicht, Körperfett, fettfreie Masse und Schlaf nach Health,
  /// sofern keine fremde Probe vorliegt. Körperfett und fettfreie Masse sind
  /// nur gemessene oder eingegebene Werte, nie berechnete. Fehler und fehlende
  /// Berechtigung werden nur protokolliert.
  Future<void> writeBack({
    required String localDate,
    required CheckInHealthSnapshot snapshot,
    required double weightKg,
    double? bodyFatPercent,
    double? leanBodyMassKg,
    DateTime? bedtime,
    DateTime? wake,
  }) async {
    final now = _clock();
    final day = DateTime.parse(localDate);
    final isToday =
        day.year == now.year && day.month == now.month && day.day == now.day;
    // Heute zählt der Speicherzeitpunkt, frühere Tage mittags.
    final measuredAt =
        (isToday ? now : DateTime(day.year, day.month, day.day, 12)).toUtc();
    if (snapshot.weightChecked &&
        !snapshot.hasForeignWeight &&
        weightKg.isFinite &&
        weightKg > 0) {
      await _attempt(
        () => platform.writeBodyMass(
          kilograms: weightKg,
          measuredAtUtc: measuredAt,
          syncIdentifier: _syncIdentifier(localDate, 'weight'),
        ),
      );
    }
    if (snapshot.bodyFatChecked &&
        !snapshot.hasForeignBodyFat &&
        bodyFatPercent != null &&
        bodyFatPercent.isFinite &&
        bodyFatPercent >= 2 &&
        bodyFatPercent <= 70) {
      await _attempt(
        () => platform.writeBodyFatPercent(
          percent: bodyFatPercent,
          measuredAtUtc: measuredAt,
          syncIdentifier: _syncIdentifier(localDate, 'bodyfat'),
        ),
      );
    }
    if (snapshot.leanBodyMassChecked &&
        !snapshot.hasForeignLeanBodyMass &&
        leanBodyMassKg != null &&
        leanBodyMassKg.isFinite &&
        leanBodyMassKg > 0 &&
        leanBodyMassKg < weightKg) {
      await _attempt(
        () => platform.writeLeanBodyMass(
          kilograms: leanBodyMassKg,
          measuredAtUtc: measuredAt,
          syncIdentifier: _syncIdentifier(localDate, 'leanmass'),
        ),
      );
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

  Future<void> _attempt(Future<Object?> Function() write) async {
    try {
      await write();
    } catch (error) {
      _onError(error);
    }
  }

  String _syncIdentifier(String localDate, String kind) =>
      '$checkInSyncPrefix$accountId-$localDate-$kind';

  static void _logError(Object error) {
    if (kDebugMode) debugPrint('Apple Health (Check-in): $error');
  }
}
