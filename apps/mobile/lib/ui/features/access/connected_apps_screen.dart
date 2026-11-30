import 'dart:async';

import 'package:flutter/cupertino.dart';

import '../../../data/models/api/api_models.dart';
import '../../../data/services/api/api_client.dart';
import '../../../data/services/auth/mobile_auth_controller.dart';
import '../../core/components/components.dart';
import '../../core/german_date_time.dart';
import '../../core/theme.dart';
import 'connector_guide_screen.dart';

/// Pfad des MCP-Endpunkts, den externe Assistenten wie ChatGPT aufrufen.
const connectorMcpPath = '/api/v1/mcp';

/// Per OAuth verbundene Assistenten (z. B. ChatGPT): ansehen und trennen.
class ConnectedAppsScreen extends StatefulWidget {
  const ConnectedAppsScreen({required this.controller, super.key});

  final MobileAuthController controller;

  @override
  State<ConnectedAppsScreen> createState() => _ConnectedAppsScreenState();
}

class _ConnectedAppsScreenState extends State<ConnectedAppsScreen> {
  List<ApiConnectorSession> _connectors = const [];
  bool _loading = true;
  bool _loadFailed = false;
  bool _busy = false;
  String? _error;

  bool get _online => widget.controller.account?.online ?? false;

  String? get _mcpUrl {
    final account = widget.controller.account;
    if (account == null) return null;
    return '${account.api.configuration.canonicalApiOrigin}$connectorMcpPath';
  }

  /// Stand von [_online] beim letzten Blick, um eine wiederhergestellte
  /// Verbindung zu erkennen.
  late bool _wasOnline;

  @override
  void initState() {
    super.initState();
    _wasOnline = _online;
    widget.controller.addListener(_onAccountChanged);
    _load();
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onAccountChanged);
    super.dispose();
  }

  /// Offline sind „Erneut versuchen“ und Ziehen zum Aktualisieren aus. Öffnet
  /// der Controller das Konto wieder mit Verbindung, lädt der Screen selbst
  /// nach, statt deaktiviert stehen zu bleiben.
  void _onAccountChanged() {
    if (!mounted) return;
    final online = _online;
    if (online == _wasOnline) return;
    _wasOnline = online;
    if (online && _loadFailed && !_loading) {
      _load();
    } else {
      setState(() {});
    }
  }

  /// [quiet] lädt im Hintergrund nach, ohne die Liste durch den Ladeindikator
  /// zu ersetzen.
  Future<void> _load({bool quiet = false}) async {
    if (!_online) {
      setState(() {
        _loading = false;
        _loadFailed = true;
      });
      return;
    }
    setState(() {
      if (!quiet) _loading = true;
      _loadFailed = false;
    });
    try {
      final connectors = await widget.controller.listConnectors();
      if (!mounted) return;
      setState(() => _connectors = connectors);
    } catch (_) {
      if (!mounted) return;
      setState(() => _loadFailed = true);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _refresh() async {
    if (_busy) return;
    await _load(quiet: true);
  }

  Future<void> _showActions(ApiConnectorSession connector) async {
    final disconnect = await showGainerActionSheet<bool>(
      context: context,
      title: connector.name,
      groups: [
        [
          const GainerSheetAction(
            label: 'Trennen',
            icon: CupertinoIcons.xmark_circle,
            value: true,
            destructive: true,
            hint: 'Die App verliert sofort den Zugriff auf dein Konto.',
          ),
        ],
      ],
    );
    if (disconnect == true && mounted && !_busy) await _disconnect(connector);
  }

  Future<void> _disconnect(ApiConnectorSession connector) async {
    setState(() {
      _busy = true;
      _error = null;
      _connectors = [
        for (final item in _connectors)
          if (item.id != connector.id) item,
      ];
    });
    var removed = true;
    try {
      await widget.controller.removeConnector(connector.id);
    } on ApiException catch (error) {
      // 404: schon getrennt, etwa auf einem anderen Gerät.
      if (error.statusCode != 404) removed = false;
    } catch (_) {
      removed = false;
    }
    if (mounted) {
      if (removed) {
        unawaited(
          showGainerConfirmation(
            context,
            '${connector.name} getrennt',
            kind: GainerConfirmationKind.deleted,
          ),
        );
      } else {
        setState(() => _error = 'Die Verbindung konnte nicht getrennt werden.');
      }
    }
    if (!mounted) return;
    await _load(quiet: true);
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    return GainerScaffold(
      title: 'Verbundene Apps',
      onRefresh: _online ? _refresh : null,
      children: [
        _section(),
        if (_error case final message?)
          GainerErrorText(
            message,
            key: const ValueKey('connected-apps-error'),
            padding: const EdgeInsets.only(top: GainerSpacing.s),
          ),
        // Erst nach erfolgreichem Laden: offline oder bei Ladefehler ließe
        // sich ein neuer Assistent ohnehin nicht freigeben.
        if ((_mcpUrl, _loading || _loadFailed) case (final url?, false)) ...[
          const SizedBox(height: GainerSpacing.l),
          _addSection(url),
        ],
      ],
    );
  }

  /// Bleibt auch mit verbundenen Apps sichtbar, damit sich ein weiterer
  /// Assistent hinzufügen lässt.
  Widget _addSection(String url) {
    return GainerGroupedSection(
      header: 'Assistent hinzufügen',
      children: [
        ConnectorUrlRow(
          url: url,
          rowKey: const ValueKey('connected-apps-mcp-url'),
        ),
        GainerListRow(
          key: const ValueKey('connector-guide'),
          title: 'KI-Assistent verbinden',
          subtitle: 'Anleitung für ChatGPT und Claude',
          leadingIcon: CupertinoIcons.book,
          showChevron: true,
          onTap: () => _openGuide(url),
        ),
      ],
    );
  }

  /// Lädt nach der Rückkehr neu, damit ein gerade verbundener Assistent
  /// sofort in der Liste steht.
  Future<void> _openGuide(String url) async {
    await Navigator.of(context).push(
      CupertinoPageRoute<void>(
        builder: (_) => ConnectorGuideScreen(mcpUrl: url),
      ),
    );
    if (mounted) await _refresh();
  }

  Widget _section() {
    if (_loading) {
      return const GainerGroupedSection(
        children: [
          Padding(
            padding: EdgeInsets.all(GainerSpacing.l),
            child: Center(child: CupertinoActivityIndicator()),
          ),
        ],
      );
    }
    if (_loadFailed) {
      return GainerGroupedSection(
        footer: _online
            ? 'Verbundene Apps konnten nicht geladen werden. Prüfe deine Verbindung.'
            : 'Verbundene Apps lassen sich nur mit Verbindung verwalten.',
        children: [
          GainerListRow(
            title: 'Erneut versuchen',
            leadingIcon: CupertinoIcons.arrow_clockwise,
            // Offline hilft „Erneut versuchen“ nicht; die Fußnote nennt den Grund.
            enabled: _online && !_busy,
            onTap: _load,
          ),
        ],
      );
    }
    if (_connectors.isEmpty) return _emptySection();
    return GainerGroupedSection(
      footer: 'Getrennte Apps verlieren sofort den Zugriff auf dein Konto.',
      children: [for (final connector in _connectors) _row(connector)],
    );
  }

  Widget _row(ApiConnectorSession connector) {
    final row = GainerListRow(
      title: connector.name,
      subtitle:
          'Verbunden am ${formatGermanDate(connector.createdAt)} · '
          'zuletzt genutzt ${formatGermanDate(connector.lastUsedAt)}'
          '${connector.canWrite ? ' · darf eintragen' : ''}',
      leadingIcon: CupertinoIcons.sparkles,
      onTap: _busy ? null : () => _showActions(connector),
    );
    // Während eine Trennung läuft, lässt sich nichts weiter trennen.
    if (_busy) return row;
    return GainerSwipeToDelete(
      dismissKey: ValueKey('connector-${connector.id}'),
      label: 'Trennen',
      confirm: () => confirmGainerDelete(
        context,
        title: '${connector.name} trennen?',
        message: 'Die App verliert sofort den Zugriff auf dein Konto.',
        deleteLabel: 'Trennen',
      ),
      onDeleted: () => _disconnect(connector),
      child: row,
    );
  }

  Widget _emptySection() {
    return const GainerGroupedSection(
      children: [
        GainerListRow(
          title: 'Kein Assistent verbunden',
          subtitle: 'Verbinde ChatGPT oder Claude über die Anleitung.',
          leadingIcon: CupertinoIcons.sparkles,
        ),
      ],
    );
  }
}
