import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/cupertino.dart';

import '../../../domain/models/timer/rest_timer_state.dart';
import '../../core/components/gainer_pill_button.dart';
import '../../core/components/gainer_sheet.dart';
import '../../core/components/gainer_time_picker.dart';
import '../../core/components/gainer_toolbar_button.dart';
import '../../core/theme.dart';
import 'rest_timer_controller.dart';
import 'rest_timer_format.dart';
import 'rest_timer_menu.dart';
import 'rest_timer_option_sheets.dart';
import 'rest_timer_toggle_button.dart';

/// Öffnet die große Timeransicht als Sheet. Läuft oder steht die Pause,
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
    // Farben aus dem Sheet-Kontext: Das Sheet liegt eine Ebene höher.
    return GainerSheetFrame(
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
    final colors = GainerDesign.colorsOf(context);
    final controller = _controller;
    final phase = controller.phase;
    final running = phase == RestTimerPhase.running;
    // Nur während die Pause läuft, sind die Shortcuts ausgeblendet.
    final showShortcuts = !running;
    // Eine laufende oder angehaltene Pause beendet das Kopf-X nicht mehr: Es
    // sähe aus wie das Schließen jedes anderen Sheets und nähme still die
    // Ablaufbenachrichtigung mit.
    final active = running || phase == RestTimerPhase.paused;
    final endButton = Center(
      child: CupertinoButton(
        key: const ValueKey('rest-timer-end'),
        minimumSize: const Size.square(44),
        onPressed: _closeTimer,
        child: Text(
          'Pause beenden',
          style: GainerTypography.body.copyWith(color: colors.accent),
        ),
      ),
    );
    return Column(
      key: const ValueKey('rest-timer-view'),
      mainAxisSize: MainAxisSize.min,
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
        const SizedBox(height: GainerSpacing.xs),
        RestTimerRing(
          progress: controller.progress,
          seconds: controller.remainingSeconds,
        ),
        const SizedBox(height: GainerSpacing.l),
        // Runde Knöpfe wie die Stepper der Dauerwahl. Abgelaufen lässt sich
        // die Pause nicht mehr verlängern oder kürzen. Die Stepper wachsen
        // nur begrenzt mit der Schrift: Sie bleiben kleiner als ⏸/▶ und
        // passen auch bei Textgröße 2 auf 320 pt neben den Knopf.
        MediaQuery.withClampedTextScaling(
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
                  text: '−15',
                  unit: 's',
                  repeatOnHold: false,
                  semanticLabel: '15 Sekunden weniger',
                  onStep: phase == RestTimerPhase.expired
                      ? null
                      : () => controller.adjust(-restTimerAdjustStepSeconds),
                ),
                const SizedBox(width: GainerSpacing.l),
                RestTimerToggleButton(
                  phase: phase,
                  diameter: 80,
                  onPressed: () =>
                      running ? controller.stop() : controller.start(),
                ),
                const SizedBox(width: GainerSpacing.l),
                GainerStepperButton(
                  key: const ValueKey('rest-timer-sheet-extend'),
                  icon: CupertinoIcons.plus,
                  text: '+15',
                  unit: 's',
                  repeatOnHold: false,
                  semanticLabel: '15 Sekunden mehr',
                  onStep: phase == RestTimerPhase.expired
                      ? null
                      : () => controller.adjust(restTimerAdjustStepSeconds),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: GainerSpacing.l),
        // Läuft die Pause, steht „Pause beenden“ dort, wo sonst die
        // Schnellwahl steht; angehalten darunter.
        if (running) endButton,
        if (showShortcuts) ...[
          Text(
            'Schnellwahl',
            style: GainerTypography.label.copyWith(color: colors.secondaryText),
          ),
          const SizedBox(height: GainerSpacing.xs),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: GainerSpacing.s,
            runSpacing: GainerSpacing.s,
            children: [
              _ShortcutChip(
                semanticLabel: 'Shortcut hinzufügen',
                onPressed: () =>
                    setState(() => _draft = restTimerNewShortcutDefault),
                child: Icon(
                  CupertinoIcons.plus,
                  size: 18,
                  color: colors.accent,
                ),
              ),
              for (final seconds in controller.shortcuts.seconds)
                _ShortcutChip(
                  semanticLabel:
                      'Timer auf ${formatRestTimerCountdown(seconds)}',
                  onPressed: () => controller.startShortcut(seconds),
                  child: Text(
                    formatRestTimerCountdown(seconds),
                    style: GainerTypography.timer.copyWith(
                      color: colors.accent,
                    ),
                  ),
                ),
            ],
          ),
        ],
        if (phase == RestTimerPhase.paused) ...[
          const SizedBox(height: GainerSpacing.l),
          endButton,
        ],
      ],
    );
  }
}

/// Kleine Pille der Shortcut-Zeile.
class _ShortcutChip extends StatelessWidget {
  const _ShortcutChip({
    required this.semanticLabel,
    required this.onPressed,
    required this.child,
  });

  final String semanticLabel;
  final VoidCallback onPressed;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    return Semantics(
      button: true,
      label: semanticLabel,
      excludeSemantics: true,
      child: CupertinoButton(
        padding: const EdgeInsets.symmetric(horizontal: GainerSpacing.m),
        minimumSize: const Size(52, 44),
        color: colors.elevatedSurface,
        borderRadius: GainerRadii.pill,
        onPressed: onPressed,
        child: child,
      ),
    );
  }
}

/// Spur des Fortschrittsrings: eine graue Fläche, gegen die der Akzentbogen
/// in allen Paletten, auch mit „Kontrast erhöhen“, mindestens 3:1 erreicht
/// (WCAG 1.4.11) und die sich trotzdem sichtbar vom Sheet abhebt. Die
/// Trennlinienfarbe reichte mit „Kontrast erhöhen“ nur für 2,8:1.
Color restTimerRingTrackColor(GainerColors colors) => colors.highlight;

/// Ring mit Countdown des Pausentimers; auch der Timer für Dehnen und
/// Mobilität nutzt ihn.
class RestTimerRing extends StatelessWidget {
  const RestTimerRing({
    required this.progress,
    required this.seconds,
    this.semanticPrefix = 'Pausenzeit',
    super.key,
  });

  static const double _diameter = 240;

  final double progress;
  final int seconds;

  /// Bezeichnung vor der Zeit für VoiceOver, z. B. „Pausenzeit 01:30“.
  final String semanticPrefix;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    return Semantics(
      label: '$semanticPrefix ${formatRestTimerCountdown(seconds)}',
      child: SizedBox.square(
        dimension: _diameter,
        child: Stack(
          alignment: Alignment.center,
          children: [
            CustomPaint(
              size: const Size.square(_diameter),
              painter: _RingPainter(
                progress: progress,
                track: restTimerRingTrackColor(colors),
                color: colors.accent,
              ),
            ),
            // Der Ring hat feste Größe: bei großer Schrift schrumpft die Zahl
            // auf die Innenbreite, statt über den Ring zu laufen.
            SizedBox(
              width: _diameter - 2 * 36,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  formatRestTimerCountdown(seconds),
                  style: GainerTypography.timer.copyWith(
                    fontSize: 56,
                    color: colors.primaryText,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter({
    required this.progress,
    required this.track,
    required this.color,
  });

  static const double _strokeWidth = 10;

  final double progress;
  final Color track;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final arc = Offset.zero & size;
    final bounds = arc.deflate(_strokeWidth / 2);
    canvas.drawArc(
      bounds,
      0,
      2 * math.pi,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = _strokeWidth
        ..color = track,
    );
    if (progress <= 0) return;
    canvas.drawArc(
      bounds,
      -math.pi / 2,
      2 * math.pi * progress,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = _strokeWidth
        ..color = color,
    );
  }

  @override
  bool shouldRepaint(_RingPainter oldDelegate) =>
      progress != oldDelegate.progress ||
      track != oldDelegate.track ||
      color != oldDelegate.color;
}
