import 'package:flutter/cupertino.dart';

import '../../../domain/models/body/body_tracking.dart';
import '../../../domain/models/german_number_format.dart';
import '../../../domain/models/nutrition/observed_expenditure.dart';
import '../../core/components/components.dart';
import '../../core/theme.dart';

/// Zeitraum zwischen zwei Tagen als reine Datumsdifferenz: „12 Wochen“,
/// „12 Wochen, 3 Tage“ oder „5 Tage“. `null`, wenn [target] nicht nach
/// [start] liegt.
String? formatGoalPeriod(DateTime start, DateTime target) {
  final days = DateTime.utc(
    target.year,
    target.month,
    target.day,
  ).difference(DateTime.utc(start.year, start.month, start.day)).inDays;
  if (days <= 0) return null;
  final weeks = days ~/ 7;
  final rest = days % 7;
  final weekText = weeks == 1 ? '1 Woche' : '$weeks Wochen';
  final dayText = rest == 1 ? '1 Tag' : '$rest Tage';
  if (weeks == 0) return dayText;
  if (rest == 0) return weekText;
  return '$weekText, $dayText';
}

/// Unterschied zwischen zwei eingegebenen Gewichten, z. B. „−6 kg“,
/// „+2,5 kg“ oder „±0 kg“.
String formatWeightChange(double from, double to, String unit) {
  final delta = to - from;
  final amount = formatGermanNumber(delta.abs(), maxDecimals: 1);
  if (amount == '0') return '±0 $unit';
  return '${delta < 0 ? '−' : '+'}$amount $unit';
}

/// Hinweis, wenn Start- und Zielgewicht nicht zur Zielart passen: Aufbau
/// braucht ein Ziel über dem Start, Abnehmen eines darunter. `null` für
/// „Halten“, ein fehlendes Gewicht oder eine passende Richtung.
String? goalDirectionHint(BodyGoalKind kind, double? start, double? target) {
  if (start == null || target == null || kind == BodyGoalKind.maintain) {
    return null;
  }
  // Auf die gezeigte Nachkommastelle gerundet, damit „84 → 84 kg“ als gleich
  // gilt, auch wenn die Eingaben sich in der zweiten Stelle unterscheiden.
  final delta = ((target - start) * 10).round();
  if (delta == 0) return 'Ziel gleich Start: dafür „Halten“ wählen';
  return switch (kind) {
    BodyGoalKind.bulk when delta < 0 =>
      'Aufbau braucht ein Ziel über dem Start',
    BodyGoalKind.cut when delta > 0 =>
      'Abnehmen braucht ein Ziel unter dem Start',
    _ => null,
  };
}

/// Kopf des Körperziel-Sheets. Aufbau und Abnehmen: „84 → 78 kg“ groß,
/// darunter die Veränderung oder, wenn die Richtung nicht zur Art passt,
/// ein ruhiger Hinweis. Halten: nur „Halten bei 82,4 kg“, ohne Pfeil und
/// Differenz. Mit Zieldatum zusätzlich der Zeitraum. Zeigt nur die Eingaben,
/// keine Prognose.
class BodyGoalSummary extends StatelessWidget {
  const BodyGoalSummary({
    required this.kind,
    required this.startWeight,
    required this.targetWeight,
    required this.unit,
    this.period,
    this.progress = const [],
    super.key,
  });

  final BodyGoalKind kind;

  /// Eingegebene Gewichte in [unit]; `null`, solange ein Feld leer ist. Bei
  /// „Halten“ zählt nur [targetWeight], das gehaltene Gewicht.
  final double? startWeight;
  final double? targetWeight;
  final String unit;

  /// Zeitraum bis zum Zieldatum, z. B. „12 Wochen“.
  final String? period;

  /// Fortschritt des Entwurfs gegen das aktuelle Gewicht (R5 F.2), etwa
  /// „noch 4,4 kg“ und „nötig −0,51 kg/Woche“; je eine Kapsel.
  final List<String> progress;

  bool get _maintain => kind == BodyGoalKind.maintain;

  static String _number(double? value) =>
      value == null ? '–' : formatGermanNumber(value, maxDecimals: 1);

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final start = startWeight;
    final target = targetWeight;
    // Gewichte als Anzeige in Geist Mono (Spec 4.2, `readoutXL`), Wörter
    // und Pfeil in Geist, die Einheit klein auf der Grundlinie.
    final figure = GainerTypography.readoutXL.copyWith(
      color: colors.primaryText,
    );
    final hint = goalDirectionHint(kind, start, target);
    final change = !_maintain && hint == null && start != null && target != null
        ? formatWeightChange(start, target, unit)
        : null;
    final details = [?change, ?hint, ?period, ...progress];
    return Semantics(
      container: true,
      label: [_summaryLabel(), ...details].join(', '),
      child: ExcludeSemantics(
        child: GainerCard(
          padding: const EdgeInsets.symmetric(
            horizontal: GainerSpacing.m,
            vertical: GainerSpacing.l,
          ),
          child: Column(
            children: [
              // Eine Zeile, auch bei großer Schrift: lieber etwas kleiner als
              // „84 →“ und „78 kg“ auf zwei Zeilen.
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text.rich(
                  TextSpan(children: _spans(context, colors, figure)),
                  key: const ValueKey('body-goal-summary'),
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  style: figure,
                ),
              ),
              if (hint != null) ...[
                const SizedBox(height: GainerSpacing.xs),
                _DirectionHint(text: hint),
              ],
              ..._footer(colors, change),
            ],
          ),
        ),
      ),
    );
  }

  /// VoiceOver-Text der großen Zeile, ohne Veränderung und Zeitraum.
  String _summaryLabel() => _maintain
      ? 'Halten bei ${_number(targetWeight)} $unit'
      : 'Von ${_number(startWeight)} auf ${_number(targetWeight)} $unit';

  /// Große Zeile: „Halten bei 82,4 kg“ oder „84 → 78 kg“.
  List<TextSpan> _spans(
    BuildContext context,
    GainerColors colors,
    TextStyle figure,
  ) {
    final quiet = GainerTypography.title.copyWith(
      color: colors.secondaryText,
      fontWeight: FontWeight.w400,
    );
    final unitStyle = GainerTypography.unit(GainerTypography.readoutXL)
        .copyWith(color: colors.secondaryText);
    final kerning = GainerReadout.kerningFor(context, figure);
    TextSpan weight(double? value) =>
        GainerReadout.kernedSpan(_number(value), kerning, style: figure);
    return _maintain
        ? [
            TextSpan(text: 'Halten bei ', style: quiet),
            weight(targetWeight),
            TextSpan(text: ' $unit', style: unitStyle),
          ]
        : [
            weight(startWeight),
            TextSpan(
              text: ' → ',
              style: GainerTypography.largeTitle.copyWith(
                color: colors.secondaryText,
                fontWeight: FontWeight.w400,
              ),
            ),
            weight(targetWeight),
            TextSpan(text: ' $unit', style: unitStyle),
          ];
  }

  /// Unter der großen Zeile: Veränderung, Zeitraum und Fortschritt als
  /// Kapseln oder, solange ein Gewicht fehlt, die Bitte, es einzutragen.
  List<Widget> _footer(GainerColors colors, String? change) {
    final period = this.period;
    if (change != null || period != null || progress.isNotEmpty) {
      return [
        const SizedBox(height: GainerSpacing.xs),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: GainerSpacing.xs,
          runSpacing: GainerSpacing.xxs,
          children: [
            if (change != null) _Capsule(text: change, color: colors.accent),
            if (period != null)
              _Capsule(text: period, color: colors.secondaryText),
            for (final text in progress)
              _Capsule(text: text, color: colors.primaryText),
          ],
        ),
      ];
    }
    final complete = _maintain
        ? targetWeight != null
        : startWeight != null && targetWeight != null;
    if (complete) return const [];
    return [
      const SizedBox(height: GainerSpacing.xs),
      Text(
        _maintain ? 'Gewicht eintragen' : 'Start- und Zielgewicht eintragen',
        textAlign: TextAlign.center,
        style: GainerTypography.label.copyWith(color: colors.secondaryText),
      ),
    ];
  }
}

/// Ruhiger Hinweis in Warnfarbe, wenn die Richtung nicht zur Art passt.
class _DirectionHint extends StatelessWidget {
  const _DirectionHint({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final color = GainerDesign.colorsOf(context).warning;
    final style = GainerTypography.label.copyWith(
      color: color,
      fontWeight: FontWeight.w600,
    );
    // Das Symbol steht im Text: Bricht er bei großer Schrift um, bleibt es
    // am Anfang der ersten Zeile, und beides bleibt gemeinsam zentriert.
    return Text.rich(
      TextSpan(
        children: [
          WidgetSpan(
            alignment: PlaceholderAlignment.middle,
            child: Padding(
              padding: const EdgeInsets.only(right: GainerSpacing.xxs),
              // Warnsymbol (Dreieck) aus den Glyphen, wie jede Warnung.
              child: GainerGlyphIcon(
                GainerGlyph.warning,
                size: GainerDesign.glyph(context, 16),
                color: color,
              ),
            ),
          ),
          TextSpan(text: text),
        ],
      ),
      key: const ValueKey('body-goal-direction-hint'),
      textAlign: TextAlign.center,
      style: style,
    );
  }
}

class _Capsule extends StatelessWidget {
  const _Capsule({required this.text, required this.color});

  final String text;
  final Color color;

  /// Kapsel mit 1-px-Kante und Radius 8 statt getönter Pille (Spec 3.4).
  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      border: Border.all(color: GainerDesign.colorsOf(context).edge),
      borderRadius: BorderRadius.circular(GainerRadii.chip),
    ),
    child: Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: GainerSpacing.s,
        vertical: GainerSpacing.xxs,
      ),
      child: Text(
        text,
        style: GainerTypography.label.copyWith(
          color: color,
          fontWeight: FontWeight.w600,
        ),
      ),
    ),
  );
}

/// „Verbrauch (beobachtet)“ am Körperziel: eine Ablesung, keine Aktion.
///
/// Der Titel steht wie in den Nachbarzeilen hinter dem Symbol, darunter der
/// auf 10 kcal gerundete Wert als Anzeige (Geist Mono 22 pt, Spec 4.2) und
/// die Herkunft. Als Listenwert stünde er in Geist (Spec 4.3); als eigene
/// Ablesung liest er sich wie die Kacheln im Check-in. VoiceOver liest den
/// Block als ein Element.
class ObservedExpenditureReading extends StatelessWidget {
  const ObservedExpenditureReading({required this.kilocalories, super.key});

  /// Beobachteter Gesamtumsatz, ungerundet.
  final int kilocalories;

  static const _title = 'Verbrauch (beobachtet)';
  static const _source = 'aus Gewichtsverlauf und Essen';

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final value = formatGermanNumber(
      ObservedExpenditures.round10(kilocalories),
    );
    return Semantics(
      container: true,
      excludeSemantics: true,
      label: '$_title, $value Kilokalorien, $_source',
      child: Padding(
        // Wie `GainerListRow`, damit Symbol und Titel mit den Nachbarzeilen
        // fluchten.
        padding: const EdgeInsets.fromLTRB(
          GainerSpacing.m,
          11,
          GainerSpacing.m,
          GainerSpacing.s,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              CupertinoIcons.gauge,
              size: GainerDesign.glyph(context, 22),
              color: colors.accent,
            ),
            const SizedBox(width: GainerSpacing.s),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    _title,
                    style: GainerTypography.body.copyWith(
                      color: colors.primaryText,
                    ),
                  ),
                  const SizedBox(height: GainerSpacing.xxs),
                  GainerReadout(
                    value: value,
                    unit: 'kcal',
                    size: GainerReadoutSize.m,
                    semanticsLabel: '',
                  ),
                  const SizedBox(height: 2),
                  Text(
                    _source,
                    style: GainerTypography.footnote.copyWith(
                      color: colors.secondaryText,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
