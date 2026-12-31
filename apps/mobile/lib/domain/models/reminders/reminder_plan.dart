import '../insights/week_review.dart' show mondayOf;
import '../insights/year_review.dart' show yearReviewYearOf;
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

/// Jahr des Rückblicks, an den die App ab [today] erinnern kann: im Januar das
/// Vorjahr, davor das laufende, sobald Neujahr im Planungszeitraum liegt.
int? yearReviewReminderYear(LocalDay today) {
  if (today.month == DateTime.january) return yearReviewYearOf(today);
  final last = today.addDays(reminderHorizonDays - 1);
  return last.year > today.year ? today.year : null;
}

/// Rückblick mit genügend Trainingstagen, der weder geöffnet noch
/// ausgeblendet ist.
class OpenYearReview {
  const OpenYearReview({required this.year, this.plannedFor});

  final int year;

  /// Ortszeit, für die zuletzt eine Mitteilung geplant war.
  final DateTime? plannedFor;
}

/// Stand der lokalen Daten für [planReminders].
class ReminderFacts {
  const ReminderFacts({
    this.projection,
    this.workoutRunning = false,
    this.checkInDays = const {},
    this.openReviewWeeks = const {},
    this.openYearReview,
  });

  final TrainingScheduleProjection? projection;
  final bool workoutRunning;

  /// Tage (`YYYY-MM-DD`) mit Check-in samt Gewicht.
  final Set<String> checkInDays;

  /// Montage der Wochen mit Daten, deren Rückschau noch nicht gesehen ist.
  final Set<LocalDay> openReviewWeeks;

  final OpenYearReview? openYearReview;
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

  /// Zeitpunkt in Ortszeit.
  DateTime get localTime => _localTime(day, minuteOfDay);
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

  /// Zeitpunkt der geplanten Mitteilung zum Jahresrückblick.
  DateTime? get yearReviewTime => scheduled
      .where((reminder) => reminder.kind == ReminderKind.yearReview)
      .firstOrNull
      ?.localTime;
}

/// Berechnet alle Erinnerungen ab [now] (Ortszeit). Rein: höchstens
/// 2 × [reminderHorizonDays] + 2 Einträge, jede Id einmal.
ReminderPlan planReminders({
  required ReminderPreferences preferences,
  required ReminderFacts facts,
  required DateTime now,
}) {
  final builder = _PlanBuilder(preferences, facts, now);
  for (var offset = 0; offset < reminderHorizonDays; offset++) {
    final day = builder.today.addDays(offset);
    builder
      ..addTraining(day)
      ..addCheckIn(day);
  }
  builder
    ..addWeekReview()
    ..addYearReview();
  return ReminderPlan(
    scheduled: builder.scheduled,
    keepDelivered: builder.keepDelivered,
  );
}

class _PlanBuilder {
  _PlanBuilder(this.preferences, this.facts, this.now)
    : today = LocalDay.of(now);

  final ReminderPreferences preferences;
  final ReminderFacts facts;
  final DateTime now;
  final LocalDay today;
  final List<PlannedReminder> scheduled = [];
  final Set<String> keepDelivered = {};

  void addTraining(LocalDay day) {
    if (!preferences[ReminderKind.training].enabled) return;
    final title = _trainingTitle(facts, day, isToday: day == today);
    if (title == null) return;
    _add(
      ReminderKind.training,
      day,
      title,
      'Tippe, um dein Training zu öffnen.',
    );
  }

  void addCheckIn(LocalDay day) {
    if (!preferences[ReminderKind.checkIn].enabled ||
        facts.checkInDays.contains(day.toIso())) {
      return;
    }
    _add(
      ReminderKind.checkIn,
      day,
      'Zeit für deinen Check-in',
      'Trag dein Gewicht von heute ein.',
    );
  }

  void addWeekReview() {
    const kind = ReminderKind.weekReview;
    if (!preferences[kind].enabled) return;
    final monday = mondayOf(today);
    bool isOpen(LocalDay day) =>
        facts.openReviewWeeks.contains(day.addDays(-7));
    // Auch am Dienstag gilt die zugestellte Erinnerung vom Montag noch.
    if (isOpen(monday)) keepDelivered.add(reminderId(kind, monday));
    final minute = preferences[kind].minuteOfDay;
    final next = _isAhead(monday, minute, now) ? monday : monday.addDays(7);
    if (!isOpen(next)) return;
    _add(
      kind,
      next,
      'Deine Wochenrückschau ist da',
      'Schau dir deine letzte Woche an.',
    );
  }

  /// Einmal je Jahr: an Neujahr oder, wenn bis dahin keine geplant war, zur
  /// nächsten Uhrzeit im Januar.
  void addYearReview() {
    const kind = ReminderKind.yearReview;
    final review = facts.openYearReview;
    if (!preferences[kind].enabled || review == null) return;
    final newYear = LocalDay(review.year + 1, 1, 1);
    final plannedFor = review.plannedFor;
    if (plannedFor != null &&
        plannedFor.year == newYear.year &&
        !plannedFor.isAfter(now)) {
      // Schon gekommen; sie bleibt stehen, bis der Rückblick geöffnet ist.
      keepDelivered.add(reminderId(kind, LocalDay.of(plannedFor)));
      return;
    }
    final first = today.isBefore(newYear) ? newYear : today;
    final day = _isAhead(first, preferences[kind].minuteOfDay, now)
        ? first
        : first.addDays(1);
    if (day.month != DateTime.january) return;
    _add(
      kind,
      day,
      'Dein ${review.year} ist fertig',
      'Schau dir deinen Jahresrückblick an.',
    );
  }

  void _add(ReminderKind kind, LocalDay day, String title, String body) {
    final minute = preferences[kind].minuteOfDay;
    if (day == today) keepDelivered.add(reminderId(kind, day));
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
}

bool _isAhead(LocalDay day, int minuteOfDay, DateTime now) =>
    _localTime(day, minuteOfDay).isAfter(now);

DateTime _localTime(LocalDay day, int minuteOfDay) =>
    DateTime(day.year, day.month, day.day, minuteOfDay ~/ 60, minuteOfDay % 60);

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
