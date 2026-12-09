import 'package:flutter/cupertino.dart';

import '../../../data/services/platform/platform_ports.dart';
import '../../../data/services/platform/watch_platform.dart';
import '../../core/components/components.dart';
import '../../core/theme.dart';
import 'cardio_format.dart';
import 'cardio_session_controller.dart';

/// Gruppe „Gurt“: gemerkter Gurt, Suche, Treffer und Bluetooth-Probleme. Mit
/// Watch-Unterstützung heißt sie „Pulsquelle“ und bietet die Apple Watch an,
/// wenn eine gekoppelt und die Gainer-Watch-App installiert ist. Der
/// Aufrufer sorgt dafür, dass der Controller den Status liest
/// (`session.watch()`), und baut das Widget bei dessen Änderungen neu auf.
class CardioSensorSection extends StatefulWidget {
  const CardioSensorSection({
    required this.session,
    this.onConnected,
    this.footerWithoutSensor = 'Ohne Gurt wird kein Puls erfasst.',
    super.key,
  });

  final CardioSessionController session;

  /// Wird nach erfolgreichem Verbinden aufgerufen.
  final ValueChanged<HeartRateSensor>? onConnected;
  final String footerWithoutSensor;

  @override
  State<CardioSensorSection> createState() => _CardioSensorSectionState();
}

class _CardioSensorSectionState extends State<CardioSensorSection> {
  bool _scanned = false;
  String? _error;

  CardioSessionController get _session => widget.session;

  Future<void> _scan() async {
    setState(() => _error = null);
    await _session.scan();
    if (mounted) setState(() => _scanned = true);
  }

  Future<void> _connect(HeartRateSensor sensor) async {
    final ok = await _session.connect(sensor.id);
    if (!mounted) return;
    setState(() {
      if (ok) {
        _error = null;
        widget.onConnected?.call(sensor);
      } else {
        _error = 'Der Gurt konnte nicht verbunden werden.';
      }
    });
  }

  Future<void> _connectWatch() async {
    final ok = await _session.connectWatch();
    if (!mounted) return;
    setState(() {
      if (ok) {
        _error = null;
        widget.onConnected?.call(
          const HeartRateSensor(
            id: appleWatchSensorId,
            name: appleWatchSensorName,
            isConnected: false,
          ),
        );
      } else {
        _error = 'Die Apple Watch konnte nicht gewählt werden.';
      }
    });
  }

  /// Ohne Quelle: Hinweis des Aufrufers, mit Watch-Unterstützung ohne bereite
  /// Uhr zusätzlich die Voraussetzung für die Apple Watch.
  String? _footer(CardioSessionController session, String? name) {
    if (name != null) return null;
    if (session.watchPlatform == null || session.watchAvailability.isReady) {
      return widget.footerWithoutSensor;
    }
    return '${widget.footerWithoutSensor} Die Apple Watch steht zur Wahl, '
        'wenn sie gekoppelt und die Gainer-App darauf installiert ist.';
  }

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final session = _session;
    final problem = session.bluetoothProblem;
    final name = session.sensorName;
    final offerWatch = session.watchAvailability.isReady && !session.usesWatch;
    return GainerGroupedSection(
      header: session.watchPlatform == null ? 'Gurt' : 'Pulsquelle',
      footer: _footer(session, name),
      children: [
        if (problem != null) _problemBlock(session, problem),
        if (name != null)
          GainerListRow(
            title: name,
            subtitle: session.usesWatch
                ? cardioWatchStatus(session.connectionState)
                : cardioSensorStatus(
                    session.connectionState,
                    batteryPercent: session.batteryPercent,
                  ),
            leadingIcon: CupertinoIcons.heart_fill,
          ),
        if (offerWatch)
          GainerListRow(
            key: const ValueKey('cardio-sensor-apple-watch'),
            title: appleWatchSensorName,
            leadingIcon: CupertinoIcons.clock,
            onTap: _connectWatch,
          ),
        if (problem == null) ..._scanRows(colors, session, name),
      ],
    );
  }

  Widget _problemBlock(
    CardioSessionController session,
    BluetoothProblem problem,
  ) => Padding(
    padding: const EdgeInsets.all(GainerSpacing.m),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Fehler mit Achteck (Spec 3.4); ohne eigene Aktion entstanden,
        // deshalb ohne Haptik, aber angesagt.
        GainerErrorText(
          bluetoothProblemText(problem),
          key: const ValueKey('cardio-bluetooth-problem'),
          haptic: false,
        ),
        if (problem != BluetoothProblem.unsupported &&
            session.openSettings != null) ...[
          const SizedBox(height: GainerSpacing.s),
          GainerPillButton(
            key: const ValueKey('cardio-open-settings'),
            label: 'Einstellungen öffnen',
            variant: GainerPillVariant.tonal,
            onPressed: session.openSettings,
          ),
        ],
      ],
    ),
  );

  List<Widget> _scanRows(
    GainerColors colors,
    CardioSessionController session,
    String? name,
  ) {
    final others = [
      for (final sensor in session.sensors)
        if (sensor.id != session.sensorId) sensor,
    ];
    return [
      GainerListRow(
        key: const ValueKey('cardio-scan'),
        title: name == null || session.usesWatch
            ? 'Gurt suchen'
            : 'Anderen Gurt suchen',
        leadingIcon: CupertinoIcons.search,
        trailing: session.isScanning
            ? const CupertinoActivityIndicator()
            : null,
        onTap: session.isScanning ? null : _scan,
      ),
      for (final sensor in others)
        GainerListRow(
          key: ValueKey('cardio-sensor-${sensor.id}'),
          title: sensor.name,
          subtitle: sensor.isConnected ? 'Verbunden' : null,
          leadingIcon: CupertinoIcons.antenna_radiowaves_left_right,
          onTap: () => _connect(sensor),
        ),
      if (_scanned && !session.isScanning && others.isEmpty)
        Padding(
          padding: const EdgeInsets.all(GainerSpacing.m),
          child: Text(
            'Kein Gurt gefunden. Lege den Gurt an und prüfe, ob er nicht '
            'mit einem anderen Gerät verbunden ist.',
            style: GainerTypography.label.copyWith(color: colors.secondaryText),
          ),
        ),
      if (_error case final error?)
        GainerErrorText(
          error,
          key: const ValueKey('cardio-sensor-error'),
          padding: const EdgeInsets.all(GainerSpacing.m),
        ),
    ];
  }
}
