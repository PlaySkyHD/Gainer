import 'training_schedule.dart';

/// Höchstzahl gespeicherter Pausen (Vertrag).
const maxTrainingBreaks = 200;

/// Längste Pause, die der Nutzer eintragen kann; zusammengefasste dürfen
/// länger sein.
const maxTrainingBreakDays = 366;

/// So weit vor oder nach heute darf eine Pause beim Eintragen beginnen.
const maxTrainingBreakDistanceDays = 366;

/// Vorschlag für die Dauer einer neuen Pause.
const suggestedTrainingBreakDays = 7;

/// Eine Pause des Nutzers von [from] bis einschließlich [through], ohne Grund.
/// Nicht zu verwechseln mit Tagen, die durch „Rhythmus verschieben“ frei
/// werden ([ScheduleBaseKind.paused]).
class TrainingBreak {
  const TrainingBreak({required this.from, required this.through});

  factory TrainingBreak.fromJson(Map<String, Object?> json) => TrainingBreak(
    from: LocalDay.parse(json['from']! as String),
    through: LocalDay.parse(json['through']! as String),
  );

  final LocalDay from;
  final LocalDay through;

  int get days => from.daysUntil(through) + 1;

  bool contains(LocalDay date) =>
      !date.isBefore(from) && !date.isAfter(through);

  /// Liegt ein Tag von [first] bis [last] in der Pause?
  bool touches(LocalDay first, LocalDay last) =>
      !from.isAfter(last) && !through.isBefore(first);

  Map<String, Object?> toJson() => {
    'from': from.toIso(),
    'through': through.toIso(),
  };

  @override
  bool operator ==(Object other) =>
      other is TrainingBreak && other.from == from && other.through == through;

  @override
  int get hashCode => Object.hash(from, through);

  @override
  String toString() => '${from.toIso()}..${through.toIso()}';
}

/// Aufsteigende Pausen; überlappende und direkt anschließende werden eine
/// (`contracts/fixtures/week-streak.json`, wie `TrainingBreaks.Join`).
List<TrainingBreak> joinTrainingBreaks(Iterable<TrainingBreak> breaks) {
  final joined = <TrainingBreak>[];
  for (final item in [...breaks]..sort((a, b) => a.from.compareTo(b.from))) {
    final last = joined.lastOrNull;
    if (last == null || item.from.isAfter(last.through.addDays(1))) {
      joined.add(item);
    } else if (item.through.isAfter(last.through)) {
      joined.last = TrainingBreak(from: last.from, through: item.through);
    }
  }
  return joined;
}

/// Prüft eine einzutragende Pause; liefert eine Nutzermeldung oder null.
String? validateTrainingBreak(TrainingBreak value, LocalDay today) {
  if (value.through.isBefore(value.from)) {
    return 'Die Pause endet vor ihrem Beginn.';
  }
  if (value.days > maxTrainingBreakDays) {
    return 'Eine Pause dauert höchstens $maxTrainingBreakDays Tage.';
  }
  if (today.daysUntil(value.from).abs() > maxTrainingBreakDistanceDays) {
    return 'Eine Pause beginnt höchstens $maxTrainingBreakDistanceDays Tage '
        'vor oder nach heute.';
  }
  return null;
}
