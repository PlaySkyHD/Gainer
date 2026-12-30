import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../data/repositories/insights/year_review_source.dart';
import '../../../domain/models/insights/year_review.dart';
import '../../../domain/models/training/set_outliers.dart';
import '../../../domain/models/training/training_schedule.dart';
import '../../../domain/models/training/workout_input.dart';

/// Schätzung der Volumenkarte; bleibt bis zum Schließen erhalten.
class YearGuess {
  YearGuess(this.tenths);

  /// Tonnen in ganzen Zehnteln.
  int tenths;
  bool revealed = false;
}

/// Geöffneter Jahresrückblick: lädt, prüft Sätze und rechnet die Karten. Die
/// offenen Sätze zählen nie mit.
class YearReviewViewModel extends ChangeNotifier {
  YearReviewViewModel({required this.source, required this.year}) {
    source.confirmationChanges.addListener(_onConfirmationsChanged);
  }

  final YearReviewSource source;
  final int year;

  YearReviewData? _data;
  YearReview? _review;
  List<SetOutlier> _open = const [];
  bool _hasError = false;
  bool _disposed = false;
  int _loads = 0;
  bool _reading = false;

  /// Eigene laufende Änderungen; deren Ergebnis zeigt [_changeConfirmed].
  int _changing = 0;

  /// Meldung während einer eigenen Änderung. Gelingt diese, enthält ihr
  /// Ergebnis schon den ganzen Stand; scheitert sie, ist neu zu laden.
  bool _missedChange = false;

  bool get isLoading => _data == null && !_hasError;
  bool get hasError => _hasError;

  /// null, solange nicht geladen.
  YearReview? get review => _review;

  /// Sätze, zu denen eine Antwort fehlt.
  List<SetOutlier> get openSets => _open;

  WeightUnit get weightUnit => _data?.weightUnit ?? WeightUnit.kg;

  /// Liest neu; die bisherige Anzeige bleibt so lange stehen.
  Future<void> load() async {
    final load = ++_loads;
    if (_hasError) {
      _hasError = false;
      _data = null;
      notifyListeners();
    }
    _reading = true;
    YearReviewData? data;
    try {
      data = await source.read(year);
    } on Object {
      data = null;
    }
    if (_disposed || load != _loads) return;
    _reading = false;
    _hasError = data == null;
    _show(data);
  }

  /// „Stimmt so“. false, wenn sich die Bestätigung nicht speichern ließ; der
  /// Satz bleibt dann offen.
  Future<bool> confirm(SetOutlier outlier) =>
      _changeConfirmed(() => source.confirm(year, confirmationOf(outlier.set)));

  /// Nimmt „Stimmt so“ zurück.
  Future<bool> revoke(SetOutlier outlier) =>
      _changeConfirmed(() => source.revoke(year, confirmationOf(outlier.set)));

  Future<bool> _changeConfirmed(
    Future<Set<SetConfirmation>> Function() change,
  ) async {
    final Set<SetConfirmation> confirmed;
    _changing++;
    try {
      confirmed = await change();
    } on Object {
      _changing--;
      _loadMissedChange();
      return false;
    }
    _changing--;
    if (_changing == 0) _missedChange = false;
    if (_disposed) return true;
    // Ein laufendes Laden kann noch die alten Bestätigungen gelesen haben.
    if (_reading) unawaited(load());
    _show(_data?.withConfirmed(confirmed));
    return true;
  }

  /// „Rückgängig“ oder eine späte Bestätigung aus einem schon geschlossenen
  /// Rückblick.
  void _onConfirmationsChanged() {
    if (_changing == 0) {
      unawaited(load());
    } else {
      _missedChange = true;
    }
  }

  void _loadMissedChange() {
    if (_disposed || !_missedChange) return;
    _missedChange = false;
    unawaited(load());
  }

  void _show(YearReviewData? data) {
    _data = data;
    _open = data?.openSets ?? const [];
    _review = data?.reviewWithout(_open);
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    source.confirmationChanges.removeListener(_onConfirmationsChanged);
    super.dispose();
  }
}

/// Karte „Dein Jahr“ der Übersicht: rechnet nur im Januar und nur, solange
/// die Karte nicht ausgeblendet ist.
class YearReviewEntryViewModel extends ChangeNotifier {
  YearReviewEntryViewModel({required this.source, required this.clock}) {
    source.confirmationChanges.addListener(_onConfirmationsChanged);
  }

  final YearReviewSource source;
  final DateTime Function() clock;

  LocalDay? _today;
  YearReview? _review;
  bool _disposed = false;
  int _loads = 0;

  /// Rückblick für die Karte; null, wenn sie fehlt.
  YearReview? reviewOn(LocalDay selected) =>
      selected == _today ? _review : null;

  /// Ein Lesefehler blendet die Karte aus, statt die Übersicht zu stören.
  Future<void> load() async {
    final load = ++_loads;
    final today = LocalDay.of(clock());
    YearReview? review;
    try {
      review = await _read(today);
    } on Object {
      review = null;
    }
    if (_disposed || load != _loads) return;
    _today = today;
    _review = review;
    notifyListeners();
  }

  /// Ob die Karte steht, hängt nicht an Bestätigungen; fehlt sie, etwa nach
  /// ×, bleibt sie weg.
  void _onConfirmationsChanged() {
    if (_today == null || _review != null) unawaited(load());
  }

  Future<YearReview?> _read(LocalDay today) async {
    if (today.month != DateTime.january) return null;
    final year = yearReviewYearOf(today);
    if (await source.isDismissed(year)) return null;
    final data = await source.read(year);
    final review = data.reviewWithout(data.openSets);
    return review.hasEnoughData ? review : null;
  }

  /// × auf der Karte.
  Future<void> dismiss() async {
    final year = _review?.year;
    if (year == null) return;
    // Ein laufendes Laden würde die Karte sonst wieder zeigen.
    _loads++;
    _review = null;
    notifyListeners();
    try {
      await source.dismiss(year);
    } on Object {
      // Ohne gespeicherten Merker erscheint die Karte beim nächsten Laden
      // wieder; das stört weniger als ein Fehlerhinweis.
    }
  }

  @override
  void dispose() {
    _disposed = true;
    source.confirmationChanges.removeListener(_onConfirmationsChanged);
    super.dispose();
  }
}
