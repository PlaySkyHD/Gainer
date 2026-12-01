import 'package:flutter/cupertino.dart';

import '../../../domain/models/german_number_format.dart';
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

/// Kopf des Körperziel-Sheets: „84 → 78 kg“ groß, darunter die Veränderung
/// und, mit Zieldatum, der Zeitraum. Zeigt nur die Eingaben, keine Prognose.
class BodyGoalSummary extends StatelessWidget {
  const BodyGoalSummary({
    required this.startWeight,
    required this.targetWeight,
    required this.unit,
    this.period,
    super.key,
  });

  /// Eingegebene Gewichte in [unit]; `null`, solange ein Feld leer ist.
  final double? startWeight;
  final double? targetWeight;
  final String unit;

  /// Zeitraum bis zum Zieldatum, z. B. „12 Wochen“.
  final String? period;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final start = startWeight;
    final target = targetWeight;
    String number(double? value) =>
        value == null ? '–' : formatGermanNumber(value, maxDecimals: 1);
    final figure = GainerTypography.largeTitle.copyWith(
      color: colors.primaryText,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    final change = start != null && target != null
        ? formatWeightChange(start, target, unit)
        : null;
    final details = [?change, ?period];
    return Semantics(
      container: true,
      label: [
        'Von ${number(start)} auf ${number(target)} $unit',
        ...details,
      ].join(', '),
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
                  TextSpan(
                    children: [
                      TextSpan(text: number(start)),
                      TextSpan(
                        text: '  →  ',
                        style: figure.copyWith(
                          color: colors.secondaryText,
                          fontWeight: FontWeight.w400,
                        ),
                      ),
                      TextSpan(text: number(target)),
                      TextSpan(
                        text: ' $unit',
                        style: GainerTypography.title.copyWith(
                          color: colors.secondaryText,
                          fontWeight: FontWeight.w400,
                        ),
                      ),
                    ],
                  ),
                  key: const ValueKey('body-goal-summary'),
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  style: figure,
                ),
              ),
              const SizedBox(height: GainerSpacing.xs),
              if (details.isEmpty)
                Text(
                  'Start- und Zielgewicht eintragen',
                  textAlign: TextAlign.center,
                  style: GainerTypography.label.copyWith(
                    color: colors.secondaryText,
                  ),
                )
              else
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: GainerSpacing.xs,
                  runSpacing: GainerSpacing.xxs,
                  children: [
                    if (change != null)
                      _Capsule(text: change, color: colors.accent),
                    if (period != null)
                      _Capsule(text: period!, color: colors.secondaryText),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Capsule extends StatelessWidget {
  const _Capsule({required this.text, required this.color});

  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: color.withValues(alpha: .12),
      borderRadius: BorderRadius.circular(999),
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
