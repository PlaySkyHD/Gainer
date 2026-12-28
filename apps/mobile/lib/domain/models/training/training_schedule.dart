import 'training_break.dart';
import 'training_plan_model.dart';
import 'unknown_wire_value_exception.dart';
import 'week_streak.dart';
import 'workout_model.dart';

/// Lokaler Kalendertag ohne Uhrzeit. Rechnet mit Kalendertagen statt mit
/// 24-Stunden-Dauern, damit ein Sommerzeitwechsel keinen Tag verschiebt.
class LocalDay implements Comparable<LocalDay> {
  LocalDay(int year, int month, int day)
    : this._(DateTime.utc(year, month, day));

  LocalDay._(DateTime utcMidnight)
    : year = utcMidnight.year,
      month = utcMidnight.month,
      day = utcMidnight.day;

  /// Kalendertag eines Zeitpunkts in der Zeitzone, in der er vorliegt.
  /// Für UTC-Zeitpunkte vorher `toLocal()` aufrufen.
  factory LocalDay.of(DateTime moment) =>
      LocalDay(moment.year, moment.month, moment.day);

  /// Liest „YYYY-MM-DD“.
  factory LocalDay.parse(String value) {
    final match = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$').firstMatch(value);
    if (match == null) {
      throw FormatException('Expected a date as YYYY-MM-DD.', value);
    }
    final day = LocalDay(
      int.parse(match.group(1)!),
      int.parse(match.group(2)!),
      int.parse(match.group(3)!),
    );
    if (day.toIso() != value) {
      throw FormatException('Not a calendar date.', value);
    }
    return day;
  }

  final int year;
  final int month;
  final int day;

  DateTime get _utc => DateTime.utc(year, month, day);

  /// 1 = Montag … 7 = Sonntag.
  int get weekday => _utc.weekday;

  LocalDay addDays(int days) => LocalDay(year, month, day + days);

  /// Tage von diesem Tag bis [other]; negativ, wenn [other] davor liegt.
  int daysUntil(LocalDay other) => other._utc.difference(_utc).inDays;

  bool isBefore(LocalDay other) => compareTo(other) < 0;

  bool isAfter(LocalDay other) => compareTo(other) > 0;

  /// „YYYY-MM-DD“, wie im Sync-Vertrag.
  String toIso() =>
      '${year.toString().padLeft(4, '0')}-'
      '${month.toString().padLeft(2, '0')}-'
      '${day.toString().padLeft(2, '0')}';

  /// Lokale Mitternacht dieses Tages, z. B. für Anzeigeformate.
  DateTime toDateTime() => DateTime(year, month, day);

  @override
  int compareTo(LocalDay other) => _utc.compareTo(other._utc);

  @override
  bool operator ==(Object other) =>
      other is LocalDay &&
      other.year == year &&
      other.month == month &&
      other.day == day;

  @override
  int get hashCode => Object.hash(year, month, day);

  @override
  String toString() => toIso();
}

/// Lokaler Tag eines UTC-Zeitpunkts in der Gerätezeitzone.
LocalDay localDayOfUtc(DateTime utc) => LocalDay.of(utc.toLocal());

/// Modus des Rhythmus.
enum TrainingScheduleMode {
  /// Geordnete Folge aus Plänen und Ruhetagen, 1 bis 28 Slots.
  cycle('cycle'),

  /// Sieben Slots von Montag bis Sonntag.
  weekly('weekly'),

  /// Geordnete Liste von 1 bis 28 Plänen ohne Datum und ohne Ruhetage.
  /// Gainer zeigt nur, welcher Plan als Nächstes dran ist.
  sequence('sequence');

  const TrainingScheduleMode(this.wireName);

  final String wireName;

  static TrainingScheduleMode fromWire(Object? value) => values.firstWhere(
    (mode) => mode.wireName == value,
    orElse: () =>
        throw UnknownWireValueException('Unknown schedule mode.', value),
  );
}

/// Ein Tag des Rhythmus: ein Plan oder ein Ruhetag (`planId == null`).
class TrainingScheduleSlot {
  const TrainingScheduleSlot({this.planId});

  const TrainingScheduleSlot.rest() : planId = null;

  factory TrainingScheduleSlot.fromJson(Map<String, Object?> json) =>
      TrainingScheduleSlot(planId: json['planId'] as String?);

  final String? planId;

  bool get isRest => planId == null;

  Map<String, Object?> toJson() => {'planId': planId};

  @override
  bool operator ==(Object other) =>
      other is TrainingScheduleSlot && other.planId == planId;

  @override
  int get hashCode => planId.hashCode;
}

/// „Rhythmus verschieben“: ab [fromDate] rückt der Zyklus um [days] Tage nach.
class TrainingScheduleShift {
  const TrainingScheduleShift({required this.fromDate, required this.days});

  factory TrainingScheduleShift.fromJson(Map<String, Object?> json) =>
      TrainingScheduleShift(
        fromDate: LocalDay.parse(json['fromDate']! as String),
        days: (json['days']! as num).toInt(),
      );

  final LocalDay fromDate;
  final int days;

  /// Die frei werdenden Tage gelten als pausiert.
  bool pauses(LocalDay date) =>
      !date.isBefore(fromDate) && date.isBefore(fromDate.addDays(days));

  Map<String, Object?> toJson() => {'fromDate': fromDate.toIso(), 'days': days};

  @override
  bool operator ==(Object other) =>
      other is TrainingScheduleShift &&
      other.fromDate == fromDate &&
      other.days == days;

  @override
  int get hashCode => Object.hash(fromDate, days);
}

/// Verschiebung (`movedToDate`) oder Überspringen (`movedToDate == null`)
/// eines einzelnen Trainings. Sie gilt nur, solange an [date] noch [planId]
/// vorgesehen ist.
class TrainingScheduleException {
  const TrainingScheduleException({
    required this.date,
    required this.planId,
    this.movedToDate,
  });

  factory TrainingScheduleException.fromJson(Map<String, Object?> json) {
    final moved = json['movedToDate'] as String?;
    return TrainingScheduleException(
      date: LocalDay.parse(json['date']! as String),
      planId: json['planId']! as String,
      movedToDate: moved == null ? null : LocalDay.parse(moved),
    );
  }

  final LocalDay date;
  final String planId;
  final LocalDay? movedToDate;

  bool get isSkip => movedToDate == null;

  Map<String, Object?> toJson() => {
    'date': date.toIso(),
    'planId': planId,
    'movedToDate': movedToDate?.toIso(),
  };

  @override
  bool operator ==(Object other) =>
      other is TrainingScheduleException &&
      other.date == date &&
      other.planId == planId &&
      other.movedToDate == movedToDate;

  @override
  int get hashCode => Object.hash(date, planId, movedToDate);
}

/// Höchstzahl der Slots im Zyklus.
const maxCycleSlots = 28;

/// Höchstzahl der Pläne in der Reihenfolge (wie im Zyklus).
const maxSequencePlans = 28;

/// Spanne des Wochenziels in Trainingstagen.
const minWeeklyGoal = 1;
const maxWeeklyGoal = 7;

/// Höchstzahl an Tagen einer einzelnen Rhythmus-Verschiebung (Vertrag).
const maxShiftDays = 31;

/// Wie viele Tage ein verpasstes Training höchstens zurückliegen darf, um es
/// nachzuholen.
const catchUpWindowDays = 7;

/// Der Trainingsrhythmus eines Nutzers. Die lokale Arbeitskopie hat die Form
/// des Server-Snapshots (D3a); `deletedAtUtc` gibt es nur lokal, solange eine
/// Löschung noch nicht bestätigt ist.
class TrainingSchedule {
  TrainingSchedule({
    required this.scheduleId,
    required this.mode,
    required this.validFrom,
    required List<TrainingScheduleSlot> slots,
    this.anchorDate,
    List<TrainingScheduleShift> shifts = const [],
    List<TrainingScheduleException> exceptions = const [],
    this.updatedAtUtc,
    this.deletedAtUtc,
    this.nextPlanId,
    DateTime? nextSetAtUtc,
    this.weeklyGoal,
  }) : slots = List.unmodifiable(slots),
       nextSetAtUtc = nextSetAtUtc == null
           ? null
           : _roundToSecondUtc(nextSetAtUtc),
       shifts = List.unmodifiable(shifts),
       exceptions = List.unmodifiable(exceptions),
       continuity = ScheduleContinuity.empty;

  TrainingSchedule._with(TrainingSchedule source, this.continuity)
    : scheduleId = source.scheduleId,
      mode = source.mode,
      validFrom = source.validFrom,
      slots = source.slots,
      anchorDate = source.anchorDate,
      shifts = source.shifts,
      exceptions = source.exceptions,
      updatedAtUtc = source.updatedAtUtc,
      deletedAtUtc = source.deletedAtUtc,
      nextPlanId = source.nextPlanId,
      nextSetAtUtc = source.nextSetAtUtc,
      weeklyGoal = source.weeklyGoal;

  factory TrainingSchedule.fromJson(Map<String, Object?> json) {
    final anchor = json['anchorDate'] as String?;
    final updated = json['updatedAtUtc'] as String?;
    final deleted = json['deletedAtUtc'] as String?;
    final nextSet = json['nextSetAtUtc'] as String?;
    List<Map<String, Object?>> list(String key) => [
      for (final entry in (json[key] as List<Object?>? ?? const []))
        (entry! as Map).cast<String, Object?>(),
    ];
    return TrainingSchedule(
      scheduleId: json['scheduleId']! as String,
      mode: TrainingScheduleMode.fromWire(json['mode']),
      anchorDate: anchor == null ? null : LocalDay.parse(anchor),
      validFrom: LocalDay.parse(json['validFrom']! as String),
      slots: [
        for (final slot in list('slots')) TrainingScheduleSlot.fromJson(slot),
      ],
      shifts: [
        for (final shift in list('shifts'))
          TrainingScheduleShift.fromJson(shift),
      ],
      exceptions: [
        for (final exception in list('exceptions'))
          TrainingScheduleException.fromJson(exception),
      ],
      updatedAtUtc: updated == null ? null : DateTime.parse(updated),
      deletedAtUtc: deleted == null ? null : DateTime.parse(deleted),
      nextPlanId: json['nextPlanId'] as String?,
      nextSetAtUtc: nextSet == null ? null : DateTime.parse(nextSet),
      weeklyGoal: (json['weeklyGoal'] as num?)?.toInt(),
    ).withContinuity(
      ScheduleContinuity(
        breaks: [
          for (final item in list('breaks')) TrainingBreak.fromJson(item),
        ],
        goalHistory: [
          for (final item in list('goalHistory'))
            WeeklyGoalPeriod.fromJson(item),
        ],
      ),
    );
  }

  /// Neuer Rhythmus ab [today]. Im Zyklus liegt [todaySlotIndex] auf heute.
  /// [nextPlanId], [nextSetAtUtc] und [weeklyGoal] gelten nur in der
  /// Reihenfolge und entfallen in anderen Modi.
  factory TrainingSchedule.create({
    required String scheduleId,
    required TrainingScheduleMode mode,
    required List<TrainingScheduleSlot> slots,
    required LocalDay today,
    int todaySlotIndex = 0,
    String? nextPlanId,
    DateTime? nextSetAtUtc,
    int? weeklyGoal,
  }) {
    final sequence = mode == TrainingScheduleMode.sequence;
    final pointer = sequence && nextPlanId != null && nextSetAtUtc != null;
    return TrainingSchedule(
      scheduleId: scheduleId,
      mode: mode,
      validFrom: today,
      slots: slots,
      anchorDate: mode == TrainingScheduleMode.cycle
          ? today.addDays(-todaySlotIndex)
          : null,
      nextPlanId: pointer ? nextPlanId : null,
      nextSetAtUtc: pointer ? nextSetAtUtc : null,
      weeklyGoal: sequence ? weeklyGoal : null,
    );
  }

  final String scheduleId;
  final TrainingScheduleMode mode;

  /// Nur im Zyklus: Tag, an dem Slot 0 ohne Verschiebungen liegt.
  final LocalDay? anchorDate;

  /// Tag der letzten Änderung an Modus oder Slots.
  final LocalDay validFrom;
  final List<TrainingScheduleSlot> slots;
  final List<TrainingScheduleShift> shifts;
  final List<TrainingScheduleException> exceptions;
  final DateTime? updatedAtUtc;
  final DateTime? deletedAtUtc;

  /// Nur in der Reihenfolge: manuell festgelegter Plan „als Nächstes“
  /// („Überspringen“, „Als Nächstes festlegen“). Gilt, bis danach ein
  /// Training aus einem Plan der Liste beendet wird.
  final String? nextPlanId;

  /// Zeitpunkt der Festlegung von [nextPlanId] (UTC, sekundengenau); nur
  /// gemeinsam mit [nextPlanId] gesetzt.
  final DateTime? nextSetAtUtc;

  /// Nur in der Reihenfolge: Ziel an Trainingstagen je Woche (1 bis 7);
  /// null heißt aus.
  final int? weeklyGoal;

  /// Pausen und frühere Wochenziele, in jedem Modus.
  final ScheduleContinuity continuity;

  /// Derselbe Rhythmus mit anderen Pausen oder früheren Wochenzielen.
  TrainingSchedule withContinuity(ScheduleContinuity value) =>
      TrainingSchedule._with(this, value);

  bool get isCycle => mode == TrainingScheduleMode.cycle;

  bool get isSequence => mode == TrainingScheduleMode.sequence;

  Map<String, Object?> toJson() => {
    'scheduleId': scheduleId,
    'mode': mode.wireName,
    'anchorDate': isCycle ? anchorDate?.toIso() : null,
    'validFrom': validFrom.toIso(),
    'slots': [for (final slot in slots) slot.toJson()],
    'shifts': [for (final shift in shifts) shift.toJson()],
    'exceptions': [for (final exception in exceptions) exception.toJson()],
    'nextPlanId': isSequence ? nextPlanId : null,
    'nextSetAtUtc': isSequence ? nextSetAtUtc?.toIso8601String() : null,
    'weeklyGoal': isSequence ? weeklyGoal : null,
    'breaks': [for (final item in continuity.breaks) item.toJson()],
    'goalHistory': [for (final item in continuity.goalHistory) item.toJson()],
    if (updatedAtUtc case final updated?)
      'updatedAtUtc': updated.toUtc().toIso8601String(),
    if (deletedAtUtc case final deleted?)
      'deletedAtUtc': deleted.toUtc().toIso8601String(),
  };

  TrainingSchedule copyWith({
    TrainingScheduleMode? mode,
    LocalDay? anchorDate,
    LocalDay? validFrom,
    List<TrainingScheduleSlot>? slots,
    List<TrainingScheduleShift>? shifts,
    List<TrainingScheduleException>? exceptions,
    DateTime? Function()? deletedAtUtc,
    ({String? planId, DateTime? setAtUtc})? nextPlan,
    int? Function()? weeklyGoal,
  }) => TrainingSchedule(
    scheduleId: scheduleId,
    mode: mode ?? this.mode,
    anchorDate: anchorDate ?? this.anchorDate,
    validFrom: validFrom ?? this.validFrom,
    slots: slots ?? this.slots,
    shifts: shifts ?? this.shifts,
    exceptions: exceptions ?? this.exceptions,
    updatedAtUtc: updatedAtUtc,
    deletedAtUtc: deletedAtUtc == null ? this.deletedAtUtc : deletedAtUtc(),
    nextPlanId: nextPlan == null ? nextPlanId : nextPlan.planId,
    nextSetAtUtc: nextPlan == null ? nextSetAtUtc : nextPlan.setAtUtc,
    weeklyGoal: weeklyGoal == null ? this.weeklyGoal : weeklyGoal(),
  ).withContinuity(continuity);

  // Rhythmus ändern

  /// Neuer Modus bzw. neue Slots ab [today]. Verschiebungen und Ausnahmen
  /// beziehen sich auf den alten Rhythmus und entfallen. Plan „als Nächstes“
  /// und Wochenziel gelten nur in der Reihenfolge; ein Plan „als Nächstes“,
  /// der nicht mehr in der Liste steht, entfällt. Pausen bleiben, und ein
  /// dadurch geändertes Wochenziel gilt ab dieser Woche.
  TrainingSchedule withRhythm({
    required TrainingScheduleMode mode,
    required List<TrainingScheduleSlot> slots,
    required LocalDay today,
    int todaySlotIndex = 0,
  }) {
    final sequence = mode == TrainingScheduleMode.sequence;
    final keepsPointer =
        sequence && slots.any((slot) => slot.planId == nextPlanId);
    return TrainingSchedule(
      scheduleId: scheduleId,
      mode: mode,
      validFrom: today,
      slots: slots,
      anchorDate: mode == TrainingScheduleMode.cycle
          ? today.addDays(-todaySlotIndex)
          : null,
      updatedAtUtc: updatedAtUtc,
      nextPlanId: keepsPointer ? nextPlanId : null,
      nextSetAtUtc: keepsPointer ? nextSetAtUtc : null,
      weeklyGoal: sequence ? weeklyGoal : null,
    ).withContinuity(
      continuity.withGoalChange(
        weeklyGoal,
        sequence ? weeklyGoal : null,
        today,
      ),
    );
  }

  /// Nur Reihenfolge: legt [planId] als Nächstes fest, Zeitpunkt [nowUtc].
  /// Gültig-ab bleibt, weil sich weder Modus noch Slots ändern.
  TrainingSchedule withNextPlan(String planId, DateTime nowUtc) {
    if (!isSequence) {
      throw StateError('Nur eine Reihenfolge hat einen Plan als Nächstes.');
    }
    if (!slots.any((slot) => slot.planId == planId)) {
      throw StateError('Der Plan steht nicht in der Reihenfolge.');
    }
    return copyWith(nextPlan: (planId: planId, setAtUtc: nowUtc.toUtc()));
  }

  /// Index des Slots, der im Zyklus heute gilt; null bei festen Tagen,
  /// pausierten Tagen oder vor dem Gültig-ab-Datum.
  int? cycleSlotIndexOn(LocalDay date) {
    final raw = _rawSlot(date);
    return raw is _SlotAt && isCycle ? raw.index : null;
  }

  /// Slot, der im Zyklus für [today] gilt, wie ihn der Editor als „Heute
  /// ist“ zeigt. An einem pausierten Tag ist es der Slot vor dem nächsten
  /// nicht pausierten Tag. Null bei festen Tagen oder ohne Slots.
  int? effectiveCycleIndex(LocalDay today) {
    if (!isCycle || slots.isEmpty) return null;
    for (var offset = 0; offset <= maxShiftDays * 2; offset++) {
      final index = cycleSlotIndexOn(today.addDays(offset));
      if (index != null) return (index - offset) % slots.length;
    }
    return null;
  }

  /// Gleicher Modus, gleiche Slots und im Zyklus heute derselbe Slot wie bei
  /// [todaySlotIndex]. Dann ändert ein Speichern den Rhythmus nicht.
  bool hasSameRhythm({
    required TrainingScheduleMode mode,
    required List<TrainingScheduleSlot> slots,
    required LocalDay today,
    int todaySlotIndex = 0,
  }) {
    if (mode != this.mode || slots.length != this.slots.length) return false;
    for (var i = 0; i < slots.length; i++) {
      if (slots[i] != this.slots[i]) return false;
    }
    return !isCycle || effectiveCycleIndex(today) == todaySlotIndex;
  }

  /// Verschiebungen, die vor [boundary] enden, gehen in den Anker ein.
  ({LocalDay? anchor, List<TrainingScheduleShift> keptShifts}) _foldShifts(
    LocalDay boundary,
  ) {
    var anchor = anchorDate;
    final keptShifts = <TrainingScheduleShift>[];
    for (final shift in shifts) {
      if (anchor != null &&
          !shift.fromDate.addDays(shift.days).isAfter(boundary)) {
        anchor = anchor.addDays(shift.days);
      } else {
        keptShifts.add(shift);
      }
    }
    return (anchor: anchor, keptShifts: keptShifts);
  }

  /// Wie viele Tage die Vergangenheit beim Verdichten mindestens unverändert
  /// bleibt (gut 13 Monate).
  static const compactionKeepDays = 400;

  /// Entfernt Verlauf, der für die Vorschau ab `today - keepDays` keine Rolle
  /// mehr spielt, damit Verschiebungen und Ausnahmen nicht unbegrenzt
  /// wachsen (Server-Obergrenze 1000):
  /// - Ausnahmen, deren Tag und Ziel vor der Grenze liegen, entfallen.
  /// - Verschiebungen, die vor der Grenze enden, gehen in den Anker ein.
  /// - Gültig-ab rückt bis zur Grenze vor.
  /// Die Vorschau ab der Grenze bleibt identisch.
  TrainingSchedule compacted(
    LocalDay today, {
    int keepDays = compactionKeepDays,
  }) {
    final cutoff = today.addDays(-keepDays);
    final kept = [
      for (final exception in exceptions)
        if (!exception.date.isBefore(cutoff) ||
            (exception.movedToDate != null &&
                !exception.movedToDate!.isBefore(cutoff)))
          exception,
    ];
    // Eine behaltene Ausnahme gilt nur, solange ihr Tag noch vorgesehen ist;
    // ihr Tag muss deshalb im Gültigkeitsbereich bleiben.
    var boundary = cutoff;
    for (final exception in kept) {
      if (exception.date.isBefore(boundary)) boundary = exception.date;
    }
    if (!validFrom.isBefore(boundary)) {
      if (kept.length == exceptions.length) return this;
      return copyWith(exceptions: kept);
    }
    final (:anchor, :keptShifts) = _foldShifts(boundary);
    return TrainingSchedule(
      scheduleId: scheduleId,
      mode: mode,
      anchorDate: anchor,
      validFrom: boundary,
      slots: slots,
      shifts: keptShifts,
      exceptions: kept,
      updatedAtUtc: updatedAtUtc,
      deletedAtUtc: deletedAtUtc,
      nextPlanId: nextPlanId,
      nextSetAtUtc: nextSetAtUtc,
      weeklyGoal: weeklyGoal,
    ).withContinuity(continuity);
  }

  // Tagesaktionen (reine Funktionen, liefern einen neuen Stand)

  /// Verschiebt den Zyklus ab [from] um [days] Tage. Gibt es schon eine
  /// Verschiebung ab diesem Tag, wächst sie.
  TrainingSchedule shiftRhythm(LocalDay from, int days) {
    if (!isCycle) {
      throw StateError('Nur ein Zyklus lässt sich verschieben.');
    }
    if (days < 1) throw ArgumentError.value(days, 'days');
    final existing = shifts
        .where((shift) => shift.fromDate == from)
        .firstOrNull;
    final total = (existing?.days ?? 0) + days;
    if (total > maxShiftDays) {
      throw StateError('Der Rhythmus lässt sich nicht weiter verschieben.');
    }
    final next = [
      for (final shift in shifts)
        if (shift.fromDate != from) shift,
      TrainingScheduleShift(fromDate: from, days: total),
    ]..sort((a, b) => a.fromDate.compareTo(b.fromDate));
    return copyWith(shifts: next);
  }

  /// Verschiebt nur das Training [planId], das an [date] vorgesehen ist,
  /// auf [target].
  TrainingSchedule moveSingle(LocalDay date, String planId, LocalDay target) =>
      _withException(
        TrainingScheduleException(
          date: date,
          planId: planId,
          movedToDate: target,
        ),
      );

  /// Überspringt das Training [planId], das an [date] vorgesehen ist.
  TrainingSchedule skip(LocalDay date, String planId) =>
      _withException(TrainingScheduleException(date: date, planId: planId));

  /// Hebt die Verschiebung oder das Überspringen von [planId] an [date] auf.
  TrainingSchedule undo(LocalDay date, String planId) => copyWith(
    exceptions: [
      for (final exception in exceptions)
        if (exception.date != date || exception.planId != planId) exception,
    ],
  );

  /// Verpasstes Training von [missedDate] nur für sich auf heute legen.
  TrainingSchedule catchUpToday(
    LocalDay missedDate,
    String planId,
    LocalDay today,
  ) => moveSingle(missedDate, planId, today);

  /// Zyklus ab [missedDate] so verschieben, dass das verpasste Training heute
  /// liegt.
  TrainingSchedule continueFromToday(LocalDay missedDate, LocalDay today) =>
      shiftRhythm(missedDate, missedDate.daysUntil(today));

  TrainingSchedule _withException(TrainingScheduleException next) => copyWith(
    exceptions: [
      for (final exception in exceptions)
        if (exception.date != next.date || exception.planId != next.planId)
          exception,
      next,
    ],
  );

  // Vorschau

  _RawSlot _rawSlot(LocalDay date) {
    // Die Reihenfolge plant keinen Tag: jeder Tag ist wie ohne Rhythmus.
    if (isSequence) return const _NoSlot();
    if (date.isBefore(validFrom) || slots.isEmpty) return const _NoSlot();
    if (!isCycle) {
      if (slots.length != 7) return const _NoSlot();
      return _SlotAt(date.weekday - 1);
    }
    final anchor = anchorDate;
    if (anchor == null) return const _NoSlot();
    var shifted = 0;
    for (final shift in shifts) {
      if (shift.fromDate.isAfter(date)) continue;
      if (shift.pauses(date)) return const _PausedSlot();
      shifted += shift.days;
    }
    // `%` ist in Dart bei positivem Divisor nie negativ, auch vor dem Anker.
    return _SlotAt((anchor.daysUntil(date) - shifted) % slots.length);
  }
}

DateTime _roundToSecondUtc(DateTime moment) {
  final utc = moment.toUtc();
  return DateTime.utc(
    utc.year,
    utc.month,
    utc.day,
    utc.hour,
    utc.minute,
    utc.second,
  );
}

sealed class _RawSlot {
  const _RawSlot();
}

class _NoSlot extends _RawSlot {
  const _NoSlot();
}

class _PausedSlot extends _RawSlot {
  const _PausedSlot();
}

class _SlotAt extends _RawSlot {
  const _SlotAt(this.index);
  final int index;
}

/// Was der Rhythmus selbst für einen Tag vorsieht, vor Ausnahmen.
enum ScheduleBaseKind {
  /// Kein Rhythmus oder vor dem Gültig-ab-Datum.
  none,

  /// Ruhetag, auch für einen Slot mit archiviertem Plan.
  rest,

  /// Durch „Rhythmus verschieben“ frei gewordener Tag; keine Pause des
  /// Nutzers ([ScheduleDay.trainingBreak]).
  paused,

  /// Ein aktiver Plan ist vorgesehen.
  training,
}

/// Status eines geplanten Trainings an seinem Tag.
enum ScheduledTrainingStatus {
  /// Heute oder künftig, noch nicht erledigt.
  planned,

  /// Ein beendetes Training aus diesem Plan wurde an dem Tag gestartet, oder
  /// Cardio allein hat den Plan erledigt.
  done,

  /// Vergangen, an dem Tag wurde kein Training beendet.
  missed,

  /// Vergangen, an dem Tag wurde ein anderes Training beendet.
  insteadOf,

  /// Nur dieses Training liegt auf einem anderen Tag.
  moved,

  /// Dieses Training fällt weg.
  skipped,

  /// Wäre geplant oder verpasst, aber sein Tag liegt in einer Pause.
  onBreak,
}

/// Eine Cardio-Einheit, die einen Plan ohne Übungen allein erledigt hat
/// (#1186); sie zählt für den lokalen Tag ihres Starts.
typedef ScheduleCardioCompletion = ({
  String sessionId,
  String planId,
  DateTime startedAtUtc,
  DateTime endedAtUtc,
});

/// Ein geplantes Training an einem Tag.
class ScheduledTraining {
  const ScheduledTraining({
    required this.planId,
    required this.planName,
    required this.date,
    required this.originDate,
    required this.status,
    this.movedToDate,
    this.completion = const (workouts: [], cardio: []),
    this.instead = const [],
  });

  final String planId;
  final String planName;

  /// Tag, an dem das Training angezeigt wird.
  final LocalDay date;

  /// Tag, an dem der Rhythmus es vorsieht. Weicht bei verschobenen
  /// (hineingeschobenen) Trainings von [date] ab.
  final LocalDay originDate;
  final ScheduledTrainingStatus status;

  /// Ziel einer Verschiebung bei Status [ScheduledTrainingStatus.moved].
  final LocalDay? movedToDate;

  /// Beendete Trainings aus diesem Plan an diesem Tag.
  List<Workout> get completedBy => completion.workouts;

  /// Cardio-Einheiten, die diesen Plan ohne Übungen an diesem Tag erledigt haben.
  List<ScheduleCardioCompletion> get completedByCardio => completion.cardio;

  /// Was diesen Plan an diesem Tag erledigt hat.
  final ({List<Workout> workouts, List<ScheduleCardioCompletion> cardio})
  completion;

  /// Bei [ScheduledTrainingStatus.insteadOf]: die stattdessen beendeten Trainings.
  final List<Workout> instead;

  /// Durch eine Ausnahme von einem anderen Tag hierher verschoben.
  bool get isMovedIn => originDate != date;

  /// Kann der Nutzer es noch an [date] trainieren (geplant, nicht erledigt)?
  bool get isOpen => status == ScheduledTrainingStatus.planned;
}

/// Ein Tag der Vorschau mit allen geplanten Trainings.
class ScheduleDay {
  const ScheduleDay({
    required this.date,
    required this.baseKind,
    required this.trainings,
    this.slotIndex,
    this.archivedPlanId,
    this.trainingBreak,
  });

  final LocalDay date;
  final ScheduleBaseKind baseKind;

  /// Pause des Nutzers, in der dieser Tag liegt, auch ohne geplantes Training
  /// und in der Reihenfolge; sonst null.
  final TrainingBreak? trainingBreak;

  bool get isBreak => trainingBreak != null;

  /// Slot des Rhythmus an diesem Tag; null ohne Rhythmus und an pausierten Tagen.
  final int? slotIndex;

  /// Plan im Slot, der archiviert ist und deshalb als Ruhetag zählt.
  final String? archivedPlanId;

  /// Das vom Rhythmus vorgesehene Training (auch verschoben oder übersprungen)
  /// und alle hierher verschobenen Trainings.
  final List<ScheduledTraining> trainings;

  /// Trainings, die an diesem Tag tatsächlich anstehen oder erledigt wurden.
  List<ScheduledTraining> get effective => [
    for (final training in trainings)
      if (training.status != ScheduledTrainingStatus.moved &&
          training.status != ScheduledTrainingStatus.skipped &&
          training.status != ScheduledTrainingStatus.onBreak)
        training,
  ];

  /// Kein Training steht an: Ruhetag, Pause oder alles verschoben.
  bool get isFree => effective.isEmpty;
}

/// Abschluss eines Plans der Reihenfolge durch ein Training oder nur Cardio.
typedef _Completion = ({String id, String? planId, DateTime endedAtUtc});

/// Berechnet die Vorschau eines Rhythmus. Rein und deterministisch: Pläne,
/// Trainings und der heutige Tag werden übergeben.
class TrainingScheduleProjection {
  TrainingScheduleProjection({
    required this.schedule,
    required List<TrainingPlanModel> plans,
    required List<Workout> workouts,
    required this.today,
    List<ScheduleCardioCompletion> cardioCompletions = const [],
    LocalDay Function(DateTime utc) localDayOf = localDayOfUtc,
  }) : _plans = {for (final plan in plans) plan.planId: plan},
       _finishedByDay = _groupFinished(workouts, localDayOf),
       _cardioByDay = _groupCardio(cardioCompletions, localDayOf);

  /// Null ohne Rhythmus; dann ist jeder Tag [ScheduleBaseKind.none].
  final TrainingSchedule? schedule;
  final LocalDay today;
  final Map<String, TrainingPlanModel> _plans;
  final Map<LocalDay, List<Workout>> _finishedByDay;
  final Map<LocalDay, List<ScheduleCardioCompletion>> _cardioByDay;

  static Map<LocalDay, List<ScheduleCardioCompletion>> _groupCardio(
    List<ScheduleCardioCompletion> completions,
    LocalDay Function(DateTime utc) localDayOf,
  ) {
    final byDay = <LocalDay, List<ScheduleCardioCompletion>>{};
    for (final completion in completions) {
      byDay
          .putIfAbsent(localDayOf(completion.startedAtUtc), () => [])
          .add(completion);
    }
    return byDay;
  }

  static Map<LocalDay, List<Workout>> _groupFinished(
    List<Workout> workouts,
    LocalDay Function(DateTime utc) localDayOf,
  ) {
    final byDay = <LocalDay, List<Workout>>{};
    for (final workout in workouts) {
      if (workout.endedAtUtc == null || workout.deletedAtUtc != null) continue;
      byDay
          .putIfAbsent(localDayOf(workout.startedAtUtc), () => [])
          .add(workout);
    }
    return byDay;
  }

  TrainingPlanModel? plan(String planId) => _plans[planId];

  /// Alle bekannten Pläne, auch archivierte.
  List<TrainingPlanModel> get plans => List.unmodifiable(_plans.values);

  /// Wurde an [date] ein (nicht gelöschtes) Krafttraining gestartet und
  /// beendet? Gilt auch ohne Rhythmus.
  bool hasFinishedOn(LocalDay date) =>
      _finishedByDay[date]?.isNotEmpty ?? false;

  /// Beendete, nicht gelöschte Krafttrainings, die an [date] begonnen haben.
  List<Workout> finishedOn(LocalDay date) =>
      _finishedByDay[date] ?? const <Workout>[];

  /// Name dessen, was an [date] zuletzt abgeschlossen wurde: der Plan eines
  /// Trainings bzw. sein Titel oder ein allein durch Cardio erledigter Plan
  /// (#1186). Null, wenn an dem Tag nichts abgeschlossen wurde.
  String? lastCompletedOn(LocalDay date) {
    String? name;
    DateTime? end;
    void consider(String candidate, DateTime endedAtUtc) {
      if (end != null && !endedAtUtc.isAfter(end!)) return;
      name = candidate;
      end = endedAtUtc;
    }

    for (final workout in finishedOn(date)) {
      consider(
        _plans[workout.sourcePlanId]?.name ?? workout.title,
        workout.endedAtUtc!,
      );
    }
    for (final completion
        in _cardioByDay[date] ?? const <ScheduleCardioCompletion>[]) {
      consider(planName(completion.planId), completion.endedAtUtc);
    }
    return name;
  }

  // Reihenfolge

  /// Aktive Pläne der Reihenfolge in gespeicherter Ordnung; leer außerhalb
  /// der Reihenfolge.
  List<String> get sequencePlans {
    final active = schedule;
    if (active == null || !active.isSequence) return const [];
    return [
      for (final slot in active.slots)
        if (_isActivePlan(slot.planId)) slot.planId!,
    ];
  }

  /// Der maßgebliche Abschluss W: ein beendetes, nicht gelöschtes Training aus
  /// einem Plan der Liste (auch archiviert) oder ein allein durch Cardio
  /// erledigter Plan der Liste, mit dem spätesten Ende; bei Gleichstand die
  /// größte ID. `validFrom` begrenzt nicht.
  _Completion? _lastSequenceCompletion(TrainingSchedule active) {
    final listed = {
      for (final slot in active.slots)
        if (slot.planId != null) slot.planId!,
    };
    _Completion? last;
    for (final candidate in _completions()) {
      if (!listed.contains(candidate.planId)) continue;
      if (last == null || _endsLater(candidate, last)) last = candidate;
    }
    return last;
  }

  Iterable<_Completion> _completions() sync* {
    for (final workouts in _finishedByDay.values) {
      for (final workout in workouts) {
        yield (
          id: workout.workoutId,
          planId: workout.sourcePlanId,
          endedAtUtc: workout.endedAtUtc!,
        );
      }
    }
    for (final completions in _cardioByDay.values) {
      for (final completion in completions) {
        yield (
          id: completion.sessionId,
          planId: completion.planId,
          endedAtUtc: completion.endedAtUtc,
        );
      }
    }
  }

  static bool _endsLater(_Completion candidate, _Completion current) {
    final order = candidate.endedAtUtc.compareTo(current.endedAtUtc);
    if (order != 0) return order > 0;
    return candidate.id.compareTo(current.id) > 0;
  }

  /// Plan, der in der Reihenfolge als Nächstes dran ist (Regeln 1–5 in
  /// `training-schedule`, „Als Nächstes dran“); null außerhalb der
  /// Reihenfolge oder ohne aktiven Plan.
  String? nextInSequence() {
    final active = schedule;
    if (active == null || !active.isSequence) return null;
    if (sequencePlans.isEmpty) return null;
    final last = _lastSequenceCompletion(active);
    final pointer = active.nextPlanId;
    final setAt = active.nextSetAtUtc;
    if (_isActivePlan(pointer) &&
        active.slots.any((slot) => slot.planId == pointer) &&
        (last == null ||
            (setAt != null && setAt.isAfter(last.endedAtUtc.toUtc())))) {
      return pointer;
    }
    if (last == null) return sequencePlans.first;
    return _activeAfterSlot(
      active,
      active.slots.indexWhere((slot) => slot.planId == last.planId),
    );
  }

  /// Erster aktiver Plan nach dem Slot [index], zyklisch.
  String? _activeAfterSlot(TrainingSchedule active, int index) {
    final count = active.slots.length;
    for (var step = 1; step <= count; step++) {
      final planId = active.slots[(index + step) % count].planId;
      if (_isActivePlan(planId)) return planId;
    }
    return null;
  }

  /// Plan, den „Überspringen“ als Nächstes festlegt: der nächste aktive
  /// nach dem aktuell fälligen. Null, wenn es keinen anderen gibt.
  String? sequenceSkipTarget() {
    final active = schedule;
    final current = nextInSequence();
    if (active == null || current == null) return null;
    final target = _activeAfterSlot(
      active,
      active.slots.indexWhere((slot) => slot.planId == current),
    );
    return target == current ? null : target;
  }

  /// „Überspringen“ in der Reihenfolge: liefert den neuen Stand.
  TrainingSchedule skipInSequence(DateTime nowUtc) {
    final target = sequenceSkipTarget();
    final active = schedule;
    if (active == null || target == null) {
      throw StateError('Hier lässt sich nichts überspringen.');
    }
    return active.withNextPlan(target, nowUtc);
  }

  /// „Als Nächstes festlegen“: [planId] muss ein aktiver Plan der Liste sein.
  TrainingSchedule setNextInSequence(String planId, DateTime nowUtc) {
    final active = schedule;
    if (active == null || !sequencePlans.contains(planId)) {
      throw StateError('Dieser Plan lässt sich nicht festlegen.');
    }
    return active.withNextPlan(planId, nowUtc);
  }

  /// Fortschritt zum Wochenziel (Spec „Wochenziel“): Tage von Montag dieser
  /// Woche bis heute mit beendetem Krafttraining. Null ohne Ziel oder
  /// außerhalb der Reihenfolge.
  WeekProgress? weekProgress() {
    final active = schedule;
    final goal = active?.weeklyGoal;
    if (active == null || !active.isSequence || goal == null) return null;
    final weekStart = today.addDays(1 - today.weekday);
    var done = 0;
    for (var date = weekStart; !date.isAfter(today); date = date.addDays(1)) {
      if (hasFinishedOn(date)) done++;
    }
    return WeekProgress(done: done, goal: goal, weekStart: weekStart);
  }

  /// Wochenziel, das am Ende der Woche ab Montag [week] galt; null ohne Ziel.
  int? weeklyGoalOf(LocalDay week) => switch (schedule) {
    final active? => active.continuity.goalOf(
      week,
      active.isSequence ? active.weeklyGoal : null,
    ),
    null => null,
  };

  /// Wochenserie bis einschließlich der Woche ab Montag [week]. Null ohne
  /// Rhythmus.
  WeekStreak? weekStreak(LocalDay week) {
    final active = schedule;
    if (active == null) return null;
    return computeWeekStreak(
      week: week,
      today: today,
      weeklyGoal: active.isSequence ? active.weeklyGoal : null,
      continuity: active.continuity,
      trainingDays: _finishedByDay.keys.toSet(),
    );
  }

  /// Zeile der Heute-Karte zur Serie bis heute (Spec „Wochenserie anzeigen“);
  /// null ohne Wochenziel und unter zwei Wochen.
  String? weekStreakLabel() =>
      weekProgress() == null ? null : weekStreak(weekStartOf(today))?.label;

  /// Pause des Nutzers, in der [date] liegt; null außerhalb und ohne Rhythmus.
  TrainingBreak? breakOn(LocalDay date) => schedule?.continuity.breakOn(date);

  String planName(String planId) => _plans[planId]?.name ?? 'Plan';

  bool _isActivePlan(String? planId) {
    if (planId == null) return false;
    final plan = _plans[planId];
    return plan != null && !plan.isArchived;
  }

  /// Aktiver Plan, den der Rhythmus an [date] ohne Ausnahmen vorsieht.
  String? basePlanOn(LocalDay date) {
    final active = schedule;
    if (active == null) return null;
    final raw = active._rawSlot(date);
    if (raw is! _SlotAt) return null;
    final planId = active.slots[raw.index].planId;
    return _isActivePlan(planId) ? planId : null;
  }

  /// Gilt die Ausnahme noch, d. h. ist an ihrem Tag noch derselbe Plan vorgesehen?
  bool isEffective(TrainingScheduleException exception) =>
      basePlanOn(exception.date) == exception.planId;

  ({ScheduleBaseKind kind, int? slotIndex, String? archived, String? basePlan})
  _baseOf(TrainingSchedule active, _RawSlot raw) {
    switch (raw) {
      case _SlotAt(:final index):
        final planId = active.slots[index].planId;
        if (_isActivePlan(planId)) {
          return (
            kind: ScheduleBaseKind.training,
            slotIndex: index,
            archived: null,
            basePlan: planId,
          );
        }
        return (
          kind: ScheduleBaseKind.rest,
          slotIndex: index,
          archived: planId,
          basePlan: null,
        );
      case _PausedSlot():
        return (
          kind: ScheduleBaseKind.paused,
          slotIndex: null,
          archived: null,
          basePlan: null,
        );
      case _NoSlot():
        return (
          kind: ScheduleBaseKind.none,
          slotIndex: null,
          archived: null,
          basePlan: null,
        );
    }
  }

  ScheduleDay day(LocalDay date) {
    final active = schedule;
    if (active == null) {
      return ScheduleDay(
        date: date,
        baseKind: ScheduleBaseKind.none,
        trainings: const [],
      );
    }
    final (:kind, :slotIndex, :archived, :basePlan) = _baseOf(
      active,
      active._rawSlot(date),
    );

    final finished = _finishedByDay[date] ?? const <Workout>[];
    final entries = <(String, LocalDay, TrainingScheduleException?)>[];
    if (basePlan != null) {
      final exception = active.exceptions
          .where((e) => e.date == date && e.planId == basePlan)
          .firstOrNull;
      entries.add((basePlan, date, exception));
    }
    for (final exception in active.exceptions) {
      if (exception.movedToDate == date &&
          exception.date != date &&
          isEffective(exception)) {
        entries.add((exception.planId, exception.date, null));
      }
    }

    // Trainings aus geplanten Plänen zählen nicht als „stattdessen“.
    final scheduledPlans = {
      for (final (planId, _, exception) in entries)
        if (exception == null) planId,
    };
    final others = [
      for (final workout in finished)
        if (!scheduledPlans.contains(workout.sourcePlanId)) workout,
    ];

    final trainings = [
      for (final (planId, origin, exception) in entries)
        _training(planId, date, origin, exception, finished, others),
    ];
    return ScheduleDay(
      date: date,
      baseKind: kind,
      slotIndex: slotIndex,
      archivedPlanId: archived,
      trainingBreak: breakOn(date),
      trainings: trainings,
    );
  }

  ScheduledTraining _training(
    String planId,
    LocalDay date,
    LocalDay origin,
    TrainingScheduleException? exception,
    List<Workout> finished,
    List<Workout> others,
  ) {
    final name = planName(planId);
    if (exception != null) {
      return ScheduledTraining(
        planId: planId,
        planName: name,
        date: date,
        originDate: origin,
        status: exception.isSkip
            ? ScheduledTrainingStatus.skipped
            : ScheduledTrainingStatus.moved,
        movedToDate: exception.movedToDate,
      );
    }
    final completed = [
      for (final workout in finished)
        if (workout.sourcePlanId == planId) workout,
    ];
    final completedByCardio = [
      for (final completion
          in _cardioByDay[date] ?? const <ScheduleCardioCompletion>[])
        if (completion.planId == planId) completion,
    ];
    final status = completed.isNotEmpty || completedByCardio.isNotEmpty
        ? ScheduledTrainingStatus.done
        : _undoneStatus(date, others);
    return ScheduledTraining(
      planId: planId,
      planName: name,
      date: date,
      originDate: origin,
      status: status,
      completion: (workouts: completed, cardio: completedByCardio),
      instead: status == ScheduledTrainingStatus.insteadOf ? others : const [],
    );
  }

  /// Stand eines nicht erledigten Trainings an [date]; [others] sind an dem
  /// Tag beendete Trainings ohne eigenen Platz im Rhythmus.
  ScheduledTrainingStatus _undoneStatus(LocalDay date, List<Workout> others) {
    final past = date.isBefore(today);
    if (past && others.isNotEmpty) return ScheduledTrainingStatus.insteadOf;
    if (breakOn(date) != null) return ScheduledTrainingStatus.onBreak;
    return past
        ? ScheduledTrainingStatus.missed
        : ScheduledTrainingStatus.planned;
  }

  /// Tage von [from] bis einschließlich [to].
  List<ScheduleDay> days(LocalDay from, LocalDay to) => [
    for (var date = from; !date.isAfter(to); date = date.addDays(1)) day(date),
  ];

  /// Nächstes offenes Training nach [after] innerhalb von [horizonDays] Tagen
  /// außerhalb von Pausen; Pausentage haben keines und zählen nicht mit.
  ScheduledTraining? nextPlannedAfter(LocalDay after, {int horizonDays = 60}) {
    if (schedule == null) return null;
    var date = after;
    for (var searched = 0; searched < horizonDays; searched++) {
      final next = _nextDayOutsideBreaks(date);
      if (next == null) return null;
      date = next;
      final open = day(date).trainings.where((t) => t.isOpen);
      if (open.isNotEmpty) return open.first;
    }
    return null;
  }

  /// Erster Tag nach [date] außerhalb jeder Pause; null, wenn bis 9999-12-31
  /// (letzter Tag im Vertrag) keiner bleibt.
  LocalDay? _nextDayOutsideBreaks(LocalDay date) {
    final last = LocalDay(9999, 12, 31);
    var current = date;
    while (current.isBefore(last)) {
      current = current.addDays(1);
      final pause = breakOn(current);
      if (pause == null) return current;
      current = pause.through;
    }
    return null;
  }

  /// Zulässige Tagesaktionen für [training] (D7, `training-schedule`).
  List<ScheduleAction> actionsFor(ScheduledTraining training) {
    final active = schedule;
    if (active == null) return const [];
    final date = training.date;
    final actions = <ScheduleAction>[];
    switch (training.status) {
      case ScheduledTrainingStatus.planned:
        _addPlannedActions(actions, active, training);
      case ScheduledTrainingStatus.missed:
        _addMissedActions(actions, active, training);
      case ScheduledTrainingStatus.skipped:
        if (!date.isBefore(today)) actions.add(const ScheduleAction.undo());
      case ScheduledTrainingStatus.moved:
        final target = training.movedToDate;
        if (target != null && !target.isBefore(today)) {
          actions.add(const ScheduleAction.undo());
        }
      case ScheduledTrainingStatus.done:
      case ScheduledTrainingStatus.insteadOf:
      case ScheduledTrainingStatus.onBreak:
        break;
    }
    return actions;
  }

  void _addPlannedActions(
    List<ScheduleAction> actions,
    TrainingSchedule active,
    ScheduledTraining training,
  ) {
    final date = training.date;
    if (date.isBefore(today)) return;
    if (active.isCycle && !training.isMovedIn) {
      actions
        ..add(const ScheduleAction.shiftRhythm(1))
        ..add(const ScheduleAction.shiftRhythm(2));
    }
    // Auf einem Pausentag fiele das Training gleich wieder weg.
    for (final target in [date.addDays(1), date.addDays(2)]) {
      if (breakOn(target) == null) {
        actions.add(ScheduleAction.moveSingle(target));
      }
    }
    actions.add(const ScheduleAction.skip());
    if (training.isMovedIn) actions.add(const ScheduleAction.undo());
  }

  void _addMissedActions(
    List<ScheduleAction> actions,
    TrainingSchedule active,
    ScheduledTraining training,
  ) {
    if (training.date.daysUntil(today) > catchUpWindowDays) return;
    if (breakOn(today) != null) return;
    actions.add(const ScheduleAction.catchUpToday());
    if (active.isCycle && !training.isMovedIn) {
      actions.add(const ScheduleAction.continueFromToday());
    }
    if (training.isMovedIn) actions.add(const ScheduleAction.undo());
  }

  /// Wendet eine zulässige Aktion an und liefert den neuen Stand.
  TrainingSchedule apply(ScheduledTraining training, ScheduleAction action) {
    final active = schedule;
    if (active == null) throw StateError('Es gibt keinen Rhythmus.');
    if (!actionsFor(training).contains(action)) {
      throw StateError('Diese Aktion ist hier nicht möglich.');
    }
    return switch (action.kind) {
      ScheduleActionKind.shiftRhythm => active.shiftRhythm(
        training.date,
        action.days!,
      ),
      ScheduleActionKind.moveSingle => active.moveSingle(
        training.originDate,
        training.planId,
        action.targetDate!,
      ),
      ScheduleActionKind.skip => active.skip(
        training.originDate,
        training.planId,
      ),
      ScheduleActionKind.catchUpToday => active.catchUpToday(
        training.originDate,
        training.planId,
        today,
      ),
      ScheduleActionKind.continueFromToday => active.continueFromToday(
        training.date,
        today,
      ),
      ScheduleActionKind.undo => active.undo(
        training.originDate,
        training.planId,
      ),
    };
  }

  /// Ausnahmen nach [from], die durch „Rhythmus verschieben“ wirkungslos würden.
  int exceptionsVoidedByShift(LocalDay from, int days) {
    final active = schedule;
    if (active == null || !active.isCycle) return 0;
    final shifted = TrainingScheduleProjection._derived(
      active.shiftRhythm(from, days),
      this,
    );
    return active.exceptions
        .where(
          (e) =>
              !e.date.isBefore(from) &&
              isEffective(e) &&
              !shifted.isEffective(e),
        )
        .length;
  }

  TrainingScheduleProjection._derived(
    TrainingSchedule this.schedule,
    TrainingScheduleProjection source,
  ) : today = source.today,
      _plans = source._plans,
      _finishedByDay = source._finishedByDay,
      _cardioByDay = source._cardioByDay;
}

/// Tagesaktion der Reihenfolge („Überspringen“, „Als Nächstes festlegen“).
class SequenceAction {
  /// Überspringt [expectedNext], den Plan, der beim Öffnen des Menüs dran war.
  const SequenceAction.skip(String this.expectedNext) : planId = null;

  /// Legt [planId] als Nächstes fest.
  const SequenceAction.setNext(String this.planId) : expectedNext = null;

  final String? expectedNext;
  final String? planId;

  bool get isSkip => expectedNext != null;

  @override
  bool operator ==(Object other) =>
      other is SequenceAction &&
      other.expectedNext == expectedNext &&
      other.planId == planId;

  @override
  int get hashCode => Object.hash(expectedNext, planId);
}

/// Fortschritt der laufenden Woche zum Wochenziel der Reihenfolge.
class WeekProgress {
  const WeekProgress({
    required this.done,
    required this.goal,
    required this.weekStart,
  });

  /// Trainingstage dieser Woche bis heute.
  final int done;
  final int goal;

  /// Montag der Woche.
  final LocalDay weekStart;

  bool get reached => done >= goal;

  /// „Diese Woche: 2 von 3 Trainingstagen“; VoiceOver liest denselben Text.
  String get label =>
      'Diese Woche: $done von $goal '
      '${goal == 1 ? 'Trainingstag' : 'Trainingstagen'}';

  @override
  bool operator ==(Object other) =>
      other is WeekProgress &&
      other.done == done &&
      other.goal == goal &&
      other.weekStart == weekStart;

  @override
  int get hashCode => Object.hash(done, goal, weekStart);
}

enum ScheduleActionKind {
  /// Nur Zyklus: dieses und alle folgenden Trainings um [ScheduleAction.days].
  shiftRhythm,

  /// Nur dieses Training auf [ScheduleAction.targetDate].
  moveSingle,
  skip,

  /// Verpasstes Training nur für sich auf heute.
  catchUpToday,

  /// Nur Zyklus: Rhythmus ab dem verpassten Tag so verschieben, dass es heute liegt.
  continueFromToday,

  /// Verschiebung oder Überspringen aufheben.
  undo,
}

/// Eine Tagesaktion für ein geplantes Training.
class ScheduleAction {
  const ScheduleAction.shiftRhythm(int this.days)
    : kind = ScheduleActionKind.shiftRhythm,
      targetDate = null;

  const ScheduleAction.moveSingle(LocalDay this.targetDate)
    : kind = ScheduleActionKind.moveSingle,
      days = null;

  const ScheduleAction.skip()
    : kind = ScheduleActionKind.skip,
      days = null,
      targetDate = null;

  const ScheduleAction.catchUpToday()
    : kind = ScheduleActionKind.catchUpToday,
      days = null,
      targetDate = null;

  const ScheduleAction.continueFromToday()
    : kind = ScheduleActionKind.continueFromToday,
      days = null,
      targetDate = null;

  const ScheduleAction.undo()
    : kind = ScheduleActionKind.undo,
      days = null,
      targetDate = null;

  final ScheduleActionKind kind;
  final int? days;
  final LocalDay? targetDate;

  @override
  bool operator ==(Object other) =>
      other is ScheduleAction &&
      other.kind == kind &&
      other.days == days &&
      other.targetDate == targetDate;

  @override
  int get hashCode => Object.hash(kind, days, targetDate);

  @override
  String toString() => 'ScheduleAction($kind, $days, $targetDate)';
}

/// Prüft die Slot-Regeln (Spec „Rhythmus anlegen“, „Modus Zyklus“, „Modus
/// Feste Tage“). Liefert eine Nutzermeldung oder null, wenn gespeichert
/// werden darf. [activePlanIds] sind die nicht archivierten Pläne.
String? validateScheduleSlots(
  TrainingScheduleMode mode,
  List<TrainingScheduleSlot> slots,
  Set<String> activePlanIds,
) {
  if (mode == TrainingScheduleMode.sequence) {
    return _validateSequenceSlots(slots, activePlanIds);
  }
  if (mode == TrainingScheduleMode.weekly && slots.length != 7) {
    return 'Feste Tage brauchen genau sieben Tage.';
  }
  if (mode == TrainingScheduleMode.cycle &&
      (slots.isEmpty || slots.length > maxCycleSlots)) {
    return 'Ein Zyklus hat 1 bis $maxCycleSlots Tage.';
  }
  if (!slots.any((slot) => activePlanIds.contains(slot.planId))) {
    return 'Mindestens ein Tag braucht einen Plan.';
  }
  return null;
}

String? _validateSequenceSlots(
  List<TrainingScheduleSlot> slots,
  Set<String> activePlanIds,
) {
  if (slots.isEmpty || slots.length > maxSequencePlans) {
    return 'Eine Reihenfolge hat 1 bis $maxSequencePlans Pläne.';
  }
  if (slots.any((slot) => slot.isRest)) {
    return 'Eine Reihenfolge hat keine Ruhetage.';
  }
  if ({for (final slot in slots) slot.planId}.length != slots.length) {
    return 'Jeder Plan steht höchstens einmal in der Reihenfolge.';
  }
  if (!slots.any((slot) => activePlanIds.contains(slot.planId))) {
    return 'Die Reihenfolge braucht mindestens einen aktiven Plan.';
  }
  return null;
}

/// Prüft Wochenziel und Plan „als Nächstes“ einer Reihenfolge; liefert eine
/// Nutzermeldung oder null.
String? validateSequenceExtras({
  required List<TrainingScheduleSlot> slots,
  String? nextPlanId,
  int? weeklyGoal,
}) {
  if (weeklyGoal != null &&
      (weeklyGoal < minWeeklyGoal || weeklyGoal > maxWeeklyGoal)) {
    return 'Das Wochenziel liegt zwischen $minWeeklyGoal und $maxWeeklyGoal Tagen.';
  }
  if (nextPlanId != null && !slots.any((slot) => slot.planId == nextPlanId)) {
    return 'Der Plan „als Nächstes“ steht nicht in der Reihenfolge.';
  }
  return null;
}
