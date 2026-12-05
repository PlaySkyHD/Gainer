import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/cupertino.dart';

import '../../../domain/models/timer/rest_timer_state.dart';
import '../../../domain/models/timer/training_rest_settings.dart';
import '../../core/components/components.dart';
import '../../core/theme.dart';
import 'rest_timer_controller.dart';
import 'rest_timer_format.dart';
import 'rest_timer_menu.dart';
import 'rest_timer_option_sheets.dart';
import 'rest_timer_toggle_button.dart';

/// Öffnet die große Timeransicht als Sheet im Anzeigefenster (Spec 9.3):
/// in Hell und Dunkel die dunkle Fensterpalette. Läuft oder steht die Pause,
/// minimiert der Pfeil im Kopf nur, wie Wischen nach unten oder ein Tipp
/// daneben; beendet wird sie über „Pause beenden“. Bereit oder abgelaufen
/// schließt das X und setzt den Timer zurück.
Future<void> showRestTimerSheet(
  BuildContext context,
  RestTimerController controller,
) {
  // Ohne sichtbare Tastatur hat kein Feld den Fokus. Flutter stellt ihn sonst
  // nach dem Schließen wieder her und blendet die Tastatur ungefragt ein.
  if (View.of(context).viewInsets.bottom <= 0) {
    FocusManager.instance.primaryFocus?.unfocus();
  }
  return showCupertinoModalPopup<void>(
    context: context,
    builder: (_) =>
        GainerSwipeToDismiss(child: RestTimerSheet(controller: controller)),
  );
}

class RestTimerSheet extends StatefulWidget {
  const RestTimerSheet({required this.controller, super.key});

  final RestTimerController controller;

  @override
  State<RestTimerSheet> createState() => _RestTimerSheetState();
}

class _RestTimerSheetState extends State<RestTimerSheet> {
  RestTimerController get _controller => widget.controller;

  /// Dauer eines neuen Shortcuts. Solange sie gesetzt ist, zeigt das Sheet
  /// statt des Timers die Dauerwahl: kein zweites Sheet für eine Eingabe.
  Duration? _draft;

  Future<void> _addShortcut(Duration duration) async {
    setState(() => _draft = null);
    await addRestTimerShortcut(_controller, duration);
  }

  void _closeTimer() {
    unawaited(_controller.close());
    Navigator.of(context).pop();
  }

  Future<void> _openMenu(BuildContext buttonContext) async {
    final choice = await showRestTimerMenu(
      buttonContext,
      autoStart: _controller.autoStartEnabled,
    );
    if (!mounted || choice == null) return;
    switch (choice) {
      case RestTimerMenuChoice.sound:
        await showRestTimerSoundSheet(context, _controller);
      case RestTimerMenuChoice.edit:
        await showRestTimerEditSheet(context, _controller);
      case RestTimerMenuChoice.autoStart:
        await _controller.setAutoStart(!_controller.autoStartEnabled);
    }
  }

  @override
  Widget build(BuildContext context) {
    // Anzeigefenster: Farben aus der Fensterpalette, auch im Hellmodus.
    return GainerSheetFrame(
      surface: GainerSheetSurface.window,
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          final draft = _draft;
          return SingleChildScrollView(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                GainerSpacing.m,
                0,
                GainerSpacing.m,
                GainerSpacing.m,
              ),
              child: AnimatedSize(
                duration: MediaQuery.disableAnimationsOf(context)
                    ? Duration.zero
                    : const Duration(milliseconds: 220),
                curve: Curves.easeOut,
                alignment: Alignment.topCenter,
                child: draft == null
                    ? _timerView(context)
                    : _newShortcutView(draft),
              ),
            ),
          );
        },
      ),
    );
  }

  /// Dauerwahl für einen neuen Shortcut im selben Sheet. „Zurück“ führt zum
  /// Timer zurück, ohne ihn zu beenden.
  Widget _newShortcutView(Duration draft) {
    return Column(
      key: const ValueKey('rest-timer-new-shortcut'),
      mainAxisSize: MainAxisSize.min,
      children: [
        // Ohne Kapsel im Kopf bleibt der Titel auch bei großer Schrift
        // ganz lesbar; „Hinzufügen“ steht breit unter der Auswahl.
        GainerSheetHeader(
          title: 'Neuer Timer',
          leading: GainerToolbarButton(
            icon: CupertinoIcons.chevron_left,
            semanticLabel: 'Zurück',
            onPressed: () => setState(() => _draft = null),
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(top: GainerSpacing.m),
          child: RestTimerDurationPicker(
            value: draft,
            onChanged: (value) => setState(() => _draft = value),
          ),
        ),
        const SizedBox(height: GainerSpacing.l),
        GainerPillButton(
          key: const ValueKey('rest-timer-add-shortcut'),
          label: 'Hinzufügen',
          expand: true,
          onPressed: () => _addShortcut(draft),
        ),
      ],
    );
  }

  Widget _timerView(BuildContext context) {
    final controller = _controller;
    final phase = controller.phase;
    final running = phase == RestTimerPhase.running;
    // Nur während die Pause läuft, sind die Shortcuts ausgeblendet.
    final showShortcuts = !running;
    // Eine laufende oder angehaltene Pause beendet das Kopf-X nicht mehr: Es
    // sähe aus wie das Schließen jedes anderen Sheets und nähme still die
    // Ablaufbenachrichtigung mit.
    final active = running || phase == RestTimerPhase.paused;
    // Tonale Taste unten; nur solange eine Pause läuft oder steht.
    final endButton = GainerPillButton(
      key: const ValueKey('rest-timer-end'),
      label: 'Pause beenden',
      variant: GainerPillVariant.tonal,
      expand: true,
      onPressed: _closeTimer,
    );
    return Column(
      key: const ValueKey('rest-timer-view'),
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        GainerSheetHeader(
          title: 'Pausentimer',
          leading: active
              ? GainerToolbarButton(
                  icon: CupertinoIcons.chevron_down,
                  semanticLabel: 'Minimieren',
                  onPressed: () => Navigator.of(context).pop(),
                )
              : GainerToolbarButton(
                  icon: CupertinoIcons.xmark,
                  semanticLabel: 'Timer schließen',
                  onPressed: _closeTimer,
                ),
          trailing: Builder(
            builder: (buttonContext) => GainerToolbarButton(
              icon: CupertinoIcons.ellipsis,
              semanticLabel: 'Timer-Optionen',
              onPressed: () => _openMenu(buttonContext),
            ),
          ),
        ),
        const SizedBox(height: GainerSpacing.s),
        RestTimerCountdown(
          progress: controller.progress,
          seconds: controller.remainingSeconds,
          totalSeconds: controller.state.baseDurationSeconds,
        ),
        const SizedBox(height: GainerSpacing.l),
        _controls(phase),
        if (showShortcuts) ...[
          const SizedBox(height: GainerSpacing.l),
          _RestKindQuickStarts(controller: controller),
          const SizedBox(height: GainerSpacing.m),
          _shortcuts(controller),
        ],
        if (active) ...[const SizedBox(height: GainerSpacing.l), endButton],
      ],
    );
  }

  /// −15 s · Anhalten bzw. ▶ Start · +15 s als Fenstertasten 52. Abgelaufen
  /// lässt sich die Pause nicht mehr verlängern oder kürzen. Die Reihe
  /// wächst nur begrenzt mit der Schrift und passt auch bei Textgröße 2 auf
  /// 320 pt.
  Widget _controls(RestTimerPhase phase) {
    final controller = _controller;
    final running = phase == RestTimerPhase.running;
    final adjustable = phase != RestTimerPhase.expired;
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.3,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Ein Schritt je Tipp, auch beim Halten: alle 110 ms ±15 s
            // wären zwischen zwei Sätzen nicht zu treffen.
            GainerStepperButton(
              key: const ValueKey('rest-timer-sheet-shorten'),
              icon: CupertinoIcons.minus,
              text: '−15 s',
              size: GainerSizes.windowKey,
              repeatOnHold: false,
              semanticLabel: '15 Sekunden weniger',
              onStep: adjustable
                  ? () => controller.adjust(-restTimerAdjustStepSeconds)
                  : null,
            ),
            const SizedBox(width: GainerSpacing.m),
            RestTimerToggleButton(
              phase: phase,
              label: 'Start',
              onPressed: () => running ? controller.stop() : controller.start(),
            ),
            const SizedBox(width: GainerSpacing.m),
            GainerStepperButton(
              key: const ValueKey('rest-timer-sheet-extend'),
              icon: CupertinoIcons.plus,
              text: '+15 s',
              size: GainerSizes.windowKey,
              repeatOnHold: false,
              semanticLabel: '15 Sekunden mehr',
              onStep: adjustable
                  ? () => controller.adjust(restTimerAdjustStepSeconds)
                  : null,
            ),
          ],
        ),
      ),
    );
  }

  /// Schnellwahl in gleich breiten Spalten (drei je Reihe); die gewählte
  /// Dauer trägt die Auswahlform (R5 D.7). Die Werkzeugtaste „+“ legt eine
  /// neue an.
  Widget _shortcuts(RestTimerController controller) {
    final seconds = controller.shortcuts.seconds;
    final selected = controller.state.baseDurationSeconds;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            const Expanded(child: GainerKennung('Schnellwahl')),
            GainerToolbarButton(
              icon: CupertinoIcons.plus,
              semanticLabel: 'Shortcut hinzufügen',
              onPressed: () =>
                  setState(() => _draft = restTimerNewShortcutDefault),
            ),
          ],
        ),
        const SizedBox(height: GainerSpacing.xs),
        for (var start = 0; start < seconds.length; start += _shortcutColumns)
          Padding(
            padding: const EdgeInsets.only(bottom: GainerSpacing.xs),
            child: Row(
              children: [
                for (var column = 0; column < _shortcutColumns; column++) ...[
                  if (column > 0) const SizedBox(width: GainerSpacing.xs),
                  Expanded(
                    child: start + column < seconds.length
                        ? _ShortcutKey.duration(
                            seconds: seconds[start + column],
                            selected: seconds[start + column] == selected,
                            onPressed: () => controller.startShortcut(
                              seconds[start + column],
                            ),
                          )
                        : const SizedBox.shrink(),
                  ),
                ],
              ],
            ),
          ),
      ],
    );
  }
}

/// Spalten der Schnellwahl.
const _shortcutColumns = 3;

/// Ab dieser Textgröße stehen die Schnellstarts untereinander; dieselbe
/// Grenze, bis zu der die Tasten darüber mitwachsen.
const _quickStartStackTextScale = 1.3;

/// Schnellstarts „Aufwärmen · M:SS“ und „Normal · M:SS“ mit der aktuellen
/// Vorgabe, als eigene Gruppe über den freien Shortcuts. Ein Tipp startet
/// sofort eine Pause dieser Art, ohne einen Satz anzulegen.
class _RestKindQuickStarts extends StatelessWidget {
  const _RestKindQuickStarts({required this.controller});

  final RestTimerController controller;

  @override
  Widget build(BuildContext context) {
    final stacked =
        MediaQuery.textScalerOf(context).scale(1) >= _quickStartStackTextScale;
    final keys = [
      for (final kind in RestKind.values)
        KeyedSubtree(
          key: ValueKey('rest-timer-quick-start-${kind.name}'),
          child: _ShortcutKey.restKind(
            kind: kind,
            seconds: controller.presetSeconds(kind),
            onPressed: () => controller.startRest(kind),
          ),
        ),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const GainerKennung('Pausenzeiten'),
        const SizedBox(height: GainerSpacing.xs),
        if (stacked)
          for (final (index, key) in keys.indexed) ...[
            if (index > 0) const SizedBox(height: GainerSpacing.xs),
            key,
          ]
        else
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final (index, key) in keys.indexed) ...[
                if (index > 0) const SizedBox(width: GainerSpacing.xs),
                Expanded(child: key),
              ],
            ],
          ),
      ],
    );
  }
}

/// Taste der Schnellwahl (52 hoch, Radius 14): Feld mit der Dauer in Geist
/// 600; die gewählte Dauer mit Auswahlfläche und 1,5-pt-Rahmen (R5 D.7).
/// Schnellstarts einer Pausenart nutzen dieselbe Form, wachsen aber mit der
/// Schrift und brechen um, statt die Schrift zu verkleinern.
class _ShortcutKey extends StatelessWidget {
  const _ShortcutKey({
    required this.text,
    required this.semanticLabel,
    required this.selected,
    required this.fitText,
    required this.onPressed,
  });

  _ShortcutKey.duration({
    required int seconds,
    required bool selected,
    required VoidCallback onPressed,
  }) : this(
         text: formatRestTimerCountdown(seconds),
         semanticLabel: 'Timer auf ${formatRestTimerCountdown(seconds)}',
         selected: selected,
         fitText: true,
         onPressed: onPressed,
       );

  _ShortcutKey.restKind({
    required RestKind kind,
    required int seconds,
    required VoidCallback onPressed,
  }) : this(
         text: '${restKindLabel(kind)} · ${formatRestTimerCountdown(seconds)}',
         semanticLabel:
             '${restKindPauseName(kind)} ${spokenRestDuration(seconds)} starten',
         selected: false,
         fitText: false,
         onPressed: onPressed,
       );

  final String text;
  final String semanticLabel;
  final bool selected;

  /// true: feste Höhe, die Schrift verkleinert sich bei Bedarf (kurze
  /// Dauern); false: mindestens 52 hoch, der Text bricht um.
  final bool fitText;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final fill = selected ? colors.selectionFill : colors.elevatedSurface;
    final radius = BorderRadius.circular(GainerRadii.windowKey);
    final label = Text(
      text,
      textAlign: TextAlign.center,
      style: GainerTypography.button.copyWith(
        color: colors.primaryText,
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
    );
    return Semantics(
      button: true,
      selected: selected,
      label: semanticLabel,
      excludeSemantics: true,
      onTap: onPressed,
      child: GainerKeyPress(
        enabled: true,
        builder: (context, pressed, _) => CupertinoButton(
          padding: EdgeInsets.zero,
          minimumSize: const Size.square(GainerSizes.windowKey),
          pressedOpacity: null,
          onPressed: onPressed,
          child: Transform.translate(
            offset: GainerPressFeedback.pressedOffset(context, pressed),
            child: Container(
              height: fitText ? GainerSizes.windowKey : null,
              constraints: const BoxConstraints(
                minHeight: GainerSizes.windowKey,
              ),
              padding: fitText
                  ? null
                  : const EdgeInsets.symmetric(
                      horizontal: GainerSpacing.s,
                      vertical: GainerSpacing.xs,
                    ),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: GainerPressFeedback.pressedFill(
                  fill,
                  colors.pressShade,
                  pressed,
                ),
                borderRadius: radius,
                border: colors.fieldBorder.a > 0 && !selected
                    ? Border.all(color: colors.fieldBorder)
                    : null,
              ),
              // Der Rahmen liegt innen: Die Taste behält ihre Größe.
              foregroundDecoration: GainerSelection.frame(
                colors,
                selected: selected,
                radius: radius,
              ),
              child: fitText
                  ? FittedBox(fit: BoxFit.scaleDown, child: label)
                  : label,
            ),
          ),
        ),
      ),
    );
  }
}

/// Countdown der großen Timeransicht (Spec 9.3): Restzeit als Anzeige in
/// `readoutHero` (64 pt, Geist Mono, ohne Animation), darunter die
/// Segmentskala in voller Breite statt eines Rings (eine Zelle je 30 s).
/// Auch der Timer für Dehnen und Mobilität nutzt sie.
class RestTimerCountdown extends StatelessWidget {
  const RestTimerCountdown({
    required this.progress,
    required this.seconds,
    this.totalSeconds,
    this.semanticPrefix = 'Pausenzeit',
    super.key,
  });

  /// Anteil der verbleibenden Zeit, 1 am Anfang, 0 am Ende.
  final double progress;
  final int seconds;

  /// Gesamtdauer für die Zahl der Zellen; ohne Angabe aus Restzeit und
  /// Anteil geschätzt.
  final int? totalSeconds;

  /// Bezeichnung vor der Zeit für VoiceOver, z. B. „Pausenzeit 1:30“.
  final String semanticPrefix;

  @override
  Widget build(BuildContext context) {
    final text = formatRestTimerCountdown(seconds);
    final total =
        totalSeconds ??
        (progress > 0 ? (seconds / progress).round() : math.max(seconds, 30));
    return Semantics(
      label: '$semanticPrefix $text',
      excludeSemantics: true,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: GainerReadout(
                value: text,
                size: GainerReadoutSize.hero,
                semanticsLabel: text,
                animate: false,
              ),
            ),
          ),
          const SizedBox(height: GainerSpacing.m),
          GainerScale(
            progress: progress,
            emphasis: GainerScaleEmphasis.segmented,
            segments: math.max(1, (total / 30).ceil()),
            semanticsLabel: text,
          ),
        ],
      ),
    );
  }
}
