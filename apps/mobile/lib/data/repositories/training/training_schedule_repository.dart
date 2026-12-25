import '../../../domain/models/training/training_break.dart';
import '../../../domain/models/training/training_plan_model.dart';
import '../../../domain/models/training/training_schedule.dart';
import '../../../domain/models/training/week_streak.dart';
import '../../../domain/models/training/workout_model.dart';
import '../../../domain/models/training/workout_validation.dart';
import '../../models/local/local_aggregate.dart';
import '../../models/local/local_mutation.dart';
import '../sync/local_sync_store.dart';

/// Lokaler Typ des Rhythmus in `LocalResources` (D3a).
const trainingScheduleAggregateType = 'training-schedule';

/// Liest und schreibt den Trainingsrhythmus. Jede Änderung überträgt den
/// vollständigen Stand; ungesendete Änderungen fasst die Outbox zu einem
/// wartenden Eintrag zusammen. Pläne, auf die der Rhythmus verweist, sendet
/// der Sync vorher (siehe `SyncPayloadCodec.referencedAggregateIds`).
/// Ergebnis einer Tagesaktion.
class ScheduleActionResult {
  const ScheduleActionResult.applied(TrainingSchedule this.schedule)
    : message = null;

  const ScheduleActionResult.notPossible()
    : schedule = null,
      message = notPossibleMessage;

  /// Nutzertext, wenn sich der Tag seit dem Öffnen geändert hat.
  static const notPossibleMessage =
      'Diese Aktion ist nicht mehr möglich. Der Tag hat sich inzwischen geändert.';

  /// Neuer Stand; null, wenn nichts geschrieben wurde.
  final TrainingSchedule? schedule;
  final String? message;

  bool get applied => schedule != null;
}

/// Liest und schreibt den Trainingsrhythmus. Jede Änderung überträgt den
/// vollständigen Stand; ungesendete Änderungen fasst die Outbox zu einem
/// wartenden Eintrag zusammen. Pläne, auf die der Rhythmus verweist, sendet
/// der Sync vorher (siehe `SyncPayloadCodec.referencedAggregateIds`).
///
/// Der Server kennt höchstens einen Rhythmus je Nutzer. Deshalb behält der
/// Rhythmus seine ID, solange lokal eine Zeile existiert, auch eine gelöschte
/// (Löschmarke): Ein neuer Rhythmus nach dem Löschen speichert dieselbe ID
/// mit der Version der Löschung als Basis.
class TrainingScheduleRepository {
  TrainingScheduleRepository({
    required this.store,
    required this._ids,
    required this._clock,
    required this._readAllPlans,
    required this._readWorkouts,
    required this._readCardioCompletions,
  });

  final LocalSyncStore store;
  final String Function() _ids;
  final DateTime Function() _clock;
  final Future<List<TrainingPlanModel>> Function() _readAllPlans;

  /// Nicht gelöschte Trainings; mit `from`/`to` nur die, die an diesen
  /// lokalen Tagen begonnen haben.
  final Future<List<Workout>> Function({LocalDay? from, LocalDay? to})
  _readWorkouts;

  /// Pläne ohne Übungen, die Cardio-Einheiten erledigt haben (#1186).
  final Future<List<ScheduleCardioCompletion>> Function()
  _readCardioCompletions;

  /// Heutiger lokaler Kalendertag nach der Repository-Uhr.
  LocalDay today() => LocalDay.of(_clock().toLocal());

  /// Der aktuelle Rhythmus; null, wenn keiner angelegt oder er gelöscht ist.
  Future<TrainingSchedule?> read() async => (await _row())?.live;

  /// Vorschau mit allen Plänen (auch archivierten) und Trainings für heute.
  Future<TrainingScheduleProjection> readProjection() async =>
      _projectionOf(await read(), await _readWorkouts());

  Future<TrainingScheduleProjection> _projectionOf(
    TrainingSchedule? schedule,
    List<Workout> workouts,
  ) async => TrainingScheduleProjection(
    schedule: schedule,
    plans: await _readAllPlans(),
    workouts: workouts,
    cardioCompletions: await _readCardioCompletions(),
    today: today(),
  );

  /// Legt den Rhythmus an oder ändert Modus bzw. Slots. Eine Änderung setzt
  /// Gültig-ab auf heute und verwirft Verschiebungen und Ausnahmen; Pausen und
  /// frühere Wochenziele bleiben. Ist der
  /// Rhythmus effektiv gleich (gleiche Slots, heute derselbe Slot), bleibt
  /// alles unverändert, auch Verschiebungen und Ausnahmen.
  ///
  /// Nur in der Reihenfolge: [weeklyGoal] (null = aus) und [nextPlanId], ein
  /// ausdrücklich gewählter Plan „als Nächstes“ (null = abgeleitet lassen,
  /// eine bestehende Festlegung bleibt, solange der Plan in der Liste
  /// steht). Ändern sich nur diese, bleibt Gültig-ab unverändert.
  Future<TrainingSchedule> saveRhythm({
    required TrainingScheduleMode mode,
    required List<TrainingScheduleSlot> slots,
    int todaySlotIndex = 0,
    String? nextPlanId,
    int? weeklyGoal,
  }) async {
    _validateRhythm(
      plans: await _readAllPlans(),
      mode: mode,
      slots: slots,
      todaySlotIndex: todaySlotIndex,
      nextPlanId: nextPlanId,
      weeklyGoal: weeklyGoal,
    );
    final sequence = mode == TrainingScheduleMode.sequence;

    final day = today();
    final row = await _row();
    final live = row?.live;
    final now = _clock().toUtc();
    if (live != null &&
        live.hasSameRhythm(
          mode: mode,
          slots: slots,
          today: day,
          todaySlotIndex: todaySlotIndex,
        )) {
      if (!sequence) return live;
      return _saveSequenceExtras(
        row!,
        live,
        nextPlanId: nextPlanId,
        weeklyGoal: weeklyGoal,
        now: now,
      );
    }
    final kept = live != null && sequence
        ? live.withRhythm(mode: mode, slots: slots, today: day)
        : null;
    // Nur ohne jede lokale Zeile entsteht eine neue ID.
    final schedule = TrainingSchedule.create(
      scheduleId: row?.envelope.aggregateId ?? _ids(),
      mode: mode,
      slots: slots,
      today: day,
      todaySlotIndex: todaySlotIndex,
      nextPlanId: nextPlanId ?? kept?.nextPlanId,
      nextSetAtUtc: nextPlanId != null ? now : kept?.nextSetAtUtc,
      weeklyGoal: weeklyGoal,
    );
    return _commit(
      schedule.withContinuity(
        (live?.continuity ?? ScheduleContinuity.empty).withGoalChange(
          live?.weeklyGoal,
          schedule.weeklyGoal,
          day,
        ),
      ),
      row?.envelope,
    );
  }

  /// Prüft Slots, Zusatzangaben der Reihenfolge und den heutigen Slot gegen
  /// [plans]; wirft bei ungültigem Rhythmus.
  void _validateRhythm({
    required List<TrainingPlanModel> plans,
    required TrainingScheduleMode mode,
    required List<TrainingScheduleSlot> slots,
    required int todaySlotIndex,
    required String? nextPlanId,
    required int? weeklyGoal,
  }) {
    final active = {
      for (final plan in plans)
        if (!plan.isArchived) plan.planId,
    };
    final message = validateScheduleSlots(mode, slots, active);
    if (message != null) {
      throw WorkoutValidationException({'slots': message});
    }
    if (mode == TrainingScheduleMode.sequence) {
      _validateSequenceExtras(
        slots: slots,
        active: active,
        nextPlanId: nextPlanId,
        weeklyGoal: weeklyGoal,
      );
    }
    final known = {for (final plan in plans) plan.planId};
    if (slots.any(
      (slot) => slot.planId != null && !known.contains(slot.planId),
    )) {
      throw const WorkoutValidationException({
        'slots': 'Der Rhythmus enthält einen unbekannten Plan.',
      });
    }
    if (mode == TrainingScheduleMode.cycle &&
        (todaySlotIndex < 0 || todaySlotIndex >= slots.length)) {
      throw ArgumentError.value(todaySlotIndex, 'todaySlotIndex');
    }
  }

  /// Prüft Wochenziel und den Plan „als Nächstes“ der Reihenfolge.
  void _validateSequenceExtras({
    required List<TrainingScheduleSlot> slots,
    required Set<String> active,
    required String? nextPlanId,
    required int? weeklyGoal,
  }) {
    final extras = validateSequenceExtras(
      slots: slots,
      nextPlanId: nextPlanId,
      weeklyGoal: weeklyGoal,
    );
    if (extras != null) {
      throw WorkoutValidationException({'slots': extras});
    }
    if (nextPlanId != null && !active.contains(nextPlanId)) {
      throw const WorkoutValidationException({
        'slots': 'Der Plan „als Nächstes“ ist archiviert.',
      });
    }
  }

  /// Reihenfolge mit effektiv gleichem Rhythmus: übernimmt nur Wochenziel
  /// und Festlegung „als Nächstes“; ohne Änderung bleibt [live] unverändert.
  Future<TrainingSchedule> _saveSequenceExtras(
    _ScheduleRow row,
    TrainingSchedule live, {
    required String? nextPlanId,
    required int? weeklyGoal,
    required DateTime now,
  }) async {
    var updated = live.weeklyGoal == weeklyGoal
        ? live
        : live
              .copyWith(weeklyGoal: () => weeklyGoal)
              .withContinuity(
                live.continuity.withGoalChange(
                  live.weeklyGoal,
                  weeklyGoal,
                  today(),
                ),
              );
    // Auch derselbe Plan wird neu festgelegt: Eine ältere Festlegung kann
    // durch ein späteres Training abgelöst sein.
    if (nextPlanId != null) {
      updated = updated.withNextPlan(nextPlanId, now);
    }
    if (identical(updated, live)) return live;
    return _commit(updated, row.envelope);
  }

  /// Trägt [value] als Pause ein oder ersetzt damit [replacing]. Überlappende
  /// und direkt anschließende Pausen werden eine. Der Rhythmus selbst bleibt.
  /// Wirft eine [WorkoutValidationException] mit Nutzertext.
  Future<TrainingSchedule> saveBreak(
    TrainingBreak value, {
    TrainingBreak? replacing,
  }) async {
    final message = validateTrainingBreak(value, today());
    if (message != null) throw WorkoutValidationException({'breaks': message});
    return _changeBreaks(replacing, value);
  }

  /// Löscht die Pause [value]; ihre Tage folgen wieder dem Rhythmus.
  Future<TrainingSchedule> deleteBreak(TrainingBreak value) =>
      _changeBreaks(value, null);

  /// Lässt die laufende Pause [value] gestern enden; eine heute begonnene
  /// entfällt.
  Future<TrainingSchedule> endBreak(TrainingBreak value) {
    final yesterday = today().addDays(-1);
    return _changeBreaks(
      value,
      yesterday.isBefore(value.from)
          ? null
          : TrainingBreak(from: value.from, through: yesterday),
    );
  }

  Future<TrainingSchedule> _changeBreaks(
    TrainingBreak? removed,
    TrainingBreak? added,
  ) async {
    final row = await _row();
    final live = row?.live;
    if (row == null || live == null) {
      throw const WorkoutValidationException({
        'breaks': 'Es gibt keinen Rhythmus mehr.',
      });
    }
    final stored = live.continuity.breaks;
    if (removed != null && !stored.contains(removed)) {
      throw const WorkoutValidationException({
        'breaks': 'Diese Pause hat sich inzwischen geändert.',
      });
    }
    final next = live.continuity.withBreaks([
      for (final item in stored)
        if (item != removed) item,
      ?added,
    ]);
    if (next.breaks.length > maxTrainingBreaks) {
      throw const WorkoutValidationException({
        'breaks':
            'Mehr als $maxTrainingBreaks Pausen gehen nicht. '
            'Lösche zuerst alte.',
      });
    }
    return _commit(live.withContinuity(next), row.envelope);
  }

  /// Tagesaktion der Reihenfolge. „Als Nächstes“ wird aus allen Trainings
  /// neu bestimmt; weicht es von dem beim Öffnen ab oder ist der Plan nicht
  /// mehr wählbar, wird nichts geschrieben. Gültig-ab bleibt unverändert.
  Future<ScheduleActionResult> applySequenceAction(
    SequenceAction action,
  ) async {
    final row = await _row();
    final schedule = row?.live;
    if (row == null || schedule == null || !schedule.isSequence) {
      return const ScheduleActionResult.notPossible();
    }
    final projection = await _projectionOf(schedule, await _readWorkouts());
    final now = _clock().toUtc();
    final TrainingSchedule next;
    if (action.expectedNext case final expected?) {
      if (projection.nextInSequence() != expected ||
          projection.sequenceSkipTarget() == null) {
        return const ScheduleActionResult.notPossible();
      }
      next = projection.skipInSequence(now);
    } else {
      final planId = action.planId!;
      if (!projection.sequencePlans.contains(planId)) {
        return const ScheduleActionResult.notPossible();
      }
      if (projection.nextInSequence() == planId) {
        return ScheduleActionResult.applied(schedule);
      }
      next = projection.setNextInSequence(planId, now);
    }
    return ScheduleActionResult.applied(await _commit(next, row.envelope));
  }

  /// Wendet eine Tagesaktion an. Das Training wird im aktuellen Stand neu
  /// gesucht (gleicher Tag, Plan und Ursprungstag); fehlt es dort oder ist
  /// die Aktion nicht mehr zulässig, wird nichts geschrieben.
  Future<ScheduleActionResult> applyAction(
    ScheduledTraining training,
    ScheduleAction action,
  ) async {
    final row = await _row();
    final schedule = row?.live;
    if (row == null || schedule == null) {
      return const ScheduleActionResult.notPossible();
    }
    // Status und Aktionen hängen nur von den Trainings dieses Tages ab.
    final projection = await _projectionOf(
      schedule,
      await _readWorkouts(from: training.date, to: training.date),
    );
    final current = projection
        .day(training.date)
        .trainings
        .where(
          (candidate) =>
              candidate.planId == training.planId &&
              candidate.originDate == training.originDate,
        )
        .firstOrNull;
    if (current == null || !projection.actionsFor(current).contains(action)) {
      return const ScheduleActionResult.notPossible();
    }
    final saved = await _commit(
      projection.apply(current, action),
      row.envelope,
    );
    return ScheduleActionResult.applied(saved);
  }

  /// Löscht den Rhythmus. Lokal verschwindet er sofort; der Server folgt
  /// über Sync. Ein nie gesendeter Rhythmus wird ganz verworfen.
  Future<void> delete() async {
    final row = await _row();
    final schedule = row?.live;
    if (row == null || schedule == null) return;
    await _commit(
      schedule.copyWith(deletedAtUtc: () => _roundToSecond(_clock())),
      row.envelope,
      operation: LocalMutationOperation.delete,
    );
  }

  /// Die lokale Zeile des Rhythmus; eine lebende hat Vorrang vor einer
  /// Löschmarke.
  Future<_ScheduleRow?> _row() async {
    _ScheduleRow? deleted;
    for (final envelope in await store.readAggregates(
      trainingScheduleAggregateType,
    )) {
      final working = envelope.workingCopy;
      if (working is! Map || working['deletedAtUtc'] != null) {
        deleted ??= _ScheduleRow(envelope, null);
        continue;
      }
      return _ScheduleRow(
        envelope,
        TrainingSchedule.fromJson(working.cast<String, Object?>()),
      );
    }
    return deleted;
  }

  /// Entwurf für die Reihenfolge aus [planIds], der erste Plan als Nächstes
  /// und ohne Wochenziel; null, wenn schon ein Rhythmus gilt. Für
  /// [LocalSyncStore.commitMutations]: Die Pläne entstehen in derselben
  /// Transaktion.
  Future<MutationDraft?> draftFirstSequence(
    List<String> planIds, {
    required DateTime createdAtUtc,
  }) async {
    final row = await _row();
    if (row?.live != null) return null;
    final slots = [
      for (final planId in planIds) TrainingScheduleSlot(planId: planId),
    ];
    const mode = TrainingScheduleMode.sequence;
    final message = validateScheduleSlots(mode, slots, planIds.toSet());
    if (message != null) throw WorkoutValidationException({'slots': message});
    return _draft(
      TrainingSchedule.create(
        scheduleId: row?.envelope.aggregateId ?? _ids(),
        mode: mode,
        slots: slots,
        today: today(),
      ),
      row?.envelope,
      createdAtUtc: createdAtUtc,
    );
  }

  /// Schreibt den Stand. Ohne bisherige Zeile ist es ein Anlegen mit Basis 0,
  /// sonst eine Änderung auf Basis der bekannten Serverversion. Eine noch
  /// nicht gesendete Löschung fasst die Outbox mit dem neuen Stand zusammen.
  /// Vor dem Schreiben wird alter Verlauf verdichtet.
  Future<TrainingSchedule> _commit(
    TrainingSchedule schedule,
    LocalAggregateEnvelope<Object?>? old, {
    LocalMutationOperation? operation,
  }) async {
    final compacted = schedule.deletedAtUtc == null
        ? schedule.compacted(today())
        : schedule;
    await store.commitMutation(
      _draft(
        compacted,
        old,
        operation: operation,
        createdAtUtc: _clock().toUtc(),
      ),
    );
    return compacted;
  }

  MutationDraft _draft(
    TrainingSchedule schedule,
    LocalAggregateEnvelope<Object?>? old, {
    required DateTime createdAtUtc,
    LocalMutationOperation? operation,
  }) {
    final body = schedule.toJson();
    final id = schedule.scheduleId;
    return MutationDraft(
      mutationId: _ids(),
      aggregateType: trainingScheduleAggregateType,
      aggregateId: id,
      operation:
          operation ??
          (old == null
              ? LocalMutationOperation.create
              : LocalMutationOperation.update),
      baseVersion: old == null ? 0 : old.serverVersion,
      body: body,
      envelope: old == null
          ? localEnvelope(aggregateId: id, workingCopy: body)
          : LocalAggregateEnvelope<Object?>(
              aggregateId: id,
              serverSnapshot: old.serverSnapshot,
              workingCopy: body,
              serverVersion: old.serverVersion,
              optimisticVersion: old.optimisticVersion + 1,
              syncState: LocalSyncState.pending,
            ),
      createdAtUtc: createdAtUtc,
    );
  }
}

class _ScheduleRow {
  _ScheduleRow(this.envelope, this.live);

  final LocalAggregateEnvelope<Object?> envelope;

  /// Null bei einer Löschmarke.
  final TrainingSchedule? live;
}

DateTime _roundToSecond(DateTime now) {
  final utc = now.toUtc();
  return DateTime.utc(
    utc.year,
    utc.month,
    utc.day,
    utc.hour,
    utc.minute,
    utc.second,
  );
}
