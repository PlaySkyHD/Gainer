import 'package:flutter/cupertino.dart';

import '../../../domain/models/german_number_format.dart';
import '../../../domain/models/training/set_outliers.dart';
import '../../../domain/models/training/workout_input.dart';
import '../../core/components/components.dart';
import '../../core/german_date_time.dart';
import '../../core/theme.dart';
import 'year_review_texts.dart';

const yearReviewConfirmError =
    'Das konnte nicht gespeichert werden. Der Satz bleibt offen.';

/// Ab dieser Textgröße stehen die beiden Tasten untereinander.
const _stackActionsFrom = 1.3;

/// Was die Prüfseite mit einem Satz tun kann.
typedef YearCheckActions = ({
  void Function(SetOutlier outlier) correct,
  void Function(SetOutlier outlier) confirm,
  VoidCallback proceed,
  VoidCallback close,
});

/// Fragt vor dem Rückblick nach auffälligen Sätzen, im normalen Design der
/// App. „Weiter zum Rückblick“ geht immer; offene Sätze zählen dann nicht.
class YearReviewCheckPage extends StatelessWidget {
  const YearReviewCheckPage({
    required this.openSets,
    required this.unit,
    required this.today,
    required this.actions,
    required this.failures,
    super.key,
  });

  final List<SetOutlier> openSets;
  final WeightUnit unit;
  final DateTime today;
  final YearCheckActions actions;

  /// Fehlgeschlagene Versuche zu speichern je Satz-ID; der Fehler steht am
  /// Satz selbst, damit er auch in langen Listen sichtbar ist.
  final Map<String, int> failures;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    return GainerScaffold(
      title: 'Stimmen diese Sätze?',
      leading: GainerToolbarButton(
        key: const ValueKey('year-review-close'),
        icon: CupertinoIcons.xmark,
        semanticLabel: 'Schließen',
        onPressed: () {
          GainerHaptics.selection();
          actions.close();
        },
      ),
      children: [
        Text(
          _summary(openSets.length),
          style: GainerTypography.body.copyWith(color: colors.secondaryText),
        ),
        const SizedBox(height: GainerSpacing.m),
        for (final outlier in openSets) ...[
          _OutlierCard(
            key: ValueKey('year-review-set-${outlier.set.setId}'),
            outlier: outlier,
            unit: unit,
            today: today,
            failures: failures[outlier.set.setId] ?? 0,
            actions: actions,
          ),
          const SizedBox(height: GainerSpacing.panelGap),
        ],
        const SizedBox(height: GainerSpacing.m),
        GainerPillButton(
          key: const ValueKey('year-review-continue'),
          label: 'Weiter zum Rückblick',
          expand: true,
          onPressed: actions.proceed,
        ),
      ],
    );
  }

  static String _summary(int count) => switch (count) {
    0 => 'Alles geklärt.',
    1 =>
      '1 Satz weicht stark ab. '
          'Offene Sätze zählen im Rückblick nicht mit.',
    _ =>
      '$count Sätze weichen stark ab. '
          'Offene Sätze zählen im Rückblick nicht mit.',
  };
}

class _OutlierCard extends StatelessWidget {
  const _OutlierCard({
    required this.outlier,
    required this.unit,
    required this.today,
    required this.failures,
    required this.actions,
    super.key,
  });

  final SetOutlier outlier;
  final WeightUnit unit;
  final DateTime today;
  final int failures;
  final YearCheckActions actions;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final hint = GainerTypography.meta.copyWith(color: colors.secondaryText);
    return GainerCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          MergeSemantics(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  outlier.exerciseName,
                  style: GainerTypography.headline.copyWith(
                    color: colors.primaryText,
                  ),
                ),
                Text(
                  '${formatGermanDate(outlier.startedAtUtc, today: today)} · '
                  '${_setName(outlier.setLabel)}',
                  style: hint,
                ),
                const SizedBox(height: GainerSpacing.xs),
                _SetValue(outlier: outlier, unit: unit),
                const SizedBox(height: GainerSpacing.xxs),
                if (outlier.usualWeightKg case final kg?)
                  Text(
                    'Üblich sind hier ${formatReviewWeight(kg, unit)} '
                    '${unit.label}.',
                    style: hint,
                  ),
                if (outlier.usualRepetitions case final repetitions?)
                  Text(_usualRepetitions(repetitions), style: hint),
              ],
            ),
          ),
          // Über den Tasten: Dort hat der Nutzer gerade getippt.
          if (failures > 0)
            GainerErrorText(
              yearReviewConfirmError,
              occurrence: failures,
              padding: const EdgeInsets.only(top: GainerSpacing.xs),
            ),
          const SizedBox(height: GainerSpacing.s),
          _buttons(context),
        ],
      ),
    );
  }

  static String _setName(String label) =>
      label == 'D' ? 'Dropsatz' : 'Satz $label';

  static String _usualRepetitions(double repetitions) => repetitions == 1
      ? 'Üblich ist hier 1 Wiederholung.'
      : 'Üblich sind hier ${formatGermanNumber(repetitions)} Wiederholungen.';

  Widget _buttons(BuildContext context) {
    final correct = GainerPillButton(
      label: 'Korrigieren',
      variant: GainerPillVariant.tonal,
      expand: true,
      compact: true,
      onPressed: () => actions.correct(outlier),
    );
    final confirm = GainerPillButton(
      label: 'Stimmt so',
      variant: GainerPillVariant.tonal,
      expand: true,
      compact: true,
      onPressed: () {
        GainerHaptics.selection();
        actions.confirm(outlier);
      },
    );
    if (MediaQuery.textScalerOf(context).scale(17) / 17 >= _stackActionsFrom) {
      return Column(
        children: [
          correct,
          const SizedBox(height: GainerSpacing.xs),
          confirm,
        ],
      );
    }
    return Row(
      children: [
        Expanded(child: correct),
        const SizedBox(width: GainerSpacing.xs),
        Expanded(child: confirm),
      ],
    );
  }
}

/// „62,5 kg × 101“ mit der auffälligen Zahl fett in der Warnfarbe.
class _SetValue extends StatelessWidget {
  const _SetValue({required this.outlier, required this.unit});

  final SetOutlier outlier;
  final WeightUnit unit;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final normal = GainerTypography.titleLarge.copyWith(
      color: colors.primaryText,
      fontWeight: FontWeight.w400,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    final marked = normal.copyWith(
      color: colors.warning,
      fontWeight: FontWeight.w700,
    );
    final weight = outlier.set.weightKg ?? 0;
    final repetitions = TextSpan(
      text: '${outlier.set.repetitions}',
      style: outlier.usualRepetitions == null ? null : marked,
    );
    return Text.rich(
      TextSpan(
        style: normal,
        children: [
          if (weight > 0) ...[
            TextSpan(
              text: formatReviewWeight(weight, unit),
              style: outlier.usualWeightKg == null ? null : marked,
            ),
            TextSpan(text: ' ${unit.label} × '),
            repetitions,
          ] else ...[
            repetitions,
            const TextSpan(text: ' Wiederholungen'),
          ],
        ],
      ),
    );
  }
}
