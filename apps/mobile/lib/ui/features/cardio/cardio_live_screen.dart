import 'dart:async';

import 'package:flutter/cupertino.dart';

import '../../../data/services/platform/platform_ports.dart';
import '../../../domain/models/cardio/cardio_session.dart';
import '../../core/components/components.dart';
import '../../core/navigation/single_instance_route.dart';
import '../../core/theme.dart';
import 'cardio_detail_screen.dart';
import 'cardio_feature.dart';
import 'cardio_format.dart';
import 'cardio_session_controller.dart';
import 'cardio_settings_screen.dart';
import 'cardio_zone_fields.dart';

/// Unter dieser Dauer fragt die App, ob die Einheit verworfen werden soll.
const cardioMinimumSaveDuration = Duration(seconds: 60);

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
  bool _closing = false;
  String? _error;

  /// Gespeicherte Einheit, solange die Erholung noch läuft.
  String? _savedId;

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

  Future<_FinishAction?> _askFinish(
    bool short,
    int elapsedSeconds,
  ) => showGainerStackedDialog<_FinishAction>(
    context: context,
    title: short ? 'Sehr kurze Einheit' : 'Einheit beenden?',
    message: short
        ? 'Die Einheit läuft erst seit $elapsedSeconds s. '
              'Verwerfen oder trotzdem speichern?'
        : 'Die Einheit wird gespeichert. „Verwerfen“ beendet sie ohne '
              'Speichern.',
    actions: [
      if (short)
        const GainerDialogAction(label: 'Speichern', value: _FinishAction.save)
      else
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
    final session = widget.feature.session;
    final short = session.elapsed < cardioMinimumSaveDuration;
    final action = await _askFinish(short, session.elapsed.inSeconds);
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
      await _completeSession(session, discard: action == _FinishAction.discard);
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

  Future<void> _completeSession(
    CardioSessionController session, {
    required bool discard,
  }) async {
    if (discard) {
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
    final saved = await session.finish();
    if (!mounted) return;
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
    await _openDetail(saved.sessionId);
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

  Future<void> _openDetail(String sessionId) async {
    _closing = true;
    await Navigator.of(context).pushReplacement<void, void>(
      CupertinoPageRoute<void>(
        builder: (_) =>
            CardioDetailScreen(feature: widget.feature, sessionId: sessionId),
      ),
    );
  }

  void _closeWhenDone(BuildContext context, CardioSessionController session) {
    final savedId = _savedId;
    if (savedId != null && !session.isRecovering && !_closing) {
      // Erholung beendet oder übersprungen: weiter zur Einheit.
      _closing = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _openDetail(savedId);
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
          children: session.isRecovering
              ? _recoveryContent(context)
              : session.isRunning
              ? _content(context)
              : const [],
        );
      },
    );
  }

  List<Widget> _recoveryContent(BuildContext context) {
    final session = widget.feature.session;
    final colors = GainerDesign.colorsOf(context);
    final remaining = session.recoveryRemaining;
    final evaluating = remaining == Duration.zero;
    final bpm = session.liveBpm;
    return [
      GainerCard(
        padding: const EdgeInsets.symmetric(
          vertical: GainerSpacing.l,
          horizontal: GainerSpacing.m,
        ),
        child: Semantics(
          label: evaluating
              ? 'Erholung wird ausgewertet'
              : 'Erholung ${remaining.inSeconds} Sekunden',
          excludeSemantics: true,
          child: Column(
            children: [
              Text(
                'Erholung',
                style: GainerTypography.cardTitle.copyWith(
                  color: colors.secondaryText,
                ),
              ),
              const SizedBox(height: GainerSpacing.xs),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  evaluating ? '–' : formatCountdown(remaining),
                  key: const ValueKey('cardio-recovery-countdown'),
                  style: GainerTypography.timer.copyWith(
                    fontSize: 72,
                    fontWeight: FontWeight.w700,
                    color: colors.primaryText,
                  ),
                ),
              ),
              const SizedBox(height: GainerSpacing.s),
              Text(
                bpm == null ? 'Kein Signal' : formatBpm(bpm),
                key: const ValueKey('cardio-recovery-bpm'),
                style: GainerTypography.cardTitle.copyWith(
                  color: colors.primaryText,
                ),
              ),
              const SizedBox(height: GainerSpacing.xs),
              Text(
                evaluating
                    ? 'Die Erholung wird ausgewertet …'
                    : 'Die Einheit ist gespeichert. Bleib ruhig stehen oder '
                          'sitzen, Gainer misst, wie schnell dein Puls fällt.',
                textAlign: TextAlign.center,
                style: GainerTypography.label.copyWith(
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

  List<Widget> _content(BuildContext context) {
    final session = widget.feature.session;
    final colors = GainerDesign.colorsOf(context);
    final zone = session.currentZone;
    final analysis = session.currentAnalysis;
    final average = analysis?.averageBpm;
    final max = analysis?.maxBpm;
    final problem = session.bluetoothProblem;
    return [
      if (session.liveActivitiesOff) ...[
        _LiveActivitiesOffHint(onOpenSettings: session.openSettings),
        const SizedBox(height: GainerSpacing.m),
      ],
      _Hero(
        bpm: session.liveBpm,
        state: session.zoneState,
        hasSensor: session.sensorId != null,
      ),
      if (session.hasTemplate) ...[
        const SizedBox(height: GainerSpacing.m),
        _PhaseCard(session: session),
      ],
      const SizedBox(height: GainerSpacing.l),
      GainerGroupedSection(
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
        ],
      ),
      const SizedBox(height: GainerSpacing.m),
      // Laufende Werte nebeneinander wie auf einer Trainingsuhr.
      _LiveStats(
        stats: [
          // Laufende Uhr mit Beschriftung: ohne Einheit.
          ('Dauer', formatClockDuration(session.elapsed)),
          ('Ø-Puls', average == null ? '–' : formatAverageBpm(average)),
          ('Max-Puls', max == null ? '–' : formatBpm(max)),
        ],
      ),
      const SizedBox(height: GainerSpacing.l),
      GainerGroupedSection(
        children: [
          GainerListRow(
            key: const ValueKey('cardio-live-sensor'),
            title: session.sensorName ?? 'Kein Gurt',
            subtitle: session.sensorId == null
                ? 'Es wird kein Puls erfasst.'
                : _sensorSubtitle(session),
            leadingIcon: CupertinoIcons.heart_fill,
          ),
          if (problem != null)
            Padding(
              padding: const EdgeInsets.all(GainerSpacing.m),
              child: Text(
                bluetoothProblemText(problem),
                style: GainerTypography.label.copyWith(
                  color: colors.destructive,
                ),
              ),
            ),
        ],
      ),
      if (_error case final error?) ...[
        const SizedBox(height: GainerSpacing.s),
        GainerErrorText(error, key: const ValueKey('cardio-live-error')),
      ],
      const SizedBox(height: GainerSpacing.l),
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
  }

  String _sensorSubtitle(CardioSessionController session) {
    final state = session.connectionState;
    if (state == HeartRateConnectionState.connected &&
        session.liveBpm == null) {
      return 'Kein Signal';
    }
    return cardioSensorStatus(state, batteryPercent: session.batteryPercent);
  }
}

enum _FinishAction { save, discard, cancel }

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
    return GainerCard(
      key: const ValueKey('cardio-live-activities-off'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(CupertinoIcons.lock_circle, color: colors.warning),
              const SizedBox(width: GainerSpacing.s),
              Flexible(
                child: Text(
                  'Live-Aktivitäten sind aus',
                  style: GainerTypography.body.copyWith(
                    color: colors.primaryText,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: GainerSpacing.xxs),
          Text(
            'Puls und Zielbereich fehlen auf dem Sperrbildschirm.',
            style: GainerTypography.label.copyWith(color: colors.secondaryText),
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
/// Ziel weiterläuft.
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
      style: GainerTypography.cardTitle.copyWith(color: colors.primaryText),
    );
    final countdown = Text(
      formatCountdown(remaining),
      key: const ValueKey('cardio-phase-countdown'),
      style: GainerTypography.timer.copyWith(
        fontSize: 36,
        fontWeight: FontWeight.w700,
        color: colors.primaryText,
      ),
    );
    if (MediaQuery.textScalerOf(context).scale(1) > 1.5) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [titleText, countdown],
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
    if (phase == null || index == null || remaining == null) {
      return GainerCard(
        key: const ValueKey('cardio-phase-card'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Vorlage beendet',
              key: const ValueKey('cardio-phase-finished'),
              style: GainerTypography.cardTitle.copyWith(
                color: colors.primaryText,
              ),
            ),
            const SizedBox(height: GainerSpacing.xxs),
            Text(
              'Vorlage beendet – du kannst beenden oder weitermachen.',
              style: GainerTypography.label.copyWith(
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
      child: Semantics(
        label:
            '$title, noch ${remaining.inSeconds} Sekunden, '
            'Ziel ${formatPhaseZone(phase)}',
        excludeSemantics: true,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (template != null)
              Text(
                template,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GainerTypography.caption.copyWith(
                  color: colors.secondaryText,
                ),
              ),
            _titleAndCountdown(context, colors, title, remaining),
            const SizedBox(height: GainerSpacing.xxs),
            Text(
              'Ziel ${formatPhaseZone(phase)}',
              key: const ValueKey('cardio-phase-target'),
              style: GainerTypography.label.copyWith(color: colors.accent),
            ),
            if (next != null) ...[
              const SizedBox(height: GainerSpacing.xxs),
              Text(
                'Nächste: ${next.name} '
                '${formatPhaseDuration(next.durationSeconds)}',
                key: const ValueKey('cardio-phase-next'),
                style: GainerTypography.label.copyWith(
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

/// Laufende Werte nebeneinander wie auf einer Trainingsuhr; bei großer
/// Schrift untereinander, Beschriftung links und Wert rechts.
class _LiveStats extends StatelessWidget {
  const _LiveStats({required this.stats});

  final List<(String, String)> stats;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    if (MediaQuery.textScalerOf(context).scale(1) > 1.3 ||
        MediaQuery.sizeOf(context).width < 360) {
      return GainerCard(
        key: const ValueKey('cardio-live-stats'),
        child: Column(
          children: [
            for (var i = 0; i < stats.length; i++) ...[
              if (i > 0) const SizedBox(height: GainerSpacing.xs),
              Semantics(
                label: '${stats[i].$1} ${stats[i].$2}',
                excludeSemantics: true,
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        stats[i].$1,
                        style: GainerTypography.label.copyWith(
                          color: colors.secondaryText,
                        ),
                      ),
                    ),
                    const SizedBox(width: GainerSpacing.s),
                    Flexible(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerRight,
                        child: Text(
                          stats[i].$2,
                          maxLines: 1,
                          style: GainerTypography.cardTitle.copyWith(
                            color: colors.primaryText,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      );
    }
    return GainerCard(
      key: const ValueKey('cardio-live-stats'),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (var i = 0; i < stats.length; i++) ...[
            if (i > 0) const SizedBox(width: GainerSpacing.s),
            Expanded(
              child: _LiveStat(label: stats[i].$1, value: stats[i].$2),
            ),
          ],
        ],
      ),
    );
  }
}

/// Ein laufender Wert: Beschriftung oben, Zahl darunter.
class _LiveStat extends StatelessWidget {
  const _LiveStat({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    return Semantics(
      label: '$label $value',
      excludeSemantics: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: GainerTypography.label.copyWith(color: colors.secondaryText),
          ),
          const SizedBox(height: GainerSpacing.xxs),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              maxLines: 1,
              style: GainerTypography.cardTitle.copyWith(
                color: colors.primaryText,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Hero extends StatelessWidget {
  const _Hero({
    required this.bpm,
    required this.state,
    required this.hasSensor,
  });

  final int? bpm;
  final HeartRateZoneState state;
  final bool hasSensor;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final color = cardioZoneColor(context, colors, state);
    final label = cardioZoneLabel(state, hasSensor: hasSensor);
    return GainerCard(
      padding: const EdgeInsets.symmetric(
        vertical: GainerSpacing.l,
        horizontal: GainerSpacing.m,
      ),
      child: Semantics(
        label: bpm == null ? label : '${formatBpm(bpm!)}, $label',
        excludeSemantics: true,
        child: Column(
          children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Text(
                    bpm?.toString() ?? '–',
                    key: const ValueKey('cardio-live-bpm'),
                    style: GainerTypography.timer.copyWith(
                      fontSize: 96,
                      fontWeight: FontWeight.w700,
                      color: colors.primaryText,
                    ),
                  ),
                  const SizedBox(width: GainerSpacing.xs),
                  Text(
                    'bpm',
                    style: GainerTypography.body.copyWith(
                      color: colors.secondaryText,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: GainerSpacing.xs),
            Text(
              label,
              key: const ValueKey('cardio-live-state'),
              textAlign: TextAlign.center,
              style: GainerTypography.cardTitle.copyWith(color: color),
            ),
          ],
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
