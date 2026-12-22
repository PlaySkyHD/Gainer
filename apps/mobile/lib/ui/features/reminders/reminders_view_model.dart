import 'package:flutter/foundation.dart';

import '../../../data/services/native/reminder_scheduler.dart';
import '../../../data/services/platform/platform_ports.dart';
import '../../../domain/models/reminders/reminder_plan.dart';
import '../../../domain/models/reminders/reminder_preferences.dart';

/// Ergebnis eines Schalters; [denied] zeigt der Hinweis oben auf der Seite.
enum ReminderChangeResult { saved, denied, failed }

/// Seite „Erinnerungen“: Einstellungen, Sperre von „Training“ und Erlaubnis.
class RemindersViewModel extends ChangeNotifier {
  RemindersViewModel(this.scheduler) {
    scheduler
      ..state.addListener(_notify)
      ..pageOpened();
  }

  final ReminderScheduler scheduler;

  NotificationPermission? _permission;

  /// Umgelegte Schalter, bis die Änderung gespeichert oder abgelehnt ist.
  final Map<ReminderKind, bool> _pending = {};

  /// Gewählte Uhrzeiten, bis sie gespeichert sind: Der nächste Schritt der
  /// Auswahl baut auf der letzten Wahl auf, nicht auf dem gespeicherten Stand.
  final Map<ReminderKind, int> _pendingMinutes = {};
  final Map<ReminderKind, int> _minuteWrites = {};
  bool _failed = false;
  bool _disposed = false;

  bool get isLoaded => _permission != null;

  /// Das erste Laden ist gescheitert.
  bool get loadFailed => _failed && !isLoaded;

  bool get isDenied => _permission == NotificationPermission.denied;

  ReminderTrainingAvailability? get training => scheduler.state.value.training;

  bool isLocked(ReminderKind kind) =>
      kind == ReminderKind.training && scheduler.state.value.trainingLocked;

  /// Hat iOS noch nie gefragt (neues Gerät aus einem Backup), steht auch eine
  /// gespeicherte Wahl auf aus; das Einschalten fragt dann.
  bool isOn(ReminderKind kind) =>
      _pending[kind] ??
      (scheduler.state.value.isActive(kind) &&
          _permission != NotificationPermission.notDetermined);

  int minuteOfDay(ReminderKind kind) =>
      _pendingMinutes[kind] ??
      scheduler.state.value.preferences[kind].minuteOfDay;

  /// Liest Erlaubnis und Stand, ohne zu fragen; auch nach der Rückkehr aus
  /// den iOS-Einstellungen.
  Future<void> load() async {
    try {
      await scheduler.refreshState();
      _permission = await scheduler.platform.permission();
      _failed = false;
    } on Object {
      _failed = true;
    }
    _notify();
  }

  Future<ReminderChangeResult> setEnabled(
    ReminderKind kind, {
    required bool enabled,
  }) async {
    // Ein zweiter Tipp während der iOS-Frage fragt nicht noch einmal.
    if (_pending.containsKey(kind)) return ReminderChangeResult.saved;
    _pending[kind] = enabled;
    _notify();
    try {
      if (enabled && !await _requestPermission()) {
        return ReminderChangeResult.denied;
      }
      await scheduler.change(kind, enabled: enabled);
      return ReminderChangeResult.saved;
    } on Object {
      return ReminderChangeResult.failed;
    } finally {
      _pending.remove(kind);
      _notify();
    }
  }

  Future<bool> _requestPermission() async {
    final granted = await scheduler.platform.requestPermission();
    _permission = granted
        ? NotificationPermission.authorized
        : NotificationPermission.denied;
    return granted;
  }

  /// Liefert false, wenn das Speichern scheitert.
  Future<bool> setMinuteOfDay(ReminderKind kind, int minuteOfDay) async {
    final write = _minuteWrites[kind] = (_minuteWrites[kind] ?? 0) + 1;
    _pendingMinutes[kind] = minuteOfDay;
    _notify();
    try {
      await scheduler.change(kind, minuteOfDay: minuteOfDay);
      return true;
    } on Object {
      return false;
    } finally {
      if (_minuteWrites[kind] == write) {
        _pendingMinutes.remove(kind);
        _notify();
      }
    }
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    scheduler
      ..state.removeListener(_notify)
      ..pageClosed();
    super.dispose();
  }
}
