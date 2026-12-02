import 'package:flutter/cupertino.dart';

import '../theme.dart';
import 'gainer_confirmation.dart';
import 'gainer_glyphs.dart';
import 'gainer_haptics.dart';

/// Fehlermeldung in Rot mit Fehlersymbol (Achteck), etwa unter einem Formular oder in
/// einer Karte. Erscheint sie, ändert sich der Text oder [occurrence], gibt
/// sie Fehler-Haptik und VoiceOver sagt sie einmal sofort an (nur per
/// Ansage, keine Live-Region, sonst käme sie doppelt).
class GainerErrorText extends StatefulWidget {
  const GainerErrorText(
    this.message, {
    this.haptic = true,
    this.occurrence,
    this.padding = EdgeInsets.zero,
    super.key,
  });

  final String message;

  /// false für Fehler, die nicht durch eine eigene Aktion entstehen, etwa
  /// beim Laden eines Screens.
  final bool haptic;

  /// Zähler oder Token je Auftreten. Tritt derselbe Fehler nach einem neuen
  /// Versuch wieder auf, erhöht der Screen ihn, damit Haptik und Ansage
  /// erneut kommen; ohne Wert zählt nur ein geänderter Text.
  final Object? occurrence;
  final EdgeInsetsGeometry padding;

  @override
  State<GainerErrorText> createState() => _GainerErrorTextState();
}

class _GainerErrorTextState extends State<GainerErrorText> {
  @override
  void initState() {
    super.initState();
    _report();
  }

  @override
  void didUpdateWidget(GainerErrorText oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.message != widget.message ||
        oldWidget.occurrence != widget.occurrence) {
      _report();
    }
  }

  void _report() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (widget.haptic) GainerHaptics.error();
      gainerAnnounce(context, widget.message, assertive: true);
    });
  }

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    return Semantics(
      container: true,
      label: widget.message,
      excludeSemantics: true,
      child: Padding(
        padding: widget.padding,
        child: _GlyphMessage(
          glyph: GainerGlyph.error,
          message: widget.message,
          color: colors.destructive,
        ),
      ),
    );
  }
}

/// Warnhinweis in `warning` mit Warnsymbol (Dreieck), etwa „12 g über Ziel“
/// oder „vor 3 Tagen“ (Spec 3.4). Anders als [GainerErrorText] ohne Haptik
/// und Ansage: Warnungen entstehen meist aus Daten, nicht aus einer Aktion.
/// Wer ansagen muss (Ausreißer im Check-in), tut das selbst.
class GainerWarningText extends StatelessWidget {
  const GainerWarningText(
    this.message, {
    this.style,
    this.padding = EdgeInsets.zero,
    super.key,
  });

  final String message;

  /// Schriftrolle ohne Farbe; Standard `label`.
  final TextStyle? style;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    return Semantics(
      container: true,
      label: message,
      excludeSemantics: true,
      child: Padding(
        padding: padding,
        child: _GlyphMessage(
          glyph: GainerGlyph.warning,
          message: message,
          color: colors.warning,
          style: style,
        ),
      ),
    );
  }
}

/// Symbol vor einem Text in derselben Farbe; das Symbol wächst gedeckelt
/// mit der Schrift und steht auf der ersten Zeile.
class _GlyphMessage extends StatelessWidget {
  const _GlyphMessage({
    required this.glyph,
    required this.message,
    required this.color,
    this.style,
  });

  final GainerGlyph glyph;
  final String message;
  final Color color;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    final text = (style ?? GainerTypography.label).copyWith(color: color);
    final size = GainerDesign.glyph(context, (text.fontSize ?? 13) + 3);
    // Nur so breit wie nötig, damit der Hinweis auch neben anderem stehen
    // kann; bei knapper Breite bricht der Text um.
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 1),
          child: GainerGlyphIcon(glyph, size: size, color: color),
        ),
        const SizedBox(width: GainerSpacing.xs),
        Flexible(child: Text(message, style: text)),
      ],
    );
  }
}
