import 'package:flutter/foundation.dart';

import '../../../data/repositories/cardio/cardio_preferences.dart';
import '../../../data/repositories/insights/week_review_source.dart';
import '../../../domain/models/insights/week_review.dart';
import '../../../domain/models/training/training_schedule.dart';
import '../../../domain/models/training/week_streak.dart';
import '../../../domain/models/training/workout_input.dart';
import '../../core/german_date_time.dart'
    show germanMonthName, germanMonthShort;

/// Wochenrückschau der Übersicht und der Statistik: rechnet bei jedem
/// [load] aus den lokalen Daten neu (Spec „Offline und Aktualität“).
///
/// Erreichbar sind die abgeschlossenen Wochen von der ersten Woche mit Daten
/// bis zur Vorwoche; die laufende Woche nie.
class WeekReviewViewModel extends ChangeNotifier {
  WeekReviewViewModel({required this.source, DateTime Function()? clock})
    : _clock = clock ?? DateTime.now;

  final WeekReviewSource source;
  final DateTime Function() _clock;

  WeekReviewData? _data;
  LocalDay _today = LocalDay.of(DateTime.now());
  LocalDay? _firstWeek;
  WeekReview? _previousWeek;
  bool _disposed = false;

  /// Heute beim letzten [load].
  LocalDay get today => _today;

  /// Montag der Vorwoche von heute.
  LocalDay get previousWeekStart => mondayOf(_today).addDays(-7);

  /// Montag der ersten Woche mit Daten; null ohne Daten.
  LocalDay? get firstWeek => _firstWeek;

  /// Gibt es eine abgeschlossene Woche ab der ersten Woche mit Daten?
  bool get hasWeeks {
    final first = _firstWeek;
    return first != null && !first.isAfter(previousWeekStart);
  }

  /// Vorwoche; null, solange nicht geladen.
  WeekReview? get previousWeek => _previousWeek;

  WeightUnit get weightUnit => _data?.weightUnit ?? WeightUnit.kg;

  int get cardioWeeklyTargetMinutes =>
      _data?.cardioWeeklyTargetMinutes ??
      CardioPreferenceValues.defaultWeeklyTargetMinutes;

  /// Karte „Deine Woche“: Die Vorwoche hat Daten und wurde auf diesem Gerät
  /// weder geöffnet noch ausgeblendet.
  bool get showCard =>
      (_previousWeek?.hasData ?? false) && _data?.seenWeek != previousWeekStart;

  /// Karte nur in der Übersicht von heute, nie an einem anderen Tag.
  bool showCardOn(LocalDay selected) => selected == _today && showCard;

  /// Liest alle Daten neu. Ein Lesefehler blendet die Rückschau aus, statt
  /// die Übersicht zu stören.
  Future<void> load() async {
    WeekReviewData? data;
    try {
      data = await source.read();
    } on Object {
      data = null;
    }
    if (_disposed) return;
    _today = LocalDay.of(_clock());
    _data = data;
    final first = data?.input.firstDayWithData;
    _firstWeek = first == null ? null : mondayOf(first);
    _previousWeek = data == null ? null : reviewOf(previousWeekStart);
    notifyListeners();
  }

  /// Rückschau der Woche ab [weekStart]; ohne Daten eine leere Woche.
  WeekReview reviewOf(LocalDay weekStart) {
    final data = _data;
    if (data == null) return WeekReview(weekStart: weekStart);
    return computeWeekReview(data.input.forWeek(weekStart));
  }

  /// Wochenserie bis zum Ende der Woche ab [weekStart]; null ohne Rhythmus.
  WeekStreak? streakOf(LocalDay weekStart) =>
      _data?.input.projection?.weekStreak(weekStart);

  List<String> summaryOf(WeekReview review) =>
      weekReviewSummary(review, weightUnit);

  /// Merkt die Vorwoche als gesehen (geöffnet oder per × ausgeblendet).
  Future<void> markSeen() async {
    final week = previousWeekStart;
    final data = _data;
    if (data != null) {
      _data = WeekReviewData(
        input: data.input,
        weightUnit: data.weightUnit,
        cardioWeeklyTargetMinutes: data.cardioWeeklyTargetMinutes,
        seenWeek: week,
      );
      if (!_disposed) notifyListeners();
    }
    try {
      await source.markSeen(week);
    } on Object {
      // Ohne gespeicherten Merker erscheint die Karte beim nächsten Laden
      // wieder; das stört weniger als ein Fehlerhinweis.
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}

/// Zeitraum einer Woche: „24.–30. November“, über den Monat hinweg
/// „27. Okt.–2. Nov.“; außerhalb des Jahres von [today] mit Jahr.
String formatWeekRange(LocalDay start, {required LocalDay today}) {
  final end = start.addDays(6);
  final year = end.year == today.year ? '' : ' ${end.year}';
  if (start.month == end.month) {
    return '${start.day}.–${end.day}. ${germanMonthName(end.month)}$year';
  }
  return '${start.day}. ${germanMonthShort(start.month)}–'
      '${end.day}. ${germanMonthShort(end.month)}$year';
}

/// Zeitraum für VoiceOver: „24. bis 30. November“ bzw.
/// „27. Oktober bis 2. November“.
String spokenWeekRange(LocalDay start, {required LocalDay today}) {
  final end = start.addDays(6);
  final year = end.year == today.year ? '' : ' ${end.year}';
  if (start.month == end.month) {
    return '${start.day}. bis ${end.day}. ${germanMonthName(end.month)}$year';
  }
  return '${start.day}. ${germanMonthName(start.month)} bis '
      '${end.day}. ${germanMonthName(end.month)}$year';
}
