import 'package:flutter/cupertino.dart';

import '../../../domain/models/training/exercise_alternatives.dart';
import '../../../domain/models/training/exercise_context.dart';
import '../../../domain/models/training/muscle_volume.dart' show MuscleRole;
import '../../../domain/models/training/muscles.dart';
import '../../../domain/models/training/training_analysis.dart';
import '../../core/components/components.dart';
import '../../core/theme.dart';
import '../cardio/cardio_format.dart' show formatCardioNumber;

/// Muskeln als lesbare Liste, z. B. „Latissimus, Bizeps“.
String formatMuscles(List<Muscle> muscles) =>
    muscles.isEmpty ? '–' : muscles.map((muscle) => muscle.label).join(', ');

String _muscleName(Muscle? muscle, MuscleRole? role) {
  final label = muscle?.label ?? 'Muskel';
  return role == MuscleRole.secondary ? '$label (Hilfsmuskel)' : label;
}

String _sets(double? value) => formatCardioNumber(value ?? 0);

/// Überschrift eines Grundes.
String analysisCauseTitle(AnalysisCause cause) => switch (cause.kind) {
  AnalysisCauseKind.muscleVolumeDecreased =>
    '${_muscleName(cause.muscle, cause.role)}: weniger Sätze',
  AnalysisCauseKind.muscleVolumeIncreased =>
    '${_muscleName(cause.muscle, cause.role)}: mehr Sätze',
  AnalysisCauseKind.sharedMuscleFatigue =>
    'Ermüdung bei ${cause.otherExerciseName}',
  AnalysisCauseKind.overallFatigue => 'Insgesamt ermüdet',
};

/// Beleg eines Grundes mit beschrifteten Zahlen.
String analysisCauseEvidence(AnalysisCause cause) => switch (cause.kind) {
  AnalysisCauseKind.muscleVolumeDecreased ||
  AnalysisCauseKind.muscleVolumeIncreased =>
    '${formatSigned(cause.changePercent ?? 0, suffix: ' %', format: formatCardioNumber)} '
        'Sätze je Woche: ${_sets(cause.firstHalfSetsPerWeek)} → '
        '${_sets(cause.secondHalfSetsPerWeek)} (erste gegen zweite '
        'Zeitraumhälfte)',
  AnalysisCauseKind.sharedMuscleFatigue =>
    'Gleicher Hauptmuskel: ${cause.muscle?.label ?? 'Muskel'}',
  AnalysisCauseKind.overallFatigue =>
    '${cause.exercisesWithFatigue} von ${cause.eligibleExercises} Übungen '
        'mit Hinweisen',
};

/// Gründe einer stagnierenden oder sinkenden Übung.
class AnalysisCausesSection extends StatelessWidget {
  const AnalysisCausesSection({required this.causes, super.key});

  final List<AnalysisCause> causes;

  @override
  Widget build(BuildContext context) {
    return GainerGroupedSection(
      key: const ValueKey('analysis-causes'),
      header: 'Mögliche Ursachen',
      footer:
          'Wochensätze aller Übungen je Muskel, Hilfsmuskeln zählen halb. '
          'Hinweise ab ±20 %.',
      children: [
        if (causes.isEmpty)
          const GainerListRow(title: 'Keine Hinweise')
        else
          for (final cause in causes)
            GainerListRow(
              leadingIcon: CupertinoIcons.link,
              title: analysisCauseTitle(cause),
              subtitle: analysisCauseEvidence(cause),
            ),
      ],
    );
  }
}

String _equipmentNote(ExerciseAlternative alternative) =>
    switch (alternative.sameEquipment) {
      true => 'gleiches Gerät',
      false => 'anderes Gerät',
      null => 'Gerät unbekannt',
    };

/// Unterzeile einer Alternative: gemeinsame Muskeln und Gerät.
String alternativeSubtitle(ExerciseAlternative alternative) => [
  formatMuscles([
    ...alternative.sharedPrimaryMuscles,
    ...alternative.sharedOtherMuscles,
  ]),
  _equipmentNote(alternative),
].join(' · ');

/// Alternativen nach Muskelüberschneidung; [onOpen] öffnet eine Übung.
class ExerciseAlternativesSection extends StatelessWidget {
  const ExerciseAlternativesSection({
    required this.alternatives,
    this.onOpen,
    super.key,
  });

  final List<ExerciseAlternative> alternatives;
  final void Function(ExerciseAlternative alternative)? onOpen;

  @override
  Widget build(BuildContext context) {
    final open = onOpen;
    return GainerGroupedSection(
      key: const ValueKey('exercise-alternatives'),
      header: 'Alternativen',
      footer:
          'Nach gemeinsamen Muskeln: Hauptmuskel 4, Haupt- und Hilfsmuskel '
          '2, Hilfsmuskel 1 Punkt.',
      children: [
        if (alternatives.isEmpty)
          const GainerListRow(title: 'Keine Übung mit gleichem Hauptmuskel')
        else
          for (final alternative in alternatives)
            GainerListRow(
              key: ValueKey('alternative-${alternative.exerciseId}'),
              title: alternative.name,
              subtitle: alternativeSubtitle(alternative),
              value: '${alternative.score} Punkte',
              showChevron: open != null,
              onTap: open == null ? null : () => open(alternative),
            ),
      ],
    );
  }
}

/// Muskeln, Pläne und Wochenanteile einer Übung.
class ExerciseContextSections extends StatelessWidget {
  const ExerciseContextSections({required this.context, super.key});

  final ExerciseContext context;

  @override
  Widget build(BuildContext buildContext) {
    final item = context;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        GainerGroupedSection(
          key: const ValueKey('context-muscles'),
          header: 'Muskeln',
          children: [
            GainerListRow(
              title: 'Hauptmuskeln',
              subtitle: formatMuscles(item.muscles.primary),
            ),
            GainerListRow(
              title: 'Hilfsmuskeln',
              subtitle: formatMuscles(item.muscles.secondary),
            ),
            if (item.exercise.equipment case final equipment?
                when equipment.trim().isNotEmpty)
              GainerListRow(title: 'Gerät', value: equipment.trim()),
          ],
        ),
        const SizedBox(height: GainerSpacing.m),
        GainerGroupedSection(
          key: const ValueKey('context-shares'),
          header: 'Anteil am Wochenvolumen',
          footer:
              'Arbeitssätze je Woche in 3 Monaten, Hilfsmuskeln zählen halb.',
          children: [
            if (item.muscleShares.isEmpty)
              const GainerListRow(title: 'Keine Muskeln hinterlegt')
            else
              for (final share in item.muscleShares)
                GainerListRow(
                  title: _muscleName(share.muscle, share.role),
                  subtitle:
                      '${_sets(share.exerciseSetsPerWeek)} von '
                      '${_sets(share.muscleSetsPerWeek)} Sätzen je Woche',
                  value: switch (share.sharePercent) {
                    final percent? => '${formatCardioNumber(percent)} %',
                    null => '–',
                  },
                ),
          ],
        ),
        const SizedBox(height: GainerSpacing.m),
        GainerGroupedSection(
          key: const ValueKey('context-plans'),
          header: 'Pläne',
          children: [
            if (item.plans.isEmpty)
              const GainerListRow(title: 'In keinem aktiven Plan')
            else
              for (final plan in item.plans)
                GainerListRow(
                  title: plan.planName,
                  subtitle: _planSubtitle(plan),
                  value: '${plan.workingSets} Sätze',
                ),
          ],
        ),
      ],
    );
  }

  String _planSubtitle(ExercisePlanUse plan) {
    final warmups = switch (plan.warmupSets) {
      0 => null,
      1 => '1 Aufwärmsatz',
      final count => '$count Aufwärmsätze',
    };
    return [
      'Übung ${plan.position} von ${plan.entryCount}',
      ?warmups,
      ?plan.notes,
    ].join(' · ');
  }
}
