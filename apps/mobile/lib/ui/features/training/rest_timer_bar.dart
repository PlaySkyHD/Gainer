import 'dart:async';

import 'package:flutter/cupertino.dart';

import '../../../domain/models/timer/rest_timer_state.dart';
import '../../core/components/components.dart';
import '../../core/theme.dart';
import 'rest_timer_controller.dart';
import 'rest_timer_format.dart';
import 'rest_timer_sheet.dart';
import 'rest_timer_toggle_button.dart';
import 'training_format.dart';

/// Anzeige und Ansage, sobald die Pause abgelaufen ist.
const restTimerExpiredText = 'Pause vorbei';

/// Seite der Trainingszeit in der Leiste, solange kein Pausentimer aktiv ist.
enum RestTimerTrainingTimeSide { left, right }

/// Kompakte Pausenleiste am unteren Rand des Trainings. Antippen oder
/// Hochziehen öffnet [showRestTimerSheet]. Die Leiste ist nur Widget: Platzierung
/// über der Zahlentastatur übernimmt der Workout-Screen.
class RestTimerBar extends StatefulWidget {
  const RestTimerBar({
    required this.controller,
    this.trainingStartedAtUtc,
    this.trainingTimeSide = RestTimerTrainingTimeSide.left,
    super.key,
  });

  final RestTimerController controller;

  /// Startzeit des Trainings. Ohne Wert zeigt die Leiste keine Trainingszeit.
  final DateTime? trainingStartedAtUtc;

  /// Ob die Trainingszeit links oder rechts neben dem Countdown steht.
  final RestTimerTrainingTimeSide trainingTimeSide;

  @override
  State<RestTimerBar> createState() => _RestTimerBarState();
}

class _RestTimerBarState extends State<RestTimerBar> {
  Timer? _clockTicker;
  late RestTimerPhase _phase;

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
    super.dispose();
  }

  /// Läuft die Pause ab, sagt VoiceOver es an; die Haptik kommt vom Controller.
  void _onTimerChanged() {
    final phase = widget.controller.phase;
    if (phase == _phase) return;
    _phase = phase;
    if (phase == RestTimerPhase.expired && mounted) {
      gainerAnnounce(context, restTimerExpiredText);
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
    final colors = GainerDesign.colorsOf(context);
    final controller = widget.controller;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      // VoiceOver öffnet über den benannten Countdown in der Mitte.
      excludeFromSemantics: true,
      onTap: _open,
      onVerticalDragEnd: (details) {
        if ((details.primaryVelocity ?? 0) < -200) _open();
      },
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: colors.surface,
          borderRadius: const BorderRadius.vertical(
            top: Radius.circular(GainerRadii.card),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            GainerSpacing.m,
            GainerSpacing.xs,
            GainerSpacing.m,
            GainerSpacing.s,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 36,
                height: 5,
                decoration: BoxDecoration(
                  color: colors.separator,
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
              const SizedBox(height: GainerSpacing.xs),
              AnimatedBuilder(
                animation: controller,
                builder: (context, _) => _buildRow(context),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildRow(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final controller = widget.controller;
    final phase = controller.phase;
    final running = phase == RestTimerPhase.running;
    final startedAt = widget.trainingStartedAtUtc;
    final trainingTime = startedAt != null && phase == RestTimerPhase.ready
        ? Text(
            formatElapsed(controller.now.toUtc().difference(startedAt.toUtc())),
            style: GainerTypography.timer.copyWith(color: colors.secondaryText),
          )
        : null;
    // stop() hält nur an; beendet wird über das X.
    final toggle = RestTimerToggleButton(
      phase: phase,
      onPressed: () => running ? controller.stop() : controller.start(),
    );
    final expired = phase == RestTimerPhase.expired;
    final countdownText = formatRestTimerCountdown(controller.remainingSeconds);
    // Abgelaufen steht der Zustand als Text da, nicht nur als Farbe.
    final countdown = GainerPressable(
      key: const ValueKey('rest-timer-bar-open'),
      onTap: _open,
      effect: GainerPressEffect.dim,
      semanticLabel: expired
          ? '$restTimerExpiredText, Timer öffnen'
          : phase == RestTimerPhase.paused
          ? 'Pausentimer angehalten bei $countdownText, Timer öffnen'
          : 'Pausentimer $countdownText, Timer öffnen',
      child: Center(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Benennt die Zahl, damit sie nicht mit der Trainingszeit
              // verwechselt wird; angehalten steht der Zustand als Wort da.
              if (!expired)
                ExcludeSemantics(
                  child: Text(
                    phase == RestTimerPhase.paused ? 'Angehalten' : 'Pause',
                    style: GainerTypography.caption.copyWith(
                      color: colors.secondaryText,
                    ),
                  ),
                ),
              Text(
                expired ? restTimerExpiredText : countdownText,
                textAlign: TextAlign.center,
                style: GainerTypography.timer.copyWith(
                  fontSize: expired ? 20 : 24,
                  color: expired ? colors.accent : colors.primaryText,
                ),
              ),
            ],
          ),
        ),
      ),
    );
    // Das X beendet die Pause samt Benachrichtigung; die Ansage sagt das.
    final close = GainerToolbarButton(
      icon: CupertinoIcons.xmark,
      semanticLabel: 'Pause beenden',
      onPressed: () => controller.close(),
    );
    // Verlängern mit einem Tipp, ohne das Training zu verlassen. Abgelaufen
    // wirkt es nicht mehr, und „Pause vorbei“ braucht den Platz.
    final canAdjust =
        phase == RestTimerPhase.running || phase == RestTimerPhase.paused;
    final leading =
        trainingTime != null &&
            widget.trainingTimeSide == RestTimerTrainingTimeSide.left
        ? trainingTime
        : null;
    final trailing =
        trainingTime != null &&
            widget.trainingTimeSide == RestTimerTrainingTimeSide.right
        ? trainingTime
        : null;
    return Row(
      children: [
        if (leading != null) ...[
          leading,
          const SizedBox(width: GainerSpacing.xs),
        ],
        toggle,
        Expanded(child: countdown),
        if (trailing != null) ...[
          const SizedBox(width: GainerSpacing.xs),
          trailing,
        ],
        if (canAdjust) ...[
          _ExtendButton(
            onPressed: () {
              unawaited(GainerHaptics.selection());
              unawaited(controller.adjust(restTimerAdjustStepSeconds));
            },
          ),
          // Abstand, damit sich die Tap-Flächen von „+15 s“ und X nicht
          // berühren.
          const SizedBox(width: GainerSpacing.s),
        ] else
          const SizedBox(width: GainerSpacing.xs),
        close,
      ],
    );
  }
}

/// „+15 s“ in der Leiste: verlängert die laufende oder angehaltene Pause.
class _ExtendButton extends StatelessWidget {
  const _ExtendButton({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    return Semantics(
      button: true,
      label: '15 Sekunden mehr',
      excludeSemantics: true,
      child: CupertinoButton(
        key: const ValueKey('rest-timer-bar-extend'),
        padding: EdgeInsets.zero,
        minimumSize: const Size.square(44),
        onPressed: onPressed,
        child: SizedBox(
          width: 52,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              '+15 s',
              maxLines: 1,
              style: GainerTypography.body.copyWith(
                color: colors.accent,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
