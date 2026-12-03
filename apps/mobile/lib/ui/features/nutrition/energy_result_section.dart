import 'package:flutter/cupertino.dart';

import '../../../domain/models/nutrition/energy_calculator.dart';
import '../../../domain/models/nutrition/observed_expenditure.dart';
import '../../core/components/components.dart';
import '../../core/theme.dart';
import 'energy_calculator_labels.dart';

/// Ergebnis einer Rechnung: Verbrauch, Anpassung, Tagesziele, Makros,
/// Warnungen und eingeklappt die Vergleichsformeln. Zeigt nur, was in
/// [derivation] steht, und rechnet nichts neu; so zeigt die Herleitung einer
/// alten Zielphase dieselben Zahlen wie beim Berechnen.
///
/// Mit beobachtetem Gesamtumsatz zeigt die Karte die Formel und den
/// beobachteten Wert getrennt vom gemischten Gesamtumsatz. [observedWindow]
/// ist die aktuelle Schätzung des Servers: Ohne beobachteten Wert nennt die
/// Zeile „Beobachtet“ den Grund; null blendet sie aus (offline, Fehler).
class EnergyResultSection extends StatelessWidget {
  const EnergyResultSection({
    required this.derivation,
    this.header = 'Ergebnis',
    this.observedWindow,
    super.key,
  });

  final EnergyDerivation derivation;
  final String header;
  final ObservedExpenditureWindow? observedWindow;

  @override
  Widget build(BuildContext context) {
    final warnings = derivation.warnings;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        GainerGroupedSection(
          header: header,
          children: _EnergyRows(derivation, observedWindow).rows(),
        ),
        const SizedBox(height: GainerSpacing.m),
        GainerGroupedSection(
          header: 'Makros täglich',
          children: _macroRows(derivation),
        ),
        if (warnings.isNotEmpty) ...[
          const SizedBox(height: GainerSpacing.m),
          GainerGroupedSection(
            children: [
              for (final code in warnings)
                GainerListRow(
                  key: ValueKey('energy-warning-$code'),
                  title: EnergyLabels.warning(code),
                  leadingIcon: CupertinoIcons.exclamationmark_triangle,
                ),
            ],
          ),
        ],
        const SizedBox(height: GainerSpacing.m),
        _OtherFormulas(derivation: derivation),
      ],
    );
  }

  static List<Widget> _macroRows(EnergyDerivation derivation) {
    final targets = derivation.results.targets;
    final restCarbs = targets.restDayCarbsG;
    return [
      GainerListRow(
        title: 'Protein',
        value: EnergyLabels.grams(targets.proteinG),
      ),
      GainerListRow(title: 'Fett', value: EnergyLabels.grams(targets.fatG)),
      if (restCarbs == null)
        GainerListRow(
          title: 'Kohlenhydrate',
          value: EnergyLabels.grams(targets.trainingDayCarbsG),
        )
      else ...[
        GainerListRow(
          title: 'Kohlenhydrate Ruhetag',
          value: EnergyLabels.grams(restCarbs),
        ),
        GainerListRow(
          title: 'Kohlenhydrate Trainingstag',
          value: EnergyLabels.grams(targets.trainingDayCarbsG),
        ),
      ],
    ];
  }
}

/// Zeilen für Verbrauch und Tagesziele; der Schnell-Modus hat ein Ziel.
class _EnergyRows {
  const _EnergyRows(this.derivation, this.observedWindow);

  final EnergyDerivation derivation;
  final ObservedExpenditureWindow? observedWindow;

  List<Widget> rows() {
    final expenditure = derivation.formulaResults.expenditure;
    final total = derivation.results.total;
    return [
      GainerListRow(
        title: 'Grundumsatz',
        value: EnergyLabels.kcal(expenditure.bmrKcal),
      ),
      ..._activityRows(),
      ..._expenditureRows(),
      GainerListRow(
        title: 'Anpassung',
        value: EnergyLabels.adjustment(total.ratePercent, total.adjustmentKcal),
      ),
      ..._targetRows(),
    ];
  }

  /// Ohne Mischung der Gesamtumsatz, ohne beobachteten Wert dazu der Grund;
  /// mit Mischung der gemischte Gesamtumsatz und darunter die Mischung aus
  /// Formel und Verlauf als Skala.
  List<Widget> _expenditureRows() {
    final total = derivation.results.total;
    final blend = derivation.observed;
    if (blend == null) {
      final window = observedWindow;
      return [
        _tdeeRow(total.tdeeKcal),
        if (window != null && window.observedTdeeKcal == null)
          GainerListRow(
            key: const ValueKey('energy-result-observed'),
            title: 'Beobachtet',
            subtitle: ObservedExpenditures.missingText(window),
            value: '–',
          ),
      ];
    }
    final input = blend.input;
    return [
      _tdeeRow(total.tdeeKcal),
      _BlendScale(
        formulaKcal: total.formulaTdeeKcal,
        observedKcal: input.observedTdeeKcal.round(),
        observedWeight: input.observedWeight,
        detail:
            '${ObservedExpenditures.windowDays} Tage, '
            '${input.completeDays} vollständig, ${input.weighIns} '
            '${input.weighIns == 1 ? 'Wiegung' : 'Wiegungen'}',
      ),
    ];
  }

  Widget _tdeeRow(int kilocalories) => GainerListRow(
    key: const ValueKey('energy-result-tdee'),
    title: 'Gesamtumsatz',
    value: EnergyLabels.kcal(kilocalories),
  );

  /// Die Teile der Formel; gemischt wird erst im Gesamtumsatz.
  List<Widget> _activityRows() {
    final expenditure = derivation.formulaResults.expenditure;
    final rest = expenditure.restTdeeKcal;
    if (rest == null) {
      return [
        GainerListRow(
          title: 'Aktivität',
          value: EnergyLabels.factor(expenditure.factor),
        ),
      ];
    }
    return [
      GainerListRow(
        title: 'Alltag',
        subtitle: EnergyLabels.factor(expenditure.factor),
        value: EnergyLabels.kcal(rest),
      ),
      GainerListRow(
        title: 'Sport/Tag',
        subtitle: switch (expenditure.sessionNetKcal) {
          final perSession? when perSession > 0 =>
            'Ø ${EnergyLabels.kcal(perSession)} je Einheit',
          _ => null,
        },
        value: EnergyLabels.kcal(expenditure.sportKcalPerDay ?? 0),
      ),
    ];
  }

  List<Widget> _targetRows() {
    final targets = derivation.results.targets;
    final rest = targets.restDayKcal;
    if (rest == null) {
      return [
        GainerListRow(
          key: const ValueKey('energy-result-target'),
          title: 'Ziel',
          value: EnergyLabels.kcal(targets.trainingDayKcal),
        ),
      ];
    }
    return [
      GainerListRow(
        key: const ValueKey('energy-result-rest-day'),
        title: 'Ziel Ruhetag',
        value: EnergyLabels.kcal(rest),
      ),
      GainerListRow(
        key: const ValueKey('energy-result-training-day'),
        title: 'Ziel Trainingstag',
        value: EnergyLabels.kcal(targets.trainingDayKcal),
      ),
    ];
  }
}

/// Mischung des Gesamtumsatzes aus Formel und Verlauf (Spec 3.4): eine
/// Nebenskala von „Formel“ links nach „Verlauf“ rechts, der Zeiger steht beim
/// Anteil des Verlaufs. Darunter beide Werte in Geist mit Ziffern fester
/// Breite und die Datenlage des Verlaufs. Rechnet nichts, zeigt nur, was in
/// der Herleitung steht.
class _BlendScale extends StatelessWidget {
  const _BlendScale({
    required this.formulaKcal,
    required this.observedKcal,
    required this.observedWeight,
    required this.detail,
  });

  final int formulaKcal;
  final int observedKcal;

  /// Anteil des Verlaufs, 0 bis 1.
  final double observedWeight;

  /// „28 Tage, 26 vollständig, 24 Wiegungen“.
  final String detail;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final share = EnergyLabels.percent((observedWeight * 100).round());
    final caption = GainerTypography.footnote.copyWith(
      color: colors.secondaryText,
    );
    final value = GainerTypography.value.copyWith(
      color: colors.primaryText,
      fontWeight: FontWeight.w600,
    );
    final formula = EnergyLabels.kcal(formulaKcal);
    final observed = EnergyLabels.kcal(observedKcal);
    return Padding(
      key: const ValueKey('energy-result-observed'),
      padding: const EdgeInsets.fromLTRB(
        GainerSpacing.m,
        GainerSpacing.xs,
        GainerSpacing.m,
        GainerSpacing.s,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          GainerScale(
            progress: observedWeight.clamp(0.0, 1.0),
            emphasis: GainerScaleEmphasis.secondary,
            semanticsLabel: 'Anteil Verlauf $share',
          ),
          const SizedBox(height: GainerSpacing.xs),
          // Links die Formel, rechts der Verlauf; zu schmal rückt der
          // Verlauf darunter.
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            spacing: GainerSpacing.m,
            runSpacing: GainerSpacing.xxs,
            children: [
              Semantics(
                key: const ValueKey('energy-result-formula'),
                container: true,
                label: 'Formel $formula',
                excludeSemantics: true,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Formel', style: caption),
                    Text(formula, style: value),
                  ],
                ),
              ),
              Semantics(
                container: true,
                label: 'Verlauf $observed, Anteil $share',
                excludeSemantics: true,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text('Verlauf · $share', style: caption),
                    Text(observed, style: value),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: GainerSpacing.xxs),
          Text(detail, style: caption),
        ],
      ),
    );
  }
}

/// Harris-Benedict und Katch-McArdle und die Quellen, je eingeklappt;
/// darunter bleibt der Hinweis auf die Schätzung sichtbar.
class _OtherFormulas extends StatefulWidget {
  const _OtherFormulas({required this.derivation});

  final EnergyDerivation derivation;

  @override
  State<_OtherFormulas> createState() => _OtherFormulasState();
}

class _OtherFormulasState extends State<_OtherFormulas> {
  bool _open = false;
  bool _sourcesOpen = false;

  Widget _chevron(BuildContext context, bool open) => Icon(
    open ? CupertinoIcons.chevron_up : CupertinoIcons.chevron_down,
    size: 16,
    color: GainerDesign.colorsOf(context).secondaryText,
  );

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final comparisons = widget.derivation.results.expenditure.comparisons;
    final katch = comparisons.katchMcArdleKcal;
    return GainerGroupedSection(
      footer: EnergyLabels.disclaimer,
      children: [
        GainerListRow(
          key: const ValueKey('energy-other-formulas'),
          title: 'Andere Formeln',
          trailing: _chevron(context, _open),
          onTap: () => setState(() => _open = !_open),
        ),
        if (_open) ...[
          GainerListRow(
            title: 'Harris-Benedict',
            value: EnergyLabels.kcal(comparisons.harrisBenedictKcal),
          ),
          GainerListRow(
            title: 'Katch-McArdle',
            subtitle: katch == null ? 'braucht Körperfett' : null,
            value: katch == null ? '–' : EnergyLabels.kcal(katch),
          ),
        ],
        GainerListRow(
          key: const ValueKey('energy-sources'),
          title: 'Quellen',
          trailing: _chevron(context, _sourcesOpen),
          onTap: () => setState(() => _sourcesOpen = !_sourcesOpen),
        ),
        if (_sourcesOpen)
          Padding(
            key: const ValueKey('energy-sources-list'),
            padding: const EdgeInsets.fromLTRB(
              GainerSpacing.m,
              GainerSpacing.xs,
              GainerSpacing.m,
              GainerSpacing.s,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final source in widget.derivation.sources)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 2),
                    child: Text(
                      source,
                      style: GainerTypography.label.copyWith(
                        color: colors.secondaryText,
                      ),
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}
