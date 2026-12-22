import '../insights/week_review.dart' show mondayOf;
import '../training/training_schedule.dart';
import 'reminder_preferences.dart';

/// So viele Tage ab heute plant die App Training und Check-in voraus.
const reminderHorizonDays = 14;

const _maxPlanNameLength = 40;

/// Ob es geplante Trainingstage gibt, an die sich erinnern lässt.
enum ReminderTrainingAvailability {
  available,

  /// Die Reihenfolge kennt keine Termine.
  sequence,
  noSchedule;

  static ReminderTrainingAvailability of(TrainingSchedule? schedule) =>
      switch (schedule) {
        null => noSchedule,
        final value when value.isSequence => sequence,
        _ => available,
      };
}

/// Stand der lokalen Daten für [planReminders].
class ReminderFacts {
  const ReminderFacts({
    this.projection,
    this.workoutRunning = false,
    this.checkInDays = const {},
    this.openReviewWeeks = const {},
  });

  final TrainingScheduleProjection? projection;
  final bool workoutRunning;

  /// Tage (`YYYY-MM-DD`) mit Check-in samt Gewicht.
  final Set<String> checkInDays;

  /// Montage der Wochen mit Daten, deren Rückschau noch nicht gesehen ist.
  final Set<LocalDay> openReviewWeeks;
}

/// Eine geplante Mitteilung zur Ortszeit [day], [minuteOfDay].
class PlannedReminder {
  const PlannedReminder({
    required this.kind,
    required this.day,
    required this.minuteOfDay,
    required this.title,
    required this.body,
  });

  final ReminderKind kind;
  final LocalDay day;
  final int minuteOfDay;
  final String title;
  final String body;

  /// Stabil je Art und Tag, etwa `training.2026-10-24`.
  String get id => reminderId(kind, day);
}

String reminderId(ReminderKind kind, LocalDay day) =>
    '${kind.id}.${day.toIso()}';

class ReminderPlan {
  const ReminderPlan({
    this.scheduled = const [],
    this.keepDelivered = const {},
  });

  static const empty = ReminderPlan();

  final List<PlannedReminder> scheduled;

  /// Ids, deren Anlass noch offen ist: Eine schon zugestellte Mitteilung
  /// bleibt stehen. Alle anderen zugestellten sind überholt.
  final Set<String> keepDelivered;
}

/// Berechnet alle Erinnerungen ab [now] (Ortszeit). Rein: höchstens
/// 2 × [reminderHorizonDays] + 1 Einträge, jede Id einmal.
ReminderPlan planReminders({
  required ReminderPreferences preferences,
  required ReminderFacts facts,
  required DateTime now,
}) {
  final today = LocalDay.of(now);
  final scheduled = <PlannedReminder>[];
  final keep = <String>{};

  void add(ReminderKind kind, LocalDay day, String title, String body) {
    final minute = preferences[kind].minuteOfDay;
    if (day == today) keep.add(reminderId(kind, day));
    if (!_isAhead(day, minute, now)) return;
    scheduled.add(
      PlannedReminder(
        kind: kind,
        day: day,
        minuteOfDay: minute,
        title: title,
        body: body,
      ),
    );
  }

  for (var offset = 0; offset < reminderHorizonDays; offset++) {
    final day = today.addDays(offset);
    if (preferences[ReminderKind.training].enabled) {
      final title = _trainingTitle(facts, day, isToday: offset == 0);
      if (title != null) {
        add(
          ReminderKind.training,
          day,
          title,
          'Tippe, um dein Training zu öffnen.',
        );
      }
    }
    if (preferences[ReminderKind.checkIn].enabled &&
        !facts.checkInDays.contains(day.toIso())) {
      add(
        ReminderKind.checkIn,
        day,
        'Zeit für deinen Check-in',
        'Trag dein Gewicht von heute ein.',
      );
    }
  }

  if (preferences[ReminderKind.weekReview].enabled) {
    final monday = mondayOf(today);
    bool isOpen(LocalDay day) =>
        facts.openReviewWeeks.contains(day.addDays(-7));
    // Auch am Dienstag gilt die zugestellte Erinnerung vom Montag noch.
    if (isOpen(monday)) keep.add(reminderId(ReminderKind.weekReview, monday));
    final minute = preferences[ReminderKind.weekReview].minuteOfDay;
    final next = _isAhead(monday, minute, now) ? monday : monday.addDays(7);
    if (isOpen(next)) {
      add(
        ReminderKind.weekReview,
        next,
        'Deine Wochenrückschau ist da',
        'Schau dir deine letzte Woche an.',
      );
    }
  }
  return ReminderPlan(scheduled: scheduled, keepDelivered: keep);
}

bool _isAhead(LocalDay day, int minuteOfDay, DateTime now) => DateTime(
  day.year,
  day.month,
  day.day,
  minuteOfDay ~/ 60,
  minuteOfDay % 60,
).isAfter(now);

/// Titel für die offenen Trainings an [day]; null ohne Anlass.
String? _trainingTitle(
  ReminderFacts facts,
  LocalDay day, {
  required bool isToday,
}) {
  final projection = facts.projection;
  if (projection == null || (isToday && facts.workoutRunning)) return null;
  final open = [
    for (final training in projection.day(day).trainings)
      if (training.isOpen) training,
  ];
  return switch (open) {
    [] => null,
    [final only] => 'Heute steht ${_shortName(only.planName)} an',
    _ => 'Heute stehen ${open.length} Trainings an',
  };
}

String _shortName(String planName) {
  final name = planName.trim();
  if (name.runes.length <= _maxPlanNameLength) return name;
  final head = String.fromCharCodes(name.runes.take(_maxPlanNameLength - 1));
  return '${head.trimRight()}…';
}
