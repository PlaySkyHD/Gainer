import 'package:flutter/cupertino.dart';

import '../../core/components/components.dart';
import '../../core/theme.dart';

/// Zwei Kacheln nebeneinander (Spec 9.2), etwa Schlaf und Schritte. Ab
/// Textgröße [stackAbove] stehen sie untereinander, damit Anzeigen und
/// Fußnoten nicht schrumpfen.
class CheckInTileRow extends StatelessWidget {
  const CheckInTileRow({required this.start, required this.end, super.key});

  final Widget start;
  final Widget end;

  /// Ab dieser Textgröße stehen die Kacheln untereinander.
  static const double stackAbove = 1.4;

  @override
  Widget build(BuildContext context) {
    final stacked = MediaQuery.textScalerOf(context).scale(1) > stackAbove;
    if (stacked) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          start,
          const SizedBox(height: GainerSpacing.panelGap),
          end,
        ],
      );
    }
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(child: start),
          const SizedBox(width: GainerSpacing.panelGap),
          Expanded(child: end),
        ],
      ),
    );
  }
}

/// Kachel im Check-in (Spec 9.2): Kennung oben, darunter der Wert als
/// Anzeige und eine Fußnote zur Herkunft („aus Apple Health“).
///
/// Mit [onTap] ist die ganze Kachel tippbar und gedrückt hervorgehoben;
/// [expanded] zeigt dann einen Chevron, der sich beim Aufklappen dreht, und
/// meldet den Zustand an VoiceOver. VoiceOver liest die Kachel als ein
/// Element aus [semanticsLabel].
class CheckInTile extends StatelessWidget {
  const CheckInTile({
    required this.kennung,
    required this.value,
    required this.semanticsLabel,
    this.footnote,
    this.onTap,
    this.expanded,
    this.semanticsHint,
    super.key,
  });

  final String kennung;

  /// Anzeige oder Aktion, etwa [CheckInDurationReadout] oder „Eintragen“.
  final Widget value;
  final String? footnote;
  final String semanticsLabel;
  final String? semanticsHint;
  final VoidCallback? onTap;

  /// Aufklappbar: `false` Chevron nach unten, `true` nach oben gedreht.
  final bool? expanded;

  /// Innenabstand der Kachel.
  static const padding = EdgeInsets.fromLTRB(14, 11, 14, 12);

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final open = expanded;
    final note = footnote;
    final content = Padding(
      padding: padding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Expanded(child: GainerKennung(kennung)),
              if (open != null)
                AnimatedRotation(
                  turns: open ? 0.5 : 0,
                  duration: reduceMotion
                      ? Duration.zero
                      : const Duration(milliseconds: 160),
                  curve: Curves.easeOutCubic,
                  child: Icon(
                    CupertinoIcons.chevron_down,
                    size: GainerDesign.glyph(context, 14),
                    color: colors.control,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          value,
          if (note != null) ...[
            const SizedBox(height: GainerSpacing.xxs),
            Text(
              note,
              style: GainerTypography.footnote.copyWith(
                color: colors.secondaryText,
              ),
            ),
          ],
        ],
      ),
    );
    final panel = GainerCard(padding: EdgeInsets.zero, child: content);
    final tap = onTap;
    if (tap == null) {
      return Semantics(
        container: true,
        label: semanticsLabel,
        hint: semanticsHint,
        excludeSemantics: true,
        child: panel,
      );
    }
    return Semantics(
      expanded: open,
      child: GainerPressable(
        onTap: tap,
        semanticLabel: semanticsLabel,
        semanticHint: semanticsHint,
        borderRadius: BorderRadius.circular(GainerRadii.panel),
        child: panel,
      ),
    );
  }
}

/// Schlafdauer als Anzeige: „7 h 18 min“ in Geist Mono 22 pt, Einheiten
/// klein auf der Grundlinie; „8 h“ ohne Minuten, „45 min“ ohne Stunden.
class CheckInDurationReadout extends StatelessWidget {
  const CheckInDurationReadout({required this.minutes, super.key});

  final int minutes;

  @override
  Widget build(BuildContext context) {
    final hours = minutes ~/ 60;
    final rest = minutes % 60;
    return ExcludeSemantics(
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: AlignmentDirectional.centerStart,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (hours > 0)
              GainerReadout(
                value: '$hours',
                unit: 'h',
                size: GainerReadoutSize.m,
                semanticsLabel: '',
              ),
            if (hours > 0 && rest > 0) const SizedBox(width: GainerSpacing.xs),
            if (rest > 0 || hours == 0)
              GainerReadout(
                value: '$rest',
                unit: 'min',
                size: GainerReadoutSize.m,
                semanticsLabel: '',
              ),
          ],
        ),
      ),
    );
  }
}

/// „7 Stunden 18 Minuten“ für VoiceOver.
String spokenSleepDuration(int minutes) {
  final hours = minutes ~/ 60;
  final rest = minutes % 60;
  return [
    if (hours > 0) hours == 1 ? '1 Stunde' : '$hours Stunden',
    if (rest > 0 || hours == 0) rest == 1 ? '1 Minute' : '$rest Minuten',
  ].join(' ');
}

/// Zeilenaktion in einer Kachel ohne Wert: Aktionssymbol und „Eintragen“
/// in Geist 600 (Spec 3.4). Die Kachel selbst ist die Trefferfläche.
class CheckInTileAction extends StatelessWidget {
  const CheckInTileAction({required this.label, super.key});

  final String label;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    return Row(
      children: [
        const GainerActionGlyph(CupertinoIcons.add),
        const SizedBox(width: GainerSpacing.xs),
        Flexible(
          child: Text(
            label,
            style: GainerTypography.body.copyWith(
              color: colors.accent,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }
}
