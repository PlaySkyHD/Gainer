import 'dart:async';

import 'package:flutter/cupertino.dart';

import '../../../data/repositories/body/body_repository.dart';
import '../../../data/repositories/cardio/cardio_preferences.dart';
import '../../../domain/models/cardio/resting_measurement.dart';
import '../../core/components/components.dart';
import '../../core/navigation/single_instance_route.dart';
import '../../core/theme.dart';
import 'cardio_feature.dart';
import 'cardio_format.dart';
import 'cardio_sensor_section.dart';
import 'hrv_measurement_controller.dart';

/// Öffnet die HRV-Messung. Voraussetzung: [CardioFeature.body] ist gesetzt.
Future<void> openHrvMeasurement(BuildContext context, CardioFeature feature) {
  // Eine zweite Messung würde dieselbe native Überwachung übernehmen.
  return pushSingleInstance<void>(
    context,
    key: 'hrv-measurement',
    rootNavigator: false,
    fullscreenDialog: false,
    builder: (_) => HrvMeasurementScreen(feature: feature),
  );
}

/// Geführte Ruhemessung mit Pulsgurt oder Apple Watch: 30 s Einschwingen,
/// dann 1 bis 5 min Messung. Ergebnis ist Ruhepuls (Median) und HRV für den
/// Check-in: RMSSD vom Gurt bzw. der jüngste SDNN-Wert der Apple Watch.
class HrvMeasurementScreen extends StatefulWidget {
  const HrvMeasurementScreen({
    required this.feature,
    this.controller,
    super.key,
  });

  final CardioFeature feature;

  /// Für Tests; sonst entsteht der Controller aus [feature].
  final HrvMeasurementController? controller;

  @override
  State<HrvMeasurementScreen> createState() => _HrvMeasurementScreenState();
}

class _HrvMeasurementScreenState extends State<HrvMeasurementScreen> {
  late final HrvMeasurementController _controller;
  late final bool _ownsController;
  bool _askedAboutNoise = false;
  bool _watching = false;
  String? _adoptMessage;
  bool _adoptFailed = false;
  bool _adopting = false;

  /// Zählt fehlgeschlagene Übernahmen, damit ein erneuter gleicher Fehler
  /// wieder Haptik und Ansage auslöst.
  int _adoptFailures = 0;

  /// Verlassen ist bestätigt; Zurück ist dann frei.
  bool _leaving = false;
  late HrvPhase _lastPhase;

  @override
  void initState() {
    super.initState();
    final provided = widget.controller;
    _ownsController = provided == null;
    final body = widget.feature.body;
    assert(
      provided != null || body != null,
      'HRV-Messung braucht den Check-in.',
    );
    _controller =
        provided ??
        HrvMeasurementController(
          platform: widget.feature.session.platform,
          session: widget.feature.session,
          body: body!,
          preferences: widget.feature.repository.preferences,
          trainingPreferences: widget.feature.session.trainingPreferences,
        );
    _lastPhase = _controller.phase;
    _controller.addListener(_onChanged);
    _controller.load();
    _watching = true;
    widget.feature.session.watch();
  }

  @override
  void dispose() {
    _controller.removeListener(_onChanged);
    if (_watching) widget.feature.session.stopWatching();
    if (_ownsController) {
      _controller.dispose();
    } else {
      _controller.cancel();
    }
    super.dispose();
  }

  void _onChanged() {
    // Während der Messung liest der Controller selbst; sonst Gurtstatus lesen.
    if (_controller.isRunning && _watching) {
      _watching = false;
      widget.feature.session.stopWatching();
    } else if (!_controller.isRunning && !_watching) {
      _watching = true;
      widget.feature.session.watch();
    }
    if (_controller.phase != HrvPhase.result) _askedAboutNoise = false;
    final result = _controller.result;
    if (_controller.phase == HrvPhase.result &&
        _lastPhase != HrvPhase.result &&
        result != null) {
      _announceResult(result);
    }
    _lastPhase = _controller.phase;
    if (_controller.phase == HrvPhase.result &&
        result != null &&
        result.isNoisy &&
        result.isStorable &&
        !_askedAboutNoise) {
      _askedAboutNoise = true;
      WidgetsBinding.instance.addPostFrameCallback((_) => _askNoisy());
    }
  }

  /// Das Ende der Messung ist spürbar und wird angesagt: Wer ruhig liegt,
  /// schaut nicht aufs Display.
  void _announceResult(RestingMeasurement result) {
    if (!mounted) return;
    final clean = result.isStorable && !result.isNoisy;
    if (clean) {
      GainerHaptics.success();
    } else {
      GainerHaptics.warning();
    }
    gainerAnnounce(context, _resultAnnouncement(result));
  }

  static String _resultAnnouncement(RestingMeasurement result) {
    final rate = result.restingHeartRateBpm;
    final hrv = result.hrvMs;
    if (!result.isStorable || rate == null) {
      return 'Messung fertig. Aus dieser Messung lässt sich kein Wert ableiten.';
    }
    return hrv == null
        ? 'Messung fertig. Ruhepuls ${formatBpm(rate)}.'
        : 'Messung fertig. Ruhepuls ${formatBpm(rate)}, HRV $hrv ms.';
  }

  /// Läuft eine Messung oder liegt ein ungesichertes Ergebnis vor, würde
  /// Verlassen oder Abbrechen Daten verwerfen.
  bool get _wouldLoseData {
    final controller = _controller;
    if (controller.isRunning) return true;
    final result = controller.result;
    return controller.phase == HrvPhase.result &&
        result != null &&
        result.isStorable &&
        controller.saved == null;
  }

  Future<bool> _confirmDiscard() {
    final running = _controller.isRunning;
    return confirmGainerDelete(
      context,
      title: running ? 'Messung abbrechen?' : 'Ergebnis verwerfen?',
      message: running
          ? 'Die bisherige Messung geht verloren.'
          : 'Das Ergebnis ist noch nicht gespeichert und geht verloren.',
      deleteLabel: running ? 'Messung abbrechen' : 'Verwerfen',
    );
  }

  Future<void> _cancel() async {
    if (!await _confirmDiscard() || !mounted) return;
    await _controller.cancel();
  }

  Future<void> _repeat() async {
    if (_wouldLoseData && (!await _confirmDiscard() || !mounted)) return;
    await _controller.repeat();
  }

  Future<void> _leave() async {
    if (!await _confirmDiscard() || !mounted) return;
    // Erst freigeben, dann schließen: sonst hält PopScope das Zurück auf.
    setState(() => _leaving = true);
    if (_controller.isRunning) await _controller.cancel();
    // PopScope übernimmt die Freigabe erst mit dem nächsten Bild.
    await WidgetsBinding.instance.endOfFrame;
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _askNoisy() async {
    if (!mounted) return;
    final action = await showGainerStackedDialog<_NoisyAction>(
      context: context,
      title: 'Messung unruhig – wiederholen?',
      message:
          'Ein Teil der Herzschläge konnte nicht gewertet werden. Sitze oder '
          'liege ruhig und prüfe, ob der Gurt eng und feucht anliegt.',
      actions: const [
        GainerDialogAction(label: 'Wiederholen', value: _NoisyAction.repeat),
        GainerDialogAction(
          label: 'Trotzdem speichern',
          value: _NoisyAction.save,
        ),
      ],
    );
    if (!mounted) return;
    if (action == _NoisyAction.repeat) {
      await _controller.repeat();
    } else if (action == _NoisyAction.save) {
      await _controller.save();
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([
        _controller,
        widget.feature.session,
        widget.feature.repository.preferences.values,
      ]),
      builder: (context, _) => PopScope(
        // Zurückwischen verwirft eine laufende Messung nicht unbemerkt.
        canPop: _leaving || !_wouldLoseData,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) _leave();
        },
        child: GainerScaffold(
          title: 'HRV-Messung',
          children: switch (_controller.phase) {
            HrvPhase.idle => _idle(context),
            HrvPhase.settling || HrvPhase.measuring => _running(context),
            HrvPhase.result => _result(context),
          },
        ),
      ),
    );
  }

  List<Widget> _idle(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final controller = _controller;
    final reason = controller.blockedReason;
    final session = widget.feature.session;
    final median = controller.medianRestingHeartRate;
    final prefs = widget.feature.repository.preferences.values.value;
    return [
      Text(
        'Setz oder leg dich ruhig hin und atme normal. Die ersten 30 s zum '
        'Einschwingen zählen nicht.',
        style: GainerTypography.body.copyWith(color: colors.secondaryText),
      ),
      const SizedBox(height: GainerSpacing.l),
      if (!session.isBusy)
        CardioSensorSection(
          session: session,
          footerWithoutSensor: 'Für die Messung brauchst du einen Pulsgurt.',
        ),
      if (!session.isBusy) const SizedBox(height: GainerSpacing.l),
      GainerGroupedSection(
        header: 'Messdauer',
        children: [
          Padding(
            padding: const EdgeInsets.all(GainerSpacing.s),
            child: GainerSegmentedControl<int>(
              options: {
                for (
                  var minutes = CardioPreferenceValues.minHrvMinutes;
                  minutes <= CardioPreferenceValues.maxHrvMinutes;
                  minutes++
                )
                  minutes: '$minutes min',
              },
              value: controller.duration.inMinutes,
              onChanged: controller.setMinutes,
            ),
          ),
        ],
      ),
      const SizedBox(height: GainerSpacing.l),
      if (reason != null) ...[
        Text(
          reason,
          key: const ValueKey('hrv-blocked'),
          style: GainerTypography.label.copyWith(color: colors.secondaryText),
        ),
        const SizedBox(height: GainerSpacing.s),
      ],
      if (controller.error case final error?) ...[
        GainerErrorText(error, key: const ValueKey('hrv-error')),
        const SizedBox(height: GainerSpacing.s),
      ],
      GainerPillButton(
        key: const ValueKey('hrv-start'),
        label: 'Messung starten',
        expand: true,
        isLoading: controller.isBusy,
        onPressed: controller.canStart ? controller.start : null,
      ),
      const SizedBox(height: GainerSpacing.l),
      GainerGroupedSection(
        header: 'Ruhepuls · Zonen',
        footer: _restingFooter(controller, median),
        children: [
          GainerListRow(
            title: 'Median Ruhepuls',
            value: median == null ? '–' : formatBpm(median),
          ),
          GainerListRow(
            title: 'Aktuell in den Zonen',
            value: prefs.restingHeartRate == null
                ? '–'
                : formatBpm(prefs.restingHeartRate!),
          ),
          Padding(
            padding: const EdgeInsets.all(GainerSpacing.s),
            child: GainerPillButton(
              key: const ValueKey('hrv-adopt'),
              label: 'Als Ruhepuls übernehmen',
              expand: true,
              variant: GainerPillVariant.tonal,
              isLoading: _adopting,
              onPressed: controller.canAdopt && !_adopting ? _adopt : null,
            ),
          ),
          if (_adoptMessage case final message? when _adoptFailed)
            GainerErrorText(
              message,
              key: const ValueKey('hrv-adopt-message'),
              occurrence: _adoptFailures,
              padding: const EdgeInsets.fromLTRB(
                GainerSpacing.m,
                0,
                GainerSpacing.m,
                GainerSpacing.s,
              ),
            )
          else if (_adoptMessage case final message?)
            Padding(
              padding: const EdgeInsets.fromLTRB(
                GainerSpacing.m,
                0,
                GainerSpacing.m,
                GainerSpacing.s,
              ),
              child: Text(
                message,
                key: const ValueKey('hrv-adopt-message'),
                style: GainerTypography.label.copyWith(
                  color: colors.secondaryText,
                ),
              ),
            ),
        ],
      ),
    ];
  }

  /// Fußnote zum Ruhepuls für die Zonen: wie er entsteht, oder warum er
  /// sich nicht übernehmen lässt.
  static String _restingFooter(
    HrvMeasurementController controller,
    int? median,
  ) {
    if (median == null) {
      return 'Nach der ersten gespeicherten Messung kannst du den Median '
          'als Ruhepuls übernehmen.';
    }
    if (controller.canAdopt) {
      return 'Median der letzten ${controller.medianSampleCount} Messungen. '
          'Die Zonen rechnen dann nach Karvonen.';
    }
    return 'Ein Ruhepuls von $median bpm liegt außerhalb von 30 bis 120 bpm '
        'und kann nicht für die Zonen übernommen werden.';
  }

  Future<void> _adopt() async {
    final median = _controller.medianRestingHeartRate;
    setState(() => _adopting = true);
    bool ok;
    try {
      ok = await _controller.adoptRestingHeartRate();
    } on Object {
      ok = false;
    } finally {
      if (mounted) setState(() => _adopting = false);
    }
    if (!mounted) return;
    final message = ok
        ? 'Ruhepuls ${formatBpm(median!)} für die Zonen übernommen.'
        : 'Der Ruhepuls konnte nicht übernommen werden.';
    setState(() {
      _adoptMessage = message;
      _adoptFailed = !ok;
      if (!ok) _adoptFailures++;
    });
    // Der Text bleibt stehen; Haptik und Ansage bestätigen das Übernehmen.
    if (ok) unawaited(showGainerConfirmation(context, message, showHud: false));
  }

  List<Widget> _running(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final controller = _controller;
    final settling = controller.phase == HrvPhase.settling;
    final bpm = controller.liveBpm;
    return [
      GainerCard(
        child: Column(
          children: [
            GainerKennung(
              settling ? 'Einschwingen' : 'Messung läuft',
              key: const ValueKey('hrv-phase'),
            ),
            const SizedBox(height: GainerSpacing.s),
            // Restzeit in Geist Mono 600 ohne Überblenden: Sie wechselt jede
            // Sekunde.
            FittedBox(
              fit: BoxFit.scaleDown,
              child: GainerReadout(
                key: const ValueKey('hrv-countdown'),
                value: formatCountdown(controller.remaining),
                size: GainerReadoutSize.hero,
                semanticsLabel:
                    'noch ${controller.remaining.inSeconds} Sekunden',
                animate: false,
              ),
            ),
            const SizedBox(height: GainerSpacing.s),
            if (bpm == null)
              Text(
                'Kein Signal',
                key: const ValueKey('hrv-bpm'),
                style: GainerTypography.headline.copyWith(
                  color: colors.secondaryText,
                ),
              )
            else
              GainerReadout(
                key: const ValueKey('hrv-bpm'),
                value: '$bpm',
                unit: 'bpm',
                size: GainerReadoutSize.s,
                semanticsLabel: formatBpm(bpm),
                animate: false,
              ),
            const SizedBox(height: GainerSpacing.xs),
            Text(
              settling
                  ? 'Diese Zeit zählt nicht. Atme ruhig weiter.'
                  : 'Gültige RR-Werte: ${controller.validRrCount}',
              key: const ValueKey('hrv-rr'),
              textAlign: TextAlign.center,
              style: GainerTypography.footnote.copyWith(
                color: colors.secondaryText,
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: GainerSpacing.l),
      GainerPillButton(
        key: const ValueKey('hrv-cancel'),
        label: 'Abbrechen',
        expand: true,
        variant: GainerPillVariant.tonal,
        onPressed: _cancel,
      ),
    ];
  }

  /// Hinweis zur HRV der Apple Watch: SDNN ist mit RMSSD vom Gurt nicht
  /// direkt vergleichbar; ohne Wert bleibt die HRV des Check-ins.
  static String _watchHrvNote(RestingMeasurement result) =>
      result.sdnnMs == null
      ? 'Die Apple Watch hat in den letzten 24 Stunden keine HRV gemessen. '
            'Gespeichert wird nur der Ruhepuls; eine HRV im Check-in bleibt.'
      : 'Die HRV stammt von der Apple Watch (SDNN) und ist mit der HRV vom '
            'Gurt (RMSSD) nicht direkt vergleichbar.';

  static String? _resultFooter(RestingMeasurement result) {
    if (!result.isStorable) {
      return 'Aus dieser Messung lässt sich kein Wert ableiten: Es gab zu '
          'wenige gültige Herzschläge oder der Puls lag außerhalb von '
          '25 bis 150 bpm. Wiederhole die Messung in Ruhe.';
    }
    return result.method == RestingHrvMethod.sdnn
        ? _watchHrvNote(result)
        : null;
  }

  /// HRV der Uhr (SDNN) bzw. des Gurts (RMSSD) mit verworfenen Schlägen.
  static List<Widget> _hrvRows(RestingMeasurement result) =>
      switch (result.method) {
        RestingHrvMethod.sdnn => [
          GainerListRow(
            key: const ValueKey('hrv-sdnn'),
            title: 'HRV (SDNN, Apple Watch)',
            value: result.sdnnMs == null ? '–' : '${result.sdnnMs} ms',
          ),
        ],
        RestingHrvMethod.rmssd => [
          GainerListRow(
            title: 'HRV (RMSSD)',
            value: result.rmssdMs == null ? '–' : '${result.rmssdMs} ms',
          ),
          GainerListRow(
            title: 'Verworfene Schläge',
            value: formatPercent(result.artifactRatio),
          ),
        ],
      };

  List<Widget> _result(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final controller = _controller;
    final result = controller.result!;
    final saved = controller.saved;
    final storable = result.isStorable;
    return [
      GainerGroupedSection(
        header: 'Ergebnis',
        footer: _resultFooter(result),
        children: [
          GainerListRow(
            title: 'Ruhepuls',
            value: result.restingHeartRateBpm == null
                ? '–'
                : formatBpm(result.restingHeartRateBpm!),
          ),
          ..._hrvRows(result),
        ],
      ),
      const SizedBox(height: GainerSpacing.l),
      if (saved != null) ...[
        Text(
          saved == RestingMeasurementStatus.savedToCheckIn
              ? 'Im heutigen Check-in gespeichert.'
              : 'Gespeichert. Der Wert wartet auf deinen Check-in von heute '
                    'und wird beim nächsten Speichern des Check-ins '
                    'übernommen.',
          key: const ValueKey('hrv-saved'),
          style: GainerTypography.body.copyWith(color: colors.secondaryText),
        ),
        const SizedBox(height: GainerSpacing.m),
        GainerPillButton(
          key: const ValueKey('hrv-done'),
          label: 'Fertig',
          expand: true,
          onPressed: controller.discardResult,
        ),
      ] else ...[
        if (controller.error case final error?) ...[
          GainerErrorText(error, key: const ValueKey('hrv-error')),
          const SizedBox(height: GainerSpacing.s),
        ],
        if (storable)
          GainerPillButton(
            key: const ValueKey('hrv-save'),
            label: 'Speichern',
            expand: true,
            isLoading: controller.isBusy,
            onPressed: controller.save,
          ),
        if (storable) const SizedBox(height: GainerSpacing.s),
        GainerPillButton(
          key: const ValueKey('hrv-repeat'),
          label: 'Wiederholen',
          expand: true,
          variant: storable
              ? GainerPillVariant.tonal
              : GainerPillVariant.filled,
          onPressed: _repeat,
        ),
      ],
    ];
  }
}

enum _NoisyAction { repeat, save }
