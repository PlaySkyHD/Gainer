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

/// Aufbau der Karte „Heute“.
enum TrainingTodayLayout {
  /// Titel „Heute: Push“ in einer Zeile mit „Starten“ (Trainings-Tab).
  inline,

  /// Panel der Übersicht (Spec 9.1): Kennung „HEUTE · TRAINING“ mit „…“,
  /// der Planname groß, darunter die Übungen und die Signaltaste „Training
  /// starten“. Ruhetag und erledigtes Training stehen als kompakte Zeile
  /// ohne Taste.
  panel,
}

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
///
/// In der Reihenfolge (Spec „Heute-Karte in der Reihenfolge“) zeigt die
/// Karte statt eines Tagesplans den Plan „als Nächstes“ mit „Starten“, nach
/// einem heute beendeten Training „Heute erledigt: B · Als Nächstes: C“ ohne
/// Taste und ohne aktiven Plan „Rhythmus bearbeiten“; mit Wochenziel
/// zusätzlich den Wochenfortschritt. Das Menü „…“ bietet dort nur
/// „Überspringen“ und „Als Nächstes festlegen“ und meldet die Wahl über
/// [onSequenceAction]; langes Drücken und die VoiceOver-Aktion
/// „Tagesaktionen“ bieten dieselben Aktionen im Kontext-Sheet an.
class TrainingTodayCard extends StatelessWidget {
  const TrainingTodayCard({
    required this.projection,
    required this.onStart,
    required this.onSetup,
    required this.onActions,
    this.activeWorkout,
    this.onResume,
    this.clock,
    this.layout = TrainingTodayLayout.inline,
    this.exerciseNamesOf,
    this.onSequenceAction,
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

  /// Aufbau der Karte; die Übersicht zeigt sie als Panel.
  final TrainingTodayLayout layout;

  /// Übungen eines Plans in Planreihenfolge für die Zeile unter dem
  /// Plannamen; nur im Panel. Ohne Wert entfällt die Zeile.
  final List<String> Function(String planId)? exerciseNamesOf;

  /// Tagesaktion der Reihenfolge aus dem Menü „…“; ohne Wert hat die Karte
  /// dort kein Menü.
  final ValueChanged<SequenceAction>? onSequenceAction;

  /// So viele Übungen nennt die Zeile unter dem Plannamen, danach „N
  /// weitere“.
  static const shownExercises = 3;

  /// Ob die Karte eine Signaltaste zeigt: „Training starten“ für ein offenes
  /// Training von heute oder „Fortsetzen“ für ein laufendes. Ruhetag,
  /// erledigtes Training und „Rhythmus einrichten“ haben keine. Die
  /// Übersicht macht „Check-in eintragen“ nur ohne sie zur Signaltaste, damit
  /// nie zwei Signaltasten zu sehen sind.
  static bool showsMainAction(
    TrainingScheduleProjection projection, {
    required bool running,
  }) {
    if (running) return true;
    final schedule = projection.schedule;
    if (schedule == null) return false;
    if (schedule.isSequence) {
      return projection.nextInSequence() != null &&
          projection.finishedOn(projection.today).isEmpty;
    }
    return projection.day(projection.today).trainings.any((t) => t.isOpen);
  }

  bool get _panel => layout == TrainingTodayLayout.panel;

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
    if (running != null) {
      return KeyedSubtree(
        key: _todayCardKey,
        child: _panel
            ? _PanelResume(running: running, onResume: onResume, clock: clock)
            : _resume(colors, running),
      );
    }
    final schedule = projection.schedule;
    if (schedule == null) {
      return _panel ? _PanelSetup(onSetup: onSetup) : _setup(colors);
    }
    if (schedule.isSequence) {
      return KeyedSubtree(
        key: _todayCardKey,
        child: _SequenceToday(
          projection: projection,
          panel: _panel,
          onStart: onStart,
          onEdit: onSetup,
          onAction: onSequenceAction,
          exerciseLine: _exerciseLine,
        ),
      );
    }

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
    final menu = actionable.isEmpty ? null : _menu(actionable);

    // Verschieben oder Auslassen braucht man genau dann, wenn der Plan nicht
    // passt; ein sichtbarer Knopf findet sich ohne Wissen um langes Drücken.
    void openActions() {
      GainerHaptics.confirm();
      _openActions(context, actionable);
    }

    final Widget card;
    if (_panel) {
      card = _PanelToday(
        menu: menu,
        child: _panelBody(open, done.isNotEmpty, name: name, lines: lines),
      );
    } else {
      card = GainerCard(
        child: _content(
          colors,
          title: _Title(eyebrow: eyebrow, name: name),
          lines: lines,
          open: open,
          showDoneIcon: open.isEmpty && done.isNotEmpty,
          menu: menu,
        ),
      );
    }
    if (actionable.isEmpty) {
      return KeyedSubtree(key: _todayCardKey, child: card);
    }
    // Langes Drücken öffnet die Tagesaktionen ebenfalls, für VoiceOver auch als
    // Aktion „Tagesaktionen“. Die Karte selbst hat keine Tippaktion, ist also
    // kein Button und zeigt beim Scrollen keine Hervorhebung.
    return Semantics(
      key: _todayCardKey,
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

  /// Inhalt des Panels: offenes Training mit „Training starten“, sonst die
  /// kompakte Zeile „Push · erledigt“ bzw. „Ruhetag“.
  Widget _panelBody(
    List<ScheduledTraining> open,
    bool done, {
    required String name,
    required List<String> lines,
  }) {
    if (open.isNotEmpty) {
      return _PlanStart(
        name: name,
        exercises: _exerciseLine(open.first.planId),
        lines: lines,
        onStart: () => onStart(open.first.planId),
      );
    }
    if (done) {
      return _CompactToday(done: true, title: '$name · erledigt', lines: lines);
    }
    return _CompactToday(
      done: false,
      title: 'Ruhetag',
      subtitle: _restSubtitle(),
      lines: lines,
    );
  }

  static bool _isAway(ScheduledTraining training) =>
      training.status == ScheduledTrainingStatus.moved ||
      training.status == ScheduledTrainingStatus.skipped;

  /// „Kniebeuge · Bankdrücken · Rudern“, ab der vierten Übung mit „N
  /// weitere“; null ohne Übungen.
  String? _exerciseLine(String planId) {
    final names = exerciseNamesOf?.call(planId) ?? const <String>[];
    if (names.isEmpty) return null;
    final shown = names.take(shownExercises).join(' · ');
    final more = names.length - shownExercises;
    return more > 0 ? '$shown · $more weitere' : shown;
  }

  /// Pull-down „…“ mit den zulässigen Aktionen. Bei mehreren Trainings
  /// heute steht je Training ein Abschnitt mit dessen Namen als Überschrift,
  /// statt jedem Eintrag ein Präfix („Pull: Überspringen“) zu geben. Der
  /// Knopf ist eine kleine Werkzeugtaste im Kartenkopf, leiser als Titel
  /// und „Starten“.
  Widget _menu(List<ScheduledTraining> actionable) {
    final named = actionable.length > 1;
    return GainerMenuButton(
      buttonKey: const ValueKey('training-today-actions'),
      icon: CupertinoIcons.ellipsis,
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
              const TrainingDoneMark(),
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
            key: _todayStartKey,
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
  String _restTitle() => _restSubtitle() ?? '';

  /// „Nächstes: Pull am Do“; null ohne geplantes Training.
  String? _restSubtitle() {
    final today = projection.today;
    final next = projection.nextPlannedAfter(today);
    if (next == null) return null;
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
    return GainerCard(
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
            _setupHint,
            style: GainerTypography.label.copyWith(color: colors.secondaryText),
          ),
          const SizedBox(height: GainerSpacing.s),
          _SetupButton(onSetup: onSetup),
        ],
      ),
    );
  }
}

const _setupHint = 'Lege fest, an welchen Tagen du welchen Plan trainierst.';

/// Kennung der Karte im Panel.
const _todayKennung = 'Heute · Training';

/// Schlüssel der ganzen Karte, unabhängig von Zustand und Aufbau.
const _todayCardKey = ValueKey('training-today-card');

/// Schlüssel des Titels (Planname bzw. laufendes Training).
const _todayTitleKey = ValueKey('training-today-title');

/// Schlüssel der Start-Schaltfläche der Karte „Heute“, auf den Tests zugreifen.
const _todayStartKey = ValueKey('training-today-start');

class _SetupButton extends StatelessWidget {
  const _SetupButton({required this.onSetup});

  final VoidCallback onSetup;

  @override
  Widget build(BuildContext context) => GainerPillButton(
    key: const ValueKey('training-today-setup'),
    label: 'Rhythmus einrichten',
    icon: CupertinoIcons.calendar,
    variant: GainerPillVariant.tonal,
    expand: true,
    onPressed: onSetup,
  );
}

/// Erledigt-Zeichen ohne Signal (Spec 5.3, 9.1): Quadrat mit 1,5-pt-Kontur
/// und Haken in Textfarbe, 20 × 20 mit Radius 5; wächst mit der Schrift.
class TrainingDoneMark extends StatelessWidget {
  const TrainingDoneMark({super.key});

  static const double size = 20;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final side = GainerDesign.glyph(context, size);
    return Container(
      key: const ValueKey('training-done-mark'),
      width: side,
      height: side,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        border: Border.all(color: colors.primaryText, width: 1.5),
        borderRadius: BorderRadius.circular(side / 4),
      ),
      child: GainerGlyphIcon(
        GainerGlyph.squareCheck,
        size: side * .7,
        color: colors.primaryText,
      ),
    );
  }
}

/// Panel mit der Kennung „HEUTE · TRAINING“ und rechts „…“.
class _PanelToday extends StatelessWidget {
  const _PanelToday({
    required this.child,
    this.menu,
    this.kennung = _todayKennung,
  });

  final String kennung;
  final Widget? menu;
  final Widget child;

  @override
  Widget build(BuildContext context) => GainerCard(
    header: GainerPanelHeader(kennung: kennung, trailing: menu),
    child: child,
  );
}

/// Offenes Training: Planname groß, darunter die Übungen und die
/// Signaltaste „Training starten“.
class _PlanStart extends StatelessWidget {
  const _PlanStart({
    required this.name,
    required this.exercises,
    required this.lines,
    required this.onStart,
    this.progress,
  });

  final String name;
  final String? exercises;
  final List<String> lines;
  final VoidCallback onStart;

  /// Wochenfortschritt der Reihenfolge, falls ein Ziel gesetzt ist.
  final WeekProgress? progress;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final meta = GainerTypography.meta.copyWith(color: colors.secondaryText);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          name,
          key: _todayTitleKey,
          style: GainerTypography.titleLarge.copyWith(
            color: colors.primaryText,
          ),
        ),
        if (exercises case final text?) ...[
          const SizedBox(height: GainerSpacing.xxs),
          Text(
            text,
            key: const ValueKey('training-today-exercises'),
            style: meta,
          ),
        ],
        for (final line in lines) ...[
          const SizedBox(height: GainerSpacing.xxs),
          Text(line, style: meta),
        ],
        if (progress case final value?) ...[
          const SizedBox(height: GainerSpacing.xxs),
          WeekProgressLine(progress: value),
        ],
        const SizedBox(height: GainerSpacing.m),
        GainerPillButton(
          key: _todayStartKey,
          label: 'Training starten',
          icon: CupertinoIcons.play_fill,
          expand: true,
          onPressed: onStart,
        ),
      ],
    );
  }
}

/// Ruhetag oder erledigtes Training als kompakte Zeile ohne Taste; erledigt
/// mit Haken-Quadrat in Textfarbe.
class _CompactToday extends StatelessWidget {
  const _CompactToday({
    required this.done,
    required this.title,
    required this.lines,
    this.subtitle,
  });

  final bool done;
  final String title;
  final String? subtitle;
  final List<String> lines;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final meta = GainerTypography.meta.copyWith(color: colors.secondaryText);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            if (done) ...[
              const TrainingDoneMark(),
              const SizedBox(width: GainerSpacing.xs),
            ],
            Expanded(
              child: Text(
                title,
                key: _todayTitleKey,
                style: GainerTypography.headline.copyWith(
                  color: colors.primaryText,
                ),
              ),
            ),
          ],
        ),
        if (subtitle case final text?) ...[
          const SizedBox(height: GainerSpacing.xxs),
          Text(text, style: meta),
        ],
        for (final line in lines) ...[
          const SizedBox(height: GainerSpacing.xxs),
          Text(line, style: meta),
        ],
      ],
    );
  }
}

/// Laufendes Training im Panel: Titel, Signaltaste „Fortsetzen“ und
/// darunter die Trainingszeit.
class _PanelResume extends StatelessWidget {
  const _PanelResume({
    required this.running,
    required this.onResume,
    required this.clock,
  });

  final Workout running;
  final VoidCallback? onResume;
  final DateTime Function()? clock;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    return _PanelToday(
      kennung: 'Läuft · Training',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            running.title,
            key: _todayTitleKey,
            style: GainerTypography.titleLarge.copyWith(
              color: colors.primaryText,
            ),
          ),
          const SizedBox(height: GainerSpacing.m),
          GainerPillButton(
            key: const ValueKey('training-today-resume'),
            label: 'Fortsetzen',
            icon: CupertinoIcons.play_fill,
            expand: true,
            onPressed: onResume,
          ),
          const SizedBox(height: GainerSpacing.xs),
          DefaultTextStyle(
            style: GainerTypography.footnote.copyWith(
              color: colors.secondaryText,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
            textAlign: TextAlign.center,
            child: WorkoutElapsedText(
              startedAtUtc: running.startedAtUtc,
              now: clock ?? DateTime.now,
              prefix: 'Trainingszeit ',
            ),
          ),
        ],
      ),
    );
  }
}

/// Ohne Rhythmus: Hinweis und die tonale Taste „Rhythmus einrichten“.
class _PanelSetup extends StatelessWidget {
  const _PanelSetup({required this.onSetup});

  final VoidCallback onSetup;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    return _PanelToday(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            _setupHint,
            style: GainerTypography.meta.copyWith(color: colors.secondaryText),
          ),
          const SizedBox(height: GainerSpacing.s),
          _SetupButton(onSetup: onSetup),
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

/// Karte „Heute“ in der Reihenfolge, als Zeile im Trainings-Tab oder als
/// Panel der Übersicht.
class _SequenceToday extends StatelessWidget {
  const _SequenceToday({
    required this.projection,
    required this.panel,
    required this.onStart,
    required this.onEdit,
    required this.onAction,
    required this.exerciseLine,
  });

  final TrainingScheduleProjection projection;
  final bool panel;
  final ValueChanged<String> onStart;
  final VoidCallback onEdit;
  final ValueChanged<SequenceAction>? onAction;
  final String? Function(String planId) exerciseLine;

  /// Name des heute zuletzt beendeten Trainings: der Plan, sonst der Titel.
  String? _doneToday() {
    final finished = projection.finishedOn(projection.today);
    if (finished.isEmpty) return null;
    final last = finished.reduce(
      (a, b) => b.endedAtUtc!.isAfter(a.endedAtUtc!) ? b : a,
    );
    final planId = last.sourcePlanId;
    return planId == null ? last.title : projection.planName(planId);
  }

  Widget? _menu() {
    final handler = onAction;
    if (handler == null) return null;
    final sections = sequenceMenuSections(projection, handler);
    if (sections.isEmpty) return null;
    return GainerMenuButton(
      buttonKey: const ValueKey('training-today-actions'),
      icon: CupertinoIcons.ellipsis,
      semanticLabel: 'Tagesaktionen',
      plain: true,
      sections: sections,
    );
  }

  @override
  Widget build(BuildContext context) {
    final next = projection.nextInSequence();
    final progress = projection.weekProgress();
    final menu = _menu();
    final Widget body;
    if (next == null) {
      body = _SequenceNoPlan(onEdit: onEdit, progress: progress);
    } else if (_doneToday() case final done?) {
      body = _SequenceDone(
        title:
            'Heute erledigt: $done · '
            'Als Nächstes: ${projection.planName(next)}',
        progress: progress,
        trailing: panel ? null : menu,
      );
    } else if (panel) {
      body = _PlanStart(
        name: projection.planName(next),
        exercises: exerciseLine(next),
        lines: const [],
        progress: progress,
        onStart: () => onStart(next),
      );
    } else {
      body = _SequenceNext(
        name: projection.planName(next),
        progress: progress,
        menu: menu,
        onStart: () => onStart(next),
      );
    }
    final Widget card = panel
        ? _PanelToday(menu: menu, child: body)
        : GainerCard(child: body);
    final handler = onAction;
    if (menu == null || handler == null) return card;
    return _withDayActions(context, card, handler);
  }

  /// Langes Drücken und die VoiceOver-Aktion „Tagesaktionen“ öffnen wie bei
  /// der Karte im Wochenplan das Kontext-Sheet, hier mit den Aktionen der
  /// Reihenfolge.
  Widget _withDayActions(
    BuildContext context,
    Widget card,
    ValueChanged<SequenceAction> handler,
  ) {
    Future<void> openActions() async {
      GainerHaptics.confirm();
      final action = await chooseSequenceAction(context, projection);
      if (action != null) handler(action);
    }

    return Semantics(
      container: true,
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
}

/// Inline: „Als Nächstes: B“ mit „…“ und „Starten“.
class _SequenceNext extends StatelessWidget {
  const _SequenceNext({
    required this.name,
    required this.progress,
    required this.menu,
    required this.onStart,
  });

  final String name;
  final WeekProgress? progress;
  final Widget? menu;
  final VoidCallback onStart;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: _Title(eyebrow: 'Als Nächstes', name: name),
            ),
            ?menu,
          ],
        ),
        if (progress case final value?) ...[
          const SizedBox(height: GainerSpacing.xxs),
          WeekProgressLine(progress: value),
        ],
        const SizedBox(height: GainerSpacing.s),
        GainerPillButton(
          key: _todayStartKey,
          label: 'Starten',
          icon: CupertinoIcons.play_fill,
          expand: true,
          onPressed: onStart,
        ),
      ],
    );
  }
}

/// „Heute erledigt: B · Als Nächstes: C“ mit Haken, ohne Taste.
class _SequenceDone extends StatelessWidget {
  const _SequenceDone({
    required this.title,
    required this.progress,
    this.trailing,
  });

  final String title;
  final WeekProgress? progress;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            const TrainingDoneMark(),
            const SizedBox(width: GainerSpacing.xs),
            Expanded(
              child: Text(
                title,
                key: _todayTitleKey,
                style: GainerTypography.headline.copyWith(
                  color: colors.primaryText,
                ),
              ),
            ),
            ?trailing,
          ],
        ),
        if (progress case final value?) ...[
          const SizedBox(height: GainerSpacing.xxs),
          WeekProgressLine(progress: value),
        ],
      ],
    );
  }
}

/// Alle Pläne der Reihenfolge archiviert: Hinweis und „Rhythmus bearbeiten“.
class _SequenceNoPlan extends StatelessWidget {
  const _SequenceNoPlan({required this.onEdit, required this.progress});

  final VoidCallback onEdit;
  final WeekProgress? progress;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Kein aktiver Plan im Rhythmus',
          key: _todayTitleKey,
          style: GainerTypography.headline.copyWith(color: colors.primaryText),
        ),
        if (progress case final value?) ...[
          const SizedBox(height: GainerSpacing.xxs),
          WeekProgressLine(progress: value),
        ],
        const SizedBox(height: GainerSpacing.s),
        GainerPillButton(
          key: const ValueKey('training-today-edit-schedule'),
          label: 'Rhythmus bearbeiten',
          icon: CupertinoIcons.calendar,
          variant: GainerPillVariant.tonal,
          expand: true,
          onPressed: onEdit,
        ),
      ],
    );
  }
}

/// „Diese Woche: 2 von 3 Trainingstagen“, ab Erreichen mit Haken. VoiceOver
/// liest denselben Text.
class WeekProgressLine extends StatelessWidget {
  const WeekProgressLine({required this.progress, super.key});

  final WeekProgress progress;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final style = GainerTypography.label.copyWith(color: colors.secondaryText);
    return Semantics(
      key: const ValueKey('training-week-progress'),
      container: true,
      label: progress.label,
      excludeSemantics: true,
      child: Row(
        children: [
          if (progress.reached) ...[
            Icon(
              CupertinoIcons.checkmark,
              size: GainerDesign.glyph(context, 14),
              color: colors.secondaryText,
            ),
            const SizedBox(width: GainerSpacing.xxs),
          ],
          Flexible(child: Text(progress.label, style: style)),
        ],
      ),
    );
  }
}
