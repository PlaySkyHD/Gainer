import 'dart:math';

import 'package:flutter/foundation.dart';

import '../../../domain/models/cardio/cardio_draft.dart';
import '../../../domain/models/cardio/cardio_session.dart';
import '../../../domain/models/cardio/cardio_template.dart';
import '../../../domain/models/cardio/gps_track.dart';
import '../../../domain/models/training/cardio_plan_completion.dart';
import '../../../domain/models/training/strength_active_time.dart';
import '../../../domain/models/training/training_plan_model.dart';
import '../../models/local/local_aggregate.dart';
import '../../models/local/local_mutation.dart';
import '../profile/personal_data.dart';
import '../sync/local_sync_store.dart';
import '../training/unit_energy_people.dart';
import 'cardio_preferences.dart';
import 'cardio_track_repository.dart';

export 'cardio_track_repository.dart'
    show
        ApiCardioTrackRemote,
        CardioTrackRemote,
        CardioTrackRepository,
        CardioTrackUploadState;

const cardioSessionAggregateType = 'cardio-session';

/// Schlüssel des laufenden Entwurfs in den Sync-Metadaten.
const cardioDraftMetadataKey = 'cardio-active-session';

/// Höchstzahl RR-Werte je Einheit laut Server.
const _maxRrValues = 40000;

/// Obergrenzen der manuellen Ergometerwerte laut Server.
const maxDistanceKm = 1000.0;
const maxPowerWatts = 3000.0;
const maxEnergyKcal = 20000.0;

typedef CardioIdFactory = String Function();

/// Die Einheit ist schon gespeichert, etwa weil nach dem Speichern das Löschen
/// des Entwurfs scheiterte. Aufrufer behandeln sie als gespeichert.
class CardioSessionExistsException extends StateError {
  CardioSessionExistsException(this.sessionId)
    : super('Die Cardio-Einheit existiert bereits.');

  final String sessionId;
}

/// Local-first Cardio-Einheiten über die Outbox des kontogebundenen Speichers
/// sowie der laufende Entwurf.
class CardioRepository {
  CardioRepository({
    required this.store,
    CardioIdFactory? ids,
    DateTime Function()? clock,
    PersonalData? personalData,
    this.energyPeople,
    CardioTrackRemote? trackRemote,
  }) : ids = ids ?? _newUuidV4,
       clock = clock ?? DateTime.now,
       preferences = CardioPreferences(
         store: store,
         personalData: personalData,
         clock: clock,
       ),
       tracks = CardioTrackRepository(
         store: store,
         remote: trackRemote,
         clock: clock,
       );

  final LocalSyncStore store;
  final CardioIdFactory ids;
  final DateTime Function() clock;

  /// Cardio-Einstellungen desselben Kontos.
  final CardioPreferences preferences;

  /// Körperwerte der Energieschätzung (#820); ohne Wert bleibt die Energie,
  /// wie sie übergeben wurde.
  final UnitEnergyPersonSource? energyPeople;

  /// Strecken der Einheiten mit `trackRecorded` (#823): lokal, Upload und
  /// Abruf.
  final CardioTrackRepository tracks;

  final ValueNotifier<int> _revision = ValueNotifier(0);

  /// Meldet jede lokale Änderung an Einheiten (Speichern, Ändern, Löschen)
  /// und gezogene Änderungen ([notifyExternalChange]), damit Listen wie das
  /// Tagebuch neu laden.
  ValueListenable<int> get changes => _revision;

  void _changed() => _revision.value++;

  /// Einheiten haben sich außerhalb dieses Repositorys geändert, etwa durch
  /// einen Sync-Pull von einem anderen Gerät.
  void notifyExternalChange() => _changed();

  /// Neue Einheiten-ID (UUID v4).
  String newSessionId() => ids();

  /// Gibt es die Einheit lokal, auch gelöscht?
  Future<bool> hasSession(String id) async =>
      await store.readAggregate(cardioSessionAggregateType, id) != null;

  /// Nicht gelöschte Einheiten, neueste zuerst.
  Future<List<CardioSession>> readSessions() async {
    final rows = await store.readAggregates(cardioSessionAggregateType);
    final sessions = [
      for (final row in rows) CardioSession.fromJson(_map(row.workingCopy)),
    ].where((session) => session.deletedAtUtc == null).toList();
    sessions.sort((a, b) => b.startedAtUtc.compareTo(a.startedAtUtc));
    return List.unmodifiable(sessions);
  }

  /// Zeiträume der Einheiten zwischen [fromUtc] und [toUtc] samt der laufenden,
  /// damit das Krafttraining ihre Zeit nicht doppelt zählt (#1186).
  Future<List<CardioPeriod>> readPeriods(
    DateTime fromUtc,
    DateTime toUtc,
  ) async {
    final draft = await readDraft();
    return [
      for (final session in await readSessions())
        if (session.startedAtUtc.isBefore(toUtc) &&
            session.endedAtUtc.isAfter(fromUtc))
          (
            startedAtUtc: session.startedAtUtc,
            endedAtUtc: session.endedAtUtc,
            pauses: session.pauses,
          ),
      if (draft != null && draft.startedAtUtc.isBefore(toUtc))
        (
          startedAtUtc: draft.startedAtUtc,
          // Eine offene Pause zählt nicht als Cardio.
          endedAtUtc: draft.pausedAtUtc ?? toUtc,
          pauses: draft.pauses,
        ),
    ];
  }

  Future<CardioSession?> readSession(String id) async {
    final row = await store.readAggregate(cardioSessionAggregateType, id);
    if (row == null) return null;
    final session = CardioSession.fromJson(_map(row.workingCopy));
    return session.deletedAtUtc == null ? session : null;
  }

  /// Server-Version der Einheit; null, solange sie nicht synchronisiert ist.
  Future<int?> serverVersionOf(String id) async {
    final version = (await store.readAggregate(
      cardioSessionAggregateType,
      id,
    ))?.serverVersion;
    return version != null && version > 0 ? version : null;
  }

  /// Speichert eine beendete Einheit (Operation `create`). Erstellt-/
  /// Änderungszeit setzt das Repository. Pulswerte außerhalb 25–250 werden zu 0
  /// und RR-Werte außerhalb 200–3000 ms entfallen, weil der Server sie ablehnt.
  ///
  /// [track] ist die Strecke einer Einheit mit `trackRecorded` (#823); sie
  /// landet in derselben Transaktion in `cardio_tracks` und wartet dort auf
  /// den Upload.
  Future<CardioSession> saveFinished(
    CardioSession session, {
    GpsTrack? track,
  }) async {
    if (track != null && (track.isEmpty || !session.trackRecorded)) {
      throw ArgumentError.value(
        track,
        'track',
        'Eine Strecke gehört nur zu einer Einheit mit trackRecorded.',
      );
    }
    final now = _roundToSecond(clock());
    if (await hasSession(session.sessionId)) {
      throw CardioSessionExistsException(session.sessionId);
    }
    final saved = await _withEnergy(
      sanitize(
        session,
        now: now,
        completedPlanId: await _completedPlan(session),
      ),
    );
    final body = saved.toJson();
    await store.commitMutation(
      alsoInTransaction: track == null
          ? null
          : () => tracks.writePendingInTransaction(saved.sessionId, track),
      MutationDraft(
        mutationId: ids(),
        aggregateType: cardioSessionAggregateType,
        aggregateId: saved.sessionId,
        operation: LocalMutationOperation.create,
        baseVersion: 0,
        body: body,
        envelope: localEnvelope(
          aggregateId: saved.sessionId,
          workingCopy: body,
        ),
        createdAtUtc: now,
      ),
    );
    _changed();
    return saved;
  }

  /// Plan ohne Übungen, den die Einheit erledigt ([planCompletedByCardio]).
  Future<String?> _completedPlan(CardioSession session) async {
    if (session.cardioBlockId == null) return null;
    return planCompletedByCardio(
      session,
      plans: [
        for (final row in await store.readAggregates('training-plan'))
          TrainingPlanModel.fromJson(_map(row.workingCopy)),
      ],
      sessions: await readSessions(),
    );
  }

  /// Macht eine Einheit serverkonform, weil der Server sonst die ganze Einheit
  /// mit `validation_failed` ablehnt: Pulswerte außerhalb 25–250 werden 0, RR-
  /// Werte außerhalb 200–3000 ms entfallen (höchstens 40 000), die Pulsreihe
  /// hat höchstens `ceil(Dauer / Intervall) + 1` Werte, Ende liegt nach Start
  /// und höchstens 24 h danach, ungültige Zonen und Ergometerwerte entfallen
  /// (Ø-Leistung auch bei Sportarten ohne Leistung, Ø-Steigung außer beim
  /// Laufband),
  /// Gurtname, Vorlagenname, Quellname und Notiz werden gekürzt; ungültige Phasenlisten
  /// (mehr als 30, überlappend, Dauer, Zone, über 4 h) entfallen ganz, ebenso
  /// ungültige Pausenlisten (siehe [CardioPause.isValidList]).
  /// [completedPlanId] ist der Plan, den die Einheit erledigt.
  static CardioSession sanitize(
    CardioSession session, {
    DateTime? now,
    String? completedPlanId,
  }) {
    final stamp = now ?? session.updatedAtUtc;
    final started = session.startedAtUtc.toUtc();
    final ended = _clampedEnd(started, session.endedAtUtc.toUtc());
    final interval = session.sampleIntervalSeconds.clamp(1, 60);
    final maxValues =
        (ended.difference(started).inSeconds / interval).ceil() + 1;
    final phases = [
      for (final phase in session.phases)
        CardioPhase(
          startOffsetSeconds: phase.startOffsetSeconds,
          durationSeconds: phase.durationSeconds,
          name: phase.name.trim(),
          lowBpm: phase.lowBpm,
          highBpm: phase.highBpm,
        ),
    ];
    final energy = _sanitizedEnergy(session);
    return CardioSession(
      sessionId: session.sessionId,
      activityType: session.activityType,
      startedAtUtc: started,
      endedAtUtc: ended,
      targetZone: session.targetZone?.isValid == true
          ? session.targetZone
          : null,
      sampleIntervalSeconds: interval,
      heartRateBpm: [
        for (final bpm in session.heartRateBpm)
          bpm >= 25 && bpm <= 250 ? bpm : 0,
      ].take(maxValues).toList(),
      rrIntervalsMs: [
        for (final rr in session.rrIntervalsMs)
          if (rr >= 200 && rr <= 3000) rr,
      ].take(_maxRrValues).toList(),
      sensorName: _trimmedOrNull(session.sensorName, 100),
      distanceKm: _withinOrNull(session.distanceKm, maxDistanceKm),
      averagePowerWatts: session.activityType.hasPower
          ? _withinOrNull(session.averagePowerWatts, maxPowerWatts)
          : null,
      inclinePercent: _sanitizedIncline(session),
      energyKcal: energy.energyKcal,
      energyMethod: energy.method,
      energyAlgorithm: energy.algorithm,
      averageHeartRateBpm: _heartRateOrNull(session.averageHeartRateBpm),
      notes: _trimmedOrNull(session.notes, 2000),
      recovery: _validRecovery(session) ? session.recovery : null,
      templateName: _trimmedOrNull(session.templateName, 100),
      phases: CardioPhase.isValidList(phases) ? phases : const [],
      pauses:
          CardioPause.isValidList(
            session.pauses,
            ended.difference(started).inSeconds,
          )
          ? session.pauses
          : const [],
      origin: CardioSessionOrigin(
        source: _trimmedOrNull(session.source, 50),
        sourceName: _trimmedOrNull(
          session.sourceName,
          CardioSessionSource.maxNameLength,
        ),
        cardioBlockId: session.cardioBlockId,
        completedPlanId: completedPlanId ?? session.completedPlanId,
      ),
      trackStats: session.trackStats,
      createdAtUtc: stamp,
      updatedAtUtc: stamp,
    );
  }

  /// Energie der Einheit (#820): gemessene, eingegebene oder importierte
  /// bleibt, eine Schätzung oder fehlende Energie rechnet sich mit den
  /// Körperwerten am Tag neu.
  Future<CardioSession> _withEnergy(CardioSession session) async {
    final people = energyPeople;
    if (people == null) return session;
    final energy = session.resolvedEnergy(
      await people.personAt(session.startedAtUtc),
    );
    return energy == session.energy
        ? session
        : session.copyWith(energy: energy);
  }

  /// Energie innerhalb der Grenzen mit Methode; ohne Methode wie die Migration
  /// `imported` bei Apple Health, sonst `manual`. Den Algorithmus tragen nur
  /// Schätzungen.
  static UnitEnergyValue _sanitizedEnergy(CardioSession session) {
    final kcal = _withinOrNull(session.energyKcal, maxEnergyKcal);
    if (kcal == null) return UnitEnergyValue.none;
    final method =
        session.energyMethod ??
        (session.isImportedFromHealth
            ? UnitEnergyMethod.imported
            : UnitEnergyMethod.manual);
    final algorithm = session.energyAlgorithm?.trim();
    return UnitEnergyValue(
      energyKcal: kcal,
      method: method,
      algorithm: method.isEstimate && algorithm != null && algorithm.isNotEmpty
          ? _trimmedOrNull(algorithm, 32)
          : null,
    );
  }

  /// Ein Puls von 25 bis 250 bpm wie auf dem Server, sonst null.
  static int? _heartRateOrNull(int? bpm) =>
      bpm != null && bpm >= 25 && bpm <= 250 ? bpm : null;

  /// Ende nach Start und höchstens 24 h danach.
  static DateTime _clampedEnd(DateTime started, DateTime end) {
    var ended = end;
    if (!ended.isAfter(started)) {
      ended = started.add(const Duration(seconds: 1));
    }
    const maxDuration = Duration(hours: 24);
    if (ended.difference(started) > maxDuration) {
      ended = started.add(maxDuration);
    }
    return ended;
  }

  static double? _withinOrNull(double? value, double max) =>
      value != null && value.isFinite && value >= 0 && value <= max
      ? value
      : null;

  /// Ø-Steigung nur beim Laufband, 0–30 % mit höchstens einer
  /// Nachkommastelle wie auf dem Server (#937), sonst null.
  static double? _sanitizedIncline(CardioSession session) {
    final incline = session.inclinePercent;
    return session.activityType.hasIncline && isValidInclinePercent(incline)
        ? normalizedInclinePercent(incline)
        : null;
  }

  /// Gekürzter Text; leer oder null ergibt null.
  static String? _trimmedOrNull(String? raw, int maxLength) {
    final value = raw?.trim();
    if (value == null || value.isEmpty) return null;
    return value.length > maxLength ? value.substring(0, maxLength) : value;
  }

  /// Beide Erholungswerte vorhanden und 25–250.
  static bool _validRecovery(CardioSession session) {
    bool ok(int? bpm) => bpm != null && bpm >= 25 && bpm <= 250;
    return ok(session.recoveryStartBpm) && ok(session.recoveryEndBpm);
  }

  /// Ersetzt Ergometerwerte und Notiz (Operation `update`). `null` löscht den
  /// Wert. Leere Notizen entfallen. Eine Ø-Leistung bei einer Sportart ohne
  /// Leistung lehnt der Server ab, deshalb hier schon ein [ArgumentError];
  /// ebenso eine Ø-Steigung außerhalb des Laufbands oder außerhalb 0–30 % mit
  /// höchstens einer Nachkommastelle (#937).
  ///
  /// Energie (#820): Der gespeicherte Wert gilt als unverändert und behält
  /// seine Methode; eine Schätzung rechnet sich mit den neuen Werten neu. Eine
  /// andere Zahl ist eine Eingabe von Hand (`manual`), `null` stellt die
  /// Schätzung wieder her.
  ///
  /// Bei einer Einheit mit Strecke (#823) bleibt die per GPS gemessene
  /// Distanz; [distanceKm] gilt dann nicht.
  Future<CardioSession> updateDetails(
    String id, {
    double? distanceKm,
    double? averagePowerWatts,
    double? inclinePercent,
    double? energyKcal,
    String? notes,
  }) async {
    final old = await _required(id);
    final current = CardioSession.fromJson(_map(old.workingCopy));
    if (current.deletedAtUtc != null) {
      throw StateError('Die Cardio-Einheit ist gelöscht.');
    }
    final trimmed = notes?.trim();
    final note = trimmed == null || trimmed.isEmpty ? null : trimmed;
    for (final (value, max) in [
      (distanceKm, maxDistanceKm),
      (averagePowerWatts, maxPowerWatts),
      (energyKcal, maxEnergyKcal),
    ]) {
      if (value != null && (!value.isFinite || value < 0 || value > max)) {
        throw ArgumentError.value(
          value,
          'value',
          'Werte müssen zwischen 0 und $max liegen.',
        );
      }
    }
    if (averagePowerWatts != null && !current.activityType.hasPower) {
      throw ArgumentError.value(
        averagePowerWatts,
        'averagePowerWatts',
        'Diese Sportart hat keine Leistung.',
      );
    }
    _checkIncline(current.activityType, inclinePercent);
    if (note != null && note.length > 2000) {
      throw ArgumentError.value(notes, 'notes', 'Höchstens 2000 Zeichen.');
    }
    final updated = await _withEnergy(
      current.copyWith(
        // Mit Strecke bleibt die gemessene Distanz (#823); der Server lehnt
        // eine andere ab.
        distanceKm: current.trackRecorded
            ? () => current.distanceKm
            : () => distanceKm,
        averagePowerWatts: () => averagePowerWatts,
        inclinePercent: () => normalizedInclinePercent(inclinePercent),
        energy: _editedEnergy(current, energyKcal),
        notes: () => note,
        updatedAtUtc: _roundToSecond(clock()),
      ),
    );
    final body = updated.toJson();
    await store.commitMutation(
      MutationDraft(
        mutationId: ids(),
        aggregateType: cardioSessionAggregateType,
        aggregateId: id,
        operation: LocalMutationOperation.update,
        baseVersion: old.serverVersion,
        body: body,
        envelope: _pending(old, body),
        createdAtUtc: clock().toUtc(),
      ),
    );
    _changed();
    return updated;
  }

  static void _checkIncline(CardioActivityType type, double? incline) {
    if (incline == null) return;
    if (!type.hasIncline) {
      throw ArgumentError.value(
        incline,
        'inclinePercent',
        'Nur das Laufband hat eine Steigung.',
      );
    }
    if (!isValidInclinePercent(incline)) {
      throw ArgumentError.value(
        incline,
        'inclinePercent',
        'Erlaubt sind 0 bis 30 % mit einer Nachkommastelle.',
      );
    }
  }

  static UnitEnergyValue _editedEnergy(CardioSession current, double? kcal) {
    if (kcal == current.energyKcal) return current.energy;
    if (kcal == null) return UnitEnergyValue.none;
    return UnitEnergyValue(energyKcal: kcal, method: UnitEnergyMethod.manual);
  }

  /// Speichert die Erholungswerte (Puls beim Beenden und 60 s später) als
  /// Operation `update`. Beide Werte müssen zwischen 25 und 250 liegen.
  Future<CardioSession> saveRecovery(
    String id, {
    required int startBpm,
    required int endBpm,
  }) async {
    for (final bpm in [startBpm, endBpm]) {
      if (bpm < 25 || bpm > 250) {
        throw ArgumentError.value(bpm, 'bpm', 'Erlaubt sind 25 bis 250.');
      }
    }
    final old = await _required(id);
    final current = CardioSession.fromJson(_map(old.workingCopy));
    if (current.deletedAtUtc != null) {
      throw StateError('Die Cardio-Einheit ist gelöscht.');
    }
    final updated = current.copyWith(
      recovery: () => (startBpm: startBpm, endBpm: endBpm),
      updatedAtUtc: _roundToSecond(clock()),
    );
    final body = updated.toJson();
    await store.commitMutation(
      MutationDraft(
        mutationId: ids(),
        aggregateType: cardioSessionAggregateType,
        aggregateId: id,
        operation: LocalMutationOperation.update,
        baseVersion: old.serverVersion,
        body: body,
        envelope: _pending(old, body),
        createdAtUtc: clock().toUtc(),
      ),
    );
    _changed();
    return updated;
  }

  /// Löscht die Einheit lokal sofort aus der Liste; der Server folgt über Sync.
  /// Die lokale Strecke (#823) verschwindet in derselben Transaktion.
  Future<void> deleteSession(String id) async {
    final old = await _required(id);
    final current = CardioSession.fromJson(_map(old.workingCopy));
    if (current.deletedAtUtc != null) return;
    final now = _roundToSecond(clock());
    final body = current
        .copyWith(deletedAtUtc: () => now, updatedAtUtc: now)
        .toJson();
    await store.commitMutation(
      alsoInTransaction: () => tracks.deleteInTransaction(id),
      MutationDraft(
        mutationId: ids(),
        aggregateType: cardioSessionAggregateType,
        aggregateId: id,
        operation: LocalMutationOperation.delete,
        baseVersion: old.serverVersion,
        body: body,
        envelope: _pending(old, body),
        createdAtUtc: now,
      ),
    );
    _changed();
  }

  /// Laufender Entwurf; null ohne laufende Einheit oder bei unlesbarem Stand.
  Future<CardioDraft?> readDraft() async {
    final raw = await store.readSyncMetadata(cardioDraftMetadataKey);
    if (raw is! Map<String, dynamic>) return null;
    try {
      return CardioDraft.fromJson(raw);
    } on Object {
      return null;
    }
  }

  Future<void> writeDraft(CardioDraft draft) =>
      store.writeSyncMetadata(cardioDraftMetadataKey, draft.toJson());

  Future<void> clearDraft() => store.deleteSyncMetadata(cardioDraftMetadataKey);

  Future<LocalAggregateEnvelope<Object?>> _required(String id) async =>
      await store.readAggregate(cardioSessionAggregateType, id) ??
      (throw StateError('Die Cardio-Einheit ist nicht verfügbar.'));
}

LocalAggregateEnvelope<Object?> _pending(
  LocalAggregateEnvelope<Object?> prior,
  Object? value,
) => LocalAggregateEnvelope(
  aggregateId: prior.aggregateId,
  serverSnapshot: prior.serverSnapshot,
  workingCopy: value,
  serverVersion: prior.serverVersion,
  optimisticVersion: prior.optimisticVersion + 1,
  syncState: LocalSyncState.pending,
);

Map<String, dynamic> _map(Object? value) => value is Map<String, dynamic>
    ? value
    : throw const FormatException('Expected cardio object.');

DateTime _roundToSecond(DateTime value) {
  final utc = value.toUtc();
  return DateTime.utc(
    utc.year,
    utc.month,
    utc.day,
    utc.hour,
    utc.minute,
    utc.second,
  );
}

String _newUuidV4() {
  final random = Random.secure();
  final bytes = List<int>.generate(16, (_) => random.nextInt(256));
  bytes[6] = (bytes[6] & 0x0f) | 0x40;
  bytes[8] = (bytes[8] & 0x3f) | 0x80;
  final hex = bytes
      .map((byte) => byte.toRadixString(16).padLeft(2, '0'))
      .join();
  return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-${hex.substring(12, 16)}-${hex.substring(16, 20)}-${hex.substring(20)}';
}
