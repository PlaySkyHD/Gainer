import 'dart:math' as math;

import 'package:flutter/cupertino.dart';

import '../theme.dart';
import 'gainer_sheet.dart';

enum GainerPillVariant {
  filled,
  tonal,
  destructive,

  /// Ohne Fläche, nur Akzenttext, etwa „Abbrechen“ unter gestapelten
  /// Dialogaktionen.
  plain,
}

/// Pillenförmiger Button. `filled` ist die Abschlussaktion, `destructive` markiert Löschen.
/// Im Ladezustand ist der Button deaktiviert und zeigt statt des Labels einen Spinner;
/// das Label bleibt unsichtbar im Layout, damit sich die Breite nicht ändert.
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

  /// Weniger Innenabstand für mehrere Buttons nebeneinander, etwa
  /// Schnellknöpfe in einer Karte.
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final enabled = onPressed != null && !isLoading;
    final (background, foreground) = switch (variant) {
      GainerPillVariant.filled => (colors.accentFill, colors.onAccentFill),
      GainerPillVariant.tonal => (colors.elevatedSurface, colors.accent),
      GainerPillVariant.destructive => (
        colors.elevatedSurface,
        colors.destructive,
      ),
      GainerPillVariant.plain => (CupertinoColors.transparent, colors.accent),
    };
    final filled = variant == GainerPillVariant.filled;
    // Deaktiviert: blasse Akzentfläche mit lesbarer, gedämpfter Schrift –
    // erkennbar als Hauptknopf, aber nicht als aktiv.
    final contentColor = enabled || isLoading
        ? foreground
        : filled
        ? colors.secondaryText
        : colors.disabledText;
    final disabledFill = filled
        ? background.withValues(alpha: 0.3)
        : variant == GainerPillVariant.plain
        ? CupertinoColors.transparent
        : colors.elevatedSurface;
    if (GainerHeaderActionScope.of(context)) {
      return _headerAction(
        colors,
        enabled: enabled,
        background: background,
        foreground: foreground,
        contentColor: contentColor,
        disabledFill: disabledFill,
      );
    }
    // Das Symbol steht im Text: Bricht die Beschriftung bei großer Schrift
    // um, bleibt es am ersten Wort, statt getrennt links neben dem Block.
    final content = _PillLabel(
      label: label,
      icon: icon,
      iconSize: GainerDesign.glyph(context, 18),
      // Volle Breite: ein langes Wort darf nicht mitten im Wort
      // umbrechen. Nur hier messen; schmale Knöpfe stehen auch in
      // Leisten, die ihre Breite vorab erfragen.
      keepWords: expand,
      style: GainerTypography.body.copyWith(
        fontWeight: FontWeight.w600,
        color: contentColor,
      ),
    );
    // Der sichtbare Inhalt ist von der Semantik ausgeschlossen; das Label
    // kommt deshalb immer von hier, sonst bliebe der Button für VoiceOver
    // namenlos.
    final button = Semantics(
      label: isLoading ? '$label, lädt' : label,
      child: CupertinoButton(
        minimumSize: const Size.square(GainerRadii.iconButtonDiameter),
        padding: EdgeInsets.symmetric(
          horizontal: compact ? GainerSpacing.s : GainerSpacing.l,
        ),
        color: enabled || isLoading ? background : disabledFill,
        disabledColor: enabled || isLoading ? background : disabledFill,
        borderRadius: GainerRadii.pill,
        onPressed: enabled ? onPressed : null,
        child: Stack(
          alignment: Alignment.center,
          children: [
            Opacity(
              opacity: isLoading ? 0 : 1,
              child: ExcludeSemantics(child: content),
            ),
            if (isLoading) CupertinoActivityIndicator(color: foreground),
          ],
        ),
      ),
    );
    if (!expand) return button;
    return SizedBox(width: double.infinity, child: button);
  }

  /// In einer Kopfzeile: 34 pt hohe Kapsel mit 15-pt-Text in einer
  /// 44-pt-Trefferfläche, rechts bündig wie „Fertig“ in iOS.
  Widget _headerAction(
    GainerColors colors, {
    required bool enabled,
    required Color background,
    required Color foreground,
    required Color contentColor,
    required Color disabledFill,
  }) {
    final fill = enabled || isLoading ? background : disabledFill;
    return Semantics(
      button: true,
      enabled: enabled,
      label: isLoading ? '$label, lädt' : label,
      excludeSemantics: true,
      child: CupertinoButton(
        padding: EdgeInsets.zero,
        minimumSize: const Size(44, 44),
        onPressed: enabled ? onPressed : null,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          height: 34,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            color: fill,
            borderRadius: GainerRadii.pill,
          ),
          child: Center(
            widthFactor: 1,
            child: isLoading
                ? CupertinoActivityIndicator(color: foreground, radius: 8)
                : Text(
                    label,
                    maxLines: 1,
                    style: GainerTypography.body.copyWith(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: contentColor,
                    ),
                  ),
          ),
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

    Widget text(TextScaler effective) {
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
        // Ein WidgetSpan wächst mit der Skalierung des Absatzes; [iconSize]
        // ist nach `GainerDesign.glyph` schon gedeckelt skaliert. Zurück auf
        // die Grundgröße, damit es nicht doppelt wächst.
        symbolSize: iconSize / base,
        gap: gap / base,
        textAlign: TextAlign.center,
        textScaler: effective,
        style: style,
      );
    }

    if (!keepWords) return text(scaler);
    return LayoutBuilder(
      builder: (context, constraints) {
        final available = constraints.maxWidth;
        if (!available.isFinite) return text(scaler);
        final direction = Directionality.of(context);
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
        if (widest <= available) return text(scaler);
        // Verkleinert Text und Symbol gemeinsam.
        final shrink = available / widest * 0.98;
        return text(TextScaler.linear(base * shrink));
      },
    );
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
