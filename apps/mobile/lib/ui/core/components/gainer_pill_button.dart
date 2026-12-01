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
        : colors.placeholderText;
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
    final content = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (icon case final symbol?) ...[
          Icon(
            symbol,
            size: GainerDesign.glyph(context, 18),
            color: contentColor,
          ),
          const SizedBox(width: GainerSpacing.xs),
        ],
        Flexible(
          child: _PillLabel(
            label: label,
            // Volle Breite: ein langes Wort darf nicht mitten im Wort
            // umbrechen. Nur hier messen; schmale Knöpfe stehen auch in
            // Leisten, die ihre Breite vorab erfragen.
            keepWords: expand,
            style: GainerTypography.body.copyWith(
              fontWeight: FontWeight.w600,
              color: contentColor,
            ),
          ),
        ),
      ],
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

/// Beschriftung eines Knopfs. Mit [keepWords] wird sie so weit verkleinert,
/// dass ihr längstes Wort in eine Zeile passt; umbrochen wird dann nur an
/// Leerzeichen, nie mitten in „Weitertrainieren“.
class _PillLabel extends StatelessWidget {
  const _PillLabel({
    required this.label,
    required this.style,
    required this.keepWords,
  });

  final String label;
  final TextStyle style;
  final bool keepWords;

  @override
  Widget build(BuildContext context) {
    Widget text(TextScaler scaler) => Text(
      label,
      textAlign: TextAlign.center,
      textScaler: scaler,
      style: style,
    );
    final scaler = MediaQuery.textScalerOf(context);
    if (!keepWords) return text(scaler);
    return LayoutBuilder(
      builder: (context, constraints) {
        final available = constraints.maxWidth;
        if (!available.isFinite) return text(scaler);
        var widest = 0.0;
        for (final word in label.split(RegExp(r'\s+'))) {
          if (word.isEmpty) continue;
          final painter = TextPainter(
            text: TextSpan(text: word, style: style),
            textDirection: Directionality.of(context),
            textScaler: scaler,
            maxLines: 1,
          )..layout();
          if (painter.width > widest) widest = painter.width;
          painter.dispose();
        }
        if (widest <= available) return text(scaler);
        final factor = scaler.scale(1) * available / widest * 0.98;
        return text(TextScaler.linear(factor));
      },
    );
  }
}
