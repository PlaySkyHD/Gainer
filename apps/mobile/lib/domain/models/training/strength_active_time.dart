import '../cardio/cardio_pause.dart';

/// Eine Cardio-Einheit im Zeitraum eines Trainings; Pausen in Sekunden ab Start.
typedef CardioPeriod = ({
  DateTime startedAtUtc,
  DateTime endedAtUtc,
  List<CardioPause> pauses,
});

/// Aktive Sekunden eines Krafttrainings für die geschätzte Energie (#1186):
/// Dauer ohne die aktive Zeit der Cardio-Einheiten im selben Zeitraum, denn die
/// tragen ihre eigene Energie. Überlappende Einheiten zählen einmal. Der Server
/// rechnet gleich (Fixture `strength-active-time.json`).
double strengthActiveSeconds(
  DateTime startedAtUtc,
  DateTime endedAtUtc,
  Iterable<CardioPeriod> cardio,
) {
  final active = [for (final session in cardio) ..._activeParts(session)]
    ..sort((a, b) => a.from.compareTo(b.from));
  var cardioMicroseconds = 0;
  var counted = startedAtUtc;
  for (final (:from, :to) in active) {
    final begin = from.isAfter(counted) ? from : counted;
    final end = to.isBefore(endedAtUtc) ? to : endedAtUtc;
    if (!end.isAfter(begin)) continue;
    cardioMicroseconds += end.difference(begin).inMicroseconds;
    counted = end;
  }
  final total = endedAtUtc.difference(startedAtUtc).inMicroseconds;
  final remaining = total - cardioMicroseconds;
  return remaining <= 0 ? 0 : remaining / Duration.microsecondsPerSecond;
}

/// Teile einer Einheit zwischen ihren Pausen, die sortiert sind und sich nicht
/// überlappen.
Iterable<({DateTime from, DateTime to})> _activeParts(
  CardioPeriod session,
) sync* {
  final start = session.startedAtUtc;
  var from = start;
  for (final pause in session.pauses) {
    yield (
      from: from,
      to: start.add(Duration(seconds: pause.startOffsetSeconds)),
    );
    from = start.add(Duration(seconds: pause.endOffsetSeconds));
  }
  yield (from: from, to: session.endedAtUtc);
}
