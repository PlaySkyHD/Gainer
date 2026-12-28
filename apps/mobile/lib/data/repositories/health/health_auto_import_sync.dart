import 'dart:async';

import 'package:flutter/widgets.dart';

import '../../services/local/local_database.dart';
import '../../services/platform/platform_ports.dart';
import 'health_authorization.dart';

/// Schalter einer automatischen Übernahme aus Apple Health; je Installation
/// gespeichert.
abstract interface class HealthAutoImportSetting {
  /// Standard ist an, solange der Nutzer nichts gewählt hat.
  Future<bool> isEnabled();
  Future<void> setEnabled(bool enabled);
}

/// Schalter in den Installations-Metadaten: gilt wie die HealthKit-Rechte
/// für die App auf diesem Gerät, nicht je Konto.
class InstallationHealthAutoImportSetting implements HealthAutoImportSetting {
  InstallationHealthAutoImportSetting(this.database, this.metadataKey);

  final LocalDatabase database;
  final String metadataKey;

  @override
  Future<bool> isEnabled() async {
    final row = await (database.select(
      database.installationMetadata,
    )..where((table) => table.key.equals(metadataKey))).getSingleOrNull();
    return row?.value != 'false';
  }

  @override
  Future<void> setEnabled(bool enabled) => database
      .into(database.installationMetadata)
      .insertOnConflictUpdate(
        InstallationMetadataCompanion.insert(
          key: metadataKey,
          value: '$enabled',
        ),
      );
}

/// Vordergrundphasen, Schalter und Laufsteuerung einer automatischen Übernahme
/// aus Apple Health in die Daten des Kontos: nach dem ersten vollständigen
/// Pull beim Öffnen des Kontos und nach jeder Rückkehr in die App
/// ([onPullCompleted]). Laden Kalender oder Körper-Tab ([runIfDue]), läuft nur
/// dann ein Lauf, wenn in dieser Vordergrundphase noch keiner Apple Health
/// gelesen hat, etwa weil die Freigabe erst danach kam. Sonst läse jeder Sync
/// [recentDays] Tage neu.
///
/// Jeder Lauf setzt einen vollständigen Pull in der aktuellen
/// Vordergrundphase voraus: Erst dann kennt die App die Eingaben anderer
/// Geräte und des KI-Assistenten, und „Eingabe behalten“ gilt auch für sie.
/// Ohne Pull übernimmt der Lauf nichts; der nächste Auslöser versucht es
/// erneut. Ein Lauf auf einmal; weitere Auslöser schließen sich dem laufenden
/// an.
///
/// Ein Lauf schreibt nur, solange seine Vordergrundphase gilt: Verlässt der
/// Nutzer die App währenddessen, endet er ohne weitere Änderungen, und der
/// Pull der neuen Phase startet danach einen eigenen.
///
/// Fragt nie selbst nach Berechtigungen: Ein Lauf startet erst, wenn auf
/// diesem Gerät schon einmal die gemeinsame Health-Anfrage nach einer
/// Nutzeraktion gestellt wurde ([HealthAuthorization.weightReadRequested])
/// und der Schalter an ist. Fehler werden still übersprungen; der nächste
/// Auslöser versucht es erneut.
///
/// [D] ist ein gelesener Tag.
abstract class HealthAutoImportSync<D> {
  HealthAutoImportSync({
    required this.platform,
    required this.authorization,
    required this.setting,
    DateTime Function()? clock,
    bool Function()? isActive,
  }) : clock = clock ?? DateTime.now,
       _isActive = isActive ?? _always;

  /// Kalendertage je Lauf, heute eingeschlossen.
  static const recentDays = 90;

  final HealthPlatform platform;

  /// Die gemeinsame Health-Anfrage, die das Einschalten des Schalters stellt.
  final HealthAuthorization authorization;
  final HealthAutoImportSetting setting;

  @protected
  final DateTime Function() clock;
  final bool Function() _isActive;

  /// Liest die Messungen der letzten [recentDays] Tage, je Tag ein [D].
  @protected
  Future<List<D>> readDays();

  /// Übernimmt [days] und liefert die Zahl geänderter Tage. Vor jedem Tag und
  /// jedem Commit muss [mayWrite] noch gelten.
  @protected
  Future<int> importDays(List<D> days, {required bool Function() mayWrite});

  final _changes = ValueNotifier<int>(0);
  Future<int>? _running;

  /// Vordergrundphase, in der [_running] begann.
  int _runningPhase = 0;

  /// Lauf der aktuellen Phase, der auf einen alten [_running] wartet.
  Future<int>? _followUp;

  /// Vordergrundphase, in der zuletzt ein Lauf Apple Health gelesen hat.
  int? _readPhase;
  AppLifecycleListener? _lifecycle;
  bool _activated = false;
  bool _disposed = false;

  /// Ein vollständiger Pull, der in der aktuellen Vordergrundphase begann,
  /// ist abgeschlossen.
  bool _pulled = false;

  /// Zählt die Vordergrundphasen; jedes Verlassen der App beginnt eine neue.
  int _phase = 0;

  /// Der Nutzer hat den Schalter gerade ausgeschaltet; gilt sofort, auch
  /// bevor der Schalter gespeichert ist.
  bool _switchedOff = false;

  static bool _always() => true;

  bool get _canRun => !_disposed && _isActive();

  bool get _canWrite => _canRun && !_switchedOff;

  /// Meldet jeden Lauf, der mindestens einen Tag geändert hat; die Anzeigen
  /// laden dann neu.
  Listenable get changes => _changes;

  /// Ob der Schalter an ist.
  Future<bool> get enabled => setting.isEnabled();

  /// Ob die gemeinsame Health-Anfrage schon einmal gestellt wurde.
  Future<bool> get accessRequested =>
      authorization.weightReadRequested.wasRequested();

  /// Beendet beim Verlassen der App die Vordergrundphase: Nach der Rückkehr
  /// wartet die Übernahme wieder auf einen vollständigen Pull.
  void activate() {
    if (_disposed || _activated) return;
    _activated = true;
    _lifecycle = AppLifecycleListener(onHide: _endForegroundPhase);
  }

  void _endForegroundPhase() {
    _phase++;
    _pulled = false;
  }

  /// Die aktuelle Vordergrundphase. Ein Sync merkt sie sich bei seinem Start
  /// und gibt sie an [onPullCompleted] weiter.
  int get foregroundPhase => _phase;

  /// Meldet einen vollständigen Pull, der in [startedInPhase] begann. Der
  /// erste der aktuellen Vordergrundphase startet einen Lauf; weitere (etwa
  /// nach jeder lokalen Änderung) nicht, damit Apple Health nicht bei jedem
  /// Sync gelesen wird. Ein Pull, der vor dem Verlassen der App begann und
  /// erst danach endet, zählt nicht: Er kennt die Änderungen anderer Geräte
  /// während der Abwesenheit nicht.
  Future<int> onPullCompleted(int startedInPhase) {
    if (_disposed || _pulled || startedInPhase != _phase) {
      return Future.value(0);
    }
    _pulled = true;
    return run();
  }

  /// Ein Lauf; liefert die Zahl geänderter Tage. Läuft schon einer der
  /// aktuellen Vordergrundphase, liefert dies dessen Ergebnis. Einer aus einer
  /// früheren Phase schreibt nichts mehr; nach ihm folgt ein eigener Lauf.
  /// Wirft nie.
  Future<int> run() {
    final running = _running;
    if (running == null) return _start();
    if (_runningPhase == _phase) return running;
    return _followUp ??= running.then((_) {
      _followUp = null;
      return run();
    });
  }

  /// Wie [run], aber nur, wenn in der aktuellen Vordergrundphase noch kein
  /// Lauf Apple Health gelesen hat. Für das Laden von Kalender und Körper-Tab,
  /// das nach jedem Sync folgt.
  Future<int> runIfDue() {
    if (_readPhase == _phase && _running == null) return Future.value(0);
    return run();
  }

  Future<int> _start() {
    final phase = _phase;
    final next = _run(phase);
    _running = next;
    _runningPhase = phase;
    return next.whenComplete(() {
      if (identical(_running, next)) _running = null;
    });
  }

  /// Schaltet die Übernahme um. Einschalten ist eine Nutzeraktion: Gainer
  /// stellt dann die gemeinsame Health-Anfrage, falls sie noch etwas fragen
  /// würde, und übernimmt sofort.
  Future<int> setEnabled(bool value) async {
    final switchedOff = _switchedOff;
    _switchedOff = !value;
    try {
      await setting.setEnabled(value);
    } on Object {
      // Der gespeicherte und angezeigte Wert gilt weiter.
      _switchedOff = switchedOff;
      rethrow;
    }
    if (!value || !_canRun) return 0;
    try {
      if (!await authorization.request()) return 0;
    } on Object {
      // Ohne beantworteten Dialog nichts lesen; der Schalter bleibt an.
      return 0;
    }
    return run();
  }

  Future<void> dispose() async {
    _disposed = true;
    _lifecycle?.dispose();
    _lifecycle = null;
    await _running;
    // [changes] bleibt bestehen: Zuhörer wie das Körper-ViewModel melden sich
    // erst bei ihrem eigenen dispose ab, das auch danach laufen kann.
  }

  /// Ob ein Lauf aus [phase] noch schreiben darf.
  bool _current(int phase) => _canWrite && _pulled && _phase == phase;

  Future<int> _run(int phase) async {
    if (!_current(phase)) return 0;
    try {
      // Automatische Läufe fragen nie selbst an.
      if (!await setting.isEnabled() ||
          !await accessRequested ||
          !await platform.isAvailable()) {
        return 0;
      }
    } on Object {
      return 0;
    }
    var changed = 0;
    try {
      final days = await readDays();
      _readPhase = phase;
      // Ein ausgeschalteter Schalter oder das Verlassen der App beendet auch
      // einen laufenden Lauf, vor jedem einzelnen Tag.
      if (_current(phase) && await setting.isEnabled()) {
        changed = await importDays(days, mayWrite: () => _current(phase));
      }
    } on Object {
      // Ohne Zugriff oder bei gesperrtem Gerät: der nächste Lauf liest neu.
    }
    if (changed > 0 && !_disposed) _changes.value++;
    return changed;
  }
}
