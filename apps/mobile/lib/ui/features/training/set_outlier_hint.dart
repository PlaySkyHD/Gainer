import 'package:flutter/cupertino.dart';

import '../../../domain/models/german_number_format.dart';
import '../../../domain/models/training/set_outliers.dart';
import '../../../domain/models/training/workout_input.dart';
import '../../core/components/components.dart';
import '../../core/theme.dart';
import 'set_row.dart';
import 'timed_values_format.dart';

/// Ab dieser Textgröße stehen die beiden Tasten untereinander.
const _stackActionsFrom = 1.3;

const _confirmError = 'Das ließ sich nicht speichern. Versuche es noch einmal.';

/// „Üblich sind hier 80 kg und 8 Wdh.“ mit den auffälligen Werten.
String _usualValues(SetOutlier outlier, WeightUnit unit) => _usualSentence(
  outlier,
  unit,
  weightUnit: unit.label,
  repetition: 'Wdh.',
  repetitions: 'Wdh.',
);

/// Wie der Hinweis, mit ausgeschriebenen Einheiten für VoiceOver.
String spokenUsualValues(SetOutlier outlier, WeightUnit unit) => _usualSentence(
  outlier,
  unit,
  weightUnit: spokenWeightUnit(unit),
  repetition: 'Wiederholung',
  repetitions: 'Wiederholungen',
);

String _usualSentence(
  SetOutlier outlier,
  WeightUnit unit, {
  required String weightUnit,
  required String repetition,
  required String repetitions,
}) {
  final kg = outlier.usualWeightKg;
  final count = outlier.usualRepetitions;
  final single = count == 1;
  final values = [
    if (kg != null)
      '${formatGermanNumber(unit.fromKg(kg), maxDecimals: 2)} $weightUnit',
    if (count != null)
      '${formatGermanNumber(count)} ${single ? repetition : repetitions}',
  ].join(' und ');
  return kg == null && single
      ? 'Üblich ist hier $values'
      : 'Üblich sind hier $values';
}

/// Platz für den Hinweis unter einem Satz des laufenden Trainings (#1334).
/// Ohne [outlier] ist er leer; Erscheinen und Verschwinden ändern die Höhe
/// weich. Liegt außerhalb der Satzzeile, deren Schrift gedeckelt ist.
class SetOutlierHintSlot extends StatelessWidget {
  const SetOutlierHintSlot({
    required this.outlier,
    required this.unit,
    required this.failures,
    required this.onCorrect,
    required this.onConfirm,
    super.key,
  });

  final SetOutlier? outlier;
  final WeightUnit unit;

  /// Fehlgeschlagene Versuche, „Stimmt so“ zu speichern.
  final int failures;
  final VoidCallback onCorrect;
  final VoidCallback onConfirm;

  @override
  Widget build(BuildContext context) => GainerAnimatedSize(
    duration: const Duration(milliseconds: 220),
    curve: Curves.easeOutCubic,
    alignment: Alignment.topCenter,
    child: switch (outlier) {
      null => const SizedBox(width: double.infinity),
      final outlier => _hint(context, outlier),
    },
  );

  Widget _hint(BuildContext context, SetOutlier outlier) {
    final colors = GainerDesign.colorsOf(context);
    final setName = 'Satz ${outlier.setLabel}';
    return Padding(
      padding: const EdgeInsets.only(
        left: SetGrid.sideWidth + SetGrid.gap,
        top: GainerSpacing.xs,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Eigenes Element vor den Tasten; sonst läse VoiceOver alles
          // zusammen.
          Semantics(
            container: true,
            child: Text(
              _usualValues(outlier, unit),
              semanticsLabel: spokenUsualValues(outlier, unit),
              style: GainerTypography.footnote.copyWith(
                color: colors.warning,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          if (failures > 0)
            GainerErrorText(
              _confirmError,
              occurrence: failures,
              padding: const EdgeInsets.only(top: GainerSpacing.xs),
            ),
          const SizedBox(height: GainerSpacing.xs),
          SetOutlierActions(
            correctLabel: '$setName korrigieren',
            confirmLabel: '$setName stimmt so',
            onCorrect: onCorrect,
            onConfirm: onConfirm,
          ),
        ],
      ),
    );
  }
}

/// „Korrigieren“ und „Stimmt so“ zu einem auffälligen Satz, im Training und
/// auf der Prüfseite des Jahresrückblicks. Bei großer Schrift untereinander.
class SetOutlierActions extends StatelessWidget {
  const SetOutlierActions({
    required this.onCorrect,
    required this.onConfirm,
    this.correctLabel,
    this.confirmLabel,
    super.key,
  });

  final VoidCallback onCorrect;
  final VoidCallback onConfirm;

  /// Namen für VoiceOver; ohne sie gilt die Beschriftung.
  final String? correctLabel;
  final String? confirmLabel;

  @override
  Widget build(BuildContext context) {
    final correct = _button('Korrigieren', correctLabel, onCorrect);
    final confirm = _button('Stimmt so', confirmLabel, () {
      GainerHaptics.selection();
      onConfirm();
    });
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

  Widget _button(String label, String? spoken, VoidCallback onPressed) {
    final button = GainerPillButton(
      label: label,
      variant: GainerPillVariant.tonal,
      expand: true,
      compact: true,
      onPressed: onPressed,
    );
    if (spoken == null) return button;
    return Semantics(
      container: true,
      button: true,
      label: spoken,
      onTap: onPressed,
      excludeSemantics: true,
      child: button,
    );
  }
}
