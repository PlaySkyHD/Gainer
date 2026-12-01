import 'package:flutter/foundation.dart';

import '../../../domain/models/nutrition/observed_expenditure.dart';

/// Beobachteter Gesamtumsatz einer Kontositzung: nur online geladen und je
/// Kalendertag im Speicher gehalten. Fehler ergeben null und bleiben nicht
/// gespeichert, damit der nächste Aufruf es erneut versucht; die Anzeige
/// entfällt dann ohne Fehlermeldung.
class ObservedExpenditureSource {
  ObservedExpenditureSource({
    required this.load,
    required this.clock,
    this.timeout = defaultTimeout,
  });

  /// Länger wartet ein Hinweis nicht auf den Server.
  static const defaultTimeout = Duration(seconds: 8);

  final Future<ObservedExpenditure> Function() load;
  final DateTime Function() clock;
  final Duration timeout;

  String? _day;
  Future<ObservedExpenditure?>? _pending;

  Future<ObservedExpenditure?> read() {
    final day = _dayOf(clock());
    final pending = _pending;
    if (pending != null && _day == day) return pending;
    _day = day;
    final next = _fetch(day);
    _pending = next;
    return next;
  }

  Future<ObservedExpenditure?> _fetch(String day) async {
    try {
      return await load().timeout(timeout);
    } on Object catch (error) {
      if (kDebugMode) debugPrint('Beobachteter Umsatz: ${error.runtimeType}');
      if (_day == day) {
        _day = null;
        _pending = null;
      }
      return null;
    }
  }

  static String _dayOf(DateTime now) {
    final local = now.toLocal();
    return '${local.year}-${local.month}-${local.day}';
  }
}
