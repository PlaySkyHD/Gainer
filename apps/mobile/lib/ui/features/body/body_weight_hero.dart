import 'package:flutter/cupertino.dart';

import '../../../domain/models/body/body_weight_format.dart';
import '../../../domain/models/german_number_format.dart';
import '../../../domain/models/training/workout_input.dart';
import '../../core/components/components.dart';
import '../../core/german_date_time.dart';
import '../../core/theme.dart';

/// Kopf des Check-in-Tabs ohne Dashboard: das zuletzt eingetragene Gewicht
/// groß, sein Tag und das Zielgewicht. Zeigt nur gespeicherte Werte.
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
    final secondary = GainerTypography.label.copyWith(
      color: colors.secondaryText,
    );
    final dateText = date == null
        ? null
        : switch (formatGermanRelativeDate(date, today: today)) {
            final relative when relative == 'Heute' || relative == 'Gestern' =>
              relative,
            final relative => 'Zuletzt $relative',
          };
    return SizedBox(
      width: double.infinity,
      child: GainerCard(
        key: const ValueKey('body-weight-hero'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Gewicht',
              style: GainerTypography.cardTitle.copyWith(
                color: colors.primaryText,
              ),
            ),
            const SizedBox(height: GainerSpacing.xs),
            if (weight == null)
              Text(
                'Noch kein Gewicht',
                style: GainerTypography.body.copyWith(
                  color: colors.secondaryText,
                ),
              )
            else
              Text.rich(
                TextSpan(
                  text: formatGermanNumber(unit.fromKg(weight)),
                  style: GainerTypography.largeTitle.copyWith(
                    color: colors.primaryText,
                  ),
                  children: [
                    TextSpan(
                      text: ' ${unit.label}',
                      style: GainerTypography.body.copyWith(
                        color: colors.secondaryText,
                      ),
                    ),
                  ],
                ),
              ),
            if (dateText != null || targetWeightKg != null) ...[
              const SizedBox(height: GainerSpacing.xxs),
              Text(
                [
                  ?dateText,
                  if (targetWeightKg case final target?)
                    'Ziel ${formatBodyWeight(target, unit)}',
                ].join(' · '),
                style: secondary,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
