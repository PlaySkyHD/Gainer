import 'package:flutter/cupertino.dart';
import 'package:flutter/semantics.dart';

import '../theme.dart';
import 'gainer_haptics.dart';

/// Art der Rückmeldung, solange ein Finger auf einer tippbaren Fläche liegt.
enum GainerPressEffect {
  /// Grauer Hintergrund wie bei iOS-Tabellenzellen; für Zeilen.
  highlight,

  /// Inhalt wird blasser wie bei `CupertinoButton`; für Buttons ohne eigene Fläche.
  dim,

  /// Fläche gibt leicht nach (Kacheln). Bei reduzierter Bewegung wie [dim].
  scale,
}

/// Gemeinsame Werte für Druck-Feedback. `CupertinoButton` (Pillen- und
/// Toolbar-Buttons) blendet mit derselben Deckkraft ab.
abstract final class GainerPressFeedback {
  static const double pressedOpacity = 0.4;
  static const double pressedScale = 0.96;

  /// Kleinste Trefferfläche nach den Human Interface Guidelines.
  static const double minTouchTarget = 44;

  /// Hineindrücken einer Kachel. Hervorhebung und Abblenden erscheinen sofort.
  static const Duration pressIn = Duration(milliseconds: 100);

  /// Ausblenden nach dem Loslassen; macht auch kurze Taps sichtbar.
  static const Duration release = Duration(milliseconds: 200);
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

  /// Rundung der Hervorhebung, etwa für eine Kachel mit eigener Fläche.
  final BorderRadius borderRadius;

  @override
  State<GainerPressable> createState() => _GainerPressableState();
}

class _GainerPressableState extends State<GainerPressable>
    with SingleTickerProviderStateMixin {
  late final AnimationController _press = AnimationController(vsync: this);

  bool get _enabled => widget.onTap != null || widget.onLongPress != null;

  bool _reduceMotion(BuildContext context) =>
      MediaQuery.maybeDisableAnimationsOf(context) ?? false;

  GainerPressEffect _effect(BuildContext context) =>
      widget.effect == GainerPressEffect.scale && _reduceMotion(context)
      ? GainerPressEffect.dim
      : widget.effect;

  void _down(TapDownDetails _) {
    if (_effect(context) == GainerPressEffect.scale) {
      _press.animateTo(
        1,
        duration: GainerPressFeedback.pressIn,
        curve: Curves.easeOut,
      );
    } else {
      _press.value = 1;
    }
  }

  void _up() {
    // Farbe und Deckkraft dürfen auch bei reduzierter Bewegung ausblenden,
    // sonst bliebe ein kurzer Tap ohne sichtbare Rückmeldung.
    _press.animateTo(
      0,
      duration: GainerPressFeedback.release,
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
      // Inaktiv: ein gedimmter Button für VoiceOver, falls benannt.
      final label = widget.semanticLabel;
      if (label == null) return widget.child;
      return Semantics(
        button: true,
        enabled: false,
        selected: widget.selected,
        tooltip: widget.tooltip,
        label: label,
        hint: widget.semanticHint,
        excludeSemantics: true,
        child: widget.child,
      );
    }
    final colors = GainerDesign.colorsOf(context);
    final effect = _effect(context);
    final feedback = AnimatedBuilder(
      animation: _press,
      child: widget.child,
      builder: (context, child) {
        final t = _press.value;
        return switch (effect) {
          GainerPressEffect.highlight => DecoratedBox(
            decoration: BoxDecoration(
              color: colors.highlight.withValues(alpha: t),
              borderRadius: widget.borderRadius,
            ),
            child: child,
          ),
          GainerPressEffect.dim => Opacity(
            opacity: 1 - (1 - GainerPressFeedback.pressedOpacity) * t,
            child: child,
          ),
          GainerPressEffect.scale => Transform.scale(
            scale: 1 - (1 - GainerPressFeedback.pressedScale) * t,
            child: child,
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
      onTapDown: tapOnly ? _down : null,
      onTapUp: tapOnly ? (_) => _up() : null,
      onTapCancel: tapOnly ? _up : null,
      onTap: widget.onTap,
      onLongPressDown: longOnly ? (_) => _press.value = 1 : null,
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
