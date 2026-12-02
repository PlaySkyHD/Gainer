import 'dart:async';

import 'package:flutter/cupertino.dart';

import '../../../data/models/api/strava_api_models.dart';
import '../../../data/repositories/strava/strava_service.dart';
import '../../core/components/components.dart';
import '../../core/theme.dart';

const _connectLabel = 'Mit Strava verbinden';

/// Strava verbinden und einstellen, welche Arten automatisch gesendet werden.
class StravaScreen extends StatefulWidget {
  const StravaScreen({required this.service, required this.online, super.key});

  final StravaService service;
  final bool online;

  @override
  State<StravaScreen> createState() => _StravaScreenState();
}

class _StravaScreenState extends State<StravaScreen> {
  ApiStravaStatus? _status;
  bool _loading = true;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (!widget.online) {
      setState(() => _loading = false);
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final status = await widget.service.status();
      if (mounted) setState(() => _status = status);
    } on Object {
      if (mounted) {
        setState(() => _error = _loadError);
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _connect() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final result = await widget.service.connect();
      if (!mounted) return;
      switch (result) {
        case StravaConnectResult.connected:
          final status = await widget.service.status();
          if (!mounted) return;
          setState(() => _status = status);
          unawaited(showGainerConfirmation(context, 'Mit Strava verbunden'));
        case StravaConnectResult.denied:
          setState(
            () => _error = 'Gainer braucht das Recht, Aktivitäten hochzuladen.',
          );
        case StravaConnectResult.failed:
          setState(() => _error = _connectFailed);
        case StravaConnectResult.cancelled:
          break;
      }
    } on Object {
      if (mounted) setState(() => _error = _connectFailed);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  static const _loadError =
      'Der Strava-Stand konnte nicht geladen werden. Prüfe deine Verbindung.';

  static const _connectFailed =
      'Die Verbindung mit Strava hat nicht geklappt. Versuche es erneut.';

  Future<void> _update({bool? cardio, bool? strength}) async {
    final previous = _status;
    if (previous == null) return;
    final next = ApiStravaStatus(
      configured: previous.configured,
      connected: previous.connected,
      needsReconnect: previous.needsReconnect,
      athleteName: previous.athleteName,
      exportCardio: cardio ?? previous.exportCardio,
      exportStrength: strength ?? previous.exportStrength,
    );
    // Sperrt beide Schalter, bis die Antwort da ist. Sonst setzt ein
    // fehlgeschlagener erster Request auch die Änderung des zweiten zurück.
    setState(() {
      _status = next;
      _error = null;
      _busy = true;
    });
    try {
      final saved = await widget.service.updateSettings(
        exportCardio: next.exportCardio,
        exportStrength: next.exportStrength,
      );
      if (mounted) setState(() => _status = saved);
    } on Object {
      if (mounted) {
        setState(() {
          _status = previous;
          _error = 'Die Einstellung konnte nicht gespeichert werden.';
        });
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _disconnect() async {
    final confirmed = await confirmGainerDelete(
      context,
      title: 'Strava trennen?',
      message:
          'Gainer sendet keine Einheiten mehr an Strava. Bereits gesendete '
          'Aktivitäten bleiben in Strava.',
      deleteLabel: 'Trennen',
    );
    if (!confirmed || !mounted) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.service.disconnect();
      final status = await widget.service.status();
      if (!mounted) return;
      setState(() => _status = status);
      unawaited(
        showGainerConfirmation(
          context,
          'Strava getrennt',
          kind: GainerConfirmationKind.deleted,
        ),
      );
    } on Object {
      if (mounted) {
        setState(() => _error = 'Strava konnte nicht getrennt werden.');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    return GainerScaffold(
      title: 'Strava',
      children: [
        ..._sections(colors),
        if (_error case final message?)
          GainerErrorText(
            message,
            key: const ValueKey('strava-error'),
            haptic: message != _loadError,
            padding: const EdgeInsets.only(top: GainerSpacing.s),
          ),
      ],
    );
  }

  List<Widget> _sections(GainerColors colors) {
    if (_loading) {
      return const [
        Padding(
          padding: EdgeInsets.all(GainerSpacing.l),
          child: Center(child: CupertinoActivityIndicator()),
        ),
      ];
    }
    final status = _status;
    if (!widget.online || status == null) return [_unavailableSection()];
    if (!status.configured) {
      return const [
        GainerGroupedSection(
          footer:
              'Strava ist auf dem Server noch nicht eingerichtet. Ohne '
              'Strava-App-Zugang lässt sich kein Konto verbinden.',
          children: [
            GainerListRow(
              title: _connectLabel,
              leadingIcon: CupertinoIcons.link,
              enabled: false,
            ),
          ],
        ),
      ];
    }
    if (!status.connected) {
      // Noch nicht verbunden: kurz erklären, was passiert, und eine
      // eindeutige Hauptaktion anbieten.
      return [
        GainerCard(
          key: const ValueKey('strava-intro'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: colors.accent,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  CupertinoIcons.arrow_up_right,
                  color: colors.onAccent,
                ),
              ),
              const SizedBox(height: GainerSpacing.s),
              Text(
                'Einheiten an Strava senden',
                style: GainerTypography.cardTitle.copyWith(
                  color: colors.primaryText,
                ),
              ),
              const SizedBox(height: GainerSpacing.xxs),
              Text(
                'Neue Cardio-Einheiten gehen mit Pulskurve an Strava. '
                'Krafttraining schaltest du danach getrennt ein.',
                style: GainerTypography.body.copyWith(
                  color: colors.secondaryText,
                ),
              ),
              const SizedBox(height: GainerSpacing.m),
              GainerPillButton(
                key: const ValueKey('strava-connect'),
                label: _connectLabel,
                icon: CupertinoIcons.link,
                expand: true,
                isLoading: _busy,
                onPressed: _connect,
              ),
            ],
          ),
        ),
      ];
    }
    return _connectedSections(status);
  }

  Widget _unavailableSection() => GainerGroupedSection(
    footer: widget.online
        ? null
        : 'Strava lässt sich nur mit Verbindung verwalten.',
    children: [
      GainerListRow(
        title: widget.online ? 'Erneut laden' : _connectLabel,
        leadingIcon: widget.online
            ? CupertinoIcons.arrow_clockwise
            : CupertinoIcons.link,
        enabled: widget.online,
        onTap: _load,
      ),
    ],
  );

  List<Widget> _connectedSections(ApiStravaStatus status) {
    return [
      GainerGroupedSection(
        footer: status.needsReconnect
            ? 'Strava-Verbindung abgelaufen. Verbinde erneut, damit Gainer '
                  'wieder Einheiten senden kann.'
            : null,
        children: [
          GainerListRow(
            key: const ValueKey('strava-athlete'),
            title: status.athleteName == null
                ? 'Verbunden'
                : 'Verbunden als ${status.athleteName}',
            leadingIcon: status.needsReconnect
                ? CupertinoIcons.exclamationmark_triangle
                : CupertinoIcons.checkmark_circle_fill,
          ),
          if (status.needsReconnect) _connectRow('Erneut verbinden'),
        ],
      ),
      const SizedBox(height: GainerSpacing.l),
      GainerGroupedSection(
        header: 'Automatisch senden',
        footer:
            'Neue Einheiten ab dem Einschalten, kurz nach dem Sync. Ältere '
            'Cardio-Einheiten sendest du in ihrer Detailansicht.',
        children: [
          GainerListRow(
            title: 'Cardio-Einheiten',
            leadingIcon: CupertinoIcons.heart_circle,
            trailing: CupertinoSwitch(
              key: const ValueKey('strava-export-cardio'),
              value: status.exportCardio,
              onChanged: _busy ? null : (value) => _update(cardio: value),
            ),
          ),
          GainerListRow(
            title: 'Krafttraining',
            leadingIcon: CupertinoIcons.bolt,
            trailing: CupertinoSwitch(
              key: const ValueKey('strava-export-strength'),
              value: status.exportStrength,
              onChanged: _busy ? null : (value) => _update(strength: value),
            ),
          ),
        ],
      ),
      const SizedBox(height: GainerSpacing.l),
      GainerGroupedSection(
        children: [
          GainerListRow(
            key: const ValueKey('strava-disconnect'),
            title: 'Verbindung trennen',
            leadingIcon: CupertinoIcons.xmark_circle,
            isDestructive: true,
            enabled: !_busy,
            onTap: _disconnect,
          ),
        ],
      ),
    ];
  }

  Widget _connectRow(String title) {
    final colors = GainerDesign.colorsOf(context);
    return GainerListRow(
      key: const ValueKey('strava-connect'),
      title: title,
      leadingIcon: CupertinoIcons.link,
      trailing: _busy
          ? CupertinoActivityIndicator(color: colors.secondaryText)
          : null,
      enabled: !_busy,
      onTap: _connect,
    );
  }
}
