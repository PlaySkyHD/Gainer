import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../models/api/api_models.dart';
import '../../services/api/api_client.dart';

/// Merker je Gerät und Konto, ob der Hinweis auf den KI-Assistenten nach dem
/// Start erledigt ist; nicht synchronisiert.
const assistantPromptStateKey = 'assistantPrompt:state';

/// Wert von [assistantPromptStateKey], sobald kein Hinweis mehr kommen soll.
const assistantPromptDone = 'done';

/// Per OAuth verbundene KI-Assistenten des Kontos. Nur online und nicht im
/// Sync. Ein gemeinsamer Stand für „Mehr“, den Screen „KI-Assistent“ und den
/// Hinweis nach dem Start.
class AssistantConnections {
  AssistantConnections({
    required this.api,
    required this.online,
    this.onConnected,
  });

  final ApiClient api;
  final bool online;

  /// Läuft, sobald eine geladene Liste einen Assistenten enthält. So kommt
  /// auch nach einem späteren Trennen kein Hinweis. Fehler bleiben still.
  final Future<void> Function()? onConnected;

  final ValueNotifier<bool?> _connected = ValueNotifier(null);

  /// Ob ein Assistent verbunden ist; null, solange die Liste nie geladen ist.
  ValueListenable<bool?> get connected => _connected;

  /// Ob seit dem Öffnen des Kontos eine Antwort einen Assistenten enthielt,
  /// auch eine überholte. Gilt sofort, anders als das Speichern über
  /// [onConnected].
  bool get foundAssistant => _foundAssistant;
  bool _foundAssistant = false;

  Future<void>? _refreshing;
  bool _refreshAgain = false;

  /// Kennungen der zuletzt geladenen Liste; null, solange nie geladen.
  Set<String>? _ids;

  /// Nur die zuletzt begonnene Abfrage setzt den Stand.
  int _latest = 0;

  /// Verbundene Assistenten vom Server.
  Future<List<ApiConnectorSession>> list() async {
    _requireOnline();
    final request = ++_latest;
    final result = await api.listConnectors();
    if (result.isNotEmpty) {
      _foundAssistant = true;
      unawaited(_reportConnected());
    }
    if (request == _latest) _show({for (final session in result) session.id});
    return result;
  }

  /// Trennt einen Assistenten. Der Stand stimmt danach sofort, auch wenn der
  /// Aufrufer die Liste nicht mehr neu lädt.
  Future<void> remove(String id) async {
    _requireOnline();
    try {
      await api.deleteConnector(id);
    } on ApiException catch (error) {
      // 404: schon getrennt, etwa auf einem anderen Gerät.
      if (error.statusCode == 404) _forget(id);
      rethrow;
    }
    _forget(id);
  }

  void _forget(String id) {
    // Eine Antwort von vor dem Trennen gilt nicht mehr.
    _latest++;
    if (_ids case final ids?) _show(ids.difference({id}));
  }

  void _show(Set<String> ids) {
    _ids = ids;
    _connected.value = ids.isNotEmpty;
  }

  Future<void> _reportConnected() async {
    try {
      await onConnected?.call();
    } on Object {
      // Ohne Speicher kommt höchstens ein Hinweis zu viel.
    }
  }

  /// Lädt den Stand still nach, höchstens eine Abfrage gleichzeitig. Ohne
  /// Verbindung oder bei einem Fehler bleibt der letzte Stand stehen.
  ///
  /// Während einer laufenden Abfrage folgt danach noch eine: Der Nutzer kann
  /// inzwischen im Browser verbunden haben, das kennt die laufende nicht.
  Future<void> refresh() {
    if (_refreshing case final running?) {
      _refreshAgain = true;
      return running;
    }
    return _refreshing = _loadUntilCurrent().whenComplete(
      () => _refreshing = null,
    );
  }

  Future<void> _loadUntilCurrent() async {
    do {
      _refreshAgain = false;
      await _load();
    } while (_refreshAgain);
  }

  Future<void> _load() async {
    if (!online) return;
    try {
      await list();
    } on Object {
      // „Mehr“ zeigt weiter den letzten bekannten Stand.
    }
  }

  void _requireOnline() {
    if (online) return;
    throw const ApiException(
      statusCode: null,
      code: 'network_error',
      message: 'An online session is required.',
    );
  }
}
