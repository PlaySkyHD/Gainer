import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../../../data/repositories/nutrition/nutrition_repository.dart';
import '../../../domain/models/nutrition/caffeine_curve.dart';
import '../../../domain/models/nutrition/caffeine_metrics.dart';
import '../../../domain/models/nutrition/caffeine_window.dart';
import '../../../domain/models/nutrition/nutrition.dart';

/// Ladezustand eines Ausschnitts des Koffeinverlaufs.
enum CaffeineHistoryLoad { loading, failed, ready }

/// Zustand des durchgehenden Koffeinverlaufs im Sheet (#752, #774):
/// Zoomstufe, sichtbarer Ausschnitt nach dem Ausrollen, Verlaufsgrenzen und
/// blockweise gelesene Tage. Die Tageswerte oben im Sheet kommen nicht von
/// hier, sondern bleiben beim gewählten Tag
/// ([NutritionViewModel.caffeineCurve]).
class CaffeineHistoryViewModel extends ChangeNotifier {
  CaffeineHistoryViewModel({
    required this.repository,
    required String selectedDate,
    required this.settingsOf,
  }) : selectedDay = CaffeineTimeline.dayNumberOf(selectedDate) {
    _stored = CaffeineWindow.atSelected(
      CaffeineZoom.day,
      selectedDay,
      length: lengthOf(CaffeineZoom.day),
    );
  }

  /// Tage je Block; dazu liest jeder Block sieben Tage Vorlauf
  /// (Rechenfenster) und einen Tag danach (Schlafenszeit nach Mitternacht).
  static const blockDays = 31;

  static const _minutesPerDay = CaffeineTimeline.minutesPerDay;

  final NutritionRepository repository;

  /// Der im Ernährungstag gewählte Tag als Tageszahl.
  final int selectedDay;

  /// Wirksame Koffein-Einstellungen, bei jedem Rechnen frisch gelesen.
  final CaffeineSettings Function() settingsOf;

  late CaffeineWindow _stored;

  /// Gerade sichtbarer Beginn des angezeigten Streifens, auch während des
  /// Ausrollens; null ohne Streifen.
  int Function()? _visibleStart;

  int _jumps = 0;
  int _layouts = 0;
  int? _firstDay;
  int? _lastDay;
  bool _boundsLoaded = false;
  bool _disposed = false;

  final _days = <String, NutritionDay>{};
  final _loaded = <int>{};
  final _loading = <int, Future<void>>{};
  final _failed = <int>{};

  CaffeineSettings get settings => settingsOf();

  /// Die Grenzen sind gelesen; vorher steht die Breite des Verlaufs nicht
  /// fest.
  bool get boundsLoaded => _boundsLoaded;

  CaffeineZoom get zoom => window.zoom;

  /// Der Ausschnitt nach dem letzten Ausrollen oder Sprung. Ändert sich das
  /// Kurvenende des gewählten Tags (Schlafenszeit in den Einstellungen),
  /// passt sich die Länge in „Tag“ an.
  CaffeineWindow get window {
    final length = lengthOf(_stored.zoom);
    if (_stored.length != length) {
      _stored = CaffeineWindow(
        zoom: _stored.zoom,
        start: _stored.start,
        length: length,
      ).clamp(left, right);
      _layouts++;
    }
    return _stored;
  }

  /// Zähler der Sprünge durch Zoom, „Zu …“ und VoiceOver; der Streifen
  /// fährt bei jeder Änderung zum Ausschnitt.
  int get jumps => _jumps;

  /// Zähler der Wechsel von Zoomstufe oder Länge; jeder Wechsel braucht
  /// einen neuen Streifen.
  int get layouts {
    window; // normalisiert die Länge nach geänderter Schlafenszeit
    return _layouts;
  }

  /// Der Streifen meldet mit [of] seinen gerade sichtbaren Beginn, damit
  /// Sprünge während des Ausrollens davon ausgehen.
  void attachVisibleStart(int Function() of) => _visibleStart = of;

  /// [of] gehört zum aktiven, zuletzt angemeldeten Streifen.
  bool isVisibleStart(int Function() of) => _visibleStart == of;

  /// Meldet [of] ab, sofern kein neuerer Streifen übernommen hat.
  void detachVisibleStart(int Function() of) {
    if (_visibleStart == of) _visibleStart = null;
  }

  /// Der gerade sichtbare Ausschnitt.
  CaffeineWindow get _live {
    final start = _visibleStart?.call();
    return start == null ? window : window.at(start);
  }

  void _jump(CaffeineWindow next) {
    _stored = next.clamp(left, right);
    _jumps++;
    _prefetch();
    _notify();
  }

  /// Kurvenende des gewählten Tags ab 00:00 (24:00 oder Schlafenszeit
  /// + 1 h).
  int get selectedDayEnd => CaffeineTimeline(
    doses: const [],
    settings: settings,
    now: 0,
  ).day(CaffeineTimeline.dateOfDayNumber(selectedDay)).endMinute;

  /// Ausschnittslänge der Stufe [zoom].
  int lengthOf(CaffeineZoom zoom) =>
      CaffeineWindow.lengthOf(zoom, dayEndMinute: selectedDayEnd);

  /// Linke Verlaufsgrenze L: 00:00 des frühesten Koffein-Tags, spätestens
  /// des gewählten Tags.
  int get left =>
      math.min(_firstDay ?? selectedDay, selectedDay) * _minutesPerDay;

  /// Rechte Verlaufsgrenze R: 24:00 des spätesten Tags mit jetzt, letztem
  /// Eintrag oder gerundetem Restkoffein, mindestens des gewählten Tags und
  /// dessen Kurvenende.
  int get right => math.max(
    (math.max(_lastDay ?? selectedDay, selectedDay) + 1) * _minutesPerDay,
    selectedDay * _minutesPerDay + selectedDayEnd,
  );

  /// Kleinster erlaubter Beginn des Ausschnitts.
  int get minStart => window.minStart(left, right);

  /// Größter erlaubter Beginn des Ausschnitts.
  int get maxStart => window.maxStart(left, right);

  /// Der gewählte Tag ist nicht im Blick („Zu …“): in „Tag“ nicht in der
  /// Mitte [middleDay], in Woche und Monat nicht unter den gezählten Tagen.
  bool awayFromSelected({int? middleDay}) => zoom == CaffeineZoom.day
      ? (middleDay ?? window.middleDay) != selectedDay
      : !window.counts(selectedDay);

  /// Liest die Grenzen und die Seite des gewählten Tags.
  Future<void> load() async {
    await _loadBounds();
    await ensureLoaded(window.start, window.end);
    _prefetch();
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

  /// Nach dem Ausrollen bei [start]: übernimmt den Ausschnitt und lädt ihn
  /// samt Nachbarbereich.
  void settle(int start) {
    final next = window.at(start).clamp(left, right);
    if (next == _stored) return;
    _stored = next;
    _prefetch();
    _notify();
  }

  /// Lädt `[start − länge, start + 2·länge)` vor.
  void prefetch(int start) {
    final length = window.length;
    unawaited(ensureLoaded(start - length, start + 2 * length));
  }

  void _prefetch() => prefetch(window.start);

  /// Wechselt die Zoomstufe mit der Mitte des sichtbaren Ausschnitts; beim
  /// Wechsel zu „Tag“ der gewählte Tag, wenn er sichtbar war. Begrenzt auf
  /// die Grenzen.
  void setZoom(CaffeineZoom target) {
    if (target == zoom) return;
    _layouts++;
    _jump(
      _live.zoomTo(target, length: lengthOf(target), selectedDay: selectedDay),
    );
  }

  /// Zum gewählten Tag: in „Tag“ dessen 00:00, sonst sein Mittag in der
  /// Mitte; begrenzt.
  void showSelected() => _jump(
    CaffeineWindow.atSelected(zoom, selectedDay, length: window.length),
  );

  /// VoiceOver-Schritt um eine Ausschnittslänge ab dem sichtbaren Beginn,
  /// begrenzt.
  void step(int count) => _jump(_live.shift(count));

  /// Ein Schritt um [count] Längen ab [from] ändert den Ausschnitt.
  bool canStep(int count, {required int from}) =>
      count > 0 ? from < maxStart : from > minStart;

  /// Blöcke, die Minuten von [from] bis vor [to] brauchen.
  Iterable<int> _blocksOf(int from, int to) sync* {
    final first = _blockOf((from / _minutesPerDay).floor());
    final last = _blockOf(((to - 1) / _minutesPerDay).floor());
    for (var block = first; block <= last; block++) {
      yield block;
    }
  }

  static int _blockOf(int day) => (day / blockDays).floor();

  /// Ladezustand der Minuten von [from] bis vor [to].
  CaffeineHistoryLoad loadOf(int from, int to) {
    if (!_boundsLoaded) return CaffeineHistoryLoad.loading;
    final blocks = _blocksOf(from, to).toList();
    if (blocks.any(_failed.contains)) return CaffeineHistoryLoad.failed;
    if (blocks.every(_loaded.contains)) return CaffeineHistoryLoad.ready;
    return CaffeineHistoryLoad.loading;
  }

  /// Ladezustand des Ausschnitts.
  CaffeineHistoryLoad get windowLoad => loadOf(window.start, window.end);

  /// Liest fehlende Blöcke für [from] bis vor [to]; gleichzeitige Aufrufe
  /// teilen sich das Lesen.
  Future<void> ensureLoaded(int from, int to) => Future.wait([
    for (final block in _blocksOf(from, to))
      if (!_loaded.contains(block) && !_failed.contains(block))
        _loading[block] ??= _loadBlock(block),
  ]);

  /// Liest die fehlgeschlagenen Blöcke von [from] bis vor [to] erneut.
  Future<void> retry(int from, int to) {
    _blocksOf(from, to).forEach(_failed.remove);
    _notify();
    return ensureLoaded(from, to);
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
      unawaited(_loading.remove(block));
      _notify();
    }
  }

  /// Kennzahlen über die gezählten Tage der Woche oder des Monats bis
  /// jetzt (#753, #774); null im Zoom „Tag“, solange der Ausschnitt nicht
  /// geladen ist, ohne je erfasstes Koffein oder wenn die gezählten Tage vor
  /// dem ersten Koffein-Tag oder in der Zukunft liegen. Die Blöcke enthalten
  /// die sieben Tage Vorlauf des Rechenfensters.
  CaffeineMetrics? metrics() {
    final current = window;
    if (current.zoom == CaffeineZoom.day) return null;
    final first = current.countedFirstDay * _minutesPerDay;
    final end = (current.countedLastDay + 1) * _minutesPerDay;
    if (loadOf(first, end) != CaffeineHistoryLoad.ready) return null;
    return CaffeineMetrics.compute(
      timeline: timeline(),
      firstDay: current.countedFirstDay,
      dayCount: current.countedDayCount,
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
