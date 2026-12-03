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

/// Nächster offener Satz für „ALS NÄCHSTES“ in der Pausenleiste.
@immutable
final class RestTimerNextSet {
  const RestTimerNextSet({required this.name, this.values, this.spokenValues});

  /// Übung und Satz, etwa „Kniebeuge · Satz 2“.
  final String name;

  /// Gewicht und Wiederholungen, etwa „95 kg × 8“; ohne Werte null.
  final String? values;

  /// [values] für VoiceOver, etwa „95 Kilogramm mal 8“.
  final String? spokenValues;
}

/// Pausenleiste im Anzeigefenster (Spec 9.3, Punkt 7; R5 E #5), schwebend am
/// unteren Rand des Trainings:
/// - oben die Segmentskala (eine Zelle je 30 s) mit Signalfüllung, Zeiger
///   und in Mitternacht dunkel dem Verlauf
/// - darunter zwei Fokuszahlen: links der Kicker „PAUSE · VON 3:00“
///   (angehalten „ANGEHALTEN“, abgelaufen „PAUSE VORBEI“) über der Restzeit
///   als Anzeige ohne Animation, rechts „ALS NÄCHSTES“ über Übung und Satz
///   ([next]) in `headline` und „95 kg × 8“ in `readoutS`
/// - unten Anhalten/Fortsetzen als neutrale Fenstertaste, „−15 s“, „+15 s“
///   und ✕ „Pause beenden“
///
/// Ab Textgröße 1,3 steht „Als Nächstes · Kniebeuge · Satz 2“ als Zeile
/// unter der Restzeit, ohne Gewicht und Wiederholungen. Texte und
/// Beschriftungen wachsen bis zum 1,5-fachen ([maxTextScale]); die Restzeit
/// ist eine Anzeige und bei 1,3 gekappt. Passen die Tasten nicht mehr in
/// eine Reihe, stehen „−15 s“ und „+15 s“ in einer eigenen Reihe darunter.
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
    this.next,
    this.glow = false,
    super.key,
  });

  final RestTimerController controller;

  /// Startzeit des Trainings. Ohne Wert zeigt die Leiste keine Trainingszeit.
  final DateTime? trainingStartedAtUtc;

  /// Ob die Trainingszeit links oder rechts neben dem Countdown steht.
  final RestTimerTrainingTimeSide trainingTimeSide;

  /// Nächster offener Satz; ohne Wert entfällt „ALS NÄCHSTES“.
  final RestTimerNextSet? next;

  /// Glow im Fenster (R5 C.5, nur Mitternacht dunkel): Läuft die Pause im
  /// Training, trägt die Leiste den einen Glow des Screens statt der
  /// Übungskarte.
  final bool glow;

  /// Ab dieser Textgröße steht „ALS NÄCHSTES“ als Zeile unter der Restzeit,
  /// ohne Gewicht und Wiederholungen.
  static const valuesTextScaleLimit = 1.3;

  /// Bis zu dieser Textgröße wachsen Kennungen, „Als Nächstes“ und die
  /// Beschriftungen „−15 s“ und „+15 s“ mit.
  static const maxTextScale = 1.5;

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
                // Texte wachsen bis 1,5 mit; die Restzeit ist eine Anzeige
                // und kappt sich selbst bei 1,3.
                child: MediaQuery.withClampedTextScaling(
                  maxScaleFactor: RestTimerBar.maxTextScale,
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
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Die Skala wiederholt nur die Restzeit; VoiceOver liest den
        // Countdown.
        ExcludeSemantics(
          child: GainerScale(
            progress: controller.progress,
            emphasis: GainerScaleEmphasis.segmented,
            segments: restTimerSegments(controller.state.baseDurationSeconds),
            semanticsLabel: 'Restpause',
          ),
        ),
        const SizedBox(height: GainerSpacing.s),
        _focus(context),
        const SizedBox(height: GainerSpacing.s),
        _controls(context),
      ],
    );
  }

  /// Die Fokuszahlen: Restzeit und, bis Textgröße 1,3, „Als Nächstes“
  /// daneben; darüber steht „Als Nächstes“ als Zeile unter der Restzeit.
  Widget _focus(BuildContext context) {
    final countdown = _countdown(context, widget.controller.phase);
    final next = widget.next;
    if (next == null) return countdown;
    final stacked =
        MediaQuery.textScalerOf(context).scale(1) >=
        RestTimerBar.valuesTextScaleLimit;
    if (stacked) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          countdown,
          const SizedBox(height: GainerSpacing.xs),
          _NextSetLine(next: next),
        ],
      );
    }
    return LayoutBuilder(
      builder: (context, constraints) => Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Die Restzeit behält ihre Breite und schrumpft erst, wenn sie
          // mehr als die Hälfte bräuchte.
          ConstrainedBox(
            constraints: BoxConstraints(maxWidth: constraints.maxWidth / 2),
            child: countdown,
          ),
          const SizedBox(width: GainerSpacing.m),
          Expanded(child: _NextSetFocus(next: next)),
        ],
      ),
    );
  }

  /// Anhalten/Fortsetzen links, „−15 s“, „+15 s“ und ✕ rechts. Passen sie
  /// nicht in eine Reihe (große Schrift, 320 pt), stehen „−15 s“ und
  /// „+15 s“ halbe-halbe in einer zweiten Reihe darunter.
  Widget _controls(BuildContext context) {
    final controller = widget.controller;
    final phase = controller.phase;
    final running = phase == RestTimerPhase.running;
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
    // Kürzen und verlängern mit einem Tipp, ohne das Training zu verlassen.
    // Abgelaufen wirkt beides nicht mehr.
    final canAdjust =
        phase == RestTimerPhase.running || phase == RestTimerPhase.paused;
    if (!canAdjust) return _plainControls(context, phase, toggle, close);
    final width = _adjustKeyWidth(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final oneRow =
            2 * GainerSizes.windowKey + 2 * width + 3 * GainerSpacing.xs;
        if (oneRow <= constraints.maxWidth) {
          return Row(
            children: [
              toggle,
              const Spacer(),
              ..._adjustKeys(controller, width: width),
              const SizedBox(width: GainerSpacing.xs),
              close,
            ],
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(children: [toggle, const Spacer(), close]),
            const SizedBox(height: GainerSpacing.xs),
            _adjustRow(controller),
          ],
        );
      },
    );
  }

  /// „−15 s“ und „+15 s“ halbe-halbe in einer eigenen Reihe.
  Widget _adjustRow(RestTimerController controller) {
    final keys = _adjustKeys(controller);
    return Row(
      children: [
        Expanded(child: keys.first),
        const SizedBox(width: GainerSpacing.xs),
        Expanded(child: keys.last),
      ],
    );
  }

  /// Ohne Anpassen (bereit oder abgelaufen): Anhalten/Fortsetzen, die
  /// Trainingszeit und ✕.
  Widget _plainControls(
    BuildContext context,
    RestTimerPhase phase,
    Widget toggle,
    Widget close,
  ) {
    final trainingTime = _trainingTime(context, phase);
    final left = widget.trainingTimeSide == RestTimerTrainingTimeSide.left;
    return Row(
      children: [
        if (trainingTime != null && left) ...[
          trainingTime,
          const SizedBox(width: GainerSpacing.xs),
        ],
        toggle,
        const Spacer(),
        if (trainingTime != null && !left) ...[
          trainingTime,
          const SizedBox(width: GainerSpacing.xs),
        ],
        close,
      ],
    );
  }

  /// Breite von „−15 s“ und „+15 s“: die breitere Beschriftung bei der
  /// aktuellen Textgröße plus Innenabstand, mindestens [_adjustMinWidth].
  /// Beide Tasten sind gleich breit, der Text schrumpft nicht.
  static double _adjustKeyWidth(BuildContext context) {
    final scaler = MediaQuery.textScalerOf(context);
    final style = GainerTypography.button.copyWith(
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    double labelWidth(String text) {
      final painter = TextPainter(
        text: TextSpan(text: text, style: style),
        textScaler: scaler,
        textDirection: TextDirection.ltr,
        maxLines: 1,
      )..layout();
      final width = painter.width;
      painter.dispose();
      return width;
    }

    final label = math.max(labelWidth(_shortenLabel), labelWidth(_extendLabel));
    return math.max(_adjustMinWidth, (label + 2 * GainerSpacing.s).ceil() + 1);
  }

  /// „−15 s“ und „+15 s“ wie im Pausentimer-Sheet, gleiche Tastenform und
  /// gleiche Breite ([width]; ohne Wert füllt die Taste ihren Platz). Unter
  /// 0 geht die Pause nicht: Der Controller lässt sie dann ablaufen.
  List<Widget> _adjustKeys(RestTimerController controller, {double? width}) {
    TrainingWindowKey key(String id, String label, String spoken, int delta) =>
        TrainingWindowKey(
          key: ValueKey('rest-timer-bar-$id'),
          label: label,
          width: width,
          expand: width == null,
          semanticLabel: spoken,
          onPressed: () {
            unawaited(GainerHaptics.selection());
            unawaited(controller.adjust(delta));
          },
        );
    return [
      key(
        'shorten',
        _shortenLabel,
        '15 Sekunden weniger',
        -restTimerAdjustStepSeconds,
      ),
      if (width != null) const SizedBox(width: GainerSpacing.xs),
      key(
        'extend',
        _extendLabel,
        '15 Sekunden mehr',
        restTimerAdjustStepSeconds,
      ),
    ];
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

  /// Benannte Restzeit: Kicker über der Anzeige (R5 D.3). Abgelaufen steht
  /// der Zustand als Kennung da, nicht nur als Farbe.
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
              GainerKennung(kennung, kicker: true),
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

/// Mindestbreite von „−15 s“ und „+15 s“.
const _adjustMinWidth = 64.0;

const _shortenLabel = '−15 s';
const _extendLabel = '+15 s';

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

/// Gesprochene Fassung von „Als Nächstes“: „Als Nächstes: Kniebeuge, Satz 2,
/// 95 Kilogramm mal 8“; ohne [values] nur Übung und Satz.
String _spokenNext(RestTimerNextSet next, {required bool values}) {
  final spoken = next.spokenValues ?? next.values;
  return [
    'Als Nächstes: ${next.name.replaceAll(' · ', ', ')}',
    if (values && spoken != null) spoken,
  ].join(', ');
}

/// Zahlen in „95 kg × 8“.
final _number = RegExp(r'[0-9][0-9.,]*');

/// „95 kg × 8“ als Anzeige: Zahlen in `readoutS` (Geist Mono 600), Einheit
/// und Malzeichen in Geist 500, damit zwischen ihnen keine Mono-Lücken
/// stehen.
TextSpan _valuesSpan(String values, Color color) {
  final mono = GainerTypography.readoutS.copyWith(color: color);
  final sans = GainerTypography.readoutS.copyWith(
    color: color,
    fontFamily: GainerTypography.headline.fontFamily,
    fontWeight: FontWeight.w500,
  );
  final spans = <TextSpan>[];
  var start = 0;
  for (final match in _number.allMatches(values)) {
    if (match.start > start) {
      spans.add(
        TextSpan(text: values.substring(start, match.start), style: sans),
      );
    }
    spans.add(TextSpan(text: match.group(0), style: mono));
    start = match.end;
  }
  if (start < values.length) {
    spans.add(TextSpan(text: values.substring(start), style: sans));
  }
  return TextSpan(children: spans);
}

/// Zweite Fokuszahl neben der Restzeit (R5 E #5): Kennung „ALS NÄCHSTES“,
/// darunter Übung und Satz in `headline` und die Werte in `readoutS`.
/// VoiceOver liest alles als ein Element.
class _NextSetFocus extends StatelessWidget {
  const _NextSetFocus({required this.next});

  final RestTimerNextSet next;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final values = next.values;
    return Semantics(
      key: const ValueKey('rest-timer-next'),
      label: _spokenNext(next, values: true),
      excludeSemantics: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const GainerKennung('Als Nächstes'),
          const SizedBox(height: 2),
          Text(
            next.name,
            style: GainerTypography.headline.copyWith(
              color: colors.primaryText,
            ),
          ),
          if (values != null)
            Text.rich(_valuesSpan(values, colors.primaryText)),
        ],
      ),
    );
  }
}

/// „ALS NÄCHSTES · Bankdrücken · Satz 3“ als Zeile unter der Restzeit ab
/// Textgröße 1,3, ohne Werte, damit der Name lesbar bleibt.
class _NextSetLine extends StatelessWidget {
  const _NextSetLine({required this.next});

  final RestTimerNextSet next;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    return Semantics(
      key: const ValueKey('rest-timer-next'),
      label: _spokenNext(next, values: false),
      excludeSemantics: true,
      child: Wrap(
        spacing: GainerSpacing.xs,
        runSpacing: 2,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          const GainerKennung('Als Nächstes'),
          Text(
            next.name,
            style: GainerTypography.meta.copyWith(
              color: colors.primaryText,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}
