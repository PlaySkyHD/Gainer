import 'package:flutter/cupertino.dart';
import 'package:flutter/semantics.dart';

import '../../../domain/models/training/training_break.dart';
import '../../../domain/models/training/training_schedule.dart';
import '../../core/components/components.dart';
import '../../core/theme.dart';
import 'active_workout_controller.dart';
import 'schedule_day_actions.dart';
import 'training_break_actions.dart';
import 'training_schedule_format.dart';

/// Aufbau der Karte „Heute“. Ein offenes Training steht in beiden als
/// Jetzt-Panel (R5 E #8, `GainerNowPanel`): Kicker, Planname groß, die
/// Übungen und genau eine Signaltaste. Ein laufendes Training, Ruhetag,
/// erledigtes Training und „Rhythmus einrichten“ bleiben ruhige Karten ohne
/// Glow.
enum TrainingTodayLayout {
  /// Trainings-Tab: Kicker „HEUTE“ und die Taste „Starten“; Ruhetag und
  /// erledigt als Zeile „Ruhetag · Nächstes: Pull am Do“.
  inline,

  /// Panel der Übersicht (Spec 9.1): Kicker „HEUTE · TRAINING“ mit „…“ und
  /// die Signaltaste „Training starten“. Ruhetag und erledigtes Training
  /// stehen als kompakte Zeile ohne Taste.
  panel,
}

/// Karte „Heute“ nach `training-schedule` („Heutiges Training im
/// Trainings-Tab“): geplantes Training mit „Starten“, erledigt, Ruhetag mit
/// dem nächsten Training oder „Rhythmus einrichten“. Der ruhige Knopf „…“
/// oben rechts öffnet ein Pull-down mit den zulässigen Tagesaktionen, bei
/// mehreren Trainings heute je Training ein Abschnitt mit dessen Namen; die
/// gewählte meldet [onActions] mit `choice`, ohne weiteres Sheet. Langes
/// Drücken und die VoiceOver-Aktion „Tagesaktionen“ öffnen das Kontext-Sheet
/// mit denselben Aktionen. Läuft ein Training (mit [activeWorkout]
/// und [onResume]), zeigt es die minimierte Leiste über der Tableiste mit
/// der Trainingszeit; die Karte nennt es nur als kurze ruhige Zeile „Push ·
/// läuft“ ohne Zeit und ohne Taste, ein Tipp öffnet es (Council R4 S5).
///
/// In der Reihenfolge (Spec „Heute-Karte in der Reihenfolge“) zeigt die
/// Karte statt eines Tagesplans den Plan „als Nächstes“ mit „Starten“, nach
/// einem heute beendeten Training „Heute erledigt: B · Als Nächstes: C“ ohne
/// Taste und ohne aktiven Plan „Rhythmus bearbeiten“; mit Wochenziel
/// zusätzlich den Wochenfortschritt und ab zwei Wochen die Wochenserie. Das
/// Menü „…“ bietet dort „Überspringen“ und „Als Nächstes festlegen“ und
/// meldet die Wahl über [dayActions].
///
/// In jedem Modus trägt das Menü am Ende „Pause eintragen…“. Liegt heute in
/// einer Pause und ist noch nichts trainiert, steht statt des Plans ruhig
/// „Pause“ mit ihrem Ende da, mit „Pause ändern…“ und „Pause beenden“.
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
    this.dayActions,
    super.key,
  });

  /// Aktives Training des Kontos; die Karte hört darauf.
  final ActiveWorkoutController? activeWorkout;

  /// Öffnet das laufende Training; ohne Wert zeigt die Karte es nicht.
  final VoidCallback? onResume;

  /// Uhr für eine Laufzeit. Seit die Karte ein laufendes Training ohne Zeit
  /// zeigt (die Zeit steht nur in der Leiste), ist sie ungenutzt; sie
  /// bleibt, damit die geteilte API stabil ist.
  final DateTime Function()? clock;

  final TrainingScheduleProjection projection;

  /// Startet ein Training aus dem Plan wie aus der Planliste.
  final ValueChanged<String> onStart;
  final VoidCallback onSetup;

  /// Tagesaktionen für ein Training von heute; `choice` ist die im Menü „…“
  /// gewählte Aktion und fehlt, wenn erst das Training gewählt wurde.
  final ScheduledTrainingActionsCallback onActions;

  /// Aufbau der Karte; die Übersicht zeigt sie als Panel.
  final TrainingTodayLayout layout;

  /// Übungen eines Plans in Planreihenfolge für die Zeile unter dem
  /// Plannamen, in beiden Aufbauten. Ohne Wert entfällt die Zeile.
  final List<String> Function(String planId)? exerciseNamesOf;

  /// Tagesaktionen der Reihenfolge und Pause aus dem Menü „…“; ohne Wert
  /// bietet die Karte beide nicht an.
  final TodayCardActions? dayActions;

  /// So viele Übungen nennt die Zeile unter dem Plannamen, danach „N
  /// weitere“.
  static const shownExercises = 3;

  /// Ob das Training heute die Hauptaktion trägt: ein offenes Training von
  /// heute mit der Signaltaste „Training starten“ oder ein laufendes, das
  /// die Leiste über der Tableiste trägt. Ruhetag, Pause, erledigtes Training
  /// und „Rhythmus einrichten“ tragen sie nicht. Die Übersicht macht „Check-in
  /// eintragen“ nur ohne sie zur Signaltaste, damit nie zwei Signaltasten zu
  /// sehen sind und ein laufendes Training die Hauptsache bleibt.
  static bool showsMainAction(
    TrainingScheduleProjection projection, {
    required bool running,
  }) {
    if (running) return true;
    final schedule = projection.schedule;
    if (schedule == null || projection.breakOn(projection.today) != null) {
      return false;
    }
    if (schedule.isSequence) {
      return projection.nextInSequence() != null &&
          projection.lastCompletedOn(projection.today) == null;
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
        child: _Running(panel: _panel, title: running.title, onOpen: onResume),
      );
    }
    final schedule = projection.schedule;
    if (schedule == null) {
      return _panel ? _PanelSetup(onSetup: onSetup) : _setup(colors);
    }
    // Nach einem Training heute zeigt auch die Pause es als erledigt.
    final pause = projection.breakOn(projection.today);
    final completed = pause == null
        ? null
        : projection.lastCompletedOn(projection.today);
    if (pause != null && completed == null) {
      return KeyedSubtree(
        key: _todayCardKey,
        child: _BreakToday(
          projection: projection,
          pause: pause,
          panel: _panel,
          actions: dayActions,
        ),
      );
    }
    if (schedule.isSequence) {
      return KeyedSubtree(
        key: _todayCardKey,
        child: _SequenceToday(
          projection: projection,
          panel: _panel,
          onStart: onStart,
          onEdit: onSetup,
          actions: dayActions,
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

    final (:eyebrow, :name, :lines) = _headline(open, done, away, completed);
    // Verschieben oder Auslassen braucht man genau dann, wenn der Plan nicht
    // passt; ein sichtbarer Knopf findet sich ohne Wissen um langes Drücken.
    final hasActions = actionable.isNotEmpty || dayActions != null;
    final menu = hasActions ? _menu(actionable) : null;

    final card = open.isEmpty
        ? _quietCard(
            colors,
            done: done.isNotEmpty || completed != null,
            title: _Title(eyebrow: eyebrow, name: name),
            lines: lines,
            menu: menu,
          )
        : _OpenToday(
            kicker: _labels.today,
            name: name,
            exercises: _exerciseLine(open.first.planId),
            lines: lines,
            menu: menu,
            start: _labels.start,
            onStart: () => onStart(open.first.planId),
          );
    if (!hasActions) return KeyedSubtree(key: _todayCardKey, child: card);
    return _DayActions(
      key: _todayCardKey,
      onOpen: () => showTodayActions(
        context,
        projection: projection,
        actionable: actionable,
        onActions: onActions,
        onBreak: dayActions?.onBreak,
      ),
      child: card,
    );
  }

  /// Beschriftungen des Jetzt-Panels je Aufbau: Kicker und Signaltaste.
  ({String today, String start}) get _labels => _panel
      ? (today: _todayKennung, start: 'Training starten')
      : (today: _todayLabel, start: 'Starten');

  /// Ohne offenes Training: im Panel die kompakte Zeile, im Trainings-Tab
  /// die Karte mit „Heute erledigt: Push“ bzw. „Ruhetag · …“; beide ohne
  /// Taste und ohne Glow.
  Widget _quietCard(
    GainerColors colors, {
    required bool done,
    required _Title title,
    required List<String> lines,
    required Widget? menu,
  }) {
    if (_panel) {
      return _PanelToday(
        menu: menu,
        child: _panelBody(done, name: title.name, lines: lines),
      );
    }
    return GainerCard(
      child: _content(
        colors,
        title: title,
        lines: lines,
        showDoneIcon: done,
        menu: menu,
      ),
    );
  }

  /// Inhalt des Panels ohne offenes Training: die kompakte Zeile „Push ·
  /// erledigt“ bzw. „Ruhetag“.
  Widget _panelBody(
    bool done, {
    required String name,
    required List<String> lines,
  }) {
    if (done) {
      return _CompactToday(done: true, title: '$name · erledigt', lines: lines);
    }
    return _CompactToday(
      done: false,
      title: _restLabel,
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
    return _ActionsButton(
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
        if (dayActions case final actions?)
          trainingBreakMenuSection(projection, actions.onBreak),
      ],
    );
  }

  /// Trainings-Tab ohne offenes Training: „Heute erledigt: Push“ bzw.
  /// „Ruhetag · Nächstes: Pull am Do“ in einer Zeile.
  Widget _content(
    GainerColors colors, {
    required _Title title,
    required List<String> lines,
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
      ],
    );
  }

  /// Titel und Zusatzzeilen der Karte je nach Stand von heute. Der Titel
  /// besteht aus einer Beschriftung („Heute“) und dem Plannamen.
  ({String eyebrow, String name, List<String> lines}) _headline(
    List<ScheduledTraining> open,
    List<ScheduledTraining> done,
    List<ScheduledTraining> away,
    String? completedInBreak,
  ) {
    final today = projection.today;
    final String eyebrow;
    final String name;
    final lines = <String>[];
    if (open.isNotEmpty) {
      eyebrow = _todayLabel;
      name = open.first.planName;
      if (open.length > 1) {
        lines.add('Danach: ${open.skip(1).map((t) => t.planName).join(', ')}');
      }
      if (done.isNotEmpty) {
        lines.add('Erledigt: ${done.map((t) => t.planName).join(', ')}');
      }
    } else if (done.isNotEmpty || completedInBreak != null) {
      eyebrow = 'Heute erledigt';
      name = done.isEmpty
          ? completedInBreak!
          : done.map((t) => t.planName).join(', ');
    } else {
      eyebrow = _restLabel;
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

  String? _restSubtitle() => _nextPlannedLabel(projection);

  Widget _setup(GainerColors colors) {
    return GainerCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            _todayLabel,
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

/// „Nächstes: Pull am Do“; null ohne geplantes Training.
String? _nextPlannedLabel(TrainingScheduleProjection projection) {
  final today = projection.today;
  final next = projection.nextPlannedAfter(today);
  if (next == null) return null;
  return 'Nächstes: ${next.planName} am ${scheduleDayShort(next.date, today)}';
}

const _setupHint = 'Lege fest, an welchen Tagen du welchen Plan trainierst.';

/// Kennung der Karte im Panel.
const _todayKennung = 'Heute · Training';

/// Kicker im Trainings-Tab, Titel ohne Rhythmus und des Aktions-Sheets.
const _todayLabel = 'Heute';

/// Titel am Ruhetag.
const _restLabel = 'Ruhetag';

/// Ab dieser Textgröße steht die Beschriftung („Heute“, „Läuft“) über dem
/// Plannamen, damit der Name nicht mitten im Wort umbricht.
const _titleStackFrom = 1.5;

/// Schlüssel der ganzen Karte, unabhängig von Zustand und Aufbau.
const _todayCardKey = ValueKey('training-today-card');

/// Schlüssel des Titels (Planname bzw. laufendes Training).
const _todayTitleKey = ValueKey('training-today-title');

/// Schlüssel der Start-Schaltfläche der Karte „Heute“, auf den Tests zugreifen.
const _todayStartKey = ValueKey('training-today-start');

/// Kicker des nächsten Plans in der Reihenfolge im Trainings-Tab.
const _nextKicker = 'Als Nächstes';

/// Werkzeugtaste „…“ im Kartenkopf mit dem Pull-down der Tagesaktionen.
class _ActionsButton extends StatelessWidget {
  const _ActionsButton({required this.sections});

  final List<GainerMenuSection> sections;

  @override
  Widget build(BuildContext context) => GainerMenuButton(
    buttonKey: const ValueKey('training-today-actions'),
    icon: CupertinoIcons.ellipsis,
    semanticLabel: 'Tagesaktionen',
    plain: true,
    sections: sections,
  );
}

/// Langes Drücken öffnet die Tagesaktionen ebenfalls, für VoiceOver auch als
/// Aktion „Tagesaktionen“. Die Karte selbst hat keine Tippaktion, ist also
/// kein Button und zeigt beim Scrollen keine Hervorhebung.
class _DayActions extends StatelessWidget {
  const _DayActions({required this.onOpen, required this.child, super.key});

  final VoidCallback onOpen;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    void open() {
      GainerHaptics.confirm();
      onOpen();
    }

    return Semantics(
      container: true,
      // „Starten“ bleibt ein eigener Button, statt in die Karte zu verschmelzen.
      explicitChildNodes: true,
      customSemanticsActions: {
        const CustomSemanticsAction(label: 'Tagesaktionen'): open,
      },
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        excludeFromSemantics: true,
        onLongPress: open,
        child: child,
      ),
    );
  }
}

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
  const _PanelToday({required this.child, this.menu});

  final Widget? menu;
  final Widget child;

  @override
  Widget build(BuildContext context) => GainerCard(
    header: GainerPanelHeader(kennung: _todayKennung, trailing: menu),
    child: child,
  );
}

/// Offenes Training als Jetzt-Panel (R5 D.5, E #8): Kicker, Planname groß,
/// darunter die Übungen, weitere Trainings von heute und die Signaltaste.
/// Im Trainings-Tab „Heute“ und „Starten“, in der Übersicht „Heute ·
/// Training“ und „Training starten“.
class _OpenToday extends StatelessWidget {
  const _OpenToday({
    required this.kicker,
    required this.name,
    required this.exercises,
    required this.lines,
    required this.menu,
    required this.start,
    required this.onStart,
    this.week,
  });

  final String kicker;
  final String name;
  final String? exercises;
  final List<String> lines;
  final Widget? menu;
  final String start;
  final VoidCallback onStart;

  /// Wochenfortschritt und Wochenserie der Reihenfolge mit Wochenziel.
  final Widget? week;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final meta = GainerTypography.meta.copyWith(color: colors.secondaryText);
    return GainerNowPanel(
      kicker: kicker,
      title: name,
      meta: exercises,
      trailing: menu,
      action: GainerPillButton(
        key: _todayStartKey,
        label: start,
        icon: CupertinoIcons.play_fill,
        expand: true,
        onPressed: onStart,
      ),
      child: _details(meta),
    );
  }

  /// Weitere Trainings von heute und der Stand der Woche in der Reihenfolge;
  /// ohne beides kein Inhalt unter der Übungszeile.
  Widget? _details(TextStyle meta) {
    final week = this.week;
    if (lines.isEmpty && week == null) return null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (index, line) in lines.indexed) ...[
          if (index > 0) const SizedBox(height: GainerSpacing.xxs),
          Text(line, style: meta),
        ],
        if (week != null) ...[
          if (lines.isNotEmpty) const SizedBox(height: GainerSpacing.xxs),
          week,
        ],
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

/// Laufendes Training als kurze ruhige Zeile (Council R4 S5): Die
/// minimierte Leiste über der Tableiste zeigt es schon mit Zeit und
/// nächstem Satz; hier stehen nur dasselbe Zeitzeichen und „Push · läuft“
/// (im Trainings-Tab „Läuft: Push“), ohne zweite Zeitanzeige, ohne Taste
/// und ohne Glow. Die ganze Karte öffnet das Training wie die Leiste.
class _Running extends StatelessWidget {
  const _Running({
    required this.panel,
    required this.title,
    required this.onOpen,
  });

  /// Panel der Übersicht mit Kennung; sonst die Karte im Trainings-Tab.
  final bool panel;
  final String title;
  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final chevron = Icon(
      CupertinoIcons.chevron_forward,
      size: 16,
      color: colors.control,
    );
    return GainerPressable(
      key: const ValueKey('training-today-running'),
      onTap: onOpen,
      minSize: 0,
      semanticLabel: '$title läuft',
      semanticHint: 'Öffnet das Training',
      borderRadius: BorderRadius.circular(GainerRadii.panel),
      child: GainerCard(
        header: panel
            ? GainerPanelHeader(kennung: _todayKennung, trailing: chevron)
            : null,
        child: _line(context, chevron),
      ),
    );
  }

  /// Übersicht: „Push · läuft“ (der Chevron steht im Kopf). Trainings-Tab:
  /// „Läuft: Push“ mit Chevron; ab Textgröße [_titleStackFrom] steht der
  /// Planname in eigener Zeile in voller Breite, damit er nicht mitten im
  /// Wort umbricht.
  Widget _line(BuildContext context, Widget chevron) {
    if (panel) {
      return _RunningLine(
        text: '$title · läuft',
        style: GainerTypography.headline,
      );
    }
    final stacked =
        MediaQuery.textScalerOf(context).scale(1) >= _titleStackFrom;
    if (!stacked) {
      return _RunningLine(
        text: 'Läuft: $title',
        style: GainerTypography.cardTitle,
        trailing: chevron,
      );
    }
    return _RunningLine(
      text: 'Läuft',
      style: GainerTypography.cardTitle,
      trailing: chevron,
      below: title,
    );
  }
}

/// Zeitzeichen der Leiste vor dem Text, im Trainings-Tab rechts der
/// Chevron; [below] steht in voller Breite darunter.
class _RunningLine extends StatelessWidget {
  const _RunningLine({
    required this.text,
    required this.style,
    this.trailing,
    this.below,
  });

  final String text;
  final TextStyle style;
  final Widget? trailing;
  final String? below;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final textStyle = style.copyWith(color: colors.primaryText);
    final end = trailing;
    final name = below;
    final row = Row(
      children: [
        Icon(
          CupertinoIcons.timer,
          size: GainerDesign.glyph(context, 20),
          color: colors.primaryText,
        ),
        const SizedBox(width: GainerSpacing.xs),
        Expanded(
          child: Text(
            text,
            key: name == null ? _todayTitleKey : null,
            style: textStyle,
          ),
        ),
        if (end != null) ...[const SizedBox(width: GainerSpacing.xs), end],
      ],
    );
    if (name == null) return row;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        row,
        Text(name, key: _todayTitleKey, style: textStyle),
      ],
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
    final stacked =
        MediaQuery.textScalerOf(context).scale(1) >= _titleStackFrom;
    if (!stacked) {
      // Der Ruhetag nennt den nächsten Tag mit Mittelpunkt statt Doppelpunkt.
      final separator = eyebrow == _restLabel ? ' · ' : ': ';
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
    required this.actions,
    required this.exerciseLine,
  });

  final TrainingScheduleProjection projection;
  final bool panel;
  final ValueChanged<String> onStart;
  final VoidCallback onEdit;
  final TodayCardActions? actions;
  final String? Function(String planId) exerciseLine;

  @override
  Widget build(BuildContext context) {
    final next = projection.nextInSequence();
    final week = _WeekLines.of(projection);
    final actions = this.actions;
    final menu = actions == null
        ? null
        : _ActionsButton(
            sections: [
              ...sequenceMenuSections(projection, actions.onSequence),
              trainingBreakMenuSection(projection, actions.onBreak),
            ],
          );
    final Widget body;
    if (next == null) {
      body = _SequenceNoPlan(
        onEdit: onEdit,
        week: week,
        trailing: panel ? null : menu,
      );
    } else if (projection.lastCompletedOn(projection.today) case final done?) {
      body = _SequenceDone(
        title:
            'Heute erledigt: $done · '
            'Als Nächstes: ${projection.planName(next)}',
        week: week,
        trailing: panel ? null : menu,
      );
    } else {
      // Der nächste Plan ist wie ein offenes Training ein Jetzt-Panel
      // (R5 E #8), mit dem Wochenfortschritt unter der Übungszeile. Die
      // Übersicht nennt ihn wie jedes Training von heute „Heute · Training“.
      body = _OpenToday(
        kicker: panel ? _todayKennung : _nextKicker,
        name: projection.planName(next),
        exercises: exerciseLine(next),
        lines: const [],
        menu: menu,
        start: panel ? 'Training starten' : 'Starten',
        week: week,
        onStart: () => onStart(next),
      );
    }
    final Widget card = switch (body) {
      _OpenToday() => body,
      _ when panel => _PanelToday(menu: menu, child: body),
      _ => GainerCard(child: body),
    };
    if (actions == null) return card;
    return _DayActions(
      onOpen: () => showSequenceActions(context, projection, actions),
      child: card,
    );
  }
}

/// Heute liegt in einer Pause (Spec „Pause auf der Heute-Karte“): ruhig
/// „Pause“ mit ihrem Ende und dem nächsten Training, ohne Starttaste. In der
/// Reihenfolge bleibt die Wochenserie stehen, der Wochenfortschritt nicht.
class _BreakToday extends StatelessWidget {
  const _BreakToday({
    required this.projection,
    required this.pause,
    required this.panel,
    required this.actions,
  });

  final TrainingScheduleProjection projection;
  final TrainingBreak pause;
  final bool panel;
  final TodayCardActions? actions;

  String? get _next {
    if (!(projection.schedule?.isSequence ?? false)) {
      return _nextPlannedLabel(projection);
    }
    final planId = projection.nextInSequence();
    return planId == null ? null : 'Danach: ${projection.planName(planId)}';
  }

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final actions = this.actions;
    final menu = actions == null
        ? null
        : _ActionsButton(
            sections: [trainingBreakMenuSection(projection, actions.onBreak)],
          );
    final body = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Pause',
                key: _todayTitleKey,
                style:
                    (panel
                            ? GainerTypography.headline
                            : GainerTypography.cardTitle)
                        .copyWith(color: colors.primaryText),
              ),
            ),
            if (!panel) ?menu,
          ],
        ),
        const SizedBox(height: GainerSpacing.xxs),
        Text(
          [trainingBreakUntil(pause, projection.today), ?_next].join(' · '),
          style: (panel ? GainerTypography.meta : GainerTypography.label)
              .copyWith(color: colors.secondaryText),
        ),
        if (projection.weekStreakLabel() case final streak?) ...[
          const SizedBox(height: GainerSpacing.xxs),
          _WeekStreakLine(label: streak),
        ],
      ],
    );
    final card = panel
        ? _PanelToday(menu: menu, child: body)
        : GainerCard(child: body);
    if (actions == null) return card;
    return _DayActions(
      onOpen: () => showTodayActions(
        context,
        projection: projection,
        actionable: const [],
        onActions: (_, {choice}) {},
        onBreak: actions.onBreak,
      ),
      child: card,
    );
  }
}

/// „Heute erledigt: B · Als Nächstes: C“ mit Haken, ohne Taste.
class _SequenceDone extends StatelessWidget {
  const _SequenceDone({required this.title, required this.week, this.trailing});

  final String title;
  final Widget? week;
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
        if (week case final lines?) ...[
          const SizedBox(height: GainerSpacing.xxs),
          lines,
        ],
      ],
    );
  }
}

/// Alle Pläne der Reihenfolge archiviert: Hinweis und „Rhythmus bearbeiten“.
class _SequenceNoPlan extends StatelessWidget {
  const _SequenceNoPlan({
    required this.onEdit,
    required this.week,
    this.trailing,
  });

  final VoidCallback onEdit;
  final Widget? week;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Kein aktiver Plan im Rhythmus',
                key: _todayTitleKey,
                style: GainerTypography.headline.copyWith(
                  color: colors.primaryText,
                ),
              ),
            ),
            ?trailing,
          ],
        ),
        if (week case final lines?) ...[
          const SizedBox(height: GainerSpacing.xxs),
          lines,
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

/// Stand der Woche in der Reihenfolge mit Wochenziel: Fortschritt und ab zwei
/// Wochen die Wochenserie, für VoiceOver je ein Element.
class _WeekLines extends StatelessWidget {
  const _WeekLines({required this.progress, required this.streak});

  static _WeekLines? of(TrainingScheduleProjection projection) =>
      switch (projection.weekProgress()) {
        final progress? => _WeekLines(
          progress: progress,
          streak: projection.weekStreakLabel(),
        ),
        null => null,
      };

  final WeekProgress progress;
  final String? streak;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      WeekProgressLine(progress: progress),
      if (streak case final label?) ...[
        const SizedBox(height: GainerSpacing.xxs),
        _WeekStreakLine(label: label),
      ],
    ],
  );
}

/// „Wochenziel 6 Wochen in Folge erreicht“.
class _WeekStreakLine extends StatelessWidget {
  const _WeekStreakLine({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) => Semantics(
    key: const ValueKey('training-week-streak'),
    container: true,
    child: Text(
      label,
      style: GainerTypography.label.copyWith(
        color: GainerDesign.colorsOf(context).secondaryText,
      ),
    ),
  );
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
