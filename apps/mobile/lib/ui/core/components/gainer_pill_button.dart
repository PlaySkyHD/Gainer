import 'dart:math' as math;

import 'package:flutter/cupertino.dart';

import '../theme.dart';
import 'gainer_pressable.dart';
import 'gainer_sheet.dart';
import 'gainer_signal_surface.dart';

enum GainerPillVariant {
  /// Die eine Hauptaktion: Signal mit Tinte.
  filled,

  /// Feld mit Text 600.
  tonal,

  /// Feld mit roter Schrift (Löschen).
  destructive,

  /// Ohne Fläche, nur Text 600, etwa „Abbrechen“ unter gestapelten
  /// Dialogaktionen.
  plain,
}

/// Taste (Spec 6.1): Rechteck mit Fläche statt Pille. Der Klassenname bleibt,
/// damit keine Massenumbenennung entsteht.
///
/// - `filled`: 56 hoch, Radius 12, `signal` mit `onSignal`, Kontur
///   `signalEdge` (hell und mit „Kontrast erhöhen“ sichtbar). Markiert sich
///   als Signalfläche.
/// - `tonal`: Feld mit `primaryText` 600; `destructive`: Feld mit
///   `destructive` 600. Mit „Kontrast erhöhen“ beide mit `fieldBorder`.
/// - `plain`: ohne Fläche, nur in gestapelten Dialogen; blendet beim Drücken
///   ab.
/// - In einer Kopfzeile ([GainerHeaderActionScope]): 36 hoch, Radius 8,
///   Trefferfläche 44, `buttonCompact`.
/// - Deaktiviert: `filled` wird ein Feld mit Platzhalterschrift ohne Signal,
///   `tonal` und `plain` stehen in `disabledText`.
/// - Gedrückt: Fläche 8 % zum Druckschatten und 1 pt nach unten
///   ([GainerKeyPress]); ein Wechsel der Variante blendet in 160 ms über.
///
/// Im Ladezustand ist die Taste deaktiviert und zeigt statt des Labels einen
/// Spinner; das Label bleibt unsichtbar im Layout, damit sich die Breite
/// nicht ändert.
class GainerPillButton extends StatelessWidget {
  const GainerPillButton({
    required this.label,
    required this.onPressed,
    this.icon,
    this.isLoading = false,
    this.variant = GainerPillVariant.filled,
    this.expand = false,
    this.compact = false,
    super.key,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool isLoading;
  final GainerPillVariant variant;

  /// Füllt die verfügbare Breite, etwa für gestapelte Dialogaktionen.
  final bool expand;

  /// Innenabstand 12 statt 20 für mehrere Tasten nebeneinander.
  final bool compact;

  /// Überblendung beim Wechsel von Variante oder Zustand.
  static const fade = Duration(milliseconds: 160);

  /// Innenabstand der Kopftaste links und rechts.
  static const _headerKeyPadding = 10.0;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final enabled = onPressed != null && !isLoading;
    // Im Ladezustand bleibt die Fläche der aktiven Taste.
    final active = enabled || isLoading;
    final (fill, content) = _faceColors(colors, active: active);
    final signal = variant == GainerPillVariant.filled && active;
    final contour = _contourColor(colors, signal: signal);
    final header = GainerHeaderActionScope.of(context);
    final key = header
        ? _headerKey(
            colors,
            enabled: enabled,
            signal: signal,
            fill: fill,
            content: content,
            contour: contour,
          )
        : _key(
            context,
            colors,
            enabled: enabled,
            signal: signal,
            fill: fill,
            content: content,
            contour: contour,
          );
    if (!expand || header) return key;
    return SizedBox(width: double.infinity, child: key);
  }

  /// Fläche und Schriftfarbe der Variante; [active] auch im Ladezustand.
  (Color, Color) _faceColors(GainerColors colors, {required bool active}) =>
      switch (variant) {
        GainerPillVariant.filled =>
          active
              ? (colors.signal, colors.onSignal)
              : (colors.elevatedSurface, colors.placeholderText),
        GainerPillVariant.tonal => (
          colors.elevatedSurface,
          active ? colors.primaryText : colors.disabledText,
        ),
        GainerPillVariant.destructive => (
          colors.elevatedSurface,
          active ? colors.destructive : colors.disabledText,
        ),
        GainerPillVariant.plain => (
          CupertinoColors.transparent,
          active ? colors.primaryText : colors.disabledText,
        ),
      };

  /// Kontur der Variante oder null.
  Color? _contourColor(GainerColors colors, {required bool signal}) =>
      switch (variant) {
        // Dunkel ist die Kontur gleich dem Signal und entfällt.
        GainerPillVariant.filled =>
          signal && colors.signalEdge != colors.signal
              ? colors.signalEdge
              : null,
        GainerPillVariant.tonal || GainerPillVariant.destructive =>
          colors.fieldBorder.a > 0 ? colors.fieldBorder : null,
        GainerPillVariant.plain => null,
      };

  /// Markiert die Fläche als Signaltaste. Die Markierung sitzt unter der
  /// Überblendung, damit ein Wechsel tonal → Signal sie nicht neu aufbaut.
  static Widget _marked(bool signal, Widget key) => signal
      ? GainerSignalSurface(kind: GainerSignalKind.key, child: key)
      : key;

  /// Kontur über der Fläche; ohne [contour] keine.
  static Widget _contoured(Color? contour, BorderRadius radius, Widget child) =>
      DecoratedBox(
        position: DecorationPosition.foreground,
        decoration: BoxDecoration(
          border: contour == null ? null : Border.all(color: contour),
          borderRadius: radius,
        ),
        child: child,
      );

  Widget _key(
    BuildContext context,
    GainerColors colors, {
    required bool enabled,
    required bool signal,
    required Color fill,
    required Color content,
    required Color? contour,
  }) {
    final plain = variant == GainerPillVariant.plain;
    final radius = BorderRadius.circular(GainerRadii.key);
    // Das Symbol steht im Text: Bricht die Beschriftung bei großer Schrift
    // um, bleibt es am ersten Wort, statt getrennt links neben dem Block.
    final caption = _PillLabel(
      label: label,
      icon: icon,
      iconSize: GainerDesign.glyph(context, 18),
      // Volle Breite: ein langes Wort darf nicht mitten im Wort
      // umbrechen. Nur hier messen; schmale Tasten stehen auch in
      // Leisten, die ihre Breite vorab erfragen.
      keepWords: expand,
      style: GainerTypography.button.copyWith(color: content),
    );
    // Der sichtbare Inhalt ist von der Semantik ausgeschlossen; das Label
    // kommt deshalb immer von hier, sonst bliebe die Taste für VoiceOver
    // namenlos.
    return Semantics(
      label: isLoading ? '$label, lädt' : label,
      child: _PressedFace(
        enabled: enabled && !plain,
        state: (variant, enabled || isLoading),
        fill: fill,
        builder: (context, face, offset) => _marked(
          signal,
          Transform.translate(
            offset: offset,
            child: _contoured(
              contour,
              radius,
              _keyButton(
                face,
                caption: caption,
                content: content,
                enabled: enabled,
                plain: plain,
                radius: radius,
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Taste mit Fläche [face] und Beschriftung oder Spinner.
  Widget _keyButton(
    Color face, {
    required Widget caption,
    required Color content,
    required bool enabled,
    required bool plain,
    required BorderRadius radius,
  }) => CupertinoButton(
    minimumSize: Size(
      GainerSizes.minHit,
      plain ? GainerSizes.minHit : GainerSizes.key,
    ),
    padding: EdgeInsets.symmetric(horizontal: compact ? GainerSpacing.s : 20),
    color: face,
    disabledColor: face,
    // Tasten mit Fläche dunkeln beim Drücken ab; ohne Fläche blendet der Text
    // ab wie bei iOS.
    pressedOpacity: plain ? GainerPressFeedback.pressedOpacity : null,
    borderRadius: radius,
    onPressed: enabled ? onPressed : null,
    child: Stack(
      alignment: Alignment.center,
      children: [
        Opacity(
          opacity: isLoading ? 0 : 1,
          child: ExcludeSemantics(child: caption),
        ),
        if (isLoading) CupertinoActivityIndicator(color: content),
      ],
    ),
  );

  /// In einer Kopfzeile: 36 pt hohe Kopftaste mit 16-pt-Text in einer
  /// 44-pt-Trefferfläche, rechts bündig wie „Fertig“ in iOS.
  Widget _headerKey(
    GainerColors colors, {
    required bool enabled,
    required bool signal,
    required Color fill,
    required Color content,
    required Color? contour,
  }) {
    final plain = variant == GainerPillVariant.plain;
    final radius = BorderRadius.circular(GainerRadii.headerKey);
    return Semantics(
      button: true,
      enabled: enabled,
      label: isLoading ? '$label, lädt' : label,
      // Die Semantik der Taste ist ausgeschlossen; ohne eigene Aktion lösen
      // VoiceOver und Schaltersteuerung sie nicht aus.
      onTap: enabled ? onPressed : null,
      excludeSemantics: true,
      child: _PressedFace(
        enabled: enabled && !plain,
        state: (variant, enabled || isLoading),
        fill: fill,
        builder: (context, face, offset) => CupertinoButton(
          padding: EdgeInsets.zero,
          minimumSize: const Size.square(GainerSizes.minHit),
          pressedOpacity: plain ? GainerPressFeedback.pressedOpacity : null,
          onPressed: enabled ? onPressed : null,
          child: _marked(
            signal,
            Transform.translate(
              offset: offset,
              child: DecoratedBox(
                decoration: BoxDecoration(color: face, borderRadius: radius),
                child: _contoured(
                  contour,
                  radius,
                  SizedBox(
                    height: GainerSizes.headerKey,
                    child: Padding(
                      // Knapp wie ein Chip: Der Titel des Sheet-Kopfs bleibt
                      // mittig, solange beide Seiten Platz lassen.
                      padding: const EdgeInsets.symmetric(
                        horizontal: _headerKeyPadding,
                      ),
                      child: Center(
                        widthFactor: 1,
                        child: isLoading
                            ? CupertinoActivityIndicator(
                                color: content,
                                radius: 8,
                              )
                            : Text(
                                label,
                                maxLines: 1,
                                style: GainerTypography.buttonCompact.copyWith(
                                  color: content,
                                ),
                              ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Fläche einer Taste mit Druck und Überblendung: Wechselt die Variante oder
/// der Zustand (etwa „Pause starten“ tonal → Signal), blendet [fill] in
/// 160 ms über. Ein Wechsel von Erscheinungsbild oder Farbwelt gilt sofort
/// (Abschnitt 7). Der Druck kommt aus [GainerKeyPress]; [builder] bekommt
/// Fläche und Versatz.
class _PressedFace extends StatefulWidget {
  const _PressedFace({
    required this.enabled,
    required this.fill,
    required this.state,
    required this.builder,
  });

  final bool enabled;
  final Color fill;

  /// Variante und Zustand; nur ihr Wechsel blendet über.
  final Object state;
  final Widget Function(BuildContext context, Color face, Offset offset)
  builder;

  @override
  State<_PressedFace> createState() => _PressedFaceState();
}

class _PressedFaceState extends State<_PressedFace>
    with SingleTickerProviderStateMixin {
  late final AnimationController _fade = AnimationController(
    vsync: this,
    duration: GainerPillButton.fade,
    value: 1,
  );
  late ColorTween _tween = ColorTween(begin: widget.fill, end: widget.fill);

  Color get _rest =>
      _tween.transform(Curves.easeOutCubic.transform(_fade.value)) ??
      widget.fill;

  @override
  void didUpdateWidget(_PressedFace oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.fill == widget.fill) return;
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (oldWidget.state == widget.state || reduceMotion) {
      _tween = ColorTween(begin: widget.fill, end: widget.fill);
      _fade.value = 1;
      return;
    }
    _tween = ColorTween(begin: _rest, end: widget.fill);
    _fade.forward(from: 0);
  }

  @override
  void dispose() {
    _fade.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    return AnimatedBuilder(
      animation: _fade,
      builder: (context, _) => GainerKeyPress(
        enabled: widget.enabled,
        builder: (context, pressed, _) => widget.builder(
          context,
          GainerPressFeedback.pressedFill(_rest, colors.pressShade, pressed),
          GainerPressFeedback.pressedOffset(context, pressed),
        ),
      ),
    );
  }
}

/// Beschriftung eines Knopfs mit optionalem Symbol davor. Das Symbol steht
/// im Absatz vor dem ersten Wort: Bricht die Beschriftung bei großer Schrift
/// um, bleibt es am Text, statt getrennt links neben dem ganzen Block.
///
/// Mit [keepWords] wird die Beschriftung so weit verkleinert, dass ihr
/// längstes Wort (das erste samt Symbol) in eine Zeile passt; umbrochen wird
/// dann nur an Leerzeichen, nie mitten in „Weitertrainieren“ und nie
/// zwischen Symbol und erstem Wort. Nur ein Knopf mit voller Breite misst
/// so; schmale Knöpfe stehen auch in Leisten, die ihre Breite vorab
/// erfragen.
class _PillLabel extends StatelessWidget {
  const _PillLabel({
    required this.label,
    required this.style,
    required this.keepWords,
    this.icon,
    this.iconSize = 18,
  });

  final String label;
  final TextStyle style;
  final bool keepWords;
  final IconData? icon;
  final double iconSize;

  /// Abstand zwischen Symbol und Text bei normaler Schrift.
  static const _gap = GainerSpacing.xs;

  @override
  Widget build(BuildContext context) {
    final scaler = MediaQuery.textScalerOf(context);
    final gap = _gap * iconSize / 18;
    // Skalierung des Absatzes für seine Schriftgröße (iOS skaliert nicht
    // linear); ein WidgetSpan wächst um genau diesen Faktor.
    final fontSize = style.fontSize ?? 17;
    final base = math.max(0.01, scaler.scale(fontSize) / fontSize);

    Widget text(TextScaler effective) => _text(effective, base: base, gap: gap);

    if (!keepWords) return text(scaler);
    return LayoutBuilder(
      builder: (context, constraints) {
        final available = constraints.maxWidth;
        if (!available.isFinite) return text(scaler);
        final widest = _widestWord(
          Directionality.of(context),
          scaler,
          gap: gap,
        );
        if (widest <= available) return text(scaler);
        // Verkleinert Text und Symbol gemeinsam.
        final shrink = available / widest * 0.98;
        return text(TextScaler.linear(base * shrink));
      },
    );
  }

  /// Beschriftung in [effective], mit Symbol vor dem ersten Wort.
  Widget _text(
    TextScaler effective, {
    required double base,
    required double gap,
  }) {
    final symbol = icon;
    if (symbol == null) {
      return Text(
        label,
        textAlign: TextAlign.center,
        textScaler: effective,
        style: style,
      );
    }
    return _SymbolLabelText(
      label,
      symbol: symbol,
      // Ein WidgetSpan wächst mit der Skalierung des Absatzes; [iconSize] ist
      // nach `GainerDesign.glyph` schon gedeckelt skaliert. Zurück auf die
      // Grundgröße, damit es nicht doppelt wächst.
      symbolSize: iconSize / base,
      gap: gap / base,
      textAlign: TextAlign.center,
      textScaler: effective,
      style: style,
    );
  }

  /// Breite des längsten Worts in [scaler]; das erste samt Symbol.
  double _widestWord(
    TextDirection direction,
    TextScaler scaler, {
    required double gap,
  }) {
    var widest = 0.0;
    final words = label.split(RegExp(r'\s+'));
    for (final (index, word) in words.indexed) {
      if (word.isEmpty) continue;
      final painter = TextPainter(
        text: TextSpan(text: word, style: style),
        textDirection: direction,
        textScaler: scaler,
        maxLines: 1,
      )..layout();
      // Das erste Wort steht mit dem Symbol in einer Zeile.
      final width =
          painter.width + (index == 0 && icon != null ? iconSize + gap : 0);
      if (width > widest) widest = width;
      painter.dispose();
    }
    return widest;
  }
}

/// Beschriftung mit einem Symbol im Absatz vor dem ersten Wort. Erbt von
/// [Text], damit die Beschriftung `data` bleibt: Tests und Werkzeuge finden
/// „Starten“ wie jeden anderen Text, obwohl das Symbol im selben Absatz
/// steht.
class _SymbolLabelText extends Text {
  const _SymbolLabelText(
    super.data, {
    required this.symbol,
    required this.symbolSize,
    required this.gap,
    super.style,
    super.textAlign,
    super.textScaler,
  });

  final IconData symbol;

  /// Größe vor der Skalierung des Absatzes.
  final double symbolSize;
  final double gap;

  /// Verbindet das Symbol mit dem ersten Wort (Unicode WORD JOINER), damit
  /// es nie allein in einer Zeile steht.
  static final _joiner = String.fromCharCode(0x2060);

  /// Zeichnet direkt einen [RichText] statt eines zweiten [Text], damit die
  /// Beschriftung nur einmal als Text auftaucht. Stil und Fettschrift
  /// werden dafür wie in [Text] aufgelöst.
  @override
  Widget build(BuildContext context) {
    final defaults = DefaultTextStyle.of(context);
    var effective = defaults.style.merge(style);
    if (MediaQuery.boldTextOf(context)) {
      effective = effective.merge(const TextStyle(fontWeight: FontWeight.bold));
    }
    return RichText(
      textAlign: textAlign ?? defaults.textAlign ?? TextAlign.start,
      textScaler: textScaler ?? MediaQuery.textScalerOf(context),
      text: TextSpan(
        style: effective,
        children: [
          WidgetSpan(
            alignment: PlaceholderAlignment.middle,
            child: Padding(
              padding: EdgeInsets.only(right: gap),
              child: Icon(symbol, size: symbolSize, color: effective.color),
            ),
          ),
          TextSpan(text: '$_joiner$data'),
        ],
      ),
    );
  }
}
