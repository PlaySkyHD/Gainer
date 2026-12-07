import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../../../data/repositories/nutrition/nutrition_repository.dart';
import '../../../domain/models/nutrition/caffeine_curve.dart';
import '../../../domain/models/nutrition/caffeine_metrics.dart';
import '../../../domain/models/nutrition/caffeine_period.dart';
import '../../../domain/models/nutrition/nutrition.dart';

/// Ladezustand einer Seite des Koffeinverlaufs.
enum CaffeineHistoryLoad { loading, failed, ready }

/// Zustand des wischbaren Koffeinverlaufs im Sheet (#752): Zoomstufe,
/// sichtbare Periode, Wisch-Grenzen und blockweise gelesene Tage. Die
/// Tageswerte oben im Sheet kommen nicht von hier, sondern bleiben beim
/// gewählten Tag ([NutritionViewModel.caffeineCurve]).
class CaffeineHistoryViewModel extends ChangeNotifier {
  CaffeineHistoryViewModel({
    required this.repository,
    required String selectedDate,
    required this.settingsOf,
  }) : selectedDay = CaffeineTimeline.dayNumberOf(selectedDate) {
    _period = CaffeinePeriod.containing(CaffeineZoom.day, selectedDay);
  }

  /// Tage je Block; dazu liest jeder Block sieben Tage Vorlauf
  /// (Rechenfenster) und einen Tag danach (Schlafenszeit nach Mitternacht).
  static const blockDays = 31;

  final NutritionRepository repository;

  /// Der im Ernährungstag gewählte Tag als Tageszahl.
  final int selectedDay;

  /// Wirksame Koffein-Einstellungen, bei jedem Rechnen frisch gelesen.
  final CaffeineSettings Function() settingsOf;

  late CaffeinePeriod _period;
  int? _firstDay;
  int? _lastDay;
  bool _boundsLoaded = false;
  bool _disposed = false;

  final _days = <String, NutritionDay>{};
  final _loaded = <int>{};
  final _loading = <int, Future<void>>{};
  final _failed = <int>{};

  CaffeineSettings get settings => settingsOf();

  /// Die Grenzen sind gelesen; vorher steht die Seitenzahl nicht fest.
  bool get boundsLoaded => _boundsLoaded;

  CaffeineZoom get zoom => _period.zoom;

  /// Die sichtbare Periode.
  CaffeinePeriod get period => _period;

  /// Periode des gewählten Tags in der aktuellen Zoomstufe.
  CaffeinePeriod get selectedPeriod =>
      CaffeinePeriod.containing(zoom, selectedDay);

  /// Die sichtbare Periode enthält den gewählten Tag nicht („Zu …“).
  bool get awayFromSelected => !_period.containsDay(selectedDay);

  /// Erste erlaubte Periode: die mit dem frühesten Koffein-Tag, mindestens
  /// die des gewählten Tags.
  CaffeinePeriod get firstPeriod => CaffeinePeriod.containing(
    zoom,
    math.min(_firstDay ?? selectedDay, selectedDay),
  );

  /// Letzte erlaubte Periode: die späteste mit jetzt, letztem Eintrag oder
  /// gerundetem Restkoffein, mindestens die des gewählten Tags.
  CaffeinePeriod get lastPeriod => CaffeinePeriod.containing(
    zoom,
    math.max(_lastDay ?? selectedDay, selectedDay),
  );

  /// Anzahl Seiten zwischen den Grenzen.
  int get pageCount => lastPeriod.offsetFrom(firstPeriod) + 1;

  /// Seitenindex einer Periode (0 = [firstPeriod]).
  int pageOf(CaffeinePeriod period) => period.offsetFrom(firstPeriod);

  /// Periode der Seite [page].
  CaffeinePeriod periodAt(int page) => firstPeriod.shift(page);

  /// Liest die Grenzen und die Seite des gewählten Tags.
  Future<void> load() async {
    await _loadBounds();
    await ensureLoaded(_period);
  }

  Future<void> _loadBounds() async {
    final now = CaffeineTimeline.minuteOfMoment(repository.clock());
    final today = now ~/ CaffeineTimeline.minutesPerDay;
    try {
      final bounds = await repository.readCaffeineBounds();
      final first = bounds.first;
      final last = bounds.last;
      _firstDay = first == null ? null : CaffeineTimeline.dayNumberOf(first);
      var right = today;
      if (last != null) {
        right = math.max(right, await _residualEndDay(last, now));
      }
      _lastDay = right;
    } on Object {
      // Ohne Grenzen bleibt der Verlauf bei heute und dem gewählten Tag.
      _lastDay = today;
    }
    _boundsLoaded = true;
    _notify();
  }

  /// Tag, an dem das Koffein ab dem letzten Eintrag [lastDate] gerundet bei
  /// 0 mg ankommt. Nach der letzten Dose fällt „Mit Geplantem“ (das
  /// Maximum beider Linien) wie eine einzelne Dose; Dosen, die das
  /// Rechenfenster verlassen, senken sie nur weiter.
  Future<int> _residualEndDay(String lastDate, int now) async {
    final days = await repository.readDaysBetween(
      CaffeineTimeline.dateOfDayNumber(
        CaffeineTimeline.dayNumberOf(lastDate) - 7,
      ),
      lastDate,
    );
    final timeline = CaffeineTimeline(
      doses: [for (final day in days) ...CaffeineTimeline.dosesOf(day)],
      settings: settings,
      now: now,
    );
    final lastDose = timeline.doses.lastOrNull;
    if (lastDose == null) return CaffeineTimeline.dayNumberOf(lastDate);
    final amount = timeline.withPlannedAt(lastDose.minute);
    final halfLife = settings.halfLifeHours * 60;
    final minutes = amount <= 0.5
        ? 0
        : (halfLife * math.log(amount / 0.5) / math.ln2).ceil();
    return (lastDose.minute + minutes) ~/ CaffeineTimeline.minutesPerDay;
  }

  /// Zeigt die Periode der Seite [page] und lädt ihre Tage und die der
  /// Nachbarseiten.
  void showPage(int page) {
    final next = periodAt(page);
    if (next == _period) return;
    _period = next;
    _notify();
    unawaited(ensureLoaded(next));
    unawaited(ensureLoaded(next.shift(1)));
    unawaited(ensureLoaded(next.shift(-1)));
  }

  /// Wechselt die Zoomstufe; die neue Periode enthält die Mitte der
  /// bisherigen, beim Wechsel zu „Tag“ den gewählten Tag, wenn er sichtbar
  /// war. Liegt sie außerhalb der Grenzen, gilt die nächste Grenze.
  void setZoom(CaffeineZoom target) {
    if (target == zoom) return;
    var next = _period.zoomTo(target, selectedDay: selectedDay);
    final first = CaffeinePeriod.containing(
      target,
      math.min(_firstDay ?? selectedDay, selectedDay),
    );
    final last = CaffeinePeriod.containing(
      target,
      math.max(_lastDay ?? selectedDay, selectedDay),
    );
    if (next.offsetFrom(first) < 0) next = first;
    if (next.offsetFrom(last) > 0) next = last;
    _period = next;
    _notify();
    unawaited(ensureLoaded(next));
  }

  /// Zur Periode des gewählten Tags.
  void showSelected() {
    _period = selectedPeriod;
    _notify();
    unawaited(ensureLoaded(_period));
  }

  /// Blöcke, die eine Periode braucht.
  Iterable<int> _blocksOf(CaffeinePeriod period) sync* {
    final first = _blockOf(period.firstDay);
    final last = _blockOf(period.lastDay);
    for (var block = first; block <= last; block++) {
      yield block;
    }
  }

  static int _blockOf(int day) => (day / blockDays).floor();

  /// Ladezustand der Seite [period].
  CaffeineHistoryLoad loadOf(CaffeinePeriod period) {
    final blocks = _blocksOf(period).toList();
    if (!_boundsLoaded) return CaffeineHistoryLoad.loading;
    if (blocks.any(_failed.contains)) return CaffeineHistoryLoad.failed;
    if (blocks.every(_loaded.contains)) return CaffeineHistoryLoad.ready;
    return CaffeineHistoryLoad.loading;
  }

  /// Liest fehlende Blöcke der Periode; gleichzeitige Aufrufe teilen sich
  /// das Lesen.
  Future<void> ensureLoaded(CaffeinePeriod period) => Future.wait([
    for (final block in _blocksOf(period))
      if (!_loaded.contains(block) && !_failed.contains(block))
        _loading[block] ??= _loadBlock(block),
  ]);

  /// Liest die Blöcke einer fehlgeschlagenen Seite erneut.
  Future<void> retry(CaffeinePeriod period) {
    _blocksOf(period).forEach(_failed.remove);
    _notify();
    return ensureLoaded(period);
  }

  Future<void> _loadBlock(int block) async {
    final first = block * blockDays;
    try {
      final days = await repository.readDaysBetween(
        CaffeineTimeline.dateOfDayNumber(first - 7),
        CaffeineTimeline.dateOfDayNumber(first + blockDays),
      );
      for (final day in days) {
        _days[day.localDate] = day;
      }
      _loaded.add(block);
    } on Object {
      _failed.add(block);
    } finally {
      _loading.remove(block);
      _notify();
    }
  }

  /// Kennzahlen der sichtbaren Woche oder des sichtbaren Monats bis jetzt
  /// (#753); null im Zoom „Tag“, solange die Seite nicht geladen ist, ohne
  /// je erfasstes Koffein oder wenn die Periode vor dem ersten Koffein-Tag
  /// oder in der Zukunft liegt. Die Blöcke der Seite enthalten die sieben
  /// Tage Vorlauf des Rechenfensters.
  CaffeineMetrics? metrics() {
    final period = _period;
    if (period.zoom == CaffeineZoom.day) return null;
    if (loadOf(period) != CaffeineHistoryLoad.ready) return null;
    return CaffeineMetrics.compute(
      timeline: timeline(),
      firstDay: period.firstDay,
      dayCount: period.dayCount,
      firstCaffeineDay: _firstDay,
    );
  }

  /// Zeitachse aus allen gelesenen Tagen mit der aktuellen Uhrzeit.
  CaffeineTimeline timeline() => CaffeineTimeline.fromDays(
    days: _days.values,
    settings: settings,
    now: repository.clock(),
  );

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
