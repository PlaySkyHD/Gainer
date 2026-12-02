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
            if (record.limit case final limit?) ...[
              const SizedBox(height: GainerSpacing.m),
              _ChangeSection(
                key: const ValueKey('energy-derivation-limit'),
                header: 'Begrenzung',
                headerValue: '±${formatGermanNumber(limit.maxChangeKcal)} kcal',
                footer:
                    'Berechnet → begrenzt; bisheriges Ziel '
                    '${_kcal(limit.previousKcal)}.',
                before: limit.original,
                after: limit.limited,
              ),
            ],
            if (record.adjustedByUser) ...[
              const SizedBox(height: GainerSpacing.m),
              _ChangeSection(
                key: const ValueKey('energy-derivation-adjustment'),
                header: 'Anpassung',
                footer: record.limit == null
                    ? 'Berechnet → übernommen.'
                    : 'Begrenzt → übernommen.',
                before: record.proposedTargets,
                after: record.baseTargets,
              ),
            ],
            if (record.observedAdjustmentKcal != 0 ||
                record.observedAdjustments.isNotEmpty) ...[
              const SizedBox(height: GainerSpacing.m),
              _ChangeSection(
                key: const ValueKey('energy-derivation-observed-adjustment'),
                header: 'Nach Verlauf',
                headerValue:
                    '${EnergyDerivationRecord.signedKcal(record.observedAdjustmentKcal)} kcal',
                footer: _observedFooter(record),
                before: record.baseTargets,
                after: record.targets,
              ),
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

/// „2 Anpassungen, zuletzt +160 kcal bei +0,12 statt +0,33 kg/Woche.“
String _observedFooter(EnergyDerivationRecord record) {
  final count =
      record.observedAdjustments.length +
      record.earlierObservedAdjustments.count;
  final last = record.observedAdjustments.lastOrNull;
  final steps = count == 1 ? '1 Anpassung' : '$count Anpassungen';
  if (last == null) return '$steps.';
  String kg(double value) =>
      '${value < 0 ? '−' : '+'}'
      '${formatGermanNumber(value.abs(), maxDecimals: 2)}';
  return '$steps, zuletzt '
      '${EnergyDerivationRecord.signedKcal(last.deltaKcal)} kcal bei '
      '${kg(last.trendKgPerWeek)} statt ${kg(last.expectedKgPerWeek)} '
      'kg/Woche.';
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
      footer: _footer(),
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

  String? _footer() {
    if (record.targets != record.baseTargets) return 'Nach Verlauf angepasst.';
    if (record.adjustedByUser) return 'Von dir angepasst.';
    return record.limit == null ? null : 'Schrittweise begrenzt.';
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

/// Werte vor und nach einer Änderung (Begrenzung oder Anpassung), wo sie sich
/// unterscheiden. Der Kopf ist eine Kennung („NACH VERLAUF“), die Größe der
/// Änderung steht rechts daneben als Wert („+160 kcal“).
class _ChangeSection extends StatelessWidget {
  const _ChangeSection({
    required this.header,
    required this.footer,
    required this.before,
    required this.after,
    this.headerValue,
    super.key,
  });

  final String header, footer;
  final String? headerValue;
  final EnergyAdoptedTargets before, after;

  @override
  Widget build(BuildContext context) {
    final rest = before.restDay;
    final section = GainerGroupedSection(
      header: headerValue == null ? header : null,
      footer: footer,
      children: [
        _row(
          rest == null ? 'Ziel pro Tag' : 'Trainingstag',
          before.trainingDay,
          after.trainingDay,
        ),
        if (rest != null && after.restDay != null)
          _row('Ruhetag', rest, after.restDay!),
      ],
    );
    final value = headerValue;
    if (value == null) return section;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          // Wie der Kopf einer gruppierten Liste: Kennung auf der Flucht der
          // Zeilentitel.
          padding: const EdgeInsets.fromLTRB(
            GainerSpacing.m - GainerSpacing.xxs,
            0,
            GainerSpacing.m - GainerSpacing.xxs,
            GainerSpacing.xs,
          ),
          child: GainerSectionHeader(title: header, trailing: value),
        ),
        section,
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
        if (rate != null || target.customRatePercent != null)
          GainerListRow(
            title: 'Tempo',
            subtitle: 'Ziel ${_trend(tempo)} aus der Anpassung',
            value: rate != null
                ? EnergyLabels.rate(rate)
                : _customRate(record.formula.results.total.ratePercent),
          ),
      ],
    );
  }

  /// „Eigenes Tempo −25 %“ aus dem vorzeichenbehafteten Prozentwert.
  String _customRate(int ratePercent) =>
      'Eigenes Tempo ${ratePercent < 0 ? '−' : '+'}${ratePercent.abs()} %';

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
