import 'package:flutter/cupertino.dart';
import 'package:flutter/semantics.dart';

import '../../../domain/models/training/training_schedule.dart';
import '../../../domain/models/training/workout_model.dart';
import '../../core/components/components.dart';
import '../../core/theme.dart';
import 'active_workout_controller.dart';
import 'schedule_day_actions.dart';
import 'training_schedule_format.dart';
import 'workout_elapsed_text.dart';

/// Karte „Heute“ nach `training-schedule` („Heutiges Training im
/// Trainings-Tab“): geplantes Training mit „Starten“, erledigt, Ruhetag mit
/// dem nächsten Training oder „Rhythmus einrichten“. Der ruhige Knopf „…“
/// oben rechts öffnet ein Pull-down mit den zulässigen Tagesaktionen, bei
/// mehreren Trainings heute je Training ein Abschnitt mit dessen Namen; die
/// gewählte meldet [onActions] mit `choice`, ohne weiteres Sheet. Langes
/// Drücken und die VoiceOver-Aktion „Tagesaktionen“ melden ohne `choice`
/// und öffnen so das Kontext-Sheet. Läuft ein Training, zeigt die Karte es
/// mit Laufzeit und „Fortsetzen“ statt „Starten“, sofern [activeWorkout]
/// und [onResume] gesetzt sind.
class TrainingTodayCard extends StatelessWidget {
  const TrainingTodayCard({
    required this.projection,
    required this.onStart,
    required this.onSetup,
    required this.onActions,
    this.activeWorkout,
    this.onResume,
    this.clock,
    super.key,
  });

  /// Aktives Training des Kontos; die Karte hört darauf.
  final ActiveWorkoutController? activeWorkout;

  /// Öffnet das laufende Training.
  final VoidCallback? onResume;

  /// Uhr für die Laufzeit; Standard ist die Systemzeit.
  final DateTime Function()? clock;

  final TrainingScheduleProjection projection;

  /// Startet ein Training aus dem Plan wie aus der Planliste.
  final ValueChanged<String> onStart;
  final VoidCallback onSetup;

  /// Tagesaktionen für ein Training von heute; `choice` ist die im Menü „…“
  /// gewählte Aktion und fehlt bei langem Drücken.
  final ScheduledTrainingActionsCallback onActions;

  @override
  Widget build(BuildContext context) {
    final controller = activeWorkout;
    if (controller == null || onResume == null) return _build(context);
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) => _build(context),
    );
  }

  Widget _build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final running = onResume == null ? null : activeWorkout?.active;
    if (running != null) return _resume(colors, running);
    if (projection.schedule == null) return _setup(colors);

    final trainings = projection.day(projection.today).trainings;
    final open = trainings.where((t) => t.isOpen).toList();
    final done = trainings
        .where((t) => t.status == ScheduledTrainingStatus.done)
        .toList();
    final away = trainings.where(_isAway).toList();
    final actionable = trainings
        .where((t) => projection.actionsFor(t).isNotEmpty)
        .toList();

    final (:eyebrow, :name, :lines) = _headline(open, done, away);

    // Verschieben oder Auslassen braucht man genau dann, wenn der Plan nicht
    // passt; ein sichtbarer Knopf findet sich ohne Wissen um langes Drücken.
    void openActions() {
      GainerHaptics.confirm();
      _openActions(context, actionable);
    }

    final card = GainerCard(
      child: _content(
        colors,
        title: _Title(eyebrow: eyebrow, name: name),
        lines: lines,
        open: open,
        showDoneIcon: open.isEmpty && done.isNotEmpty,
        menu: actionable.isEmpty ? null : _menu(actionable),
      ),
    );
    if (actionable.isEmpty) {
      return KeyedSubtree(
        key: const ValueKey('training-today-card'),
        child: card,
      );
    }
    // Langes Drücken öffnet die Tagesaktionen ebenfalls, für VoiceOver auch als
    // Aktion „Tagesaktionen“. Die Karte selbst hat keine Tippaktion, ist also
    // kein Button und zeigt beim Scrollen keine Hervorhebung.
    return Semantics(
      key: const ValueKey('training-today-card'),
      container: true,
      // „Starten“ bleibt ein eigener Button, statt in die Karte zu verschmelzen.
      explicitChildNodes: true,
      customSemanticsActions: {
        const CustomSemanticsAction(label: 'Tagesaktionen'): openActions,
      },
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        excludeFromSemantics: true,
        onLongPress: openActions,
        child: card,
      ),
    );
  }

  static bool _isAway(ScheduledTraining training) =>
      training.status == ScheduledTrainingStatus.moved ||
      training.status == ScheduledTrainingStatus.skipped;

  /// Pull-down „…“ mit den zulässigen Aktionen. Bei mehreren Trainings
  /// heute steht je Training ein Abschnitt mit dessen Namen als Überschrift,
  /// statt jedem Eintrag ein Präfix („Pull: Überspringen“) zu geben. Der
  /// Knopf steht ohne Fläche im Kartenkopf, damit er leiser ist als Titel
  /// und „Starten“.
  Widget _menu(List<ScheduledTraining> actionable) {
    final named = actionable.length > 1;
    return GainerMenuButton(
      buttonKey: const ValueKey('training-today-actions'),
      icon: CupertinoIcons.ellipsis_circle,
      semanticLabel: 'Tagesaktionen',
      plain: true,
      sections: [
        for (final training in actionable)
          GainerMenuSection(
            title: named ? training.planName : null,
            items: [
              for (final entry in scheduledTrainingMenuEntries(
                projection,
                training,
              ))
                GainerMenuItem(
                  label: entry.label,
                  icon: entry.icon,
                  subtitle: entry.hint,
                  onPressed: () => onActions(training, choice: entry.choice),
                ),
            ],
          ),
      ],
    );
  }

  Widget _content(
    GainerColors colors, {
    required _Title title,
    required List<String> lines,
    required List<ScheduledTraining> open,
    required bool showDoneIcon,
    Widget? menu,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            if (showDoneIcon) ...[
              Icon(
                CupertinoIcons.checkmark_circle_fill,
                size: 22,
                color: colors.accent,
              ),
              const SizedBox(width: GainerSpacing.xs),
            ],
            Expanded(child: title),
            ?menu,
          ],
        ),
        for (final line in lines) ...[
          const SizedBox(height: GainerSpacing.xxs),
          Text(
            line,
            style: GainerTypography.label.copyWith(color: colors.secondaryText),
          ),
        ],
        if (open.isNotEmpty) ...[
          const SizedBox(height: GainerSpacing.s),
          GainerPillButton(
            key: const ValueKey('training-today-start'),
            label: 'Starten',
            icon: CupertinoIcons.play_fill,
            expand: true,
            onPressed: () => onStart(open.first.planId),
          ),
        ],
      ],
    );
  }

  /// Titel und Zusatzzeilen der Karte je nach Stand von heute. Der Titel
  /// besteht aus einer Beschriftung („Heute“) und dem Plannamen.
  ({String eyebrow, String name, List<String> lines}) _headline(
    List<ScheduledTraining> open,
    List<ScheduledTraining> done,
    List<ScheduledTraining> away,
  ) {
    final today = projection.today;
    final String eyebrow;
    final String name;
    final lines = <String>[];
    if (open.isNotEmpty) {
      eyebrow = 'Heute';
      name = open.first.planName;
      if (open.length > 1) {
        lines.add('Danach: ${open.skip(1).map((t) => t.planName).join(', ')}');
      }
      if (done.isNotEmpty) {
        lines.add('Erledigt: ${done.map((t) => t.planName).join(', ')}');
      }
    } else if (done.isNotEmpty) {
      eyebrow = 'Heute erledigt';
      name = done.map((t) => t.planName).join(', ');
    } else {
      eyebrow = 'Ruhetag';
      name = _restTitle();
    }
    for (final training in away) {
      lines.add(
        '${training.planName}: ${scheduledStatusLabel(training, today)}',
      );
    }
    return (eyebrow: eyebrow, name: name, lines: lines);
  }

  /// Ruhetag: der nächste geplante Tag, ohne ihn nur „Ruhetag“.
  String _restTitle() {
    final today = projection.today;
    final next = projection.nextPlannedAfter(today);
    if (next == null) return '';
    return 'Nächstes: ${next.planName} am ${scheduleDayShort(next.date, today)}';
  }

  Future<void> _openActions(
    BuildContext context,
    List<ScheduledTraining> actionable,
  ) async {
    if (actionable.length == 1) {
      onActions(actionable.single);
      return;
    }
    final chosen = await showGainerActionSheet<ScheduledTraining>(
      context: context,
      title: 'Heute',
      groups: [
        [
          for (final training in actionable)
            GainerSheetAction(
              label: training.planName,
              icon: CupertinoIcons.flame,
              value: training,
              hint: scheduledStatusLabel(training, projection.today),
            ),
        ],
      ],
    );
    if (chosen != null) onActions(chosen);
  }

  /// Laufendes Training: Titel, Laufzeit und „Fortsetzen“. Ein zweites
  /// Training ließe sich ohnehin nicht starten.
  Widget _resume(GainerColors colors, Workout running) {
    return KeyedSubtree(
      key: const ValueKey('training-today-card'),
      child: GainerCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(CupertinoIcons.timer, size: 20, color: colors.accent),
                const SizedBox(width: GainerSpacing.xs),
                Expanded(
                  child: _Title(eyebrow: 'Läuft', name: running.title),
                ),
              ],
            ),
            const SizedBox(height: GainerSpacing.xxs),
            DefaultTextStyle(
              style: GainerTypography.label.copyWith(
                color: colors.secondaryText,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
              child: WorkoutElapsedText(
                startedAtUtc: running.startedAtUtc,
                now: clock ?? DateTime.now,
                prefix: 'Trainingszeit ',
              ),
            ),
            const SizedBox(height: GainerSpacing.s),
            GainerPillButton(
              key: const ValueKey('training-today-resume'),
              label: 'Fortsetzen',
              icon: CupertinoIcons.play_fill,
              expand: true,
              onPressed: onResume,
            ),
          ],
        ),
      ),
    );
  }

  Widget _setup(GainerColors colors) {
    return GainerCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Heute',
            style: GainerTypography.cardTitle.copyWith(
              color: colors.primaryText,
            ),
          ),
          const SizedBox(height: GainerSpacing.xxs),
          Text(
            'Lege fest, an welchen Tagen du welchen Plan trainierst.',
            style: GainerTypography.label.copyWith(color: colors.secondaryText),
          ),
          const SizedBox(height: GainerSpacing.s),
          GainerPillButton(
            key: const ValueKey('training-today-setup'),
            label: 'Rhythmus einrichten',
            icon: CupertinoIcons.calendar,
            variant: GainerPillVariant.tonal,
            expand: true,
            onPressed: onSetup,
          ),
        ],
      ),
    );
  }
}

/// Titel der Karte: „Heute: Push“ in einer Zeile. Bei großer Schrift steht
/// die Beschriftung („Heute“) als eigene Zeile über dem Plannamen, damit der
/// Name nicht mitten im Wort umbricht.
class _Title extends StatelessWidget {
  const _Title({required this.eyebrow, required this.name});

  final String eyebrow;

  /// Leer: Nur die Beschriftung steht da (etwa „Ruhetag“).
  final String name;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final style = GainerTypography.cardTitle.copyWith(
      color: colors.primaryText,
    );
    if (name.isEmpty) return Text(eyebrow, style: style);
    final stacked = MediaQuery.textScalerOf(context).scale(1) >= 1.5;
    if (!stacked) {
      // Der Ruhetag nennt den nächsten Tag mit Mittelpunkt statt Doppelpunkt.
      final separator = eyebrow == 'Ruhetag' ? ' · ' : ': ';
      return Text('$eyebrow$separator$name', style: style);
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          eyebrow,
          style: GainerTypography.label.copyWith(color: colors.secondaryText),
        ),
        Text(name, style: style),
      ],
    );
  }
}
