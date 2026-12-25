import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/widgets.dart';

import '../../../domain/models/cardio/cardio_session.dart';
import '../../../domain/models/health/daily_activity.dart';
import '../../../domain/models/nutrition/nutrition.dart' show isValidLocalDate;
import '../../../domain/models/training/training_schedule.dart' show LocalDay;
import '../../services/local/local_database.dart';
import '../../services/platform/health_activity_platform.dart';
import '../cardio/cardio_repository.dart';
import '../sync/local_sync_store.dart';
import 'daily_activity_repository.dart';
import 'daily_recovery_repository.dart';
import 'health_authorization.dart';
import 'health_recovery_import.dart';
import 'health_workout_import.dart';

/// Merkt, ob auf diesem Gerät schon nach Apple Health gefragt wurde; setzt
/// `HealthAuthorization` nach der gemeinsamen Anfrage.
abstract interface class HealthImportAuthorizationFlag {
  Future<bool> wasRequested();
  Future<void> markRequested();
}

/// Merker in den Installations-Metadaten: einmal je Installation, nicht je
/// Konto, weil HealthKit-Rechte zur App gehören. Standard ist der Merker des
/// Aktivitätsimports; die Gewichtsübernahme nutzt [weightReadKey].
class InstallationHealthImportAuthorizationFlag
    implements HealthImportAuthorizationFlag {
  InstallationHealthImportAuthorizationFlag(
    this.database, {
    this.key = activityKey,
  });

  static const activityKey = 'health-activity-import-authorization-requested';

  /// Der Gewicht-Lesezugriff wurde nach einer Nutzeraktion angefragt; seit der
  /// gemeinsamen Anfrage setzt jede Health-Funktion beide Merker.
  static const weightReadKey = 'health-weight-read-authorization-requested';

  final LocalDatabase database;
  final String key;

  @override
  Future<bool> wasRequested() async {
    final row = await (database.select(
      database.installationMetadata,
    )..where((table) => table.key.equals(key))).getSingleOrNull();
    return row?.value == 'true';
  }

  @override
  Future<void> markRequested() => database
      .into(database.installationMetadata)
      .insertOnConflictUpdate(
        InstallationMetadataCompanion.insert(key: key, value: 'true'),
      );
}

/// Ergebnis eines Importlaufs (für Tests und Diagnose; keine Anzeige).
class HealthActivityImportResult {
  const HealthActivityImportResult({
    this.savedDays = (activity: 0, recovery: 0),
    this.imported = 0,
    this.skippedByType = 0,
    this.skippedOwn = 0,
    this.skippedKnown = 0,
    this.skippedOverlap = 0,
    this.skippedInvalid = 0,
    this.workoutsRead = false,
  });

  /// Tage, deren Aktivität bzw. Erholungswerte neu gespeichert wurden.
  final ({int activity, int recovery}) savedDays;

  int get daysSaved => savedDays.activity;
  int get recoveryDaysSaved => savedDays.recovery;

  /// Neu angelegte Cardio-Einheiten.
  final int imported;

  /// Sportart, die Gainer nicht importiert (Rad draußen, Kraft …).
  final int skippedByType;

  /// Von Gainer selbst nach Apple Health geschrieben.
  final int skippedOwn;

  /// Schon importiert oder vom Nutzer gelöscht.
  final int skippedKnown;

  /// Überlappt eine vorhandene Einheit oder ein bevorzugtes Workout im Lauf.
  final int skippedOverlap;

  /// Würde von App oder Server abgelehnt (z. B. länger als 24 h).
  final int skippedInvalid;

  /// Die Workouts wurden gelesen und der Anker gespeichert.
  final bool workoutsRead;
}

/// Die Tageswerte aus Apple Health, je Sync-Ressource ein Repository.
typedef HealthDayRepositories = ({
  DailyActivityRepository activity,
  DailyRecoveryRepository recovery,
});

/// Importiert Tagesaktivität, Erholungswerte und Cardio-Workouts aus Apple
/// Health in das aktive Konto, automatisch beim Öffnen des Kontos und bei
/// jeder Rückkehr in die App.
///
/// Ein Lauf auf einmal; ein weiterer Auslöser schließt sich dem laufenden an.
/// Gelesen wird nach Zeitraum und Anker, deshalb kommen auch Proben an, die
/// geschrieben wurden, während die App zu war. Automatische Läufe starten erst
/// nach der gemeinsamen Health-Anfrage
/// ([HealthAuthorization.activityImportRequested]) und fragen nie selbst. Aktive Energie wird gespeichert und
/// synchronisiert; nur der eingeschaltete Aktivitätsausgleich verwendet sie, nie ein Rechner.
class HealthActivityImporter {
  HealthActivityImporter({
    required this.platform,
    required this.store,
    required this.days,
    required this.cardio,
    required this.authorization,
    DateTime Function()? clock,
    bool Function()? isActive,
  }) : _clock = clock ?? DateTime.now,
       _isActive = isActive ?? _always;

  /// Lokale Tage (bis einschließlich heute) und Tage für Workouts beim ersten
  /// Lauf.
  static const lookbackDays = 35;

  /// Anker der Workout-Abfrage (Base64), je Konto.
  static const anchorKey = 'health-import:workout-anchor';

  /// Merker je importiertem Workout. Er hält auch nach einer bestätigten
  /// Löschung, damit eine gelöschte Einheit nicht zurückkommt.
  static String importedKey(String uuid) =>
      'health-import:workout:${uuid.toLowerCase()}';

  final HealthActivityPlatform platform;
  final LocalSyncStore store;
  final HealthDayRepositories days;
  final CardioRepository cardio;

  /// Die gemeinsame Health-Anfrage, die „Zugriff erlauben und übernehmen“
  /// stellt; ihr Merker schaltet die automatischen Läufe frei.
  final HealthAuthorization authorization;
  final DateTime Function() _clock;
  final bool Function() _isActive;

  final _recoveryChanges = ValueNotifier<int>(0);

  /// Meldet sich nach jedem Lauf, der Erholungswerte neu gespeichert hat;
  /// Übersicht und Check-in laden dann neu.
  Listenable get recoveryChanges => _recoveryChanges;

  Future<HealthActivityImportResult>? _running;
  AppLifecycleListener? _lifecycle;
  bool _activated = false;
  bool _disposed = false;

  static bool _always() => true;

  bool get _canRun => !_disposed && _isActive();

  /// Startet den ersten Lauf und danach einen bei jeder Rückkehr in die App.
  void activate() {
    if (_disposed || _activated) return;
    _activated = true;
    _lifecycle = AppLifecycleListener(onResume: () => unawaited(run()));
    authorization.addListener(_onAuthorization);
    unawaited(run());
  }

  /// Nach einem beantworteten Dialog gleich übernehmen, egal welche
  /// Health-Funktion gefragt hat; ohne Dialog ändert sich nichts.
  void _onAuthorization() {
    if (authorization.lastRequestAsked) unawaited(run());
  }

  /// Ein Importlauf. Läuft schon einer, liefert dies dessen Ergebnis. Wirft
  /// nie: Fehler (keine Berechtigung, Gerät gesperrt, Geräteübergabe) beenden
  /// den Lauf, der nächste Auslöser versucht es erneut.
  Future<HealthActivityImportResult> run() {
    final running = _running;
    if (running != null) return running;
    final next = _run();
    _running = next;
    return next.whenComplete(() {
      if (identical(_running, next)) _running = null;
    });
  }

  Future<void> dispose() async {
    _disposed = true;
    _lifecycle?.dispose();
    _lifecycle = null;
    authorization.removeListener(_onAuthorization);
    await _running;
  }

  /// Stellt die gemeinsame Health-Anfrage, falls sie noch etwas fragen würde,
  /// und übernimmt danach sofort. Nur nach einer Nutzeraktion aufrufen
  /// (Health-Berechtigungen nur auf Wunsch).
  Future<HealthActivityImportResult> requestAccessAndRun() async {
    if (!_canRun) return const HealthActivityImportResult();
    try {
      if (!await authorization.request()) {
        return const HealthActivityImportResult();
      }
    } on Object {
      // Ohne beantworteten Dialog nichts lesen; der Nutzer kann es erneut tun.
      return const HealthActivityImportResult();
    }
    return run();
  }

  /// Ob auf diesem Gerät schon die gemeinsame Health-Anfrage gestellt wurde.
  Future<bool> get accessRequested =>
      authorization.activityImportRequested.wasRequested();

  Future<HealthActivityImportResult> _run() async {
    final counts = _Counts();
    if (!_canRun) return counts.result();
    try {
      // Automatische Läufe fragen nie selbst an: Erst nach der Freigabe durch
      // den Nutzer gibt es etwas zu lesen.
      if (!await accessRequested) return counts.result();
    } on Object {
      return counts.result();
    }
    try {
      await _importDays(counts);
    } on Object {
      // Tage und Workouts sind unabhängig; Workouts versuchen es trotzdem.
    }
    try {
      await _importRecovery(counts);
    } on Object {
      // Auch die Erholungswerte halten die Workouts nicht auf.
    }
    try {
      await _importWorkouts(counts);
    } on Object {
      // Der Anker bleibt; der nächste Lauf liest dieselben Workouts erneut.
    }
    return counts.result();
  }

  Future<void> _importDays(_Counts counts) async {
    if (!_canRun) return;
    final now = _clock();
    final today = LocalDay.of(now.toLocal());
    final first = today.addDays(-(lookbackDays - 1));
    final samples = await platform.readDailyActivity(
      fromUtc: first.toDateTime().toUtc(),
      toUtc: now.toUtc(),
    );
    for (final sample in samples) {
      if (!_canRun) return;
      if (!isValidLocalDate(sample.localDate)) continue;
      final day = DailyActivityDay(
        localDate: sample.localDate,
        steps: DailyActivityLimits.steps(sample.steps),
        activeEnergyKcal: DailyActivityLimits.activeEnergyKcal(
          sample.activeEnergyKcal,
        ),
      );
      if (await days.activity.save(day)) counts.daysSaved++;
    }
  }

  Future<void> _importRecovery(_Counts counts) async {
    if (!_canRun) return;
    final now = _clock();
    final first = LocalDay.of(now.toLocal()).addDays(-(lookbackDays - 1));
    final reading = await platform.readRecovery(
      fromUtc: first.toDateTime().toUtc(),
      toUtc: now.toUtc(),
    );
    for (final day in recoveryDaysFrom(reading)) {
      if (!_canRun) return;
      if (await days.recovery.save(day)) counts.recoveryDaysSaved++;
    }
    if (counts.recoveryDaysSaved > 0) _recoveryChanges.value++;
  }

  Future<void> _importWorkouts(_Counts counts) async {
    if (!_canRun) return;
    final now = _clock();
    final batch = await platform.readWorkouts(
      anchor: await _readAnchor(),
      sinceUtc: now.toUtc().subtract(const Duration(days: lookbackDays)),
    );
    final candidates = await _candidates(batch.workouts, counts, now);
    final accepted = await _withoutOverlaps(candidates, counts, now);
    accepted.sort((a, b) => a.startedAtUtc.compareTo(b.startedAtUtc));
    for (final session in accepted) {
      if (!_canRun) return;
      try {
        await cardio.saveFinished(session);
        counts.imported++;
      } on CardioSessionExistsException {
        counts.skippedKnown++;
      }
      await store.writeSyncMetadata(importedKey(session.sessionId), true);
    }
    // Erst nach dem gespeicherten Stapel: Ein Abbruch liest ihn erneut.
    if (!_canRun) return;
    final anchor = batch.anchor;
    if (anchor != null) {
      await store.writeSyncMetadata(anchorKey, base64Encode(anchor));
    }
    counts.workoutsRead = true;
  }

  /// Workouts, die Gainer übernehmen kann, mit ihrer Einheit; Übersprungene
  /// zählen in [counts].
  Future<List<_Candidate>> _candidates(
    List<HealthWorkout> workouts,
    _Counts counts,
    DateTime now,
  ) async {
    final candidates = <_Candidate>[];
    for (final workout in workouts) {
      final type = await _importableType(workout, counts);
      if (type == null) continue;
      final session = HealthWorkoutImport.sessionFrom(workout, type, now: now);
      if (session == null) {
        counts.skippedInvalid++;
        continue;
      }
      candidates.add((workout: workout, session: session));
    }
    return candidates;
  }

  /// Die Sportart eines neuen, fremden Workouts; sonst null und gezählt.
  Future<CardioActivityType?> _importableType(
    HealthWorkout workout,
    _Counts counts,
  ) async {
    if (HealthWorkoutImport.isFromGainer(workout)) {
      counts.skippedOwn++;
      return null;
    }
    final type = HealthWorkoutImport.activityTypeOf(workout);
    if (type == null) {
      counts.skippedByType++;
      return null;
    }
    if (await _isKnown(workout.uuid)) {
      counts.skippedKnown++;
      return null;
    }
    return type;
  }

  /// Vorhandene Einheiten und eine laufende Aufzeichnung gehen vor; von sich
  /// überschneidenden neuen Workouts bleibt das bevorzugte.
  Future<List<CardioSession>> _withoutOverlaps(
    List<_Candidate> candidates,
    _Counts counts,
    DateTime now,
  ) async {
    final taken = <(DateTime, DateTime)>[
      for (final session in await cardio.readSessions())
        (session.startedAtUtc, session.endedAtUtc),
      if (await cardio.readDraft() case final draft?)
        (draft.startedAtUtc, now.toUtc()),
    ];
    candidates.sort(
      (a, b) => HealthWorkoutImport.preferenceOrder(a.workout, b.workout),
    );
    final accepted = <CardioSession>[];
    for (final candidate in candidates) {
      final session = candidate.session;
      final overlaps = taken.any(
        (interval) => HealthWorkoutImport.isSameActivity(
          interval.$1,
          interval.$2,
          session.startedAtUtc,
          session.endedAtUtc,
        ),
      );
      if (overlaps) {
        counts.skippedOverlap++;
        continue;
      }
      taken.add((session.startedAtUtc, session.endedAtUtc));
      accepted.add(session);
    }
    return accepted;
  }

  Future<Uint8List?> _readAnchor() async {
    final raw = await store.readSyncMetadata(anchorKey);
    if (raw is! String || raw.isEmpty) return null;
    try {
      return base64Decode(raw);
    } on FormatException {
      return null;
    }
  }

  /// Schon lokal vorhanden (auch gelöscht), vom Server als gelöscht gemeldet
  /// oder früher importiert.
  Future<bool> _isKnown(String uuid) async {
    final id = uuid.toLowerCase();
    return await cardio.hasSession(id) ||
        await store.hasTombstone('CardioSession', id) ||
        await store.readSyncMetadata(importedKey(id)) == true;
  }
}

class _Counts {
  int daysSaved = 0;
  int recoveryDaysSaved = 0;
  int imported = 0;
  int skippedByType = 0;
  int skippedOwn = 0;
  int skippedKnown = 0;
  int skippedOverlap = 0;
  int skippedInvalid = 0;
  bool workoutsRead = false;

  HealthActivityImportResult result() => HealthActivityImportResult(
    savedDays: (activity: daysSaved, recovery: recoveryDaysSaved),
    imported: imported,
    skippedByType: skippedByType,
    skippedOwn: skippedOwn,
    skippedKnown: skippedKnown,
    skippedOverlap: skippedOverlap,
    skippedInvalid: skippedInvalid,
    workoutsRead: workoutsRead,
  );
}

typedef _Candidate = ({HealthWorkout workout, CardioSession session});
