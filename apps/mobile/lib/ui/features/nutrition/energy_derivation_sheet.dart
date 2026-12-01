import 'package:flutter/cupertino.dart';

import '../../../domain/models/german_number_format.dart';
import '../../../domain/models/nutrition/energy_calculator.dart';
import '../../../domain/models/nutrition/energy_derivation_record.dart';
import '../../../domain/models/training/workout_input.dart' show WeightUnit;
import '../../core/components/components.dart';
import '../../core/theme.dart';
import 'energy_calculator_labels.dart';
import 'energy_result_section.dart';

/// Zeigt die gespeicherte Herleitung einer berechneten Zielphase nur lesend:
/// zuerst die übernommenen Ziele, darunter Anpassungen, die reine Rechnung und
/// die Eingaben. Rechnet nichts mit aktuellen Profilwerten neu.
Future<void> showEnergyDerivationSheet(
  BuildContext context, {
  required EnergyDerivationRecord record,
  WeightUnit weightUnit = WeightUnit.kg,
}) => showGainerSheet<void>(
  context: context,
  heightFactor: 0.92,
  builder: (_) => EnergyDerivationSheet(record: record, weightUnit: weightUnit),
);

/// Inhalt des Herleitungs-Sheets; öffentlich für Tests und Vorschauen.
class EnergyDerivationSheet extends StatelessWidget {
  const EnergyDerivationSheet({
    required this.record,
    this.weightUnit = WeightUnit.kg,
    super.key,
  });

  final EnergyDerivationRecord record;
  final WeightUnit weightUnit;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      const GainerSheetHeader(title: 'Herleitung'),
      Expanded(
        child: ListView(
          key: const ValueKey('energy-derivation-list'),
          padding: const EdgeInsets.fromLTRB(
            GainerSpacing.m,
            GainerSpacing.s,
            GainerSpacing.m,
            GainerSpacing.l,
          ),
          children: [
            _AdoptedSection(record: record),
            if (record.adjustedByUser) ...[
              const SizedBox(height: GainerSpacing.m),
              _AdjustmentSection(record: record),
            ],
            const SizedBox(height: GainerSpacing.l),
            EnergyResultSection(derivation: record.formula, header: 'Rechnung'),
            const SizedBox(height: GainerSpacing.l),
            _InputsSection(record: record, weightUnit: weightUnit),
          ],
        ),
      ),
    ],
  );
}

/// Die gespeicherten Tagesziele, wie sie in der Zielphase stehen.
class _AdoptedSection extends StatelessWidget {
  const _AdoptedSection({required this.record});

  final EnergyDerivationRecord record;

  @override
  Widget build(BuildContext context) {
    final targets = record.targets;
    final rest = targets.restDay;
    return GainerGroupedSection(
      header: 'Übernommen',
      footer: record.adjustedByUser ? 'Von dir angepasst.' : null,
      children: [
        _dayRow(
          rest == null ? 'Ziel pro Tag' : 'Trainingstag',
          targets.trainingDay,
          'energy-derivation-training-day',
        ),
        if (rest != null)
          _dayRow('Ruhetag', rest, 'energy-derivation-rest-day'),
      ],
    );
  }

  static Widget _dayRow(String title, EnergyDayValues values, String key) =>
      GainerListRow(
        key: ValueKey(key),
        title: title,
        subtitle:
            'Protein ${EnergyLabels.grams(values.proteinG)} · '
            'Kohlenhydrate ${EnergyLabels.grams(values.carbsG)} · '
            'Fett ${EnergyLabels.grams(values.fatG)}',
        value: _kcal(values.kilocalories),
      );
}

/// Berechnete und übernommene Werte, wo sie sich unterscheiden.
class _AdjustmentSection extends StatelessWidget {
  const _AdjustmentSection({required this.record});

  final EnergyDerivationRecord record;

  @override
  Widget build(BuildContext context) {
    final original = record.calculatedTargets;
    final adopted = record.targets;
    final rest = original.restDay;
    return GainerGroupedSection(
      header: 'Anpassung',
      footer: 'Berechnet → übernommen.',
      children: [
        _row(
          rest == null ? 'Ziel pro Tag' : 'Trainingstag',
          original.trainingDay,
          adopted.trainingDay,
        ),
        if (rest != null && adopted.restDay != null)
          _row('Ruhetag', rest, adopted.restDay!),
      ],
    );
  }

  static Widget _row(
    String title,
    EnergyDayValues before,
    EnergyDayValues after,
  ) {
    String change(String label, double from, double to, String unit) =>
        '$label ${_number(from)} → ${_number(to)} $unit';
    final changes = [
      if (before.proteinG != after.proteinG)
        change('Protein', before.proteinG, after.proteinG, 'g'),
      if (before.carbsG != after.carbsG)
        change('Kohlenhydrate', before.carbsG, after.carbsG, 'g'),
      if (before.fatG != after.fatG)
        change('Fett', before.fatG, after.fatG, 'g'),
    ];
    return GainerListRow(
      title: title,
      subtitle: [
        if (before.kilocalories != after.kilocalories)
          change('Kalorien', before.kilocalories, after.kilocalories, 'kcal'),
        if (changes.isNotEmpty) changes.join(' · '),
      ].join('\n'),
    );
  }
}

/// Die Eingaben der Rechnung mit ihrer Herkunft und das Körperziel.
class _InputsSection extends StatelessWidget {
  const _InputsSection({required this.record, required this.weightUnit});

  final EnergyDerivationRecord record;
  final WeightUnit weightUnit;

  @override
  Widget build(BuildContext context) {
    final inputs = record.formula.inputs;
    final origins = record.inputOrigins;
    final person = inputs.person;
    final bodyFat = person.bodyFatPercent;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        GainerGroupedSection(
          header: 'Eingaben',
          children: [
            GainerListRow(title: 'Alter', value: '${person.ageYears} Jahre'),
            GainerListRow(
              title: 'Größe',
              value: '${formatGermanNumber(person.heightCm)} cm',
            ),
            GainerListRow(
              title: 'Gewicht',
              subtitle: EnergyLabels.origin(origins.weightKg),
              value: _weight(person.weightKg),
            ),
            if (bodyFat != null)
              GainerListRow(
                title: 'Körperfett',
                value: '${formatGermanNumber(bodyFat)} %',
              ),
            ..._activityRows(inputs.activity),
          ],
        ),
        const SizedBox(height: GainerSpacing.m),
        _goalSection(),
      ],
    );
  }

  List<Widget> _activityRows(EnergyActivity activity) {
    final origins = record.inputOrigins;
    final pal = activity.palLevel;
    final daily = activity.dailyActivityLevel;
    return [
      if (pal != null)
        GainerListRow(
          title: 'Aktivitätsstufe',
          subtitle: EnergyLabels.palFactor(pal),
          value: EnergyLabels.palLevel(pal),
        ),
      if (daily != null)
        GainerListRow(
          title: 'Alltag',
          subtitle: switch (origins.dailyActivityLevel) {
            final origin? => EnergyLabels.origin(origin),
            null => null,
          },
          value: EnergyLabels.dailyLevel(daily),
        ),
      for (var index = 0; index < activity.sessions.length; index++)
        GainerListRow(
          title: EnergyLabels.sessionKind(activity.sessions[index].kind),
          subtitle:
              '${EnergyLabels.session(activity.sessions[index])} · '
              '${EnergyLabels.origin(origins.sessions[index])}',
        ),
    ];
  }

  Widget _goalSection() {
    final goal = record.bodyGoal;
    final target = record.formula.inputs.target;
    final rate = target.rate;
    final tempo = record.rateTargetKgPerWeek;
    return GainerGroupedSection(
      header: 'Körperziel',
      children: [
        GainerListRow(
          title: EnergyLabels.bodyGoal(goal.kind),
          value:
              '${_weight(goal.startWeightKg)} → '
              '${_weight(goal.targetWeightKg)}',
        ),
        if (rate != null)
          GainerListRow(
            title: 'Tempo',
            subtitle: 'Ziel ${_trend(tempo)} aus der Anpassung',
            value: EnergyLabels.rate(rate),
          ),
      ],
    );
  }

  /// Gewicht wie gespeichert, bis zu zwei Nachkommastellen.
  String _weight(double kilograms) =>
      '${_number(weightUnit.fromKg(kilograms))} ${weightUnit.label}';

  /// „+0,33 kg/Woche“.
  String _trend(double kilogramsPerWeek) {
    final text = _number(weightUnit.fromKg(kilogramsPerWeek));
    final sign = kilogramsPerWeek > 0 && text != '0' ? '+' : '';
    return '$sign$text ${weightUnit.label}/Woche';
  }
}

String _number(double value) => formatGermanNumber(value, maxDecimals: 2);

String _kcal(double value) => '${_number(value)} kcal';
