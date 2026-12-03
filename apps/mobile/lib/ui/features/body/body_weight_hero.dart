import 'package:flutter/cupertino.dart';

import '../../../domain/models/body/body_weight_format.dart';
import '../../../domain/models/german_number_format.dart';
import '../../../domain/models/training/workout_input.dart';
import '../../core/components/components.dart';
import '../../core/german_date_time.dart';
import '../../core/theme.dart';

/// Kopf des Check-in-Tabs ohne Dashboard: Panel mit Kennung „GEWICHT“, das
/// zuletzt eingetragene Gewicht als Anzeige, sein Tag und das Zielgewicht.
/// Zeigt nur gespeicherte Werte.
class BodyWeightHero extends StatelessWidget {
  const BodyWeightHero({
    required this.latestWeightKg,
    required this.latestDate,
    required this.today,
    required this.unit,
    this.targetWeightKg,
    super.key,
  });

  /// Gewicht des jüngsten Check-ins; `null` ohne Check-in.
  final double? latestWeightKg;

  /// Tag dieses Check-ins.
  final DateTime? latestDate;
  final DateTime today;
  final WeightUnit unit;
  final double? targetWeightKg;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final weight = latestWeightKg;
    final date = latestDate;
    final dateText = date == null
        ? null
        : switch (formatGermanRelativeDate(date, today: today)) {
            final relative when relative == 'Heute' || relative == 'Gestern' =>
              relative,
            final relative => 'Zuletzt $relative',
          };
    final details = [
      ?dateText,
      if (targetWeightKg case final target?)
        'Ziel ${formatBodyWeight(target, unit)}',
    ].join(' · ');
    return SizedBox(
      width: double.infinity,
      child: GainerCard(
        key: const ValueKey('body-weight-hero'),
        header: const GainerPanelHeader(kennung: 'Gewicht'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (weight == null)
              Text(
                'Noch kein Gewicht',
                style: GainerTypography.body.copyWith(
                  color: colors.secondaryText,
                ),
              )
            else
              _figure(weight),
            if (details.isNotEmpty) ...[
              const SizedBox(height: GainerSpacing.xxs),
              Text(
                details,
                style: GainerTypography.meta.copyWith(
                  color: colors.secondaryText,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  /// „82,4 kg“ als Anzeige (Spec 4.2, `readoutXL`), gelesen als „82,4
  /// Kilogramm“.
  Widget _figure(double kilograms) {
    final value = formatGermanNumber(unit.fromKg(kilograms));
    final spoken = unit == WeightUnit.kg ? 'Kilogramm' : 'Pfund';
    return GainerReadout(
      value: value,
      unit: unit.label,
      size: GainerReadoutSize.xl,
      semanticsLabel: '$value $spoken',
    );
  }
}
