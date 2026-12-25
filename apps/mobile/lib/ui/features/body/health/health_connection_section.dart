import 'package:flutter/cupertino.dart';

import '../../../../data/repositories/health/health_authorization.dart';
import '../../../core/components/components.dart';
import '../../../core/theme.dart';

/// Abschnitt „Verbindung“ ganz oben in „Mehr → Apple Health“: liest beim
/// Aufbau, nach jeder Anfrage (auch eines anderen Auslösers) und bei jeder
/// Rückkehr in die App ohne Dialog, ob die gemeinsame Health-Anfrage noch
/// etwas fragen würde, und bietet sie dann als Aktion an. Ohne Apple Health
/// oder solange der Stand unbekannt ist, zeigt er nichts.
class HealthConnectionSection extends StatefulWidget {
  const HealthConnectionSection({super.key, required this.authorization});

  final HealthAuthorization authorization;

  @override
  State<HealthConnectionSection> createState() =>
      _HealthConnectionSectionState();
}

class _HealthConnectionSectionState extends State<HealthConnectionSection> {
  static const _requestError =
      'Apple Health hat die Anfrage nicht angenommen. Versuche es noch einmal.';

  HealthConnectionStatus? _status;
  bool _requesting = false;
  String? _error;
  int _errorCount = 0;

  /// Nur das zuletzt gestartete Lesen gilt; ein älteres, langsameres Ergebnis
  /// überschreibt den Stand nach der Anfrage sonst wieder.
  int _readGeneration = 0;
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _read();
    widget.authorization.addListener(_read);
    _lifecycle = AppLifecycleListener(onResume: _read);
  }

  @override
  void didUpdateWidget(HealthConnectionSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (identical(oldWidget.authorization, widget.authorization)) return;
    oldWidget.authorization.removeListener(_read);
    widget.authorization.addListener(_read);
    _read();
  }

  @override
  void dispose() {
    widget.authorization.removeListener(_read);
    _lifecycle.dispose();
    super.dispose();
  }

  /// Zeigt nie einen Dialog.
  Future<void> _read() async {
    final generation = ++_readGeneration;
    try {
      final status = await widget.authorization.status();
      if (!mounted || generation != _readGeneration) return;
      setState(() => _status = status);
    } on Object {
      // Unbekannt: der bisherige Stand bleibt.
    }
  }

  /// Den neuen Stand liest [_read] über die Meldung der Anfrage.
  Future<void> _connect() async {
    if (_requesting) return;
    setState(() {
      _requesting = true;
      _error = null;
    });
    try {
      await widget.authorization.request();
    } on Object {
      if (mounted) {
        setState(() {
          _error = _requestError;
          _errorCount++;
        });
      }
    } finally {
      if (mounted) setState(() => _requesting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final status = _status;
    if (status == null || status == HealthConnectionStatus.unavailable) {
      return const SizedBox.shrink();
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        GainerGroupedSection(
          header: 'Verbindung',
          footer: _footer(status),
          children: _rows(status),
        ),
        if (_error case final error?)
          GainerErrorText(
            error,
            key: const ValueKey('health-connection-error'),
            occurrence: _errorCount,
            padding: const EdgeInsets.fromLTRB(
              GainerSpacing.m,
              GainerSpacing.xs,
              GainerSpacing.m,
              0,
            ),
          ),
        const SizedBox(height: GainerSpacing.m),
      ],
    );
  }

  List<Widget> _rows(HealthConnectionStatus status) => switch (status) {
    HealthConnectionStatus.notConnected => [_action('Apple Health verbinden')],
    HealthConnectionStatus.newTypes => [
      _statusRow('Neue Daten'),
      _action('Freigaben ergänzen'),
    ],
    HealthConnectionStatus.connected ||
    HealthConnectionStatus.unavailable => [_statusRow('Verbunden')],
  };

  Widget _statusRow(String value) => GainerListRow(
    key: const ValueKey('health-connection-status'),
    title: 'Status',
    value: value,
  );

  Widget _action(String title) => GainerListRow(
    key: const ValueKey('health-connection-request'),
    title: title,
    leadingIcon: CupertinoIcons.heart,
    isAction: true,
    trailing: _requesting ? const CupertinoActivityIndicator() : null,
    onTap: _requesting ? null : _connect,
  );

  String _footer(HealthConnectionStatus status) => switch (status) {
    HealthConnectionStatus.notConnected =>
      'Ein Dialog für alles, was Gainer liest und schreibt: Gewicht, '
          'Körperwerte, Schlaf, Schritte, aktive Energie, Trainings, Puls, '
          'Ruhepuls und HRV. Einzelnes kannst du dort abwählen.',
    HealthConnectionStatus.newTypes =>
      'Diese Version nutzt weitere Daten aus Apple Health. Ein Dialog fragt '
          'nur das Neue ab.',
    HealthConnectionStatus.connected || HealthConnectionStatus.unavailable =>
      'Ob Gainer lesen darf, verrät iOS keiner App. Ändern kannst du alles '
          'in Health → Datenzugriff & Geräte → Gainer.',
  };
}
