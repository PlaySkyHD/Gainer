import 'dart:async';
import 'dart:math';

import '../../../domain/models/body/body_tracking.dart';
import '../../../domain/models/health/daily_recovery.dart';
import '../../models/local/local_aggregate.dart';
import '../../models/local/local_mutation.dart';
import '../health/daily_recovery_repository.dart';
import '../nutrition/nutrition_repository.dart' show NutritionSaveException;
import '../sync/day_row_selection.dart';
import '../sync/local_sync_store.dart';

typedef BodyIdFactory = String Function();

const _bodyGoalType = 'body-goal';
const _dailyCheckInType = 'daily-check-in';

class BodyTrackingSnapshot {
  const BodyTrackingSnapshot({
    required this.activeGoal,
    required this.goalHistory,
    required this.checkIns,
    this.pendingResting = const [],
    this.recoveryDays = const [],
  });

  final ({String id, BodyGoal value})? activeGoal;
  final List<({String id, BodyGoal value})> goalHistory;
  final List<({String id, DailyCheckIn value})> checkIns;

  /// Gemessene Ruhewerte von Tagen ohne Check-in (warten auf den Check-in).
  final List<RestingEntry> pendingResting;

  /// Erholungswerte aus Apple Health, getrennt von den Check-ins.
  final List<DailyRecoveryDay> recoveryDays;

  /// Ruhewerte aus Check-ins und wartende Werte, ältester Tag zuerst.
  List<RestingEntry> get restingEntries {
    final entries = <RestingEntry>[
      for (final item in checkIns)
        if (item.value.restingHeartRateBpm != null ||
            item.value.restingHrvMs != null)
          RestingEntry(
            localDate: item.value.localDate,
            restingHeartRateBpm: item.value.restingHeartRateBpm,
            restingHrvMs: item.value.restingHrvMs,
          ),
      ...pendingResting,
    ]..sort((a, b) => a.localDate.compareTo(b.localDate));
    return List.unmodifiable(entries);
  }
}

/// Ergebnis von [BodyRepository.recordRestingMeasurement].
enum RestingMeasurementStatus {
  /// In den Check-in des Tages geschrieben.
  savedToCheckIn,

  /// Kein Check-in für den Tag: lokal gemerkt, bis er gespeichert wird.
  pending,
}

/// Sync-Metadatum mit den wartenden Ruhewerten je Tag.
const _pendingRestingKey = 'body-resting-pending';

enum HealthCheckInCommitStatus { imported, duplicate, dayConflict }

/// Jüngste fremde Gewichtsmessung eines Tages für
/// [BodyRepository.autoImportHealthWeights], mit allen fremden Werten des
/// Tages (auf zwei Stellen gerundet).
typedef HealthWeightCandidate = ({
  String probeId,
  String localDate,
  double weightKg,
  Set<double> healthValuesOfDay,
});

/// Lokales Ledger der übernommenen Health-Gewichtsproben je Konto.
const _healthLedgerKey = 'health-ledger:body-mass';

class HealthCheckInCommitResult {
  const HealthCheckInCommitResult(this.status, {this.checkInId});
  final HealthCheckInCommitStatus status;
  final String? checkInId;
}

/// Local-first body tracking backed by the account-bound SQLite outbox.
class BodyRepository {
  BodyRepository({
    required this.store,
    BodyIdFactory? ids,
    DateTime Function()? clock,
    this.transactionFaultForTesting,
  }) : ids = ids ?? _newUuidV4,
       clock = clock ?? DateTime.now;

  final LocalSyncStore store;
  final BodyIdFactory ids;
  final DateTime Function() clock;
  final void Function()? transactionFaultForTesting;

  /// Läuft vor dem Commit eines Check-ins; Tests stellen damit eine
  /// Überlappung nach dem Lesen nach.
  Future<void> Function()? beforeCheckInCommitForTesting;

  Future<void>? _checkInLock;
  static const _maxCheckInAttempts = 3;

  /// Legt alle Check-in-Schreiber hinter eine Warteschlange. Ein Check-in ist
  /// ein Lesen-Ändern-Schreiben auf einer Zeile je Tag; ohne Warteschlange
  /// überschreibt der spätere Schreiber die Felder des früheren, und zwei
  /// Schreiber für einen Tag ohne Check-in legen zwei Zeilen an. Eine
  /// gemeinsame Schlange (statt je Tag) deckt auch [flushPendingResting] ab,
  /// das mehrere Tage und das gemeinsame Metadatum der wartenden Werte
  /// berührt. Die Aktion startet ohne Vorgänger sofort.
  ///
  /// Hat sich die gelesene Zeile beim Commit geändert (Pull, Bestätigung),
  /// wirft der Store [LocalResourceChangedException]; dann liest [action]
  /// neu.
  Future<T> _serializedCheckIn<T>(Future<T> Function() action) =>
      _lockedCheckIn(() => _retryingCheckIn(action));

  /// Nur die Warteschlange von [_serializedCheckIn], ohne Wiederholung.
  Future<T> _lockedCheckIn<T>(Future<T> Function() action) async {
    final previous = _checkInLock;
    final mine = Completer<void>();
    _checkInLock = mine.future;
    if (previous != null) await previous;
    try {
      return await action();
    } finally {
      if (identical(_checkInLock, mine.future)) _checkInLock = null;
      mine.complete();
    }
  }

  /// Nur die Wiederholung von [_serializedCheckIn]; läuft in der
  /// Warteschlange.
  Future<T> _retryingCheckIn<T>(Future<T> Function() action) async {
    for (var attempt = 1; ; attempt++) {
      try {
        return await action();
      } on LocalResourceChangedException {
        if (attempt >= _maxCheckInAttempts) {
          throw const NutritionSaveException(
            'Der Check-in hat sich gerade beim Synchronisieren geändert. '
            'Bitte versuche es noch einmal.',
          );
        }
      }
    }
  }

  Future<BodyTrackingSnapshot> read() async {
    final goals = await store.readAggregates(_bodyGoalType);
    // Je Datum eine Zeile, die bestätigte zuerst: Übernahm ein Pull einen
    // lokalen Check-in nicht, erschiene der Tag sonst doppelt (#322).
    final checkIns = onePerLocalDate(
      await store.readAggregates(_dailyCheckInType),
    );
    final parsedGoals = [
      for (final item in goals)
        (
          id: item.aggregateId,
          value: BodyGoal.fromJson(_map(item.workingCopy)),
        ),
    ];
    final active = parsedGoals.where((item) => item.value.isActive).toList();
    final history = parsedGoals.where((item) => !item.value.isActive).toList()
      ..sort(
        (left, right) => right.value.startDate.compareTo(left.value.startDate),
      );
    final parsedCheckIns =
        [
          for (final item in checkIns)
            (
              id: item.aggregateId,
              value: DailyCheckIn.fromJson(_map(item.workingCopy)),
            ),
        ]..sort(
          (left, right) =>
              right.value.localDate.compareTo(left.value.localDate),
        );
    if (active.length > 1) {
      throw StateError(
        'The local body-goal state contains multiple active goals.',
      );
    }
    return BodyTrackingSnapshot(
      activeGoal: active.isEmpty ? null : active.single,
      goalHistory: List.unmodifiable(history),
      checkIns: List.unmodifiable(parsedCheckIns),
      recoveryDays: await DailyRecoveryRepository(
        store: store,
        ids: ids,
        clock: clock,
      ).readAll(),
      pendingResting: [
        for (final entry in (await _readPending()).entries)
          RestingEntry(
            localDate: entry.key,
            restingHeartRateBpm: entry.value.heartRate,
            restingHrvMs: entry.value.hrv,
            isPending: true,
          ),
      ],
    );
  }

  Future<Map<String, ({int? heartRate, int? hrv})>> _readPending() async {
    final raw = await store.readSyncMetadata(_pendingRestingKey);
    if (raw is! Map<String, dynamic>) return {};
    final result = <String, ({int? heartRate, int? hrv})>{};
    for (final entry in raw.entries) {
      final value = entry.value;
      if (value is! Map<String, dynamic>) continue;
      result[entry.key] = (
        heartRate: (value['restingHeartRateBpm'] as num?)?.toInt(),
        hrv: (value['restingHrvMs'] as num?)?.toInt(),
      );
    }
    return result;
  }

  Future<void> _writePending(
    Map<String, ({int? heartRate, int? hrv})> pending,
  ) async {
    if (pending.isEmpty) {
      await store.deleteSyncMetadata(_pendingRestingKey);
      return;
    }
    await store.writeSyncMetadata(_pendingRestingKey, {
      for (final entry in pending.entries)
        entry.key: {
          'restingHeartRateBpm': entry.value.heartRate,
          'restingHrvMs': entry.value.hrv,
        },
    });
  }

  /// Schreibt Ruhepuls und HRV (jeweils 25–150 bpm bzw. 1–300 ms) in den
  /// Check-in von [localDate]. Existiert der Check-in, wird er korrigiert
  /// (Operation `update`, übrige Werte bleiben). Fehlt er, verlangt der
  /// Check-in ein Gewicht: Die Werte werden lokal als „wartender Wert“
  /// gemerkt und beim nächsten Speichern des Check-ins dieses Tages
  /// mitgeschrieben ([saveCheckIn], [flushPendingResting]).
  ///
  /// Ohne [restingHrvMs] (Ruhemessung mit der Apple Watch ohne SDNN-Wert)
  /// bleibt eine vorhandene HRV des Tages unverändert.
  Future<RestingMeasurementStatus> recordRestingMeasurement({
    required String localDate,
    required int restingHeartRateBpm,
    int? restingHrvMs,
  }) async {
    validateDailyCheckIn(
      DailyCheckInInput(
        localDate: localDate,
        weightKg: 1,
        caloriesKcal: null,
        proteinGrams: null,
        carbohydrateGrams: null,
        fatGrams: null,
        steps: null,
        sleepMinutes: null,
        restingHeartRateBpm: restingHeartRateBpm,
        restingHrvMs: restingHrvMs,
      ),
    );
    return _serializedCheckIn(() async {
      final existing = pickDayRow(
        await store.readAggregates(_dailyCheckInType),
        localDate,
      );
      if (existing == null) {
        final pending = await _readPending();
        pending[localDate] = (
          heartRate: restingHeartRateBpm,
          hrv: restingHrvMs ?? pending[localDate]?.hrv,
        );
        await _writePending(pending);
        return RestingMeasurementStatus.pending;
      }
      final prior = DailyCheckIn.fromJson(_map(existing.workingCopy));
      await _writeCheckIn(
        existing: existing,
        checkIn: _copyCheckIn(
          prior,
          restingHeartRateBpm: restingHeartRateBpm,
          restingHrvMs: restingHrvMs,
          updatedAtUtc: clock().toUtc().toIso8601String(),
        ),
      );
      return RestingMeasurementStatus.savedToCheckIn;
    });
  }

  /// Setzt nur die Schritte eines vorhandenen Check-ins, z. B. die fertige
  /// Tagessumme aus Apple Health. Liefert true, wenn sich etwas geändert hat;
  /// ohne Check-in für den Tag oder bei gleichem Wert bleibt alles unverändert.
  Future<bool> updateSteps({
    required String localDate,
    required int steps,
  }) async {
    validateDailyCheckIn(
      DailyCheckInInput(
        localDate: localDate,
        weightKg: 1,
        caloriesKcal: null,
        proteinGrams: null,
        carbohydrateGrams: null,
        fatGrams: null,
        steps: steps,
        sleepMinutes: null,
      ),
    );
    return _serializedCheckIn(() async {
      final existing = pickDayRow(
        await store.readAggregates(_dailyCheckInType),
        localDate,
      );
      if (existing == null) return false;
      final prior = DailyCheckIn.fromJson(_map(existing.workingCopy));
      if (prior.steps == steps) return false;
      await _writeCheckIn(
        existing: existing,
        checkIn: DailyCheckIn(
          localDate: prior.localDate,
          weightKg: prior.weightKg,
          caloriesKcal: prior.caloriesKcal,
          proteinGrams: prior.proteinGrams,
          carbohydrateGrams: prior.carbohydrateGrams,
          fatGrams: prior.fatGrams,
          steps: steps,
          sleepMinutes: prior.sleepMinutes,
          restingHeartRateBpm: prior.restingHeartRateBpm,
          restingHrvMs: prior.restingHrvMs,
          bodyFatPercent: prior.bodyFatPercent,
          leanBodyMassKg: prior.leanBodyMassKg,
          createdAtUtc: prior.createdAtUtc,
          updatedAtUtc: clock().toUtc().toIso8601String(),
        ),
      );
      return true;
    });
  }

  /// Setzt Körperfett und fettfreie Masse eines vorhandenen Check-ins, z. B.
  /// die letzte Waagenmessung des Tages aus Apple Health. `null` lässt den
  /// gespeicherten Wert stehen; eine fettfreie Masse, die nicht unter dem
  /// Gewicht des Check-ins liegt, wird übergangen. Liefert true, wenn sich
  /// etwas geändert hat; ohne Check-in für den Tag oder bei gleichen Werten
  /// bleibt alles unverändert.
  Future<bool> updateBodyComposition({
    required String localDate,
    double? bodyFatPercent,
    double? leanBodyMassKg,
  }) async {
    _requireBodyComposition(bodyFatPercent, leanBodyMassKg);
    if (bodyFatPercent == null && leanBodyMassKg == null) return false;
    return _serializedCheckIn(() async {
      final existing = pickDayRow(
        await store.readAggregates(_dailyCheckInType),
        localDate,
      );
      if (existing == null) return false;
      final prior = DailyCheckIn.fromJson(_map(existing.workingCopy));
      final fat = bodyFatPercent ?? prior.bodyFatPercent;
      final lean = leanBodyMassKg != null && leanBodyMassKg < prior.weightKg
          ? leanBodyMassKg
          : prior.leanBodyMassKg;
      if (fat == prior.bodyFatPercent && lean == prior.leanBodyMassKg) {
        return false;
      }
      await _writeCheckIn(
        existing: existing,
        checkIn: _copyCheckIn(
          prior,
          restingHeartRateBpm: null,
          restingHrvMs: null,
          bodyFatPercent: fat,
          leanBodyMassKg: lean,
          updatedAtUtc: clock().toUtc().toIso8601String(),
        ),
      );
      return true;
    });
  }

  /// Überträgt wartende Ruhewerte in Check-ins, die es inzwischen gibt (z. B.
  /// aus dem Health-Import). Wartende Werte ohne Check-in bleiben liegen.
  Future<void> flushPendingResting() => _serializedCheckIn(() async {
    final pending = await _readPending();
    if (pending.isEmpty) return;
    final rows = await store.readAggregates(_dailyCheckInType);
    for (final date in [...pending.keys]) {
      final existing = pickDayRow(rows, date);
      if (existing == null) continue;
      final value = pending[date]!;
      final prior = DailyCheckIn.fromJson(_map(existing.workingCopy));
      try {
        await _writeCheckIn(
          existing: existing,
          checkIn: _copyCheckIn(
            prior,
            restingHeartRateBpm: value.heartRate,
            restingHrvMs: value.hrv,
            updatedAtUtc: clock().toUtc().toIso8601String(),
          ),
        );
      } on LocalResourceChangedException {
        // Aufräumarbeit, die das Laden nicht blockieren darf: Der Tag bleibt
        // wartend und wird beim nächsten Aufruf erneut versucht.
        continue;
      }
      // Sofort entfernen: Wiederholt ein Konflikt bei einem späteren Tag den
      // Ablauf, wird ein schon geschriebener Tag nicht noch einmal gesendet.
      pending.remove(date);
      await _writePending(pending);
    }
  });

  Future<void> _writeCheckIn({
    required LocalAggregateEnvelope<Object?> existing,
    required DailyCheckIn checkIn,
  }) async {
    await beforeCheckInCommitForTesting?.call();
    await store.commitMutation(
      MutationDraft(
        mutationId: ids(),
        aggregateType: _dailyCheckInType,
        aggregateId: existing.aggregateId,
        operation: LocalMutationOperation.update,
        baseVersion: existing.serverVersion,
        body: checkIn.toJson(),
        envelope: _pendingEnvelope(existing, checkIn.toJson()),
        resourceExpectations: [_expectation(existing.aggregateId, existing)],
        createdAtUtc: clock().toUtc(),
      ),
    );
  }

  Future<String> activateGoal({
    required BodyGoalKind kind,
    required double startWeightKg,
    required double targetWeightKg,
    required String startDate,
    required String? targetDate,
  }) async {
    validateBodyGoal(
      kind: kind,
      startWeightKg: startWeightKg,
      targetWeightKg: targetWeightKg,
      startDate: startDate,
      targetDate: targetDate,
    );
    final current = await read();
    final active = current.activeGoal;
    final now = clock().toUtc();
    final createdAtUtc = now.toIso8601String();
    final goalId = ids();
    final newGoal = BodyGoal(
      kind: kind,
      startWeightKg: startWeightKg,
      targetWeightKg: targetWeightKg,
      startDate: startDate,
      targetDate: targetDate,
      createdAtUtc: createdAtUtc,
      endedAtUtc: null,
    );
    final related = <String, LocalAggregateEnvelope<Object?>>{};
    String? dependency;
    int? expectedActiveGoalVersion;
    if (active case final previous?) {
      final oldEnvelope = await store.readAggregate(_bodyGoalType, previous.id);
      if (oldEnvelope == null) {
        throw StateError('The active body goal disappeared.');
      }
      expectedActiveGoalVersion = oldEnvelope.serverVersion ?? 1;
      related[_bodyGoalType] = _pendingEnvelope(
        oldEnvelope,
        previous.value.toJson()..['endedAtUtc'] = createdAtUtc,
      );
      final writes =
          (await store.readOutbox(aggregateType: _bodyGoalType))
              .where(
                (item) =>
                    item.aggregateId == previous.id &&
                    item.status != LocalMutationStatus.clean &&
                    item.status != LocalMutationStatus.failed &&
                    item.status != LocalMutationStatus.conflict,
              )
              .toList()
            ..sort((left, right) => right.sequence.compareTo(left.sequence));
      dependency = writes.isEmpty ? null : writes.first.mutationId;
    }
    final payload = {
      ...newGoal.toJson(),
      'expectedActiveGoalId': active?.id,
      'expectedActiveGoalVersion': expectedActiveGoalVersion,
    };
    await store.commitMutation(
      MutationDraft(
        mutationId: ids(),
        aggregateType: _bodyGoalType,
        aggregateId: goalId,
        operation: LocalMutationOperation.create,
        baseVersion: null,
        body: payload,
        envelope: localEnvelope(
          aggregateId: goalId,
          workingCopy: newGoal.toJson(),
        ),
        relatedEnvelopes: [
          for (final entry in related.entries) (entry.key, entry.value),
        ],
        dependsOnMutationId: dependency,
        createdAtUtc: now,
        afterEnvelopeWriteForTesting: transactionFaultForTesting,
      ),
    );
    return goalId;
  }

  /// Speichert den Check-in des Tages. Für Kalorien, Makros, Schritte, Schlaf
  /// Ruhewerte, Körperfett und fettfreie Masse gilt: null = gespeicherten Wert
  /// behalten; Körperfett und fettfreie Masse leert nur das ausdrückliche
  /// `clearBodyFat` bzw. `clearLeanBodyMass`. Schritte sind
  /// Tagessummen und steigen nur, also gewinnt der größere Wert; so
  /// überschreibt ein älterer Health-Stand aus dem offenen Editor keinen
  /// neueren Wert von `HealthStepsSync`.
  Future<String> saveCheckIn(DailyCheckInInput input) {
    validateDailyCheckIn(input);
    return _serializedCheckIn(() => _saveCheckIn(input));
  }

  Future<String> _saveCheckIn(DailyCheckInInput input) async {
    final localDate = input.localDate;
    final weightKg = input.weightKg;
    final caloriesKcal = input.caloriesKcal;
    final proteinGrams = input.proteinGrams;
    final carbohydrateGrams = input.carbohydrateGrams;
    final fatGrams = input.fatGrams;
    final steps = input.steps;
    final sleepMinutes = input.sleepMinutes;
    final restingHeartRateBpm = input.restingHeartRateBpm;
    final restingHrvMs = input.restingHrvMs;
    final now = clock().toUtc();
    final existing = pickDayRow(
      await store.readAggregates(_dailyCheckInType),
      localDate,
    );
    final id = existing?.aggregateId ?? ids();
    final prior = existing == null
        ? null
        : DailyCheckIn.fromJson(_map(existing.workingCopy));
    final storedSteps = prior?.steps;
    final mergedSteps = steps == null || (storedSteps ?? 0) > steps
        ? storedSteps
        : steps;
    // Ruhewerte: ein wartender Wert des Tages (neuere Messung) gewinnt, sonst
    // der übergebene, sonst der bisherige Wert des Check-ins.
    final pending = await _readPending();
    final waiting = pending[localDate];
    final checkIn = DailyCheckIn(
      localDate: localDate,
      weightKg: weightKg,
      caloriesKcal: caloriesKcal ?? prior?.caloriesKcal,
      proteinGrams: proteinGrams ?? prior?.proteinGrams,
      carbohydrateGrams: carbohydrateGrams ?? prior?.carbohydrateGrams,
      fatGrams: fatGrams ?? prior?.fatGrams,
      steps: mergedSteps,
      sleepMinutes: sleepMinutes ?? prior?.sleepMinutes,
      restingHeartRateBpm:
          waiting?.heartRate ??
          restingHeartRateBpm ??
          prior?.restingHeartRateBpm,
      restingHrvMs: waiting?.hrv ?? restingHrvMs ?? prior?.restingHrvMs,
      bodyFatPercent: input.clearBodyFat
          ? null
          : input.bodyFatPercent ?? prior?.bodyFatPercent,
      leanBodyMassKg: input.clearLeanBodyMass
          ? null
          : input.leanBodyMassKg ?? prior?.leanBodyMassKg,
      createdAtUtc: prior?.createdAtUtc ?? now.toIso8601String(),
      updatedAtUtc: now.toIso8601String(),
    );
    await beforeCheckInCommitForTesting?.call();
    await store.commitMutation(
      MutationDraft(
        mutationId: ids(),
        aggregateType: _dailyCheckInType,
        aggregateId: id,
        operation: existing == null
            ? LocalMutationOperation.create
            : LocalMutationOperation.update,
        baseVersion: existing?.serverVersion,
        body: checkIn.toJson(),
        envelope: existing == null
            ? localEnvelope(aggregateId: id, workingCopy: checkIn.toJson())
            : _pendingEnvelope(existing, checkIn.toJson()),
        resourceExpectations: _checkInExpectations(id, localDate, existing),
        createdAtUtc: now,
      ),
    );
    if (waiting != null) {
      pending.remove(localDate);
      await _writePending(pending);
    }
    return id;
  }

  /// Atomically records a reviewed Health weight sample, its ordinary Gainer
  /// check-in mutation, and its account-local idempotency mapping. The probe
  /// identifier is written only to the local Health ledger and never to the
  /// immutable HTTP payload.
  Future<HealthCheckInCommitResult> importHealthWeight({
    required String probeId,
    required String localDate,
    required double weightKg,
    required bool replaceExistingCheckIn,
    required bool Function() sessionGuard,
  }) => _serializedCheckIn(
    () => _importHealthWeight(
      probeId: probeId,
      localDate: localDate,
      weightKg: weightKg,
      replaces: (_, _) => replaceExistingCheckIn,
      sessionGuard: sessionGuard,
      attempt: 0,
    ),
  );

  /// Automatische Übernahme von Gewichtsmessungen (`HealthWeightSync`), je
  /// Tag die jüngste, mit demselben Ledger wie [importHealthWeight]. Ein Tag
  /// ohne Check-in bekommt einen Check-in nur mit dem Gewicht. Ein vorhandener
  /// Check-in behält eine Eingabe: Sein Gewicht wird nur ersetzt, wenn es
  /// selbst ein Health-Wert des Tages ist, also eine fremde Messung des Tages
  /// (`healthValuesOfDay`, auf zwei Stellen gerundet wie auf dem Server) oder
  /// eine früher übernommene Probe desselben Tages laut Ledger. Bleibt der
  /// Check-in, auch bei gleichem Gewicht, wird nichts geschrieben und nichts
  /// im Ledger vermerkt: Ändert sich der Check-in später, kann dieselbe Probe
  /// noch übernommen werden.
  ///
  /// Check-ins und Ledger werden einmal je Aufruf gelesen, in einem Durchgang
  /// der Check-in-Warteschlange; nur Tage, die sich ändern, gehen einzeln
  /// über den Commit (mit eigenem Neulesen und Wiederholen). Ein Fehler
  /// betrifft nur seinen Tag. [sessionGuard] beendet den Durchgang vor jedem
  /// Tag und schützt jeden Commit. Liefert die Zahl geänderter Check-ins.
  Future<int> autoImportHealthWeights(
    List<HealthWeightCandidate> days, {
    required bool Function() sessionGuard,
  }) => _lockedCheckIn(() async {
    final rows = await store.readAggregates(_dailyCheckInType);
    final probes = _healthProbes(
      await store.readSyncMetadata(_healthLedgerKey),
    );
    var changed = 0;
    for (final day in days) {
      if (!sessionGuard()) break;
      if (await _autoImportDay(day, rows, probes, sessionGuard)) changed++;
    }
    return changed;
  });

  /// Ein Tag von [autoImportHealthWeights]: entscheidet am einmal gelesenen
  /// Stand ([rows], [probes]) und schreibt nur, wenn sich der Check-in
  /// ändert. True, wenn er sich geändert hat; ein Fehler betrifft nur ihn.
  Future<bool> _autoImportDay(
    HealthWeightCandidate day,
    List<LocalAggregateEnvelope<Object?>> rows,
    Map<String, dynamic> probes,
    bool Function() sessionGuard,
  ) async {
    if (probes.containsKey(day.probeId)) return false;
    final replaces = _autoReplaces(day);
    final existing = pickDayRow(rows, day.localDate);
    if (existing != null &&
        !replaces(_storedWeight(existing.workingCopy), probes)) {
      return false;
    }
    try {
      final result = await _retryingCheckIn(
        () => _importHealthWeight(
          probeId: day.probeId,
          localDate: day.localDate,
          weightKg: day.weightKg,
          replaces: replaces,
          sessionGuard: sessionGuard,
          attempt: 0,
        ),
      );
      return result.status == HealthCheckInCommitStatus.imported;
    } on Object {
      // Nur dieser Tag; der nächste Lauf versucht ihn erneut.
      return false;
    }
  }

  /// Regel „Eingabe behalten“ für [day]: ob ein gespeichertes Gewicht ersetzt
  /// wird (siehe [autoImportHealthWeights]).
  static bool Function(double stored, Map<String, dynamic> probes)
  _autoReplaces(HealthWeightCandidate day) => (stored, probes) {
    final kept = healthWeightKey(stored);
    if (kept == healthWeightKey(day.weightKg)) return false;
    return day.healthValuesOfDay.contains(kept) ||
        _importedOnDay(probes, day.localDate, kept);
  };

  /// Gewicht auf zwei Nachkommastellen, wie der Server es speichert; damit
  /// vergleicht die automatische Übernahme gespeicherte und gemessene Werte.
  static double healthWeightKey(double kilograms) =>
      (kilograms * 100).roundToDouble() / 100;

  Future<HealthCheckInCommitResult> _importHealthWeight({
    required String probeId,
    required String localDate,
    required double weightKg,
    required bool Function(double storedWeightKg, Map<String, dynamic> probes)
    replaces,
    required bool Function() sessionGuard,
    required int attempt,
  }) async {
    if (probeId.isEmpty || probeId.length > 200) {
      throw ArgumentError.value(probeId, 'probeId');
    }
    validateDailyCheckIn(
      DailyCheckInInput(
        localDate: localDate,
        weightKg: weightKg,
        caloriesKcal: null,
        proteinGrams: null,
        carbohydrateGrams: null,
        fatGrams: null,
        steps: null,
        sleepMinutes: null,
      ),
    );
    const ledgerKey = _healthLedgerKey;
    final rawLedger = await store.readSyncMetadata(ledgerKey);
    final probes = _healthProbes(rawLedger);
    if (probes.containsKey(probeId)) {
      final id =
          (probes[probeId] as Map<String, dynamic>?)?['checkInId'] as String?;
      return HealthCheckInCommitResult(
        HealthCheckInCommitStatus.duplicate,
        checkInId: id,
      );
    }
    final existing = pickDayRow(
      await store.readAggregates(_dailyCheckInType),
      localDate,
    );
    if (existing != null &&
        !replaces(_storedWeight(existing.workingCopy), probes)) {
      return HealthCheckInCommitResult(
        HealthCheckInCommitStatus.dayConflict,
        checkInId: existing.aggregateId,
      );
    }
    final now = clock().toUtc();
    final id = existing?.aggregateId ?? ids();
    final previous = existing == null ? null : _map(existing.workingCopy);
    final checkIn = DailyCheckIn(
      localDate: localDate,
      weightKg: weightKg,
      // Gezogene Server-Werte ohne Nachkommastellen stehen als ganze Zahl da.
      caloriesKcal: (previous?['caloriesKcal'] as num?)?.toDouble(),
      proteinGrams: (previous?['proteinGrams'] as num?)?.toDouble(),
      carbohydrateGrams: (previous?['carbohydrateGrams'] as num?)?.toDouble(),
      fatGrams: (previous?['fatGrams'] as num?)?.toDouble(),
      steps: (previous?['steps'] as num?)?.toInt(),
      sleepMinutes: (previous?['sleepMinutes'] as num?)?.toInt(),
      restingHeartRateBpm: (previous?['restingHeartRateBpm'] as num?)?.toInt(),
      restingHrvMs: (previous?['restingHrvMs'] as num?)?.toInt(),
      bodyFatPercent: (previous?['bodyFatPercent'] as num?)?.toDouble(),
      leanBodyMassKg: _leanBelowWeight(previous?['leanBodyMassKg'], weightKg),
      createdAtUtc:
          previous?['createdAtUtc'] as String? ?? now.toIso8601String(),
      updatedAtUtc: now.toIso8601String(),
    );
    probes[probeId] = {
      'localDate': localDate,
      'checkInId': id,
      'weightKg': healthWeightKey(weightKg),
      'importedAtUtc': now.toIso8601String(),
    };
    try {
      await beforeCheckInCommitForTesting?.call();
      await store.commitMutation(
        MutationDraft(
          mutationId: ids(),
          aggregateType: _dailyCheckInType,
          aggregateId: id,
          operation: existing == null
              ? LocalMutationOperation.create
              : LocalMutationOperation.update,
          baseVersion: existing?.serverVersion,
          body: checkIn.toJson(),
          envelope: existing == null
              ? localEnvelope(aggregateId: id, workingCopy: checkIn.toJson())
              : _pendingEnvelope(existing, checkIn.toJson()),
          localMetadataExpectations: {ledgerKey: rawLedger},
          localMetadataWrites: {
            ledgerKey: {'probes': probes},
          },
          resourceExpectations: _checkInExpectations(id, localDate, existing),
          mutationGuard: sessionGuard,
          createdAtUtc: now,
        ),
      );
    } on StateError catch (error) {
      if (attempt < 2 && _isRetryableHealthImportError(error)) {
        return _importHealthWeight(
          probeId: probeId,
          localDate: localDate,
          weightKg: weightKg,
          replaces: replaces,
          sessionGuard: sessionGuard,
          attempt: attempt + 1,
        );
      }
      rethrow;
    }
    return HealthCheckInCommitResult(
      HealthCheckInCommitStatus.imported,
      checkInId: id,
    );
  }
}

/// Körperfett 2–70 % und eine positive fettfreie Masse, wie im Formular; die
/// Grenze „unter dem Gewicht“ prüft [BodyRepository.updateBodyComposition]
/// am gespeicherten Check-in.
void _requireBodyComposition(double? bodyFatPercent, double? leanBodyMassKg) {
  if (bodyFatPercent != null &&
      (!bodyFatPercent.isFinite || bodyFatPercent < 2 || bodyFatPercent > 70)) {
    throw ArgumentError.value(bodyFatPercent, 'bodyFatPercent');
  }
  if (leanBodyMassKg != null &&
      (!leanBodyMassKg.isFinite || leanBodyMassKg <= 0)) {
    throw ArgumentError.value(leanBodyMassKg, 'leanBodyMassKg');
  }
}

/// Erwartet beim Commit den gelesenen Stand der Zeile ([existing]) oder, für
/// einen neuen Check-in, dass es die Zeile noch nicht gibt.
LocalResourceExpectation _expectation(
  String id,
  LocalAggregateEnvelope<Object?>? existing,
) => LocalResourceExpectation(
  aggregateType: _dailyCheckInType,
  aggregateId: id,
  optimisticVersion: existing?.optimisticVersion,
  serverVersion: existing?.serverVersion,
);

/// Wie [_expectation]; ein neuer Check-in erwartet zusätzlich, dass bis zum
/// Commit keine andere Zeile für [localDate] entstanden ist. Ein Pull kann
/// den Server-Check-in des Tages unter einer anderen ID schreiben; der Server
/// lehnt einen zweiten Check-in je Tag ab und der Eintrag hinge in der Outbox.
/// Der Store wirft dann [LocalResourceChangedException] und
/// [BodyRepository._serializedCheckIn] liest neu und ändert die Serverzeile.
List<LocalResourceExpectation> _checkInExpectations(
  String id,
  String localDate,
  LocalAggregateEnvelope<Object?>? existing,
) => [
  _expectation(id, existing),
  if (existing == null)
    LocalUniqueFieldExpectation(
      aggregateType: _dailyCheckInType,
      aggregateId: id,
      field: 'localDate',
      value: localDate,
    ),
];

/// Übernommene fettfreie Masse nur, solange sie unter dem neuen Gewicht liegt;
/// sonst gehört sie zu einer anderen Messung und verfällt.
double? _leanBelowWeight(Object? stored, double weightKg) {
  final lean = (stored as num?)?.toDouble();
  return lean != null && lean < weightKg ? lean : null;
}

DailyCheckIn _copyCheckIn(
  DailyCheckIn prior, {
  required int? restingHeartRateBpm,
  required int? restingHrvMs,
  double? bodyFatPercent,
  double? leanBodyMassKg,
  required String updatedAtUtc,
}) => DailyCheckIn(
  localDate: prior.localDate,
  weightKg: prior.weightKg,
  caloriesKcal: prior.caloriesKcal,
  proteinGrams: prior.proteinGrams,
  carbohydrateGrams: prior.carbohydrateGrams,
  fatGrams: prior.fatGrams,
  steps: prior.steps,
  sleepMinutes: prior.sleepMinutes,
  restingHeartRateBpm: restingHeartRateBpm ?? prior.restingHeartRateBpm,
  restingHrvMs: restingHrvMs ?? prior.restingHrvMs,
  bodyFatPercent: bodyFatPercent ?? prior.bodyFatPercent,
  leanBodyMassKg: leanBodyMassKg ?? prior.leanBodyMassKg,
  createdAtUtc: prior.createdAtUtc,
  updatedAtUtc: updatedAtUtc,
);

LocalAggregateEnvelope<Object?> _pendingEnvelope(
  LocalAggregateEnvelope<Object?> old,
  Object? workingCopy,
) => LocalAggregateEnvelope(
  aggregateId: old.aggregateId,
  serverSnapshot: old.serverSnapshot,
  workingCopy: workingCopy,
  serverVersion: old.serverVersion,
  optimisticVersion: old.optimisticVersion + 1,
  syncState: LocalSyncState.pending,
);

Map<String, dynamic> _map(Object? value) {
  if (value is! Map<String, dynamic>) {
    throw const FormatException('Expected a local body resource object.');
  }
  return value;
}

Map<String, dynamic> _healthProbes(Object? rawLedger) {
  final ledger = rawLedger is Map<String, dynamic>
      ? Map<String, dynamic>.from(rawLedger)
      : <String, dynamic>{'probes': <String, Object?>{}};
  return ledger['probes'] is Map<String, dynamic>
      ? Map<String, dynamic>.from(ledger['probes'] as Map<String, dynamic>)
      : <String, dynamic>{};
}

/// Gespeichertes Gewicht eines Check-ins; NaN, falls es fehlt (gilt dann
/// nicht als Health-Wert).
double _storedWeight(Object? workingCopy) {
  final weight = workingCopy is Map ? workingCopy['weightKg'] : null;
  return weight is num ? weight.toDouble() : double.nan;
}

/// Ob das Ledger für [localDate] eine übernommene Probe mit [weightKg]
/// (gerundet) kennt. Einträge vor dieser Änderung tragen kein Gewicht.
bool _importedOnDay(
  Map<String, dynamic> probes,
  String localDate,
  double weightKg,
) => probes.values.any(
  (entry) =>
      entry is Map &&
      entry['localDate'] == localDate &&
      entry['weightKg'] is num &&
      (entry['weightKg'] as num).toDouble() == weightKg,
);

/// Nur der Ledger-Konflikt: Ein geänderter Check-in
/// ([LocalResourceChangedException]) wird von [_serializedCheckIn] wiederholt,
/// eine zweite Wiederholung hier würde die Versuche vervielfachen.
bool _isRetryableHealthImportError(StateError error) =>
    error is! LocalResourceChangedException &&
    error.message.contains('Health import state changed');

String _newUuidV4() {
  final random = Random.secure();
  final bytes = List<int>.generate(16, (_) => random.nextInt(256));
  bytes[6] = (bytes[6] & 0x0f) | 0x40;
  bytes[8] = (bytes[8] & 0x3f) | 0x80;
  final hex = bytes
      .map((item) => item.toRadixString(16).padLeft(2, '0'))
      .join();
  return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-'
      '${hex.substring(12, 16)}-${hex.substring(16, 20)}-${hex.substring(20)}';
}
