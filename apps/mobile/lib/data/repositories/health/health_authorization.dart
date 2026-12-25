import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../services/platform/platform_ports.dart';
import 'health_activity_importer.dart' show HealthImportAuthorizationFlag;

/// Stand der gemeinsamen Apple-Health-Anfrage, ohne Dialog gelesen.
enum HealthConnectionStatus {
  /// Apple Health fehlt auf dem Gerät.
  unavailable,

  /// Gainer hat auf diesem Gerät noch nie nach Apple Health gefragt.
  notConnected,

  /// Die Anfrage würde nichts mehr fragen. Ob Lesen erlaubt ist, verrät iOS
  /// nicht.
  connected,

  /// Gainer hat schon gefragt, aber diese Version nutzt weitere Typen.
  newTypes,
}

/// Die eine Apple-Health-Anfrage der App: alle Typen, die die iPhone-App liest
/// und schreibt, in einem Systemdialog. Jede Health-Funktion fragt über diesen
/// Dienst und nur nach einer Nutzeraktion; Start, Rückkehr und automatische
/// Läufe rufen [request] nie auf.
///
/// Gleichzeitige Aufrufe teilen sich einen Lauf. Würde die Anfrage nichts mehr
/// fragen, fragt [request] nicht. Danach setzt es beide Installationsmerker,
/// die die automatischen Läufe freischalten: eine Freigabe für alles. Nach
/// jeder Anfrage meldet es sich bei seinen Zuhörern, damit Anzeigen ihren Stand
/// ohne Dialog neu lesen. Es lebt so lange wie das Konto und wird nicht
/// verworfen.
class HealthAuthorization extends ChangeNotifier {
  /// Ohne übergebene Merker gelten flüchtige (Tests, Screenshots); die App
  /// übergibt die der Installation.
  HealthAuthorization({
    required this.platform,
    HealthImportAuthorizationFlag? activityImportRequested,
    HealthImportAuthorizationFlag? weightReadRequested,
    void Function(Object error)? onError,
  }) : activityImportRequested =
           activityImportRequested ?? _TransientRequestedFlag(),
       weightReadRequested = weightReadRequested ?? _TransientRequestedFlag(),
       _onError = onError ?? _logError;

  final HealthAuthorizationPlatform platform;

  /// Ob auf diesem Gerät schon gefragt wurde; schaltet den automatischen
  /// Aktivitätsimport frei.
  final HealthImportAuthorizationFlag activityImportRequested;

  /// Ob auf diesem Gerät schon nach dem Gewicht gefragt wurde; schaltet die
  /// automatische Gewichtsübernahme frei. Ältere Versionen setzten ihn nur im
  /// Check-in und beim Gewichtsimport.
  final HealthImportAuthorizationFlag weightReadRequested;
  final void Function(Object error) _onError;

  List<HealthImportAuthorizationFlag> get _flags => [
    activityImportRequested,
    weightReadRequested,
  ];

  Future<bool>? _running;

  /// Ob die letzte Anfrage einen Dialog gezeigt hat.
  bool get lastRequestAsked => _lastRequestAsked;
  bool _lastRequestAsked = false;

  /// Ob die Anfrage noch etwas fragen würde; ohne Apple Health `false`. Zeigt
  /// nie einen Dialog.
  Future<bool> pending() async =>
      await platform.isAvailable() &&
      await platform.healthAuthorizationPending();

  /// Stellt die gemeinsame Anfrage, falls sie noch etwas fragen würde, und
  /// setzt danach die Merker. `false` ohne Apple Health (dann fragt es nicht),
  /// sonst `true`; das verrät nicht, ob Lesen erlaubt wurde. Ein Fehler der
  /// Plattform geht an den Aufrufer, ein Fehler beim Merken nicht.
  Future<bool> request() {
    final running = _running;
    if (running != null) return running;
    final next = _request();
    _running = next;
    return next.whenComplete(() {
      if (identical(_running, next)) _running = null;
      notifyListeners();
    });
  }

  Future<bool> _request() async {
    _lastRequestAsked = false;
    if (!await platform.isAvailable()) return false;
    if (await platform.healthAuthorizationPending()) {
      await platform.requestHealthAuthorization();
      _lastRequestAsked = true;
    }
    await _markRequested();
    return true;
  }

  /// Ein Fehler beim Merken verhindert nur die automatischen Läufe. Ein schon
  /// gesetzter Merker wird nicht neu geschrieben; der Check-in fragt bei jedem
  /// Öffnen.
  Future<void> _markRequested() async {
    for (final flag in _flags) {
      try {
        if (await flag.wasRequested()) continue;
        await flag.markRequested();
      } on Object catch (error) {
        _onError(error);
      }
    }
  }

  /// Stand für „Mehr → Apple Health“; zeigt nie einen Dialog.
  Future<HealthConnectionStatus> status() async {
    if (!await platform.isAvailable()) {
      return HealthConnectionStatus.unavailable;
    }
    if (!await platform.healthAuthorizationPending()) {
      return HealthConnectionStatus.connected;
    }
    return await _requestedBefore()
        ? HealthConnectionStatus.newTypes
        : HealthConnectionStatus.notConnected;
  }

  /// Ein gesetzter Merker belegt eine frühere Anfrage, auch aus einer älteren
  /// App-Version.
  Future<bool> _requestedBefore() async {
    for (final flag in _flags) {
      if (await flag.wasRequested()) return true;
    }
    return false;
  }

  static void _logError(Object error) {
    if (kDebugMode) debugPrint('Apple Health (Freigabe): $error');
  }
}

/// Merker nur im Speicher, für Aufbauten ohne Installationsdatenbank.
class _TransientRequestedFlag implements HealthImportAuthorizationFlag {
  bool _requested = false;

  @override
  Future<bool> wasRequested() async => _requested;

  @override
  Future<void> markRequested() async => _requested = true;
}
