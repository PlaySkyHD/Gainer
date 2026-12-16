/// Aktivitätsvorschläge für den Bedarfsrechner als reine Funktion: die
/// Alltagsstufe aus den Schritten und die Einheiten aus Workouts und
/// Cardio-Einheiten der letzten 28 lokalen Tage bis gestern. Der Server rechnet
/// gleich (`ActivitySuggestions.cs`); beide prüft
/// `contracts/fixtures/activity-suggestions.json`. Dauern werden als ganze
/// Mikrosekunden summiert, so ändert die Reihenfolge der Eingabe nichts.
library;

import 'dart:math' as math;

import '../german_number_format.dart';
import '../training/training_schedule.dart';
import 'energy_calculator.dart';

/// Schritte eines Check-ins; ohne Wert ist der Tag kein Schritt-Tag.
class ActivityStepDay {
  const ActivityStepDay({required this.localDate, this.steps});

  final LocalDay localDate;
  final int? steps;
}

/// Eine erfasste Einheit: Workouts haben die Art
/// [EnergyActivityKinds.strength], Cardio-Einheiten ihre Sportart.
class RecordedActivity {
  const RecordedActivity({
    required this.kind,
    required this.startedAtUtc,
    required this.endedAtUtc,
    required this.localDate,
    this.paused = Duration.zero,
  });

  final String kind;
  final DateTime startedAtUtc;

  /// Null, solange die Einheit nicht beendet ist.
  final DateTime? endedAtUtc;
  final LocalDay localDate;

  /// Summe der Pausen einer Cardio-Einheit; die Dauer ist die aktive Zeit.
  final Duration paused;
}

/// Vorgeschlagene Eingaben des Bedarfsrechners.
class ActivitySuggestion {
  const ActivitySuggestion({
    required this.dailyActivityLevel,
    required this.avgSteps,
    required this.stepDays,
    required this.sessions,
    required this.notes,
  });

  /// Null bei zu wenigen Schritt-Tagen.
  final EnergyDailyActivityLevel? dailyActivityLevel;

  /// Bereinigter Schritt-Mittelwert; null bei zu wenigen Schritt-Tagen.
  final int? avgSteps;
  final int stepDays;
  final List<EnergySession> sessions;

  /// Codes aus [ActivitySuggestionNotes].
  final List<String> notes;

  Map<String, Object?> toJson() => {
    'dailyActivityLevel': dailyActivityLevel?.name,
    'avgSteps': avgSteps,
    'stepDays': stepDays,
    'sessions': [for (final session in sessions) session.toJson()],
    'notes': notes,
  };
}

abstract final class ActivitySuggestionNotes {
  static const notEnoughStepDays = 'notEnoughStepDays';

  /// Der Rechner kennt die Art nicht, sie wird nicht vorgeschlagen.
  static String unknownKind(String kind) => 'unknownKind:$kind';

  /// Die Häufigkeit wurde auf die Obergrenze des Rechners begrenzt.
  static String perWeekCapped(String kind) => 'perWeekCapped:$kind';
}

abstract final class ActivitySuggestions {
  static const windowDays = 28;
  static const _weeksInWindow = windowDays ~/ 7;
  static const _minStepDays = 14;
  static const _minSession = Duration(minutes: 10);

  // Dieselben Obergrenzen wie die Eingaben des Bedarfsrechners.
  static const _maxSession = Duration(minutes: 180);
  static const _maxPerWeek = 21.0;

  /// Schritte je Minute, die eine erfasste Einheit zu den Tagesschritten
  /// beiträgt. Das Laufband zählt wie Gehen: Ohne Tempo ist offen, ob
  /// gelaufen wurde (#937).
  static const _cadence = {
    EnergyActivityKinds.walking: 110,
    EnergyActivityKinds.running: 160,
    EnergyActivityKinds.treadmill: 110,
  };

  static const _sessionNames = {
    EnergyActivityKinds.strength: ('Krafttraining', 'Krafttrainings'),
    EnergyActivityKinds.indoorCycling: (
      'Rad-Ergometer-Einheit',
      'Rad-Ergometer-Einheiten',
    ),
    EnergyActivityKinds.running: ('Laufeinheit', 'Laufeinheiten'),
    EnergyActivityKinds.walking: ('Geheinheit', 'Geheinheiten'),
    EnergyActivityKinds.hiking: ('Wanderung', 'Wanderungen'),
    EnergyActivityKinds.outdoorCycling: ('Radtour', 'Radtouren'),
    EnergyActivityKinds.rowing: ('Rudereinheit', 'Rudereinheiten'),
    EnergyActivityKinds.elliptical: (
      'Crosstrainer-Einheit',
      'Crosstrainer-Einheiten',
    ),
    EnergyActivityKinds.skiErgometer: (
      'Skiergometer-Einheit',
      'Skiergometer-Einheiten',
    ),
    EnergyActivityKinds.stairStepper: ('Stepper-Einheit', 'Stepper-Einheiten'),
    EnergyActivityKinds.treadmill: ('Laufband-Einheit', 'Laufband-Einheiten'),
  };

  /// Erster lokaler Tag des Fensters, das am Tag vor [onDate] endet.
  static LocalDay windowStart(LocalDay onDate) => onDate.addDays(-windowDays);

  /// Tage und Einheiten außerhalb des Fensters zählen nicht.
  static ActivitySuggestion suggest({
    required Iterable<ActivityStepDay> stepDays,
    required Iterable<RecordedActivity> activities,
    required LocalDay onDate,
  }) {
    final from = windowStart(onDate);
    bool inWindow(LocalDay day) => !day.isBefore(from) && day.isBefore(onDate);

    final finished = [
      for (final item in activities)
        if (inWindow(item.localDate) && _isFinished(item)) item,
    ];
    final steps = _adjustedStepMicros(
      stepDays.where((day) => inWindow(day.localDate)),
      finished,
    );
    final average = steps.length < _minStepDays
        ? null
        : (steps.fold(0, (sum, value) => sum + value) /
                  (steps.length * Duration.microsecondsPerMinute))
              .round();
    final notes = [
      if (average == null) ActivitySuggestionNotes.notEnoughStepDays,
    ];
    final sessions = _sessions(finished, notes);
    return ActivitySuggestion(
      dailyActivityLevel: average == null ? null : _level(average),
      avgSteps: average,
      stepDays: steps.length,
      sessions: List.unmodifiable(sessions),
      notes: List.unmodifiable(notes),
    );
  }

  /// Deutsche Herleitung der Alltagsstufe; null ohne Vorschlag.
  static String? stepText(ActivitySuggestion suggestion) {
    final average = suggestion.avgSteps;
    final level = suggestion.dailyActivityLevel;
    if (average == null || level == null) return null;
    return 'Ø ${formatGermanNumber(average, maxDecimals: 0)} Schritte an '
        '${suggestion.stepDays} Tagen → ${_levelName(level)}';
  }

  /// Deutsche Herleitung einer Einheit aus [suggestion].
  static String sessionText(
    ActivitySuggestion suggestion,
    EnergySession session,
  ) {
    final count = (session.perWeek * _weeksInWindow).round();
    final (one, many) = _sessionNames[session.kind]!;
    final capped = suggestion.notes.contains(
      ActivitySuggestionNotes.perWeekCapped(session.kind),
    );
    return '${capped ? 'Mehr als ' : ''}$count ${count == 1 ? one : many} in '
        '$_weeksInWindow Wochen, Ø ${session.minutes} min';
  }

  /// Nicht beendete und negative Einheiten zählen nicht.
  static bool _isFinished(RecordedActivity item) =>
      item.endedAtUtc?.isAfter(item.startedAtUtc) ?? false;

  static Duration _duration(RecordedActivity item) =>
      item.endedAtUtc!.difference(item.startedAtUtc) - item.paused;

  /// Je Schritt-Tag ein Wert: Schritte · Mikrosekunden je Minute, abzüglich der
  /// Schritte der Geh- und Lauf-Einheiten des Tages, nicht unter 0. Mehrere
  /// Zeilen eines Tages zählen einmal mit dem höchsten Wert.
  static List<int> _adjustedStepMicros(
    Iterable<ActivityStepDay> days,
    List<RecordedActivity> finished,
  ) {
    final deductions = <LocalDay, int>{};
    for (final item in finished) {
      final cadence = _cadence[item.kind];
      if (cadence == null) continue;
      deductions[item.localDate] =
          (deductions[item.localDate] ?? 0) +
          _duration(item).inMicroseconds * cadence;
    }
    final highest = <LocalDay, int>{};
    for (final day in days) {
      final steps = day.steps;
      if (steps == null) continue;
      highest[day.localDate] = math.max(steps, highest[day.localDate] ?? 0);
    }
    return [
      for (final MapEntry(:key, :value) in highest.entries)
        math.max(
          0,
          value * Duration.microsecondsPerMinute - (deductions[key] ?? 0),
        ),
    ];
  }

  /// Je Art eine Einheit, Kraft zuerst; ergänzt die Notizen entfallener und
  /// begrenzter Arten.
  static List<EnergySession> _sessions(
    List<RecordedActivity> finished,
    List<String> notes,
  ) {
    final byKind = <String, List<RecordedActivity>>{};
    for (final item in finished.where((i) => _duration(i) >= _minSession)) {
      (byKind[item.kind] ??= []).add(item);
    }
    final sessions = <EnergySession>[];
    for (final kind in byKind.keys.toList()..sort(_compareKinds)) {
      if (!EnergyActivityKinds.met.containsKey(kind)) {
        notes.add(ActivitySuggestionNotes.unknownKind(kind));
        continue;
      }
      sessions.add(_session(kind, byKind[kind]!, notes));
    }
    return sessions;
  }

  static int _compareKinds(String a, String b) {
    if (a == b) return 0;
    if (a == EnergyActivityKinds.strength) return -1;
    if (b == EnergyActivityKinds.strength) return 1;
    return a.compareTo(b);
  }

  static EnergySession _session(
    String kind,
    List<RecordedActivity> items,
    List<String> notes,
  ) {
    // Viertel sind exakt und haben höchstens zwei Nachkommastellen, wie es der
    // Rechner verlangt.
    var perWeek = items.length / _weeksInWindow;
    if (perWeek > _maxPerWeek) {
      notes.add(ActivitySuggestionNotes.perWeekCapped(kind));
      perWeek = _maxPerWeek;
    }
    final cappedMicros = items.fold(
      0,
      (sum, item) =>
          sum +
          math.min(_duration(item).inMicroseconds, _maxSession.inMicroseconds),
    );
    return EnergySession(
      kind: kind,
      perWeek: perWeek,
      minutes: (cappedMicros / (items.length * Duration.microsecondsPerMinute))
          .round(),
      intensity: EnergyIntensity.moderate,
    );
  }

  static EnergyDailyActivityLevel _level(int averageSteps) =>
      switch (averageSteps) {
        < 5000 => EnergyDailyActivityLevel.sedentary,
        < 7500 => EnergyDailyActivityLevel.light,
        < 10000 => EnergyDailyActivityLevel.active,
        _ => EnergyDailyActivityLevel.veryActive,
      };

  static String _levelName(EnergyDailyActivityLevel level) => switch (level) {
    EnergyDailyActivityLevel.sedentary => 'Überwiegend sitzend',
    EnergyDailyActivityLevel.light => 'Leicht aktiv',
    EnergyDailyActivityLevel.active => 'Aktiv',
    EnergyDailyActivityLevel.veryActive => 'Sehr aktiv',
  };
}
