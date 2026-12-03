import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/cupertino.dart';

import '../../../domain/models/timer/rest_timer_state.dart';
import '../../core/components/components.dart';
import '../../core/theme.dart';
import 'rest_timer_controller.dart';
import 'rest_timer_format.dart';
import 'rest_timer_sheet.dart';
import 'rest_timer_toggle_button.dart';
import 'training_format.dart';
import 'training_window_keys.dart';

/// Anzeige und Ansage, sobald die Pause abgelaufen ist.
const restTimerExpiredText = 'Pause vorbei';

/// Seite der Trainingszeit in der Leiste, solange kein Pausentimer aktiv ist.
enum RestTimerTrainingTimeSide { left, right }

/// Zellen der Segmentskala: eine je 30 s Pause (Spec 5.3), mindestens eine.
int restTimerSegments(int baseSeconds) =>
    math.max(1, (baseSeconds / 30).ceil());

/// Pausenleiste im Anzeigefenster (Spec 9.3, Punkt 7), schwebend am unteren
/// Rand des Trainings:
/// - oben die Segmentskala (eine Zelle je 30 s) mit Signalfüllung und Zeiger
/// - links Anhalten/Fortsetzen als neutrale Fenstertaste
/// - Mitte Kennung „PAUSE · VON 3:00“ (angehalten „ANGEHALTEN“, abgelaufen
///   „PAUSE VORBEI“) über der Restzeit als Anzeige ohne Animation
/// - rechts „+15 s“ und ✕ „Pause beenden“
/// - unten nach einer Haarlinie [nextSet] mit der Kennung „ALS NÄCHSTES“
///
/// Läuft die Pause ab, kehrt sich die Leiste einmal um (Signal vollflächig,
/// 180 + 180 ms) und VoiceOver sagt „Pause vorbei“ an. Antippen oder
/// Hochziehen öffnet [showRestTimerSheet]. Die Leiste ist nur Widget:
/// Platzierung über der Zahlentastatur übernimmt der Workout-Screen.
class RestTimerBar extends StatefulWidget {
  const RestTimerBar({
    required this.controller,
    this.trainingStartedAtUtc,
    this.trainingTimeSide = RestTimerTrainingTimeSide.left,
    this.nextSet,
    this.nextSetValues,
    this.glow = false,
    super.key,
  });

  final RestTimerController controller;

  /// Startzeit des Trainings. Ohne Wert zeigt die Leiste keine Trainingszeit.
  final DateTime? trainingStartedAtUtc;

  /// Ob die Trainingszeit links oder rechts neben dem Countdown steht.
  final RestTimerTrainingTimeSide trainingTimeSide;

  /// Nächster offener Satz, etwa „Bankdrücken · Satz 3“; ohne Wert entfällt
  /// die Zeile „ALS NÄCHSTES“.
  final String? nextSet;

  /// Werte des nächsten Satzes, etwa „75 kg × 8“; ab Textgröße 1,3
  /// entfallen sie.
  final String? nextSetValues;

  /// Glow im Fenster (R5 C.5, nur Mitternacht dunkel): Läuft die Pause im
  /// Training, trägt die Leiste den einen Glow des Screens statt der
  /// Übungskarte.
  final bool glow;

  /// Ab dieser Textgröße entfallen die Werte in „ALS NÄCHSTES“.
  static const valuesTextScaleLimit = 1.3;

  /// Dauer je Richtung der einmaligen Umkehrung beim Ablauf.
  static const expiryFlash = Duration(milliseconds: 180);

  @override
  State<RestTimerBar> createState() => _RestTimerBarState();
}

class _RestTimerBarState extends State<RestTimerBar>
    with SingleTickerProviderStateMixin {
  Timer? _clockTicker;
  late RestTimerPhase _phase;
  late final AnimationController _flash = AnimationController(
    vsync: this,
    duration: RestTimerBar.expiryFlash,
  );

  @override
  void initState() {
    super.initState();
    // Sofort lesen: Ein lazy Initialisierer liefe erst im Listener und sähe
    // dort schon die neue Phase, der Wechsel bliebe unbemerkt.
    _phase = widget.controller.phase;
    _syncClockTicker();
    widget.controller.addListener(_onTimerChanged);
  }

  @override
  void didUpdateWidget(RestTimerBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncClockTicker();
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_onTimerChanged);
      widget.controller.addListener(_onTimerChanged);
      _phase = widget.controller.phase;
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onTimerChanged);
    _clockTicker?.cancel();
    _flash.dispose();
    super.dispose();
  }

  /// Läuft die Pause ab, kehrt sich die Leiste einmal um und VoiceOver sagt
  /// es an; die Haptik kommt vom Controller.
  void _onTimerChanged() {
    final phase = widget.controller.phase;
    if (phase == _phase) return;
    _phase = phase;
    if (phase == RestTimerPhase.expired && mounted) {
      gainerAnnounce(context, restTimerExpiredText);
      unawaited(_flashOnce());
    }
  }

  Future<void> _flashOnce() async {
    if (MediaQuery.disableAnimationsOf(context)) return;
    try {
      await _flash.forward(from: 0).orCancel;
      await _flash.reverse().orCancel;
    } on TickerCanceled {
      // Die Leiste ist verschwunden, bevor die Umkehrung fertig war.
    }
  }

  /// Die Trainingszeit zählt sichtbar weiter, auch ohne laufenden Timer.
  void _syncClockTicker() {
    if (widget.trainingStartedAtUtc == null) {
      _clockTicker?.cancel();
      _clockTicker = null;
    } else {
      _clockTicker ??= Timer.periodic(const Duration(seconds: 1), (_) {
        if (mounted) setState(() {});
      });
    }
  }

  void _open() => showRestTimerSheet(context, widget.controller);

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      // VoiceOver öffnet über den benannten Countdown in der Mitte.
      excludeFromSemantics: true,
      onTap: _open,
      onVerticalDragEnd: (details) {
        if ((details.primaryVelocity ?? 0) < -200) _open();
      },
      child: GainerDisplayWindow(
        margin: const EdgeInsets.fromLTRB(
          GainerDisplayWindow.edgeMargin,
          GainerSpacing.xxs,
          GainerDisplayWindow.edgeMargin,
          GainerSpacing.xs,
        ),
        child: _glow(
          Stack(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  GainerSpacing.s,
                  GainerSpacing.s,
                  GainerSpacing.s,
                  GainerSpacing.s,
                ),
                // Wie eine Navigationsleiste wächst die Leiste nur bis 1,3;
                // die Restzeit ist eine Anzeige und ohnehin bei 1,3 gekappt.
                child: MediaQuery.withClampedTextScaling(
                  maxScaleFactor: RestTimerBar.valuesTextScaleLimit,
                  child: AnimatedBuilder(
                    animation: controller,
                    builder: (context, _) => _content(context),
                  ),
                ),
              ),
              Positioned.fill(child: _ExpiryFlash(animation: _flash)),
            ],
          ),
        ),
      ),
    );
  }

  /// Der Glow liegt im Fenster, damit er dessen Palette und Stil liest.
  Widget _glow(Widget child) => widget.glow
      ? GainerGlow(borderRadius: _windowRadius, child: child)
      : child;

  Widget _content(BuildContext context) {
    final controller = widget.controller;
    final next = widget.nextSet;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Die Skala wiederholt nur die Restzeit; VoiceOver liest den
        // Countdown in der Mitte.
        ExcludeSemantics(
          child: GainerScale(
            progress: controller.progress,
            emphasis: GainerScaleEmphasis.segmented,
            segments: restTimerSegments(controller.state.baseDurationSeconds),
            semanticsLabel: 'Restpause',
          ),
        ),
        const SizedBox(height: GainerSpacing.s),
        _buildRow(context),
        if (next != null) _NextSetLine(set: next, values: widget.nextSetValues),
      ],
    );
  }

  Widget _buildRow(BuildContext context) {
    final controller = widget.controller;
    final phase = controller.phase;
    final running = phase == RestTimerPhase.running;
    final trainingTime = _trainingTime(context, phase);
    // stop() hält nur an; beendet wird über das X.
    final toggle = RestTimerToggleButton(
      phase: phase,
      onPressed: () => running ? controller.stop() : controller.start(),
    );
    // Das X beendet die Pause samt Benachrichtigung; die Ansage sagt das.
    final close = TrainingWindowKey(
      icon: CupertinoIcons.xmark,
      semanticLabel: 'Pause beenden',
      onPressed: () => controller.close(),
    );
    // Verlängern mit einem Tipp, ohne das Training zu verlassen. Abgelaufen
    // wirkt es nicht mehr, und „Pause vorbei“ braucht den Platz.
    final canAdjust =
        phase == RestTimerPhase.running || phase == RestTimerPhase.paused;
    final left = widget.trainingTimeSide == RestTimerTrainingTimeSide.left;
    return Row(
      children: [
        if (trainingTime != null && left) ...[
          trainingTime,
          const SizedBox(width: GainerSpacing.xs),
        ],
        toggle,
        const SizedBox(width: GainerSpacing.s),
        Expanded(child: _countdown(context, phase)),
        if (trainingTime != null && !left) ...[
          const SizedBox(width: GainerSpacing.xs),
          trainingTime,
        ],
        const SizedBox(width: GainerSpacing.xs),
        if (canAdjust) ...[
          TrainingWindowKey(
            key: const ValueKey('rest-timer-bar-extend'),
            label: '+15 s',
            width: _extendWidth,
            semanticLabel: '15 Sekunden mehr',
            onPressed: () {
              unawaited(GainerHaptics.selection());
              unawaited(controller.adjust(restTimerAdjustStepSeconds));
            },
          ),
          // Abstand, damit sich die Tap-Flächen von „+15 s“ und X nicht
          // berühren.
          const SizedBox(width: GainerSpacing.xs),
        ],
        close,
      ],
    );
  }

  Widget? _trainingTime(BuildContext context, RestTimerPhase phase) {
    final startedAt = widget.trainingStartedAtUtc;
    if (startedAt == null || phase != RestTimerPhase.ready) return null;
    final colors = GainerDesign.colorsOf(context);
    return Text(
      formatElapsed(
        widget.controller.now.toUtc().difference(startedAt.toUtc()),
      ),
      style: GainerTypography.timer.copyWith(color: colors.secondaryText),
    );
  }

  /// Benannte Restzeit: Kennung über der Anzeige. Abgelaufen steht der
  /// Zustand als Kennung da, nicht nur als Farbe.
  Widget _countdown(BuildContext context, RestTimerPhase phase) {
    final controller = widget.controller;
    final countdownText = formatRestTimerCountdown(controller.remainingSeconds);
    final total = formatRestTimerCountdown(
      controller.state.baseDurationSeconds,
    );
    final kennung = switch (phase) {
      RestTimerPhase.expired => 'Pause vorbei',
      RestTimerPhase.paused => 'Angehalten',
      RestTimerPhase.running => 'Pause · von $total',
      RestTimerPhase.ready => 'Pause',
    };
    final semanticLabel = switch (phase) {
      RestTimerPhase.expired => '$restTimerExpiredText, Timer öffnen',
      RestTimerPhase.paused =>
        'Pausentimer angehalten bei $countdownText, Timer öffnen',
      RestTimerPhase.running ||
      RestTimerPhase.ready => 'Pausentimer $countdownText, Timer öffnen',
    };
    return GainerPressable(
      key: const ValueKey('rest-timer-bar-open'),
      onTap: _open,
      effect: GainerPressEffect.dim,
      semanticLabel: semanticLabel,
      child: Align(
        alignment: AlignmentDirectional.centerStart,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: AlignmentDirectional.centerStart,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              GainerKennung(kennung),
              GainerReadout(
                value: countdownText,
                size: GainerReadoutSize.xl,
                semanticsLabel: countdownText,
                animate: false,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

const _windowRadius = BorderRadius.all(Radius.circular(GainerRadii.window));

/// Breite von „+15 s“: fest, damit die Restzeit auch auf 320 pt Platz hat.
const _extendWidth = 64.0;

/// Einmalige Umkehrung beim Ablauf: Signal deckt die Leiste und blendet
/// zurück.
class _ExpiryFlash extends StatelessWidget {
  const _ExpiryFlash({required this.animation});

  final Animation<double> animation;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    return IgnorePointer(
      child: ExcludeSemantics(
        child: AnimatedBuilder(
          animation: animation,
          builder: (context, _) => animation.value <= 0
              ? const SizedBox.shrink()
              : Opacity(
                  opacity: animation.value,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: colors.signal,
                      borderRadius: BorderRadius.circular(GainerRadii.window),
                    ),
                  ),
                ),
        ),
      ),
    );
  }
}

/// „ALS NÄCHSTES · Bankdrücken · Satz 3 · 75 kg × 8“ unter einer Haarlinie.
/// Ab Textgröße 1,3 entfallen die Werte, damit der Name lesbar bleibt.
class _NextSetLine extends StatelessWidget {
  const _NextSetLine({required this.set, required this.values});

  final String set;
  final String? values;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final large =
        MediaQuery.textScalerOf(context).scale(1) >=
        RestTimerBar.valuesTextScaleLimit;
    final shown = values;
    final text = [set, if (!large && shown != null) shown].join(' · ');
    return Padding(
      padding: const EdgeInsets.only(top: GainerSpacing.s),
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: Border(top: BorderSide(color: colors.separator)),
        ),
        child: Padding(
          padding: const EdgeInsets.only(top: GainerSpacing.s),
          child: Semantics(
            label: 'Als Nächstes: ${text.replaceAll(' · ', ', ')}',
            excludeSemantics: true,
            child: Wrap(
              spacing: GainerSpacing.xs,
              runSpacing: 2,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                const GainerKennung('Als Nächstes'),
                Text(
                  text,
                  style: GainerTypography.meta.copyWith(
                    color: colors.primaryText,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
