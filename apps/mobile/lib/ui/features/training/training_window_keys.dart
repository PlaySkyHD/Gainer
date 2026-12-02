import 'package:flutter/cupertino.dart';

import '../../core/components/components.dart';
import '../../core/theme.dart';

/// Art einer Fenstertaste (Spec 9.3, 5.2 `windowKey`).
enum TrainingWindowKeyKind {
  /// Feld des Anzeigefensters mit Symbol oder Text in Textfarbe, etwa
  /// Anhalten, „+15 s“ oder ✕.
  neutral,

  /// Die eine Hauptaktion im Fenster, etwa ▶ „Start“: Signal mit Tinte,
  /// hell und mit „Kontrast erhöhen“ mit Kontur. Markiert sich als
  /// Signaltaste.
  signal,
}

/// Taste im Anzeigefenster: 52 hoch, Radius 14, Trefferfläche mindestens
/// 52 × 52. Mit [icon] und ohne [label] ist sie quadratisch, mit [label]
/// wächst sie mit dem Text („+15 s“, „Pause beenden“).
///
/// Gedrückt dunkelt die Fläche zum Druckschatten ab und rückt 1 pt nach
/// unten (Spec 6.1, 7); bei reduzierter Bewegung nur die Farbe.
class TrainingWindowKey extends StatelessWidget {
  const TrainingWindowKey({
    required this.semanticLabel,
    required this.onPressed,
    this.icon,
    this.label,
    this.kind = TrainingWindowKeyKind.neutral,
    this.expand = false,
    this.size = GainerSizes.windowKey,
    this.width,
    super.key,
  }) : assert(icon != null || label != null);

  final IconData? icon;
  final String? label;
  final String semanticLabel;
  final VoidCallback? onPressed;
  final TrainingWindowKeyKind kind;

  /// Füllt die verfügbare Breite.
  final bool expand;

  /// Kantenlänge; Standard 52.
  final double size;

  /// Feste Breite einer Taste mit [label]; der Text schrumpft dann darin.
  final double? width;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final enabled = onPressed != null;
    final signal = kind == TrainingWindowKeyKind.signal && enabled;
    final fill = signal ? colors.signal : colors.elevatedSurface;
    final content = switch ((signal, enabled)) {
      (true, _) => colors.onSignal,
      (false, true) => colors.primaryText,
      (false, false) => colors.disabledText,
    };
    final contour = _contour(colors, signal: signal);
    final radius = BorderRadius.circular(GainerRadii.windowKey);
    final key = Semantics(
      button: true,
      enabled: enabled,
      label: semanticLabel,
      excludeSemantics: true,
      onTap: onPressed,
      child: GainerKeyPress(
        enabled: enabled,
        builder: (context, pressed, _) => CupertinoButton(
          padding: EdgeInsets.zero,
          minimumSize: Size.square(size),
          pressedOpacity: null,
          onPressed: onPressed,
          child: Transform.translate(
            offset: GainerPressFeedback.pressedOffset(context, pressed),
            child: Container(
              constraints: BoxConstraints(minWidth: size, minHeight: size),
              width: expand ? double.infinity : width,
              padding: EdgeInsets.symmetric(
                horizontal: label == null ? 0 : GainerSpacing.s,
              ),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: GainerPressFeedback.pressedFill(
                  fill,
                  colors.pressShade,
                  pressed,
                ),
                borderRadius: radius,
                border: contour == null ? null : Border.all(color: contour),
              ),
              child: _content(context, content),
            ),
          ),
        ),
      ),
    );
    return signal
        ? GainerSignalSurface(kind: GainerSignalKind.key, child: key)
        : key;
  }

  /// Signal trägt hell und mit „Kontrast erhöhen“ seine Kontur, Felder mit
  /// „Kontrast erhöhen“ die Feldkontur.
  Color? _contour(GainerColors colors, {required bool signal}) {
    if (signal) {
      return colors.signalEdge == colors.signal ? null : colors.signalEdge;
    }
    return colors.fieldBorder.a > 0 ? colors.fieldBorder : null;
  }

  Widget _content(BuildContext context, Color color) {
    final text = label;
    final glyph = icon;
    final style = GainerTypography.button.copyWith(
      color: color,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    if (text == null) {
      return Icon(glyph, size: GainerDesign.glyph(context, 22), color: color);
    }
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (glyph != null) ...[
            Icon(glyph, size: GainerDesign.glyph(context, 20), color: color),
            const SizedBox(width: GainerSpacing.xs),
          ],
          Text(text, maxLines: 1, style: style),
        ],
      ),
    );
  }
}

/// Konturquadrat mit Häkchen in Textfarbe (Spec 9.3, Punkt 4): erledigt,
/// aber kein Signal, etwa an einer zugeklappten Übung.
class TrainingDoneSquare extends StatelessWidget {
  const TrainingDoneSquare({this.size = 22, super.key});

  final double size;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    return ExcludeSemantics(
      child: Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          border: Border.all(color: colors.primaryText, width: 1.5),
          borderRadius: BorderRadius.circular(GainerRadii.actionGlyph),
        ),
        child: GainerGlyphIcon(
          GainerGlyph.squareCheck,
          size: size * 0.75,
          color: colors.primaryText,
        ),
      ),
    );
  }
}
