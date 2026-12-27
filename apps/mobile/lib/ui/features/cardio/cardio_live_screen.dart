import 'dart:async';

import 'package:flutter/cupertino.dart';

import '../../../data/services/platform/platform_ports.dart';
import '../../../domain/models/cardio/cardio_session.dart';
import '../../../domain/models/german_number_format.dart';
import '../../../domain/models/training/watch_metrics.dart';
import '../../core/components/components.dart';
import '../../core/navigation/single_instance_route.dart';
import '../../core/theme.dart';
import '../training/unit_energy_text.dart';
import 'cardio_detail_screen.dart';
import 'cardio_feature.dart';
import 'cardio_format.dart';
import 'cardio_live_track.dart';
import 'cardio_session_controller.dart';
import 'cardio_settings_screen.dart';
import 'cardio_zone_bar.dart';
import 'cardio_zone_fields.dart';

/// Unter dieser Dauer fragt die App, ob die Einheit verworfen werden soll.
const cardioMinimumSaveDuration = CardioSessionController.minimumSaveDuration;

/// Öffnet die Live-Ansicht der laufenden Einheit als Vollbild.
Future<void> openCardioLive(BuildContext context, CardioFeature feature) {
  // Ist die Live-Ansicht schon offen, kommt sie nach vorn statt doppelt.
  return pushSingleInstance(
    context,
    key: 'cardio-live',
    builder: (_) => CardioLiveScreen(feature: feature),
  );
}

class CardioLiveScreen extends StatefulWidget {
  const CardioLiveScreen({required this.feature, super.key});

  final CardioFeature feature;

  @override
  State<CardioLiveScreen> createState() => _CardioLiveScreenState();
}

class _CardioLiveScreenState extends State<CardioLiveScreen> {
  Timer? _ticker;
  bool _finishing = false;
  bool _pausing = false;
  bool _asking = false;
  bool _closing = false;
  String? _error;

  /// Gespeicherte Einheit, solange die Erholung noch läuft.
  String? _savedId;

  /// Aus einem Cardio-Block gestartet (#1186): Nach dem Ende geht es dorthin
  /// zurück, statt die Einheit zu öffnen.
  bool _fromBlock = false;

  @override
  void initState() {
    super.initState();
    // Die Dauer läuft jede Sekunde weiter, auch wenn der Gurt nichts meldet.
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  Future<void> _editZone() async {
    final session = widget.feature.session;
    final current = session.active?.targetZone;
    final zone = await showGainerSheet<CardioTargetZone>(
      context: context,
      builder: (_) => _ZoneSheet(feature: widget.feature, current: current),
    );
    if (zone == null || !mounted) return;
    try {
      await session.updateZone(zone);
    } on Object {
      if (mounted) {
        setState(
          () => _error = 'Der Zielbereich konnte nicht geändert werden.',
        );
      }
    }
  }

  static String _finishMessage(
    bool short,
    int elapsedSeconds, {
    required bool askRecovery,
  }) {
    if (short) {
      return 'Die Einheit läuft erst seit $elapsedSeconds s. '
          'Verwerfen oder trotzdem speichern?';
    }
    if (askRecovery) {
      return 'Die Einheit wird gespeichert. Soll der Erholungspuls noch '
          'gemessen werden? Das dauert höchstens 1 Minute.';
    }
    return 'Die Einheit wird gespeichert. „Verwerfen“ beendet sie ohne '
        'Speichern.';
  }

  /// [askRecovery]: Ende in der Pause mit offener Erholungsmessung; der Nutzer
  /// wählt, ob sie noch läuft.
  Future<_FinishAction?> _askFinish(
    bool short,
    int elapsedSeconds, {
    required bool askRecovery,
  }) => showGainerStackedDialog<_FinishAction>(
    context: context,
    title: short ? 'Sehr kurze Einheit' : 'Einheit beenden?',
    message: _finishMessage(short, elapsedSeconds, askRecovery: askRecovery),
    actions: [
      if (short)
        const GainerDialogAction(label: 'Speichern', value: _FinishAction.save)
      else if (askRecovery) ...const [
        GainerDialogAction(label: 'Erholung messen', value: _FinishAction.save),
        GainerDialogAction(
          label: 'Ohne Messung beenden',
          value: _FinishAction.saveWithoutRecovery,
        ),
      ] else
        const GainerDialogAction(label: 'Beenden', value: _FinishAction.save),
      // Immer anbieten: Scheitert das Speichern, bleibt so ein Ausweg.
      const GainerDialogAction(
        label: 'Verwerfen',
        value: _FinishAction.discard,
        destructive: true,
      ),
      const GainerDialogAction(label: 'Abbrechen', value: _FinishAction.cancel),
    ],
  );

  Future<void> _finish() async {
    // Die Frage steht schon (Tipp und „Beenden“ der Uhr kurz nacheinander).
    if (_asking) return;
    final session = widget.feature.session;
    final short = session.elapsed < cardioMinimumSaveDuration;
    _asking = true;
    final _FinishAction? action;
    try {
      action = await _askFinish(
        short,
        session.elapsed.inSeconds,
        askRecovery: session.pausedRecoveryPending,
      );
    } finally {
      _asking = false;
    }
    if (!mounted || action == null || action == _FinishAction.cancel) return;
    // Eine längere Einheit geht nicht mit einem einzigen Tipp verloren.
    if (action == _FinishAction.discard && !short) {
      final confirmed = await confirmGainerDelete(
        context,
        title: 'Einheit verwerfen?',
        message: 'Die Daten gehen verloren.',
        deleteLabel: 'Verwerfen',
      );
      if (!mounted || !confirmed) return;
    }
    setState(() {
      _finishing = true;
      _error = null;
    });
    try {
      await _completeSession(session, action);
    } on CardioSessionDeletedException {
      await _closeAfterDeleted();
    } on Object {
      if (mounted) {
        setState(() {
          _finishing = false;
          _error = 'Die Einheit konnte nicht gespeichert werden.';
        });
      }
    }
  }

  /// Pausiert bzw. setzt fort. Der Controller serialisiert die Aufrufe; die
  /// Taste wartet sichtbar, bis der Zustand gesichert ist.
  Future<void> _togglePause() async {
    if (_pausing) return;
    final session = widget.feature.session;
    setState(() {
      _pausing = true;
      _error = null;
    });
    unawaited(GainerHaptics.confirm());
    final resuming = session.isPaused;
    try {
      if (resuming) {
        await session.resume();
      } else {
        await session.pause();
      }
    } on Object {
      if (mounted) {
        setState(
          () => _error = resuming
              ? 'Die Einheit konnte nicht fortgesetzt werden.'
              : 'Die Einheit konnte nicht pausiert werden.',
        );
      }
    } finally {
      if (mounted) setState(() => _pausing = false);
    }
  }

  Future<void> _completeSession(
    CardioSessionController session,
    _FinishAction action,
  ) async {
    if (action == _FinishAction.discard) {
      await session.discard();
      if (!mounted) return;
      unawaited(
        showGainerConfirmation(
          context,
          'Einheit verworfen',
          kind: GainerConfirmationKind.deleted,
        ),
      );
      Navigator.of(context).pop();
      return;
    }
    final saved = await session.finish(
      measureRecovery: action != _FinishAction.saveWithoutRecovery,
    );
    if (!mounted) return;
    _fromBlock = saved.cardioBlockId != null;
    // Aufzeichnung beendet und gespeichert: Erfolgs-Haptik und Ansage.
    unawaited(GainerHaptics.success());
    unawaited(gainerAnnounce(context, 'Einheit gespeichert'));
    if (session.isRecovering) {
      // Die Einheit ist gespeichert; die Erholung misst noch 60 s.
      setState(() {
        _finishing = false;
        _savedId = saved.sessionId;
      });
      return;
    }
    await _showResult(saved.sessionId);
  }

  /// Die Einheit war schon gespeichert und ist inzwischen gelöscht; der
  /// Entwurf ist aufgeräumt. Erklären und schließen.
  Future<void> _closeAfterDeleted() async {
    if (!mounted) return;
    _closing = true;
    await showGainerStackedDialog<void>(
      context: context,
      title: 'Einheit gelöscht',
      message:
          'Diese Einheit wurde bereits gespeichert und danach gelöscht. '
          'Sie wird nicht erneut gespeichert.',
      actions: const [GainerDialogAction(label: 'OK', value: null)],
    );
    if (mounted) Navigator.of(context).pop();
  }

  /// Nach dem Ende: zurück zu Training, Plan oder Zusammenfassung, wenn die
  /// Einheit dort gestartet wurde, sonst zur Einheit.
  Future<void> _showResult(String sessionId) async {
    _closing = true;
    if (_fromBlock) {
      Navigator.of(context).pop();
      return;
    }
    await Navigator.of(context).pushReplacement<void, void>(
      CupertinoPageRoute<void>(
        builder: (_) =>
            CardioDetailScreen(feature: widget.feature, sessionId: sessionId),
      ),
    );
  }

  /// Folgt Änderungen von außen, etwa „Beenden“ auf der Apple Watch: Eine
  /// kurze Einheit stellt hier die übliche Frage; eine dort gespeicherte
  /// Einheit zeigt die Erholung und danach die Einheit.
  void _followExternalChanges(CardioSessionController session) {
    final recovery = session.recovery;
    if (_savedId == null &&
        !session.isRunning &&
        recovery != null &&
        !_finishing) {
      _savedId = recovery.sessionId;
      _fromBlock = recovery.fromBlock;
    }
    if (session.takeFinishRequest() && !_finishing) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && !_finishing) unawaited(_finish());
      });
    }
  }

  void _closeWhenDone(BuildContext context, CardioSessionController session) {
    _followExternalChanges(session);
    final savedId = _savedId;
    if (savedId != null && !session.isRecovering && !_closing) {
      // Erholung beendet oder übersprungen: weiter zur Einheit.
      _closing = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _showResult(savedId);
      });
    }
    if (!session.isRunning &&
        !session.isRecovering &&
        !_finishing &&
        !_closing) {
      // Die Einheit wurde anderswo beendet.
      _closing = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) Navigator.of(context).maybePop();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = widget.feature.session;
    return ListenableBuilder(
      listenable: session,
      builder: (context, _) {
        _closeWhenDone(context, session);
        return GainerScaffold(
          // Sportart der laufenden Einheit, in der Erholung die der beendeten.
          title:
              session.active?.activityType.label ??
              session.recovery?.config.title ??
              'Cardio',
          leading: GainerToolbarButton(
            icon: CupertinoIcons.chevron_down,
            semanticLabel: 'Minimieren',
            onPressed: () => Navigator.of(context).pop(),
          ),
          // GPS-Zustand oben rechts, nur mit Strecke (#823).
          trailing: [
            if (session.gpsSignal case final signal?)
              CardioGpsStatus(signal: signal),
          ],
          children: _children(context, session),
        );
      },
    );
  }

  List<Widget> _children(
    BuildContext context,
    CardioSessionController session,
  ) {
    if (session.isRecovering) return _recoveryContent(context);
    if (session.isRunning) return _content(context);
    return const [];
  }

  List<Widget> _recoveryContent(BuildContext context) {
    final session = widget.feature.session;
    final colors = GainerDesign.colorsOf(context);
    final remaining = session.recoveryRemaining;
    final evaluating = remaining == Duration.zero;
    final bpm = session.liveBpm;
    return [
      Semantics(
        label: evaluating
            ? 'Erholung wird ausgewertet'
            : 'Erholung ${remaining.inSeconds} Sekunden',
        excludeSemantics: true,
        child: GainerCard(
          header: const GainerPanelHeader(kennung: 'Erholung'),
          child: Column(
            children: [
              const SizedBox(height: GainerSpacing.xs),
              // Uhr in Geist Mono 600 mit gekerntem Doppelpunkt, ohne
              // Überblenden: Sie wechselt jede Sekunde.
              FittedBox(
                fit: BoxFit.scaleDown,
                child: GainerReadout(
                  key: const ValueKey('cardio-recovery-countdown'),
                  value: evaluating ? '–' : formatCountdown(remaining),
                  size: GainerReadoutSize.hero,
                  semanticsLabel: evaluating
                      ? 'wird ausgewertet'
                      : '${remaining.inSeconds} Sekunden',
                  animate: false,
                ),
              ),
              const SizedBox(height: GainerSpacing.s),
              if (bpm == null)
                Text(
                  'Kein Signal',
                  key: const ValueKey('cardio-recovery-bpm'),
                  style: GainerTypography.headline.copyWith(
                    color: colors.secondaryText,
                  ),
                )
              else
                GainerReadout(
                  key: const ValueKey('cardio-recovery-bpm'),
                  value: '$bpm',
                  unit: 'bpm',
                  size: GainerReadoutSize.s,
                  semanticsLabel: formatBpm(bpm),
                  animate: false,
                ),
              const SizedBox(height: GainerSpacing.xs),
              Text(
                evaluating
                    ? 'Die Erholung wird ausgewertet …'
                    : 'Die Einheit ist gespeichert. Bleib ruhig stehen oder '
                          'sitzen, Gainer misst, wie schnell dein Puls fällt.',
                textAlign: TextAlign.center,
                style: GainerTypography.footnote.copyWith(
                  color: colors.secondaryText,
                ),
              ),
            ],
          ),
        ),
      ),
      const SizedBox(height: GainerSpacing.l),
      GainerPillButton(
        key: const ValueKey('cardio-recovery-skip'),
        label: 'Überspringen',
        expand: true,
        variant: GainerPillVariant.tonal,
        onPressed: session.skipRecovery,
      ),
    ];
  }

  /// Energie unter den laufenden Werten: gemessen von der Apple Watch (#831),
  /// sonst aus dem Puls geschätzt (#820); in der Pause steht der Wert.
  List<Widget> _energy(CardioSessionController session) {
    final section = _energySection(session);
    if (section == null) return const [];
    return [const SizedBox(height: GainerSpacing.m), section];
  }

  Widget? _energySection(CardioSessionController session) {
    if (session.liveWatchMetrics case final watch?) {
      return _LiveWatchMetrics(metrics: watch, track: session.recordsTrack);
    }
    if (session.liveEnergy?.energyKcal case final kcal?) {
      return _LiveEnergy(kcal: kcal);
    }
    return null;
  }

  /// Pausen- und Live-Activities-Hinweis über dem Inhalt.
  List<Widget> _hints(CardioSessionController session) => [
    if (session.pausedFor case final pausedFor?) ...[
      _PausedHint(pausedFor: pausedFor, auto: session.isAutoPaused),
      const SizedBox(height: GainerSpacing.m),
    ],
    if (session.liveActivitiesOff) ...[
      _LiveActivitiesOffHint(onOpenSettings: session.openSettings),
      const SizedBox(height: GainerSpacing.m),
    ],
  ];

  /// Mit Strecke (#823): Seiten „Werte“ und „Karte“; Phase, Ziel, Energie
  /// und Gurt stehen auf „Werte“ unter den Kacheln, „Pause“ und „Beenden“
  /// unter den Seiten.
  List<Widget> _trackContent(CardioSessionController session) {
    final energy = _energySection(session);
    return [
      ..._hints(session),
      CardioLiveTrackPages(
        key: const ValueKey('cardio-live-track'),
        session: session,
        details: [
          if (session.hasTemplate) _PhaseCard(session: session),
          _zoneSection(session),
          ?energy,
          _sensorSection(session),
        ],
      ),
      ..._errorLine(),
      ..._actions(session.isPaused),
    ];
  }

  List<Widget> _content(BuildContext context) {
    final session = widget.feature.session;
    if (session.recordsTrack) return _trackContent(session);
    final analysis = session.currentAnalysis;
    final average = analysis?.averageBpm;
    final max = analysis?.maxBpm;
    final paused = session.isPaused;
    return [
      ..._hints(session),
      _Hero(
        bpm: session.liveBpm,
        state: session.zoneState,
        hasSensor: session.sensorId != null,
        zone: session.currentZone,
      ),
      if (session.hasTemplate) ...[
        const SizedBox(height: GainerSpacing.m),
        _PhaseCard(session: session),
      ],
      const SizedBox(height: GainerSpacing.l),
      _zoneSection(session),
      const SizedBox(height: GainerSpacing.m),
      // Laufende Werte nebeneinander wie auf einer Trainingsuhr.
      _LiveStats(
        stats: [
          // Laufende Uhr mit Beschriftung: ohne Einheit. Als Live-Wert in
          // Akzenttext (R5 D.4), in Graphit hell und Iris gleich der
          // Textfarbe.
          // In der Pause steht die Dauer still und verliert den Akzent.
          _LiveValue(
            'Dauer',
            formatClockDuration(session.elapsed),
            running: !paused,
          ),
          if (average == null)
            const _LiveValue('Ø-Puls', '–')
          else
            _LiveValue(
              'Ø-Puls',
              formatGermanNumber(average),
              unit: 'bpm',
              spoken: formatAverageBpm(average),
            ),
          if (max == null)
            const _LiveValue('Max-Puls', '–')
          else
            _LiveValue('Max-Puls', '$max', unit: 'bpm', spoken: formatBpm(max)),
        ],
      ),
      ..._energy(session),
      const SizedBox(height: GainerSpacing.l),
      _sensorSection(session),
      ..._errorLine(),
      ..._actions(paused),
    ];
  }

  Widget _zoneSection(CardioSessionController session) {
    final zone = session.currentZone;
    return GainerGroupedSection(
      // Bei einer Vorlage bestimmen die Phasen das Ziel.
      footer: session.hasTemplate
          ? 'Die Phasen der Vorlage bestimmen das Ziel.'
          : null,
      children: [
        GainerListRow(
          key: const ValueKey('cardio-live-zone'),
          title: 'Ziel',
          value: zone == null ? 'Kein Zielbereich' : '$zone bpm',
          showChevron: !session.hasTemplate,
          onTap: session.hasTemplate ? null : _editZone,
        ),
        if (session.targetRemaining case final remaining?)
          GainerListRow(
            key: const ValueKey('cardio-live-target'),
            title: 'Zieldauer',
            value: _targetText(session.active!.targetSeconds!, remaining),
          ),
      ],
    );
  }

  /// „5 min · noch 1:48“, nach dem Erreichen „5 min · erreicht“.
  static String _targetText(int targetSeconds, Duration remaining) {
    final rest = remaining == Duration.zero
        ? 'erreicht'
        : 'noch ${formatCountdown(remaining)}';
    return '${targetSeconds ~/ 60} min · $rest';
  }

  Widget _sensorSection(CardioSessionController session) {
    final problem = session.bluetoothProblem;
    return GainerGroupedSection(
      children: [
        GainerListRow(
          key: const ValueKey('cardio-live-sensor'),
          title: session.sensorName ?? 'Kein Gurt',
          subtitle: session.sensorId == null
              ? 'Es wird kein Puls erfasst.'
              : _sensorSubtitle(session),
          leadingIcon: CupertinoIcons.heart_fill,
        ),
        // Fehler mit Achteck (Spec 3.4); er entsteht ohne eigene Aktion,
        // deshalb ohne Haptik, aber angesagt.
        if (problem != null)
          GainerErrorText(
            bluetoothProblemText(problem),
            key: const ValueKey('cardio-live-bluetooth-problem'),
            haptic: false,
            padding: const EdgeInsets.all(GainerSpacing.m),
          ),
      ],
    );
  }

  List<Widget> _errorLine() => [
    if (_error case final error?) ...[
      const SizedBox(height: GainerSpacing.s),
      GainerErrorText(error, key: const ValueKey('cardio-live-error')),
    ],
  ];

  /// „Pause“ bzw. „Fortsetzen“ über „Beenden“. Pausiert ist „Fortsetzen“
  /// die eine Aktion des Moments (Signal).
  List<Widget> _actions(bool paused) => [
    const SizedBox(height: GainerSpacing.l),
    GainerPillButton(
      key: const ValueKey('cardio-pause'),
      label: paused ? 'Fortsetzen' : 'Pause',
      icon: paused ? CupertinoIcons.play_fill : CupertinoIcons.pause_fill,
      expand: true,
      isLoading: _pausing,
      variant: paused ? GainerPillVariant.filled : GainerPillVariant.tonal,
      onPressed: _finishing ? null : _togglePause,
    ),
    const SizedBox(height: GainerSpacing.m),
    GainerPillButton(
      key: const ValueKey('cardio-finish'),
      label: 'Beenden',
      icon: CupertinoIcons.stop_fill,
      expand: true,
      isLoading: _finishing,
      variant: GainerPillVariant.destructive,
      onPressed: _finish,
    ),
  ];

  String _sensorSubtitle(CardioSessionController session) {
    final state = session.connectionState;
    if (state == HeartRateConnectionState.connected &&
        session.liveBpm == null) {
      return 'Kein Signal';
    }
    return cardioSensorStatus(state, batteryPercent: session.batteryPercent);
  }
}

enum _FinishAction { save, saveWithoutRecovery, discard, cancel }

/// Hinweis „Pausiert · seit m:ss“ unter dem Titel; mit Symbol und Wort, damit
/// der Zustand nicht nur an der Farbe hängt. Hat die Auto-Pause pausiert
/// (#823): „Automatisch pausiert · seit m:ss“.
class _PausedHint extends StatelessWidget {
  const _PausedHint({required this.pausedFor, this.auto = false});

  final Duration pausedFor;
  final bool auto;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final since = formatClockDuration(pausedFor);
    final state = auto ? 'Automatisch pausiert' : 'Pausiert';
    return Semantics(
      key: const ValueKey('cardio-paused-hint'),
      label: '$state seit $since',
      excludeSemantics: true,
      child: Row(
        children: [
          Icon(
            CupertinoIcons.pause_circle_fill,
            size: 20,
            color: colors.secondaryText,
          ),
          const SizedBox(width: GainerSpacing.xs),
          Flexible(
            child: Text(
              '$state · seit $since',
              style: GainerTypography.headline.copyWith(
                color: colors.secondaryText,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Hinweis, wenn Live Activities in den iOS-Einstellungen aus sind: Puls und
/// Zielbereich fehlen dann auf dem Sperrbildschirm. Nach dem Einschalten
/// startet die Activity bei der Rückkehr in die App.
class _LiveActivitiesOffHint extends StatelessWidget {
  const _LiveActivitiesOffHint({required this.onOpenSettings});

  final Future<void> Function()? onOpenSettings;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final open = onOpenSettings;
    final title = GainerTypography.headline.copyWith(color: colors.primaryText);
    return GainerCard(
      key: const ValueKey('cardio-live-activities-off'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Warnung mit Dreieck (Spec 3.4): Form und Wort, nicht nur
              // Orange.
              Padding(
                padding: const EdgeInsets.only(top: 1),
                child: GainerGlyphIcon(
                  GainerGlyph.warning,
                  size: GainerDesign.glyph(context, 20),
                  color: colors.warning,
                ),
              ),
              const SizedBox(width: GainerSpacing.xs),
              Flexible(child: Text('Live-Aktivitäten sind aus', style: title)),
            ],
          ),
          const SizedBox(height: GainerSpacing.xxs),
          Text(
            'Puls und Zielbereich fehlen auf dem Sperrbildschirm.',
            style: GainerTypography.footnote.copyWith(
              color: colors.secondaryText,
            ),
          ),
          if (open != null) ...[
            const SizedBox(height: GainerSpacing.s),
            GainerPillButton(
              key: const ValueKey('cardio-live-activities-settings'),
              label: 'Einstellungen öffnen',
              variant: GainerPillVariant.tonal,
              expand: true,
              onPressed: open,
            ),
          ],
        ],
      ),
    );
  }
}

/// Phase einer laufenden Vorlage: Nummer und Name, Restzeit, Ziel und die
/// nächste Phase. Nach der letzten Phase der Hinweis, dass die Einheit ohne
/// Ziel weiterläuft. Der Vorlagenname steht als Kennung im Kopf; ein zu
/// langer Name fällt dort auf Geist zurück.
class _PhaseCard extends StatelessWidget {
  const _PhaseCard({required this.session});

  final CardioSessionController session;

  /// Titel und Restzeit nebeneinander; bei großer Schrift untereinander, damit
  /// der Titel nicht Zeichen für Zeichen umbricht.
  Widget _titleAndCountdown(
    BuildContext context,
    GainerColors colors,
    String title,
    Duration remaining,
  ) {
    final titleText = Text(
      title,
      key: const ValueKey('cardio-phase-title'),
      style: GainerTypography.headline.copyWith(color: colors.primaryText),
    );
    // Restzeit als Anzeige ohne Überblenden: Sie wechselt jede Sekunde.
    final countdown = GainerReadout(
      key: const ValueKey('cardio-phase-countdown'),
      value: formatCountdown(remaining),
      size: GainerReadoutSize.xl,
      semanticsLabel: 'noch ${remaining.inSeconds} Sekunden',
      animate: false,
    );
    if (MediaQuery.textScalerOf(context).scale(1) > 1.5) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          titleText,
          const SizedBox(height: GainerSpacing.xxs),
          countdown,
        ],
      );
    }
    return Row(
      children: [
        Expanded(child: titleText),
        const SizedBox(width: GainerSpacing.s),
        countdown,
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final phase = session.currentPhase;
    final next = session.nextPhase;
    final remaining = session.phaseRemaining;
    final index = session.phaseIndex;
    final template = session.active?.templateName;
    final header = template == null
        ? null
        : GainerPanelHeader(kennung: template);
    if (phase == null || index == null || remaining == null) {
      return GainerCard(
        key: const ValueKey('cardio-phase-card'),
        header: header,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Vorlage beendet',
              key: const ValueKey('cardio-phase-finished'),
              style: GainerTypography.headline.copyWith(
                color: colors.primaryText,
              ),
            ),
            const SizedBox(height: GainerSpacing.xxs),
            Text(
              'Vorlage beendet – du kannst beenden oder weitermachen.',
              style: GainerTypography.footnote.copyWith(
                color: colors.secondaryText,
              ),
            ),
          ],
        ),
      );
    }
    final title = 'Phase ${index + 1}/${session.phaseCount} · ${phase.name}';
    return GainerCard(
      key: const ValueKey('cardio-phase-card'),
      header: header,
      child: Semantics(
        label:
            '$title, noch ${remaining.inSeconds} Sekunden, '
            'Ziel ${formatPhaseZone(phase)}',
        excludeSemantics: true,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _titleAndCountdown(context, colors, title, remaining),
            const SizedBox(height: GainerSpacing.xxs),
            Text(
              'Ziel ${formatPhaseZone(phase)}',
              key: const ValueKey('cardio-phase-target'),
              style: GainerTypography.meta.copyWith(color: colors.primaryText),
            ),
            if (next != null) ...[
              const SizedBox(height: GainerSpacing.xxs),
              Text(
                'Nächste: ${next.name} '
                '${formatPhaseDuration(next.durationSeconds)}',
                key: const ValueKey('cardio-phase-next'),
                style: GainerTypography.meta.copyWith(
                  color: colors.secondaryText,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Ein laufender Wert: Beschriftung als Kennung, Zahl als Anzeige mit
/// Einheit. [spoken] ist der Wert für VoiceOver, etwa „128,5 bpm“.
class _LiveValue {
  const _LiveValue(
    this.label,
    this.value, {
    this.unit,
    String? spoken,
    this.running = false,
  }) : spoken = spoken ?? value;

  final String label;
  final String value;
  final String? unit;
  final String spoken;

  /// Die laufende Zeit der Einheit: Live-Wert in `accentText` (R5 D.4).
  /// Puls und Mittelwerte bleiben in Textfarbe.
  final bool running;

  Widget readout(BuildContext context, {TextAlign align = TextAlign.start}) =>
      GainerReadout(
        value: value,
        unit: unit,
        size: GainerReadoutSize.m,
        semanticsLabel: spoken,
        align: align,
        color: running ? GainerDesign.colorsOf(context).accentText : null,
        // Die Werte wechseln laufend; Überblenden zöge die Ziffern nach.
        animate: false,
      );
}

/// Laufende Werte nebeneinander wie auf einer Trainingsuhr; bei großer
/// Schrift oder schmalem Gerät untereinander, Kennung links und Wert rechts.
class _LiveStats extends StatelessWidget {
  const _LiveStats({required this.stats});

  final List<_LiveValue> stats;

  /// Über dieser Textgröße stehen die Werte untereinander.
  static const stackScale = 1.3;

  @override
  Widget build(BuildContext context) {
    final stacked =
        MediaQuery.textScalerOf(context).scale(1) > stackScale ||
        MediaQuery.sizeOf(context).width < 360;
    return GainerCard(
      key: const ValueKey('cardio-live-stats'),
      child: stacked ? _column(context) : _row(),
    );
  }

  Widget _column(BuildContext context) => Column(
    children: [
      for (var i = 0; i < stats.length; i++) ...[
        if (i > 0) const SizedBox(height: GainerSpacing.xs),
        Semantics(
          label: '${stats[i].label} ${stats[i].spoken}',
          excludeSemantics: true,
          child: Row(
            children: [
              Expanded(child: GainerKennung(stats[i].label)),
              const SizedBox(width: GainerSpacing.s),
              // Rechtsbündig; ein zu breiter Wert schrumpft, statt die
              // Kennung zu verdrängen.
              Flexible(
                child: Align(
                  alignment: Alignment.centerRight,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerRight,
                    child: stats[i].readout(context, align: TextAlign.end),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    ],
  );

  Widget _row() => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      for (var i = 0; i < stats.length; i++) ...[
        if (i > 0) const SizedBox(width: GainerSpacing.s),
        Expanded(child: _LiveStat(stat: stats[i])),
      ],
    ],
  );
}

/// Aus dem Puls geschätzte Energie unter den laufenden Werten (#820).
class _LiveEnergy extends StatelessWidget {
  const _LiveEnergy({required this.kcal});

  final double kcal;

  @override
  Widget build(BuildContext context) {
    final value = UnitEnergyText.number(kcal);
    return Semantics(
      key: const ValueKey('cardio-live-energy'),
      label: 'Energie etwa $value Kilokalorien, aus Puls geschätzt',
      excludeSemantics: true,
      child: GainerGroupedSection(
        footer: 'Energie aus Puls geschätzt.',
        children: [GainerListRow(title: 'Energie', value: '≈ $value kcal')],
      ),
    );
  }
}

/// Von der Apple Watch gemessene Energie und Distanz (#831), ohne „≈“. Ohne
/// Distanz der Uhr fehlt nur deren Zeile. Mit Strecke ([track], #823)
/// zeigt die Kachel „Distanz“ die Strecke; die Distanz der Uhr entfällt.
class _LiveWatchMetrics extends StatelessWidget {
  const _LiveWatchMetrics({required this.metrics, this.track = false});

  final WatchMetrics metrics;
  final bool track;

  @override
  Widget build(BuildContext context) {
    final energy = UnitEnergyText.number(metrics.energyKcal ?? 0);
    final km = track ? null : metrics.distanceKm;
    final distance = km == null ? null : formatGermanNumber(km, maxDecimals: 2);
    return GainerGroupedSection(
      key: const ValueKey('cardio-live-watch'),
      footer: track
          ? 'Energie misst die Apple Watch; Pausen zählen nicht mit.'
          : 'Energie und Distanz misst die Apple Watch; Pausen zählen nicht '
                'mit.',
      children: [
        Semantics(
          container: true,
          label: 'Energie $energy Kilokalorien',
          excludeSemantics: true,
          child: GainerListRow(title: 'Energie', value: '$energy kcal'),
        ),
        if (distance != null)
          Semantics(
            container: true,
            label: 'Distanz $distance Kilometer',
            excludeSemantics: true,
            child: GainerListRow(title: 'Distanz', value: '$distance km'),
          ),
      ],
    );
  }
}

/// Ein laufender Wert: Kennung oben, Anzeige darunter.
class _LiveStat extends StatelessWidget {
  const _LiveStat({required this.stat});

  final _LiveValue stat;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: '${stat.label} ${stat.spoken}',
      excludeSemantics: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          GainerKennung(stat.label),
          const SizedBox(height: GainerSpacing.xxs),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: stat.readout(context),
          ),
        ],
      ),
    );
  }
}

/// Leitwert der Live-Ansicht: der Puls groß in Geist Mono, darunter der
/// Zonenbalken (R5 E #10) mit dem Zielband in Signalfarbe und der
/// Zonenstatus mit Symbol und Wort (Spec 3.4, ohne Farbe erkennbar). Ohne
/// Zielbereich entfällt der Balken. Außerhalb der Zone stehen Pulszahl und
/// Panelkante in Warnfarbe (Council R4 N3/S6); Symbol und Wort bleiben.
class _Hero extends StatelessWidget {
  const _Hero({
    required this.bpm,
    required this.state,
    required this.hasSensor,
    required this.zone,
  });

  final int? bpm;
  final HeartRateZoneState state;
  final bool hasSensor;
  final CardioTargetZone? zone;

  /// Größe der Pulszahl; größer als `readoutHero`, damit sie auf dem
  /// Ergometer aus einem Meter lesbar bleibt.
  static const fontSize = 96.0;

  bool get _outside =>
      state == HeartRateZoneState.above || state == HeartRateZoneState.below;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final label = cardioZoneLabel(state, hasSensor: hasSensor);
    final outside = _outside;
    return _LivePanel(
      alert: outside,
      child: Semantics(
        label: bpm == null ? label : '${formatBpm(bpm!)}, $label',
        excludeSemantics: true,
        child: Column(
          children: [
            // Wie jede Anzeige ab 22 pt höchstens auf das 1,3-Fache; die
            // Zahl schrumpft, bevor sie das Panel sprengt. Der Puls wechselt
            // jede Sekunde wie ein Timer, deshalb ohne Überblendung.
            GainerReadout(
              key: const ValueKey('cardio-live-bpm'),
              value: bpm?.toString() ?? '–',
              unit: 'bpm',
              size: GainerReadoutSize.hero,
              fontSize: fontSize,
              semanticsLabel: bpm == null ? label : formatBpm(bpm!),
              align: TextAlign.center,
              animate: false,
              color: outside ? colors.warning : null,
            ),
            const SizedBox(height: GainerSpacing.s),
            if (zone case final zone?) ...[
              CardioZoneBar(zone: zone, bpm: bpm),
              const SizedBox(height: GainerSpacing.s),
            ],
            CardioZoneStatus(
              state: state,
              hasSensor: hasSensor,
              textKey: const ValueKey('cardio-live-state'),
            ),
          ],
        ),
      ),
    );
  }
}

/// Puls-Panel der Live-Ansicht als ihre Jetzt-Karte (R5 C.5, D.5): Panel
/// mit dem Kicker „PULS“ über der Anzeige und, in Mitternacht dunkel, dem
/// einen Glow des Screens unter dem Inhalt. Mit [alert] (Puls außerhalb
/// des Zielbereichs) trägt es statt der 1-px-Kante eine 2-pt-Kante in
/// `warning`, innen gezeichnet, damit das Panel nicht wächst.
class _LivePanel extends StatelessWidget {
  const _LivePanel({required this.alert, required this.child});

  final bool alert;
  final Widget child;

  /// Breite der Warnkante.
  static const alertEdge = 2.0;

  static const _radius = BorderRadius.all(Radius.circular(GainerRadii.panel));

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final edge = alert
        ? Border.all(color: colors.warning, width: alertEdge)
        : Border.all(color: colors.edge);
    return Container(
      key: const ValueKey('cardio-live-panel'),
      decoration: BoxDecoration(color: colors.surface, borderRadius: _radius),
      foregroundDecoration: BoxDecoration(border: edge, borderRadius: _radius),
      child: GainerGlow(
        child: Padding(
          padding: GainerSpacing.panelPadding,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const GainerKennung('Puls', kicker: true),
              const SizedBox(height: GainerSpacing.xs),
              child,
            ],
          ),
        ),
      ),
    );
  }
}

/// Sheet zum Ändern des Zielbereichs während der Einheit.
class _ZoneSheet extends StatefulWidget {
  const _ZoneSheet({required this.feature, required this.current});

  final CardioFeature feature;
  final CardioTargetZone? current;

  @override
  State<_ZoneSheet> createState() => _ZoneSheetState();
}

class _ZoneSheetState extends State<_ZoneSheet> {
  late final CardioTargetZone _initial =
      widget.current ??
      widget.feature.repository.preferences.values.value.lastZone;
  late CardioTargetZone? _zone = _initial;

  @override
  Widget build(BuildContext context) {
    final maxHeight = MediaQuery.sizeOf(context).height * 0.85;
    final preferences = widget.feature.repository.preferences;
    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: maxHeight),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const GainerSheetHeader(title: 'Zielbereich ändern'),
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(GainerSpacing.m),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  CardioZoneFields(
                    initial: _initial,
                    zones: preferences.values.value.zones,
                    onOpenSettings: () =>
                        openHeartData(context, preferences: preferences),
                    onChanged: (zone) => setState(() => _zone = zone),
                  ),
                  const SizedBox(height: GainerSpacing.l),
                  GainerPillButton(
                    key: const ValueKey('cardio-zone-save'),
                    label: 'Übernehmen',
                    expand: true,
                    onPressed: _zone == null
                        ? null
                        : () => Navigator.of(context).pop(_zone),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
