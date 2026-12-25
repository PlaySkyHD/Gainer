import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../domain/models/nutrition/day_target.dart';
import '../../../domain/models/training/training_schedule.dart';
import '../../../domain/models/widget/today_widget_snapshot.dart';
import '../../models/local/local_mutation.dart';
import '../../repositories/nutrition/nutrition_repository.dart';
import '../../repositories/sync/local_sync_store.dart';
import '../../repositories/training/training_log_repository.dart';

/// Hält den Stand des Widgets „Heute“ für ein Konto aktuell. Er rechnet wie
/// die Übersicht aus den lokalen Repositories und schreibt nur geänderten
/// Inhalt. Alle Läufe gehen nacheinander durch eine Warteschlange, damit ein
/// älterer Stand nie einen neueren überschreibt.
class TodayWidgetPublisher {
  TodayWidgetPublisher({
    required this.training,
    required this.nutrition,
    DateTime Function()? clock,
    this.localMidnight = DateTime.new,
  }) : _clock = clock ?? DateTime.now;

  /// Schalter „Werte im Widget zeigen“, je Konto auf diesem Gerät.
  static const visibleKey = 'today-widget-values-visible';

  /// So lange sammelt der Publisher Änderungen; danach bleibt Zeit, den
  /// Stand innerhalb der zugesagten zwei Sekunden zu bauen und zu schreiben.
  /// Weitere Änderungen starten die Zeit nicht neu.
  static const collectFor = Duration(milliseconds: 1500);

  final TrainingLogRepository training;
  final NutritionRepository nutrition;

  /// Beginn eines Tages in der Zone des Geräts; im Test ersetzbar.
  final DateTime Function(int year, int month, int day) localMidnight;
  final DateTime Function() _clock;

  final ValueNotifier<bool> _valuesVisible = ValueNotifier(true);
  Future<void> Function(TodayWidgetSnapshot snapshot)? _write;
  StreamSubscription<LocalMutation>? _mutations;
  Timer? _collect;
  Timer? _midnight;
  Future<void> _queue = Future<void>.value();
  TodayWidgetSnapshot? _published;

  /// Die nächsten Mitternachten beim letzten Schreiben. Das Widget rechnet sie
  /// nur beim Laden aus; nach einem Zonenwechsel muss es auch bei gleichem
  /// Inhalt neu laden. Der UTC-Versatz genügt nicht: Zwei Zonen mit gleichem
  /// Versatz können vor einer Zeitumstellung verschiedene Mitternachten haben.
  List<int>? _publishedMidnights;
  bool _closed = false;

  /// Steht die gespeicherte oder eine neue Wahl schon in [valuesVisible]?
  /// Danach ändert sie nur noch der Schalter, sonst spränge er kurz zurück.
  bool _visibleKnown = false;

  /// Zuletzt gelesene oder vollständig übernommene Wahl.
  bool _storedVisible = true;

  LocalSyncStore get _store => training.store;

  /// Aktuelle Wahl des Schalters; bis zum ersten Lesen an.
  ValueListenable<bool> get valuesVisible => _valuesVisible;

  /// Beginnt zu veröffentlichen. [write] vergibt die Generation und schreibt
  /// in die App Group.
  void start(Future<void> Function(TodayWidgetSnapshot snapshot) write) {
    if (_closed || _write != null) return;
    _write = write;
    _mutations = _store.committedMutations.listen((_) => scheduleRefresh());
    unawaited(refresh());
  }

  /// Merkt eine Änderung vor; spätestens zwei Sekunden später ist sie
  /// geschrieben.
  void scheduleRefresh() {
    if (_closed || _write == null) return;
    _collect ??= Timer(collectFor, refresh);
  }

  /// Schreibt Vorgemerktes sofort, etwa beim Wechsel in den Hintergrund.
  Future<void> flush() => _collect == null ? _queue : refresh();

  /// Baut den Stand jetzt neu. Ein Fehler lässt den alten Stand stehen; der
  /// nächste Auslöser versucht es erneut. Vor [start] liest er nichts.
  Future<void> refresh() {
    if (_write == null) return _queue;
    _collect?.cancel();
    _collect = null;
    return _enqueue(() async {
      if (_closed) return;
      final visible = await _readVisible();
      if (!_visibleKnown && !_closed) {
        _visibleKnown = true;
        _valuesVisible.value = visible;
      }
      await _publish(visible: visible);
    }).catchError((Object _) {});
  }

  /// Speichert die Wahl und schreibt sofort. Scheitert ein Schritt, gilt
  /// wieder die alte Wahl, und der Fehler erreicht den Aufrufer.
  Future<void> setValuesVisible(bool visible) async {
    if (_closed) return;
    _visibleKnown = true;
    _valuesVisible.value = visible;
    await _enqueue(() async {
      if (_closed) return;
      try {
        final before = await _readVisible();
        try {
          await _store.writeSyncMetadata(visibleKey, visible);
          await _publish(visible: visible);
          _storedVisible = visible;
          if (!_closed) _valuesVisible.value = visible;
        } on Object {
          await _store.writeSyncMetadata(visibleKey, before);
          rethrow;
        }
      } on Object {
        // Was gespeichert ist, kann hier unklar sein: Der nächste Lauf liest
        // es und stellt den Schalter danach.
        _visibleKnown = false;
        if (!_closed) _valuesVisible.value = _storedVisible;
        rethrow;
      }
    });
  }

  /// Beendet den Publisher; danach schreibt er nichts mehr. Wartet auf einen
  /// laufenden Schreibvorgang, damit das Löschen danach das letzte Wort hat.
  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    _collect?.cancel();
    _midnight?.cancel();
    await _mutations?.cancel();
    await _queue;
    _valuesVisible.dispose();
  }

  Future<void> _enqueue(Future<void> Function() action) {
    final result = _queue.then((_) => action());
    _queue = result.catchError((Object _) {});
    return result;
  }

  Future<bool> _readVisible() async =>
      _storedVisible = await _store.readSyncMetadata(visibleKey) != false;

  Future<void> _publish({required bool visible}) async {
    final write = _write;
    final next = visible ? await _build() : TodayWidgetSnapshot.hidden;
    if (_closed || write == null) return;
    final midnights = _nextMidnights();
    if (next != _published || !listEquals(midnights, _publishedMidnights)) {
      // Scheitert das Schreiben, ist der Stand in der App Group unbekannt.
      _published = null;
      await write(next);
      _published = next;
      _publishedMidnights = midnights;
    }
    if (!_closed) _scheduleMidnight();
  }

  /// Die Mitternachten der Timeline des Widgets als UTC-Zeitpunkte.
  List<int> _nextMidnights() {
    final today = _clock().toLocal();
    return [
      for (var day = 1; day <= TodayWidgetSnapshot.dayCount; day++)
        localMidnight(
          today.year,
          today.month,
          today.day + day,
        ).millisecondsSinceEpoch,
    ];
  }

  Future<TodayWidgetSnapshot> _build() async {
    final workouts = await training.readDiary();
    final plans = await training.readPlans(includeArchived: true);
    final today = training.schedule.today();
    final projection = TrainingScheduleProjection(
      schedule: await training.schedule.read(),
      plans: plans,
      workouts: workouts,
      cardioCompletions: await training.readCardioCompletions(),
      today: today,
    );
    final date = today.toIso();
    // 29 Tage mehr: der Verlauf des Aktivitätsausgleichs, wie im Kalender.
    final food = await nutrition.readDays(today.addDays(-29).toIso(), date);
    final day = food.days.where((day) => day.localDate == date).firstOrNull;
    final running = workouts.where((workout) => workout.isActive).firstOrNull;
    return TodayWidgetSnapshot.of(
      projection: projection,
      running: running,
      day: day,
      target: dayTarget(
        localDate: date,
        targets: food.targets,
        manualKind: day?.dayKind,
        projection: projection,
        activity: await nutrition.readActivityHistory(food.days),
      )?.target,
    );
  }

  /// Bleibt die App über Mitternacht offen, beginnt der neue Tag ohne
  /// weiteren Auslöser. Gilt nur für einen geschriebenen Stand; nach einem
  /// Fehler versucht es der nächste Auslöser.
  void _scheduleMidnight() {
    final now = _clock().toLocal();
    final next = DateTime(now.year, now.month, now.day + 1);
    _midnight?.cancel();
    _midnight = Timer(
      next.difference(now) + const Duration(seconds: 1),
      refresh,
    );
  }
}
