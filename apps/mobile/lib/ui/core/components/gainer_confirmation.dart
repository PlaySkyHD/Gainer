import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/cupertino.dart';
import 'package:flutter/rendering.dart';

import '../theme.dart';
import 'gainer_display_window.dart';
import 'gainer_glyphs.dart';
import 'gainer_haptics.dart';
import 'gainer_pill_button.dart';
import 'gainer_sheet.dart';
import 'gainer_signal_surface.dart';

/// Lässt VoiceOver eine kurze Rückmeldung vorlesen, etwa „Kopiert“.
/// Fehler laufen mit `assertive`, damit sie laufende Ansagen unterbrechen.
Future<void> gainerAnnounce(
  BuildContext context,
  String message, {
  bool assertive = false,
}) {
  final view = View.maybeOf(context);
  if (view == null) return Future.value();
  return SemanticsService.sendAnnouncement(
    view,
    message,
    Directionality.maybeOf(context) ?? TextDirection.ltr,
    assertiveness: assertive ? Assertiveness.assertive : Assertiveness.polite,
  );
}

/// Art einer kurzen Bestätigung; bestimmt Symbol, Farbe und Haptik.
enum GainerConfirmationKind {
  /// Aktion hat gegriffen (Gespeichert, Hinzugefügt, Kopiert).
  success,

  /// Etwas wurde gelöscht oder entfernt.
  deleted,

  /// Aktion ist fehlgeschlagen.
  error,
}

/// Wie lange eine Bestätigung stehen bleibt, bevor sie ausblendet.
const gainerConfirmationDuration = Duration(milliseconds: 1600);

/// Mindestdauer einer Bestätigung mit Aktion: Zeit genug, die Taste zu
/// treffen.
const gainerConfirmationActionDuration = Duration(seconds: 5);

/// Ab dieser Textgröße steht die Aktion unter dem Text statt daneben; auf
/// schmalen Geräten schon früher, wenn sonst ein Wort umbräche.
const gainerConfirmationActionStackFrom = 1.3;

/// Bis zu dieser Textgröße wächst die Beschriftung der Aktionstaste mit;
/// darüber bliebe in der festen 36-pt-Kopftaste kein Platz (wie im
/// Sheet-Kopf).
const _actionKeyMaxTextScale = 1.3;

/// Schlüssel der Aktionstaste in der Bestätigung (Tests, Szenarien).
const gainerConfirmationActionKey = ValueKey<String>(
  'gainer-confirmation-action',
);

/// Aktion in einer Bestätigung, etwa „Rückgängig“ nach schnellem
/// Hinzufügen. [onPressed] liefert true, wenn die Aktion gegriffen hat; sie
/// greift höchstens einmal und läuft nie zweimal gleichzeitig.
@immutable
class GainerConfirmationAction {
  const GainerConfirmationAction({
    required this.label,
    required this.onPressed,
  });

  /// Beschriftung der Text-Taste, etwa „Rückgängig“.
  final String label;

  /// Führt die Aktion aus. Bei false (abgewiesen oder fehlgeschlagen) bleibt
  /// die Taste für einen weiteren Versuch stehen; den Grund meldet der
  /// Aufrufer.
  final Future<bool> Function() onPressed;
}

_GainerHudHandle? _activeHud;

/// Kurze Rückmeldung für eine abgeschlossene Aktion: spürbar (Haptik nach
/// [GainerHaptics]), für VoiceOver angesagt und oben als Kapsel im
/// Anzeigefenster sichtbar (dunkel, Radius 12, 44 hoch; Spec 6.1), die nicht
/// antippbar ist und nach [duration] von selbst verschwindet. Erfolg zeigt
/// ein Signalquadrat mit Haken, ein Fehler das Achteck. Eine neue
/// Bestätigung ersetzt eine noch sichtbare.
///
/// Liegt ein Sheet mit [GainerSheetHeader] oben, steht die Kapsel unter
/// dessen Kopf, damit sie X und „Fertig“ nicht verdeckt, gleich ob das Sheet
/// oder die Seite darunter meldet. Ein Sheet ohne solchen Kopf zeigt sie am
/// unteren Rand. Auf Seiten bleibt sie oben.
///
/// Mit `showHud: false` bleibt es bei Haptik und Ansage, etwa wenn die Zeile
/// den Zustand schon selbst zeigt (siehe `GainerCopyRow`).
///
/// Mit [action] trägt die Kapsel rechts (ab Textgröße
/// [gainerConfirmationActionStackFrom] darunter) eine tonale Text-Taste mit
/// mindestens 44 pt Trefferfläche, steht mindestens
/// [gainerConfirmationActionDuration] und blendet aus, sobald die Aktion
/// gegriffen hat; die Aktion greift höchstens einmal. Schlägt sie fehl, bleibt
/// die Taste für einen weiteren Versuch stehen, die Wartezeit beginnt neu.
/// Nur die Taste nimmt Tipps an, der Rest der Kapsel bleibt durchlässig.
/// VoiceOver hört „… Rückgängig möglich.“ und findet die Taste.
///
/// `withHaptic: false`, wenn der Tipp schon eine eigene Haptik auslöste.
Future<void> showGainerConfirmation(
  BuildContext context,
  String message, {
  GainerConfirmationKind kind = GainerConfirmationKind.success,
  Duration duration = gainerConfirmationDuration,
  bool showHud = true,
  GainerConfirmationAction? action,
  bool withHaptic = true,
}) {
  assert(action == null || showHud, 'Eine Aktion braucht die Kapsel.');
  final haptic = switch (kind) {
    _ when !withHaptic => Future<void>.value(),
    GainerConfirmationKind.success => GainerHaptics.confirm(),
    GainerConfirmationKind.deleted => GainerHaptics.delete(),
    GainerConfirmationKind.error => GainerHaptics.error(),
  };
  if (showHud) {
    _showHud(
      context,
      message: message,
      kind: kind,
      duration: action == null || duration > gainerConfirmationActionDuration
          ? duration
          : gainerConfirmationActionDuration,
      action: action,
    );
  }
  final announcement = gainerAnnounce(
    context,
    action == null ? message : '$message ${action.label} möglich.',
    assertive: kind == GainerConfirmationKind.error,
  );
  return Future.wait([haptic, announcement]).then((_) {});
}

void _showHud(
  BuildContext context, {
  required String message,
  required GainerConfirmationKind kind,
  required Duration duration,
  required GainerConfirmationAction? action,
}) {
  // Der Kontext des Root-Navigators liegt über seinem Overlay.
  final overlay =
      Overlay.maybeOf(context, rootOverlay: true) ??
      Navigator.maybeOf(context, rootNavigator: true)?.overlay;
  if (overlay == null) return;
  final placement = _placementFor(context);
  _activeHud?.remove();
  late final _GainerHudHandle handle;
  final entry = OverlayEntry(
    builder: (_) => _GainerHud(
      message: message,
      kind: kind,
      duration: duration,
      placement: placement,
      action: action,
      onDone: () => handle.remove(),
    ),
  );
  handle = _GainerHudHandle(entry);
  _activeHud = handle;
  overlay.insert(entry);
}

/// Wo die Kapsel steht: oben auf der Seite, unter einem Sheet-Kopf (globale
/// Unterkante) oder am unteren Rand eines Sheets ohne Kopf.
sealed class _HudPlacement {
  const _HudPlacement();
}

final class _HudTop extends _HudPlacement {
  const _HudTop();
}

final class _HudBelow extends _HudPlacement {
  const _HudBelow(this.y);

  final double y;
}

final class _HudBottom extends _HudPlacement {
  const _HudBottom();
}

_HudPlacement _placementFor(BuildContext context) {
  if (gainerTopSheetHeaderBottom() case final y?) return _HudBelow(y);
  // Ein Sheet ohne Kopf meldet selbst: unten statt über seinem Inhalt.
  final route = ModalRoute.of(context);
  if (route is PopupRoute && route.isCurrent) return const _HudBottom();
  return const _HudTop();
}

final class _GainerHudHandle {
  _GainerHudHandle(this.entry);

  final OverlayEntry entry;
  bool _removed = false;

  void remove() {
    if (_removed) return;
    _removed = true;
    entry
      ..remove()
      ..dispose();
    if (identical(_activeHud, this)) _activeHud = null;
  }
}

class _GainerHud extends StatefulWidget {
  const _GainerHud({
    required this.message,
    required this.kind,
    required this.duration,
    required this.placement,
    required this.action,
    required this.onDone,
  });

  final String message;
  final GainerConfirmationKind kind;
  final Duration duration;
  final _HudPlacement placement;
  final GainerConfirmationAction? action;
  final VoidCallback onDone;

  @override
  State<_GainerHud> createState() => _GainerHudState();
}

class _GainerHudState extends State<_GainerHud>
    with SingleTickerProviderStateMixin {
  late final AnimationController _visibility = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 200),
    reverseDuration: const Duration(milliseconds: 150),
  );
  late final Animation<double> _curve = CurvedAnimation(
    parent: _visibility,
    curve: Curves.easeOut,
    reverseCurve: Curves.easeOut,
  );
  Timer? _hold;

  /// Die Aktion läuft; ein weiterer Tipp bleibt so lange ohne Wirkung.
  bool _running = false;

  /// Die Aktion hat gegriffen; ein weiterer Tipp bleibt ohne Wirkung.
  bool _used = false;

  @override
  void initState() {
    super.initState();
    _visibility.forward();
    _hold = Timer(widget.duration, _dismiss);
  }

  @override
  void dispose() {
    _hold?.cancel();
    _visibility.dispose();
    super.dispose();
  }

  void _dismiss() {
    if (!mounted) return;
    _visibility.reverse().whenCompleteOrCancel(() {
      // Holt ein Tipp die Kapsel zurück ([_trigger]), bricht er das
      // Ausblenden ab; sie bleibt dann stehen.
      if (mounted && _visibility.isDismissed) widget.onDone();
    });
  }

  /// Führt die Aktion aus, nie zweimal gleichzeitig. Greift sie, blendet die
  /// Kapsel aus; sonst bleibt die Taste und die Wartezeit beginnt neu.
  Future<void> _trigger() async {
    final action = widget.action;
    if (_used || _running || action == null) return;
    _running = true;
    _hold?.cancel();
    // Ein Tipp während des Ausblendens holt die Kapsel zurück.
    _visibility.forward();
    var done = false;
    try {
      done = await action.onPressed();
    } finally {
      _running = false;
      if (mounted) _settle(done: done);
    }
  }

  void _settle({required bool done}) {
    if (!done) {
      _hold = Timer(widget.duration, _dismiss);
      return;
    }
    setState(() => _used = true);
    _dismiss();
  }

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final hasAction = widget.action != null;
    // Kapsel im Anzeigefenster: dunkel auch auf heller Seite (Spec 6.1).
    final pill = GainerDisplayWindow(
      radius: GainerRadii.panel,
      margin: EdgeInsets.zero,
      // Oben fällt der Schatten nach unten, unten nach oben.
      top: widget.placement is! _HudBottom,
      // Mit Aktion steht die Taste mit eigener Trefferfläche nah am Rand.
      padding: EdgeInsets.only(left: 14, right: hasAction ? 4 : 14),
      child: Builder(
        builder: (context) => ConstrainedBox(
          constraints: const BoxConstraints(minHeight: GainerSizes.minHit),
          child: _content(context),
        ),
      ),
    );
    final animated = AnimatedBuilder(
      animation: _curve,
      child: pill,
      builder: (context, child) {
        final t = _curve.value;
        final faded = Opacity(opacity: t, child: child);
        // Bei reduzierter Bewegung nur Einblenden, kein Größenwechsel.
        if (reduceMotion) return faded;
        return Transform.scale(scale: 0.95 + 0.05 * t, child: faded);
      },
    );
    final placed = _placed(context, animated);
    // Ohne Aktion ganz durchlässig und still (VoiceOver hört die Ansage);
    // mit Aktion nimmt nur die Taste Tipps an.
    if (!hasAction) {
      return IgnorePointer(child: ExcludeSemantics(child: placed));
    }
    return _ActionOnlyHits(child: placed);
  }

  /// Zeichen und Text; mit Aktion die Taste daneben oder darunter
  /// ([_stacks]).
  Widget _content(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final action = widget.action;
    final line = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        ExcludeSemantics(
          child: _GainerHudMark(kind: widget.kind, colors: colors),
        ),
        const SizedBox(width: 10),
        Flexible(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Text(
              widget.message,
              textAlign: action == null ? TextAlign.center : TextAlign.start,
              style: GainerTypography.headline.copyWith(
                color: colors.primaryText,
              ),
            ),
          ),
        ),
      ],
    );
    if (action == null) return line;
    final key = _ActionKey(
      label: action.label,
      onPressed: _used ? null : () => unawaited(_trigger()),
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        if (_stacks(context, constraints.maxWidth, action.label)) {
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(padding: const EdgeInsets.only(right: 10), child: line),
              Padding(
                padding: const EdgeInsets.only(right: 2, bottom: 4),
                child: Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: key,
                ),
              ),
            ],
          );
        }
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(child: line),
            const SizedBox(width: GainerSpacing.xs),
            key,
          ],
        );
      },
    );
  }

  /// Die Taste rückt unter den Text ab Textgröße
  /// [gainerConfirmationActionStackFrom] oder schon früher, wenn daneben
  /// das längste Wort der Meldung nicht mehr in eine Zeile passt (schmale
  /// Geräte); so bricht kein Wort mitten durch.
  bool _stacks(BuildContext context, double maxWidth, String label) {
    final scaler = MediaQuery.textScalerOf(context);
    if (scaler.scale(1) >= gainerConfirmationActionStackFrom) return true;
    double widthOf(String text, TextStyle style, TextScaler textScaler) {
      final painter = TextPainter(
        text: TextSpan(text: text, style: style),
        textDirection: TextDirection.ltr,
        textScaler: textScaler,
        maxLines: 1,
      )..layout();
      final width = painter.width;
      painter.dispose();
      return width;
    }

    // Kopftaste: Beschriftung mit 10 pt Innenabstand je Seite, mindestens
    // 44 pt breit; gemessen mit derselben Deckelung wie in [_ActionKey].
    final keyWidth = math.max(
      widthOf(
            label,
            GainerTypography.buttonCompact,
            scaler.clamp(maxScaleFactor: _actionKeyMaxTextScale),
          ) +
          20,
      GainerSizes.minHit,
    );
    final longestWord = widget.message
        .split(' ')
        .map((word) => widthOf(word, GainerTypography.headline, scaler))
        .fold<double>(0, math.max);
    // Zeichen 20, Abstand 10, Abstand zur Taste.
    final textWidth = maxWidth - 30 - GainerSpacing.xs - keyWidth;
    return textWidth < longestWord;
  }

  /// Stellt die Kapsel oben, unter einen Sheet-Kopf oder an den unteren Rand.
  Widget _placed(BuildContext context, Widget animated) =>
      switch (widget.placement) {
        _HudTop() => SafeArea(
          child: Align(
            alignment: Alignment.topCenter,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                GainerDisplayWindow.edgeMargin,
                GainerSpacing.xs,
                GainerDisplayWindow.edgeMargin,
                0,
              ),
              child: animated,
            ),
          ),
        ),
        // Unter dem Sheet-Kopf: X und „Fertig“ bleiben sichtbar.
        _HudBelow(:final y) => Padding(
          padding: EdgeInsets.fromLTRB(
            GainerDisplayWindow.edgeMargin,
            y + GainerSpacing.xs,
            GainerDisplayWindow.edgeMargin,
            0,
          ),
          child: Align(alignment: Alignment.topCenter, child: animated),
        ),
        // Über Tastatur und Home-Indikator am unteren Rand.
        _HudBottom() => Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.viewInsetsOf(context).bottom,
          ),
          child: SafeArea(
            child: Align(
              alignment: Alignment.bottomCenter,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  GainerDisplayWindow.edgeMargin,
                  0,
                  GainerDisplayWindow.edgeMargin,
                  GainerSpacing.m,
                ),
                child: animated,
              ),
            ),
          ),
        ),
      };
}

/// Markiert die Aktionstaste für [_ActionOnlyHits].
const _actionHitTag = Object();

/// Text-Taste der Bestätigung: tonale Kopftaste (36 pt Fläche in 44 pt
/// Trefferfläche), nie Signal. Die Beschriftung bricht nicht um und wächst
/// nur bis Textgröße [_actionKeyMaxTextScale], damit die feste Taste sie
/// nicht abschneidet.
class _ActionKey extends StatelessWidget {
  const _ActionKey({required this.label, required this.onPressed});

  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => MetaData(
    key: gainerConfirmationActionKey,
    metaData: _actionHitTag,
    behavior: HitTestBehavior.opaque,
    child: MediaQuery.withClampedTextScaling(
      maxScaleFactor: _actionKeyMaxTextScale,
      child: GainerHeaderActionScope(
        child: GainerPillButton(
          label: label,
          variant: GainerPillVariant.tonal,
          onPressed: onPressed,
        ),
      ),
    ),
  );
}

/// Lässt Tipps nur auf die Aktionstaste durch. Daneben bleibt die Kapsel
/// durchlässig wie ohne Aktion, damit Inhalte darunter (etwa die Suche im
/// Hinzufügen-Sheet) bedienbar bleiben.
class _ActionOnlyHits extends SingleChildRenderObjectWidget {
  const _ActionOnlyHits({required super.child});

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderActionOnlyHits();
}

class _RenderActionOnlyHits extends RenderProxyBox {
  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    // Erst prüfen, ob der Tipp die Taste trifft; nur dann zählt er.
    final probe = BoxHitTestResult();
    if (!super.hitTest(probe, position: position)) return false;
    final onAction = probe.path.any((entry) {
      final target = entry.target;
      return target is RenderMetaData &&
          identical(target.metaData, _actionHitTag);
    });
    return onAction && super.hitTest(result, position: position);
  }
}

/// Zeichen links in der Bestätigung: Erfolg als 20 × 20-Quadrat in Signal
/// mit Tintenhaken (eine laufende Signalfläche), Löschen als Papierkorb,
/// Fehler als Achteck in `destructive`.
class _GainerHudMark extends StatelessWidget {
  const _GainerHudMark({required this.kind, required this.colors});

  final GainerConfirmationKind kind;

  /// Rollen des Anzeigefensters.
  final GainerColors colors;

  static const _size = 20.0;

  @override
  Widget build(BuildContext context) {
    switch (kind) {
      case GainerConfirmationKind.success:
        final radius = BorderRadius.circular(GainerRadii.actionGlyph);
        return GainerSignalSurface(
          kind: GainerSignalKind.running,
          child: SizedBox.square(
            dimension: _size,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: colors.signal,
                borderRadius: radius,
              ),
              child: DecoratedBox(
                position: DecorationPosition.foreground,
                decoration: BoxDecoration(
                  // Mit „Kontrast erhöhen“ trägt das Signal eine Kontur.
                  border: colors.signalEdge == colors.signal
                      ? null
                      : Border.all(color: colors.signalEdge),
                  borderRadius: radius,
                ),
                child: Center(
                  child: GainerGlyphIcon(
                    GainerGlyph.squareCheck,
                    size: 16,
                    color: colors.onSignal,
                  ),
                ),
              ),
            ),
          ),
        );
      case GainerConfirmationKind.deleted:
        return Icon(
          CupertinoIcons.trash_fill,
          size: 18,
          color: colors.primaryText,
        );
      case GainerConfirmationKind.error:
        return GainerGlyphIcon(
          GainerGlyph.error,
          size: _size,
          color: colors.destructive,
        );
    }
  }
}
