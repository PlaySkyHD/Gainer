import 'package:flutter/foundation.dart';

import '../../models/api/api_models.dart';
import '../../services/api/api_client.dart';

/// Per OAuth verbundene KI-Assistenten des Kontos. Nur online und nicht im
/// Sync. Ein gemeinsamer Stand für „Mehr“, den Screen „KI-Assistent“ und den
/// Hinweis nach dem Start.
class AssistantConnections {
  AssistantConnections({required this.api, required this.online});

  final ApiClient api;
  final bool online;

  final ValueNotifier<bool?> _connected = ValueNotifier(null);

  /// Ob ein Assistent verbunden ist; null, solange die Liste nie geladen ist.
  ValueListenable<bool?> get connected => _connected;

  Future<void>? _refreshing;

  /// Nur die zuletzt begonnene Abfrage setzt den Stand.
  int _latest = 0;

  /// Verbundene Assistenten vom Server.
  Future<List<ApiConnectorSession>> list() async {
    _requireOnline();
    final request = ++_latest;
    final result = await api.listConnectors();
    if (request == _latest) _connected.value = result.isNotEmpty;
    return result;
  }

  /// Trennt einen Assistenten; danach lädt der Aufrufer mit [list] neu.
  Future<void> remove(String id) async {
    _requireOnline();
    await api.deleteConnector(id);
    // Eine Antwort von vor dem Trennen gilt nicht mehr.
    _latest++;
  }

  /// Lädt den Stand still nach, höchstens eine Abfrage gleichzeitig. Ohne
  /// Verbindung oder bei einem Fehler bleibt der letzte Stand stehen.
  Future<void> refresh() =>
      _refreshing ??= _load().whenComplete(() => _refreshing = null);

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
