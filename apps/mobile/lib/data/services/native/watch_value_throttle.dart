import 'dart:async';

/// Gezählte Energie und gemessene Distanz, wie sie an die Uhr gehen.
typedef WatchValues = ({double? energyKcal, double? distanceMeters});

/// Rundet die Uhrwerte (Energie auf ganze kcal, Distanz auf ganze Meter) und
/// gibt neue Werte je Einheit höchstens alle [interval] frei. Ist ein neuer
/// Wert zurückgehalten, ruft der Timer am Ende des Fensters [onDue]; der
/// Aufrufer holt ihn dann mit [values] ab. Eine neue Einheit beginnt ohne
/// Wartezeit.
class WatchValueThrottle {
  WatchValueThrottle({
    required this.onDue,
    DateTime Function()? clock,
    Timer Function(Duration delay, void Function() callback)? timer,
    this.interval = const Duration(seconds: 10),
  }) : _clock = clock ?? DateTime.now,
       _timer = timer ?? Timer.new;

  static const WatchValues none = (energyKcal: null, distanceMeters: null);

  final void Function() onDue;
  final Duration interval;
  final DateTime Function() _clock;
  final Timer Function(Duration delay, void Function() callback) _timer;

  String? _sessionId;
  WatchValues _shown = none;
  DateTime? _shownAt;
  Timer? _pending;

  /// Werte, die die Uhr für die Einheit [sessionId] zeigen soll, aus den
  /// aktuellen Werten [current].
  WatchValues values(String sessionId, WatchValues current) {
    final rounded = (
      energyKcal: _rounded(current.energyKcal),
      distanceMeters: _rounded(current.distanceMeters),
    );
    final now = _clock();
    final shownAt = _shownAt;
    if (sessionId != _sessionId || shownAt == null) {
      _sessionId = sessionId;
      return _show(rounded, now);
    }
    if (rounded == _shown) return _shown;
    final due = shownAt.add(interval);
    if (!now.isBefore(due)) return _show(rounded, now);
    _pending ??= _timer(due.difference(now), () {
      _pending = null;
      onDue();
    });
    return _shown;
  }

  WatchValues _show(WatchValues values, DateTime now) {
    _pending?.cancel();
    _pending = null;
    _shown = values;
    _shownAt = now;
    return values;
  }

  static double? _rounded(double? value) =>
      value == null || !value.isFinite ? null : value.roundToDouble();

  void dispose() {
    _pending?.cancel();
    _pending = null;
  }
}
