import 'package:flutter/cupertino.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/semantics.dart';

import '../theme.dart';
import 'gainer_haptics.dart';

/// Art der Rückmeldung, solange ein Finger auf einer tippbaren Fläche liegt
/// (Spec 6.1, Abschnitt 7).
enum GainerPressEffect {
  /// Zeile, Panel oder Kachel: Die Fläche wird `highlight`, der Inhalt
  /// bleibt. Wirkt auch über einer deckenden Fläche (Panel, Kachel).
  highlight,

  /// Inhalt wird blasser wie bei `CupertinoButton`; für Bedienelemente ohne
  /// eigene Fläche.
  dim,

  /// Veraltet (Graphit): entfällt in Paket Z. Ersatz: [highlight]. Kacheln
  /// geben nicht mehr nach; der Wert verhält sich wie [highlight].
  scale,

  /// Taste: Fläche [GainerPressable.fill] in 80 ms 8 % zum Druckschatten
  /// (`pressShade`) und 1 pt nach unten, zurück in 120 ms. Bei reduzierter
  /// Bewegung nur die Farbe.
  press,
}

/// Gemeinsame Werte für Druck-Feedback.
abstract final class GainerPressFeedback {
  /// Deckkraft von [GainerPressEffect.dim].
  static const double pressedOpacity = 0.4;

  /// Veraltet (Graphit): entfällt in Paket Z. Kacheln geben nicht mehr nach.
  static const double pressedScale = 0.96;

  /// Kleinste Trefferfläche nach den Human Interface Guidelines.
  static const double minTouchTarget = 44;

  /// Taste, Zeile und Panel: Druck in 80 ms.
  static const Duration pressIn = Duration(milliseconds: 80);

  /// Taste, Zeile und Panel: zurück in 120 ms.
  static const Duration pressOut = Duration(milliseconds: 120);

  /// Ausblenden von [GainerPressEffect.dim] nach dem Loslassen; macht auch
  /// kurze Taps sichtbar.
  static const Duration release = Duration(milliseconds: 200);

  /// Anteil des Druckschattens an der gedrückten Fläche einer Taste.
  static const double pressShadeAmount = 0.08;

  /// Versatz einer gedrückten Taste nach unten.
  static const double pressOffset = 1;

  /// Fläche einer Taste beim Druckanteil [pressed] (0 bis 1):
  /// `Color.lerp(fill, pressShade, 0.08)` bei vollem Druck.
  static Color pressedFill(Color fill, Color pressShade, double pressed) =>
      pressed <= 0
      ? fill
      : Color.lerp(fill, pressShade, pressShadeAmount * pressed)!;

  /// Druckschatten über einer deckenden Fläche, die selbst überblendet
  /// (etwa ein Chip beim Wechsel der Auswahl): `pressShade` zu 8 % über der
  /// Fläche ergibt dieselbe Farbe wie [pressedFill]. Er liegt unter dem
  /// Inhalt, Text und Symbole bleiben.
  static Color pressedOverlay(Color pressShade, double pressed) =>
      pressShade.withValues(alpha: pressShadeAmount * pressed.clamp(0, 1));

  /// Versatz einer Taste beim Druckanteil [pressed]; bei reduzierter
  /// Bewegung keiner.
  static Offset pressedOffset(BuildContext context, double pressed) =>
      (MediaQuery.maybeDisableAnimationsOf(context) ?? false)
      ? Offset.zero
      : Offset(0, pressOffset * pressed);
}

/// Gemeinsame tippbare Fläche für alles, was kein `CupertinoButton` ist:
/// Zeilen, Karten, Kacheln, Tabs, Timer-Leisten.
///
/// - Reagiert beim Aufsetzen des Fingers, nicht erst beim Loslassen. Gleitet
///   der Finger weg oder beginnt ein Scrollen, verschwindet die Rückmeldung
///   ohne Aktion.
/// - Ist für VoiceOver ein Button. Mit [semanticLabel] ersetzt das Label den
///   vorgelesenen Inhalt.
/// - Langes Drücken gibt leichte Haptik und ist für VoiceOver als eigene
///   Aktion [longPressLabel] erreichbar (Standard „Optionen“).
/// - Die Trefferfläche ist mindestens [minSize] × [minSize] pt groß.
///
/// Ohne [onTap] und [onLongPress] ist sie inaktiv und zeigt kein Feedback;
/// mit [semanticLabel] bleibt sie dann ein deaktivierter Button.
class GainerPressable extends StatefulWidget {
  const GainerPressable({
    required this.child,
    required this.onTap,
    this.onLongPress,
    this.semanticLabel,
    this.semanticHint,
    this.selected,
    this.tooltip,
    this.longPressLabel = 'Optionen',
    this.minSize = GainerPressFeedback.minTouchTarget,
    this.effect = GainerPressEffect.highlight,
    this.borderRadius = BorderRadius.zero,
    this.fill,
    this.border,
    super.key,
  });

  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;

  /// Ersetzt für VoiceOver den Inhalt, etwa bei reinen Icons.
  final String? semanticLabel;

  /// VoiceOver-Hinweis, etwa der Grund einer Einschränkung.
  final String? semanticHint;

  /// Auswahlzustand für Tabs und Auswahllisten; null heißt keine Auswahl.
  final bool? selected;

  /// VoiceOver-Tooltip, etwa der Name eines Tabs.
  final String? tooltip;

  /// Name der VoiceOver-Aktion für [onLongPress].
  final String longPressLabel;

  /// Mindestgröße der Trefferfläche in pt; 0 schaltet sie ab.
  final double minSize;

  final GainerPressEffect effect;

  /// Rundung der Hervorhebung bzw. der Tastenfläche.
  final BorderRadius borderRadius;

  /// Fläche der Taste bei [GainerPressEffect.press]: Die Pressable zeichnet
  /// sie selbst und dunkelt sie beim Drücken ab; [child] trägt dann keine
  /// eigene Fläche. Ohne [fill] färbt der Druck die Fläche hinter dem Inhalt.
  final Color? fill;

  /// Kontur der Taste bei [GainerPressEffect.press], etwa `signalEdge` oder
  /// in HC `fieldBorder`.
  final BoxBorder? border;

  @override
  State<GainerPressable> createState() => _GainerPressableState();
}

class _GainerPressableState extends State<GainerPressable>
    with SingleTickerProviderStateMixin {
  late final AnimationController _press = AnimationController(vsync: this);

  bool get _enabled => widget.onTap != null || widget.onLongPress != null;

  GainerPressEffect get _effect => widget.effect == GainerPressEffect.scale
      ? GainerPressEffect.highlight
      : widget.effect;

  void _down() {
    if (_effect == GainerPressEffect.dim) {
      // Abblenden erscheint sofort wie bei `CupertinoButton`.
      _press.value = 1;
      return;
    }
    _press.animateTo(
      1,
      duration: GainerPressFeedback.pressIn,
      curve: Curves.easeOut,
    );
  }

  void _up() {
    // Farbe und Deckkraft dürfen auch bei reduzierter Bewegung ausblenden,
    // sonst bliebe ein kurzer Tap ohne sichtbare Rückmeldung.
    _press.animateTo(
      0,
      duration: _effect == GainerPressEffect.dim
          ? GainerPressFeedback.release
          : GainerPressFeedback.pressOut,
      curve: Curves.easeOut,
    );
  }

  void _longPress() {
    final action = widget.onLongPress;
    if (action == null) return;
    GainerHaptics.confirm();
    action();
  }

  @override
  void didUpdateWidget(GainerPressable oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_enabled) _press.value = 0;
  }

  @override
  void dispose() {
    _press.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_enabled) {
      // Inaktiv: ein gedimmter Button für VoiceOver, falls benannt. Eine
      // Taste zeigt ihre Fläche trotzdem.
      final face = _effect == GainerPressEffect.press
          ? GainerKeyFace(
              fill: widget.fill,
              border: widget.border,
              borderRadius: widget.borderRadius,
              pressed: 0,
              child: widget.child,
            )
          : widget.child;
      final label = widget.semanticLabel;
      if (label == null) return face;
      return Semantics(
        button: true,
        enabled: false,
        selected: widget.selected,
        tooltip: widget.tooltip,
        label: label,
        hint: widget.semanticHint,
        excludeSemantics: true,
        child: face,
      );
    }
    final effect = _effect;
    // `scale` stand für Panels und Kacheln: Ohne eigene Rundung folgt die
    // Hervorhebung dem Panel-Radius, sonst färbten sich die Ecken der Seite.
    final highlightRadius =
        widget.effect == GainerPressEffect.scale &&
            widget.borderRadius == BorderRadius.zero
        ? BorderRadius.circular(GainerRadii.panel)
        : widget.borderRadius;
    final feedback = AnimatedBuilder(
      animation: _press,
      child: widget.child,
      builder: (context, child) {
        final t = _press.value;
        return switch (effect) {
          GainerPressEffect.highlight ||
          GainerPressEffect.scale => GainerHighlight(
            pressed: t,
            borderRadius: highlightRadius,
            child: child!,
          ),
          GainerPressEffect.dim => Opacity(
            opacity: 1 - (1 - GainerPressFeedback.pressedOpacity) * t,
            child: child,
          ),
          GainerPressEffect.press => GainerKeyFace(
            fill: widget.fill,
            border: widget.border,
            borderRadius: widget.borderRadius,
            pressed: t,
            child: child!,
          ),
        };
      },
    );
    final tapOnly = widget.onTap != null;
    final longOnly = !tapOnly && widget.onLongPress != null;
    final gestures = GestureDetector(
      behavior: HitTestBehavior.opaque,
      // Semantik kommt unten gebündelt, damit VoiceOver das lange Drücken als
      // benannte Aktion findet.
      excludeFromSemantics: true,
      onTapDown: tapOnly ? (_) => _down() : null,
      onTapUp: tapOnly ? (_) => _up() : null,
      onTapCancel: tapOnly ? _up : null,
      onTap: widget.onTap,
      onLongPressDown: longOnly ? (_) => _down() : null,
      onLongPressCancel: longOnly ? _up : null,
      onLongPressEnd: widget.onLongPress == null ? null : (_) => _up(),
      onLongPress: widget.onLongPress == null ? null : _longPress,
      child: widget.minSize > 0
          ? ConstrainedBox(
              constraints: BoxConstraints(
                minWidth: widget.minSize,
                minHeight: widget.minSize,
              ),
              child: feedback,
            )
          : feedback,
    );
    return Semantics(
      button: true,
      selected: widget.selected,
      tooltip: widget.tooltip,
      label: widget.semanticLabel,
      hint: widget.semanticHint,
      excludeSemantics: widget.semanticLabel != null,
      onTap: widget.onTap,
      customSemanticsActions: widget.onLongPress == null
          ? null
          : {CustomSemanticsAction(label: widget.longPressLabel): _longPress},
      child: gestures,
    );
  }
}

/// Hervorhebung einer gedrückten Zeile, eines Panels oder einer Kachel:
/// Die Fläche wird `highlight`, Text und Symbole bleiben.
///
/// Gezeichnet wird über dem Inhalt mit `lighten` (dunkle Paletten) bzw.
/// `darken` (hell): Alles, was dunkler bzw. heller als `highlight` ist,
/// also die Fläche, nimmt `highlight` an; Text und Symbole liegen jenseits
/// davon und bleiben unverändert. So wirkt die Hervorhebung auch über einer
/// deckenden Fläche.
class GainerHighlight extends StatelessWidget {
  const GainerHighlight({
    required this.pressed,
    required this.child,
    this.borderRadius = BorderRadius.zero,
    super.key,
  });

  /// Druckanteil 0 bis 1.
  final double pressed;
  final BorderRadius borderRadius;
  final Widget child;

  /// Mischmodus für eine Palette: `highlight` heller als das Panel heißt
  /// aufhellen, sonst abdunkeln.
  static BlendMode blendModeOf(GainerColors colors) =>
      colors.highlight.computeLuminance() > colors.surface.computeLuminance()
      ? BlendMode.lighten
      : BlendMode.darken;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    return DecoratedBox(
      position: DecorationPosition.foreground,
      decoration: BoxDecoration(
        color: colors.highlight.withValues(alpha: pressed.clamp(0, 1)),
        backgroundBlendMode: blendModeOf(colors),
        borderRadius: borderRadius,
      ),
      child: child,
    );
  }
}

/// Fläche einer Taste mit Druckeffekt (Spec 6.1): [fill] geht beim
/// Druckanteil [pressed] bis 8 % zum Druckschatten, die Taste rückt 1 pt
/// nach unten (bei reduzierter Bewegung nicht). [border] liegt als Kontur
/// darüber.
///
/// Für Tasten, deren Gesten ein `CupertinoButton` verarbeitet, liefert
/// [GainerKeyPress] den Druckanteil.
class GainerKeyFace extends StatelessWidget {
  const GainerKeyFace({
    required this.pressed,
    required this.child,
    this.fill,
    this.border,
    this.borderRadius = BorderRadius.zero,
    super.key,
  });

  final double pressed;

  /// Fläche in Ruhe; ohne Fläche färbt der Druck den Grund hinter [child].
  final Color? fill;
  final BoxBorder? border;
  final BorderRadius borderRadius;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final rest = fill;
    final color = rest == null
        ? GainerPressFeedback.pressedOverlay(colors.pressShade, pressed)
        : GainerPressFeedback.pressedFill(rest, colors.pressShade, pressed);
    return Transform.translate(
      offset: GainerPressFeedback.pressedOffset(context, pressed),
      child: DecoratedBox(
        decoration: BoxDecoration(color: color, borderRadius: borderRadius),
        position: DecorationPosition.background,
        child: DecoratedBox(
          position: DecorationPosition.foreground,
          decoration: BoxDecoration(border: border, borderRadius: borderRadius),
          child: child,
        ),
      ),
    );
  }
}

/// Druckanteil einer Taste, deren Gesten ein anderes Widget verarbeitet,
/// etwa ein `CupertinoButton` mit `pressedOpacity: null`.
///
/// Beobachtet den Finger, ohne mit der Taste um die Geste zu konkurrieren:
/// Der Druck beginnt beim Aufsetzen, endet beim Loslassen und auch dann,
/// wenn ein Scrollen oder eine andere Geste gewinnt oder der Finger die
/// Taste verlässt. Die Aktion löst weiter nur die Taste aus.
///
/// [builder] bekommt den Druckanteil 0 bis 1 (80 ms rein, 120 ms raus),
/// etwa für [GainerPressFeedback.pressedFill] und
/// [GainerPressFeedback.pressedOffset]. Ohne [enabled] gibt es keinen Druck.
class GainerKeyPress extends StatefulWidget {
  const GainerKeyPress({
    required this.enabled,
    required this.builder,
    this.child,
    super.key,
  });

  final bool enabled;
  final ValueWidgetBuilder<double> builder;
  final Widget? child;

  @override
  State<GainerKeyPress> createState() => _GainerKeyPressState();
}

class _GainerKeyPressState extends State<GainerKeyPress>
    with SingleTickerProviderStateMixin {
  late final AnimationController _press = AnimationController(vsync: this);
  bool _down = false;

  void _set(bool down) {
    if (!mounted || _down == down) return;
    _down = down;
    _press.animateTo(
      down ? 1 : 0,
      duration: down
          ? GainerPressFeedback.pressIn
          : GainerPressFeedback.pressOut,
      curve: Curves.easeOut,
    );
  }

  /// Wie `CupertinoButton`: Gleitet der Finger über den Rand plus Spielraum,
  /// ist die Taste nicht mehr gedrückt; zurück darauf wieder.
  void _move(Offset position) {
    final box = context.findRenderObject();
    if (box is! RenderBox || !box.attached) return;
    final local = box.globalToLocal(position);
    _set(
      (Offset.zero & box.size)
          .inflate(CupertinoButton.tapMoveSlop())
          .contains(local),
    );
  }

  @override
  void didUpdateWidget(GainerKeyPress oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.enabled) {
      _down = false;
      _press.value = 0;
    }
  }

  @override
  void dispose() {
    _press.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final content = AnimatedBuilder(
      animation: _press,
      builder: (context, child) => widget.builder(context, _press.value, child),
      child: widget.child,
    );
    // Der Beobachter bleibt im Baum, damit die Taste darunter ihren Zustand
    // behält, wenn sie aktiv oder inaktiv wird.
    return RawGestureDetector(
      gestures: {
        if (widget.enabled)
          _PressObserver: GestureRecognizerFactoryWithHandlers<_PressObserver>(
            () => _PressObserver(debugOwner: this),
            (observer) => observer
              ..onDown = (() => _set(true))
              ..onMove = _move
              ..onEnd = (() => _set(false)),
          ),
      },
      child: content,
    );
  }
}

/// Nimmt an der Gestenarena teil, ohne je zu gewinnen: Beim Loslassen gibt
/// er auf, damit die Taste darunter (oder darüber) gewinnt. Gewinnt eine
/// andere Geste (Scrollen) oder bleibt er allein übrig, endet der Druck.
class _PressObserver extends OneSequenceGestureRecognizer {
  _PressObserver({super.debugOwner});

  VoidCallback? onDown;
  ValueChanged<Offset>? onMove;
  VoidCallback? onEnd;

  int? _pointer;

  @override
  bool isPointerAllowed(PointerDownEvent event) =>
      _pointer == null &&
      event.buttons == kPrimaryButton &&
      super.isPointerAllowed(event);

  @override
  void addAllowedPointer(PointerDownEvent event) {
    super.addAllowedPointer(event);
    _pointer = event.pointer;
    onDown?.call();
  }

  @override
  void handleEvent(PointerEvent event) {
    if (event.pointer != _pointer) return;
    if (event is PointerMoveEvent) {
      onMove?.call(event.position);
    } else if (event is PointerUpEvent || event is PointerCancelEvent) {
      _finish(event.pointer, giveUp: true);
    }
  }

  void _finish(int pointer, {required bool giveUp}) {
    if (_pointer != pointer) return;
    _pointer = null;
    onEnd?.call();
    // Vor dem Aufräumen der Arena aufgeben: Dann gewinnt die Taste.
    if (giveUp) resolve(GestureDisposition.rejected);
    stopTrackingPointer(pointer);
  }

  @override
  void acceptGesture(int pointer) {
    // Allein übrig: Die Taste hat aufgegeben (etwa zu weit gezogen), ihre
    // Aktion kommt nicht mehr.
    _finish(pointer, giveUp: false);
  }

  @override
  void rejectGesture(int pointer) {
    // Eine andere Geste hat gewonnen, etwa ein Scrollen.
    _finish(pointer, giveUp: false);
  }

  @override
  void didStopTrackingLastPointer(int pointer) {}

  @override
  String get debugDescription => 'press observer';
}
