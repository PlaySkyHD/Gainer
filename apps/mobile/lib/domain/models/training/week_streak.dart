import 'training_break.dart';
import 'training_schedule.dart';

/// Höchstzahl gespeicherter früherer Wochenziele (Vertrag).
const maxWeeklyGoalHistory = 520;

/// Ab so vielen Wochen zeigt die App die Serie.
const minShownWeekStreak = 2;

/// Montag der Woche von [day].
LocalDay weekStartOf(LocalDay day) => day.addDays(1 - day.weekday);

/// Ein früheres Wochenziel: [goal] galt bis einschließlich der Woche ab
/// Montag [throughWeek]; null heißt, es galt keines.
class WeeklyGoalPeriod {
  const WeeklyGoalPeriod({required this.throughWeek, required this.goal});

  factory WeeklyGoalPeriod.fromJson(Map<String, Object?> json) =>
      WeeklyGoalPeriod(
        throughWeek: LocalDay.parse(json['throughWeek']! as String),
        goal: (json['goal'] as num?)?.toInt(),
      );

  final LocalDay throughWeek;
  final int? goal;

  Map<String, Object?> toJson() => {
    'throughWeek': throughWeek.toIso(),
    'goal': goal,
  };

  @override
  bool operator ==(Object other) =>
      other is WeeklyGoalPeriod &&
      other.throughWeek == throughWeek &&
      other.goal == goal;

  @override
  int get hashCode => Object.hash(throughWeek, goal);
}

/// Was eine Änderung von Modus oder Slots überdauert: Pausen und frühere
/// Wochenziele. Beide entfallen nur mit dem Löschen des Rhythmus.
class ScheduleContinuity {
  ScheduleContinuity({
    List<TrainingBreak> breaks = const [],
    List<WeeklyGoalPeriod> goalHistory = const [],
  }) : breaks = List.unmodifiable(breaks),
       goalHistory = List.unmodifiable(goalHistory);

  static final empty = ScheduleContinuity();

  /// Aufsteigend, ohne Überlappung oder Berührung ([joinTrainingBreaks]).
  final List<TrainingBreak> breaks;

  /// Aufsteigend nach [WeeklyGoalPeriod.throughWeek].
  final List<WeeklyGoalPeriod> goalHistory;

  ScheduleContinuity withBreaks(Iterable<TrainingBreak> values) =>
      ScheduleContinuity(
        breaks: joinTrainingBreaks(values),
        goalHistory: goalHistory,
      );

  /// Stand nach einem Wechsel des Wochenziels von [previous] zu [next] in der
  /// Woche von [today]; die Änderung gilt ab dieser Woche
  /// (`contracts/fixtures/week-streak.json`, wie `WeekStreak.AfterGoalChange`).
  ScheduleContinuity withGoalChange(int? previous, int? next, LocalDay today) {
    if (previous == next) return this;
    final lastWeek = weekStartOf(today).addDays(-7);
    final last = goalHistory.lastOrNull;
    if (last != null && !last.throughWeek.isBefore(lastWeek)) {
      // In dieser Woche schon geändert; zurück auf das alte Ziel hinterlässt
      // keine Spur.
      return last.goal == next
          ? _withHistory(goalHistory.sublist(0, goalHistory.length - 1))
          : this;
    }
    final history = [
      ...goalHistory,
      WeeklyGoalPeriod(throughWeek: lastWeek, goal: previous),
    ];
    final surplus = history.length - maxWeeklyGoalHistory;
    return _withHistory(surplus > 0 ? history.sublist(surplus) : history);
  }

  ScheduleContinuity _withHistory(List<WeeklyGoalPeriod> history) =>
      ScheduleContinuity(breaks: breaks, goalHistory: history);

  /// Pause, in der [date] liegt; null außerhalb jeder Pause.
  TrainingBreak? breakOn(LocalDay date) =>
      breaks.where((item) => item.contains(date)).firstOrNull;

  /// Ziel, das am Ende der Woche ab [week] galt; [weeklyGoal] ist das heutige.
  /// Der allererste Eintrag ohne Ziel hält nur fest, wann das erste Ziel
  /// begann; es gilt auch für die Wochen davor.
  int? goalOf(LocalDay week, int? weeklyGoal) {
    for (final (index, period) in goalHistory.indexed) {
      if (index == 0 && period.goal == null) continue;
      if (!period.throughWeek.isBefore(week)) return period.goal;
    }
    return weeklyGoal;
  }
}

/// Die Wochenserie bis einschließlich einer Woche.
class WeekStreak {
  const WeekStreak({
    required this.weeks,
    required this.goal,
    required this.paused,
  });

  /// Wochen in Folge mit erreichtem Ziel; pausierte Wochen und Wochen ohne
  /// Ziel zählen nicht.
  final int weeks;

  /// Ziel dieser Woche; null ohne Ziel.
  final int? goal;

  /// Die Woche hat ihr Ziel nicht erreicht und einen Pausentag.
  final bool paused;

  /// „Wochenziel 6 Wochen in Folge erreicht“; null unter
  /// [minShownWeekStreak] Wochen.
  String? get label => weeks < minShownWeekStreak
      ? null
      : 'Wochenziel $weeks Wochen in Folge erreicht';

  @override
  bool operator ==(Object other) =>
      other is WeekStreak &&
      other.weeks == weeks &&
      other.goal == goal &&
      other.paused == paused;

  @override
  int get hashCode => Object.hash(weeks, goal, paused);

  @override
  String toString() => 'WeekStreak($weeks, $goal, $paused)';
}

/// Rechnet die Serie bis zur Woche ab [week] aus Zielen, Pausen und den Tagen
/// mit beendetem Krafttraining; Regeln in `contracts/fixtures/week-streak.json`.
WeekStreak computeWeekStreak({
  required LocalDay week,
  required LocalDay today,
  required int? weeklyGoal,
  required ScheduleContinuity continuity,
  required Set<LocalDay> trainingDays,
}) {
  final facts = _WeekFacts(weeklyGoal, continuity, trainingDays);
  return WeekStreak(
    weeks: facts.reachedInARow(week, weekStartOf(today)),
    goal: facts.goalOf(week),
    paused: facts.isPaused(week),
  );
}

/// Ziel, Trainingstage und Pausen je Woche; Wochen stehen als ihr Montag.
class _WeekFacts {
  const _WeekFacts(this._weeklyGoal, this._continuity, this._trainingDays);

  final int? _weeklyGoal;
  final ScheduleContinuity _continuity;
  final Set<LocalDay> _trainingDays;

  int? goalOf(LocalDay week) => _continuity.goalOf(week, _weeklyGoal);

  bool _isReached(LocalDay week, int goal) =>
      [for (var offset = 0; offset < 7; offset++) week.addDays(offset)]
          .where(_trainingDays.contains)
          .length >=
      goal;

  /// Unter dem Ziel und mit mindestens einem Pausentag.
  bool isPaused(LocalDay week) {
    final goal = goalOf(week);
    return goal != null &&
        !_isReached(week, goal) &&
        _continuity.breaks.any((item) => item.touches(week, week.addDays(6)));
  }

  /// Erreichte Wochen rückwärts ab [week] bis zur ersten verfehlten. Wochen
  /// ohne Ziel, pausierte und die noch offene [running] zählen nicht und
  /// beenden nichts.
  int reachedInARow(LocalDay week, LocalDay running) {
    if (_trainingDays.isEmpty) return 0;
    final first = weekStartOf(
      _trainingDays.reduce((a, b) => a.isBefore(b) ? a : b),
    );
    var weeks = 0;
    for (
      var monday = week;
      !monday.isBefore(first);
      monday = monday.addDays(-7)
    ) {
      final goal = goalOf(monday);
      if (goal == null) continue;
      if (_isReached(monday, goal)) {
        weeks++;
      } else if (monday.isBefore(running) && !isPaused(monday)) {
        break;
      }
    }
    return weeks;
  }
}
