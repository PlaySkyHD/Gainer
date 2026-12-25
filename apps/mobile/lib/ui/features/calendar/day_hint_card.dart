import 'package:flutter/cupertino.dart';
import 'package:flutter/semantics.dart';

import '../../../domain/models/training/day_hint.dart';
import '../../../domain/models/training/training_analysis.dart';
import '../../../domain/models/training/training_schedule.dart';
import '../../../domain/models/training/workout_input.dart';
import '../../core/components/components.dart';
import '../../core/theme.dart';
import '../training/training_analysis_screen.dart' show recommendationText;
import '../training/training_schedule_format.dart';

/// So viele Übungen nennt der Hinweis zu einer Bremse, danach „N weitere“.
const _shownExercises = 2;

const _analysisAction = 'Analyse ansehen';

/// Titel, Begründung und Aktion eines Tageshinweises.
({String title, String text, String action}) dayHintTexts(
  DayHint hint, {
  required LocalDay today,
  required WeightUnit unit,
}) => switch (hint) {
  DeloadHint(:final exercise) => (
    title: '${exercise.name}: leichter trainieren',
    text: recommendationText(exercise.recommendation, unit),
    action: _analysisAction,
  ),
  ShortNightHint(:final sleepMinutes, :final exerciseNames) => (
    title: 'Kurze Nacht: Gewicht halten',
    text:
        'Letzte Nacht ${formatSleepDuration(sleepMinutes)} Schlaf. '
        'Betrifft: ${_affected(exerciseNames)}',
    action: _analysisAction,
  ),
  RecoveryHint(:final brake, :final exerciseNames) => (
    title: 'Ruhepuls und HRV auffällig: Gewicht halten',
    text: '${brake.text(', ')}. Betrifft: ${_affected(exerciseNames)}',
    action: _analysisAction,
  ),
  MissedTrainingHint(:final training) => (
    title:
        '${training.planName} vom ${_missedDay(training.date, today)} '
        'verpasst',
    text: 'Du kannst es heute nachholen.',
    action: 'Optionen ansehen',
  ),
  StagnationHint(:final exercise) => (
    title: '${exercise.name}: Reiz wechseln',
    text: recommendationText(exercise.recommendation, unit),
    action: _analysisAction,
  ),
};

/// „Kniebeugen, Beinpresse und 1 weitere“.
String _affected(List<String> names) {
  final shown = names.take(_shownExercises).join(', ');
  final more = names.length - _shownExercises;
  return more > 0 ? '$shown und $more weitere' : shown;
}

/// „Montag“, vor genau einer Woche mit Datum: Der Wochentag allein läse sich
/// dann als heute (wie bei `scheduleDayShort`).
String _missedDay(LocalDay day, LocalDay today) => day.daysUntil(today) < 7
    ? scheduleWeekdayLong(day.weekday - 1)
    : scheduleDateLabel(day, today: today);

/// Karte „Heute wichtig“ unter dem Trainingspanel: Kennung, Titel,
/// Begründung und eine Aktion als Textzeile, nie als Signaltaste. × oben
/// rechts blendet die Hinweise für heute aus.
///
/// VoiceOver liest Kennung, Titel und Text als ein Element, danach die
/// Aktion und zuletzt ×.
class DayHintCard extends StatelessWidget {
  const DayHintCard({
    required this.hint,
    required this.today,
    required this.weightUnit,
    required this.onOpen,
    required this.onDismiss,
    super.key,
  });

  final DayHint hint;
  final LocalDay today;
  final WeightUnit weightUnit;
  final VoidCallback onOpen;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final texts = dayHintTexts(hint, today: today, unit: weightUnit);
    return Semantics(
      key: const ValueKey('day-hint-card'),
      container: true,
      explicitChildNodes: true,
      child: Stack(
        children: [
          GainerCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Semantics(
                  container: true,
                  sortKey: const OrdinalSortKey(0),
                  label: 'Heute wichtig. ${texts.title}. ${texts.text}',
                  excludeSemantics: true,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Rechts bleibt Platz für ×, das über der Karte liegt.
                      Padding(
                        padding: const EdgeInsets.only(right: GainerSpacing.l),
                        child: gainerPanelKennung(context, 'Heute wichtig'),
                      ),
                      const SizedBox(height: GainerSpacing.s),
                      Text(
                        texts.title,
                        style: GainerTypography.headline.copyWith(
                          color: colors.primaryText,
                        ),
                      ),
                      const SizedBox(height: GainerSpacing.xxs),
                      Text(
                        texts.text,
                        style: GainerTypography.meta.copyWith(
                          color: colors.secondaryText,
                        ),
                      ),
                    ],
                  ),
                ),
                Semantics(
                  container: true,
                  sortKey: const OrdinalSortKey(1),
                  child: GainerTextAction(
                    key: const ValueKey('day-hint-action'),
                    label: texts.action,
                    chevron: true,
                    onPressed: onOpen,
                  ),
                ),
              ],
            ),
          ),
          Positioned(
            top: 0,
            right: 0,
            child: Semantics(
              container: true,
              sortKey: const OrdinalSortKey(2),
              child: GainerToolbarButton(
                key: const ValueKey('day-hint-dismiss'),
                icon: CupertinoIcons.xmark,
                semanticLabel: 'Hinweis für heute ausblenden',
                compact: true,
                onPressed: onDismiss,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
