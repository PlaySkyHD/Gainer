import 'dart:async';

import 'package:flutter/cupertino.dart';

import '../../../data/repositories/training/training_log_repository.dart';
import '../../../domain/models/cardio/cardio_session.dart';
import '../../../domain/models/training/training_schedule.dart';
import '../../../domain/models/training/workout_model.dart';
import '../../core/components/components.dart';
import '../../core/theme.dart';
import '../cardio/cardio_detail_screen.dart';
import '../cardio/cardio_feature.dart';
import '../cardio/cardio_live_screen.dart';
import '../cardio/cardio_running_card.dart';
import '../cardio/cardio_start_sheet.dart';
import '../sharing/share_link_feature.dart';
import '../year_review/year_review_feature.dart';
import 'active_workout_controller.dart';
import 'plan_start.dart';
import 'schedule_day_actions.dart';
import 'training_break_actions.dart';
import 'training_diary_section.dart';
import 'training_home_view_model.dart';
import 'training_plans_section.dart';
import 'training_statistics_section.dart';
import 'workout_screen.dart';

enum TrainingSegment { diary, plans, statistics }

/// Der Trainings-Tab in der App: [changes] meldet Tab-Wechsel,
/// [openCalendarDay] öffnet einen Tag im Kalender, etwa aus der Heatmap der
/// Statistik.
typedef TrainingTab = ({
  Listenable changes,
  bool Function() isVisible,
  ValueChanged<LocalDay> openCalendarDay,
});

/// Trainings-Tab mit Segmenten Tagebuch, Pläne und Statistik.
class TrainingHomeScreen extends StatefulWidget {
  const TrainingHomeScreen({
    required this.repository,
    required this.activeWorkout,
    this.cardio,
    this.reviews = noGainerReviews,
    this.shareLinks,
    this.tab,
    super.key,
  });

  final TrainingLogRepository repository;
  final ActiveWorkoutController activeWorkout;

  /// Cardio mit Pulsgurt; ohne Wert startet „+“ direkt ein leeres Training.
  final CardioFeature? cardio;

  /// „Deine Woche“ und „Dein Jahr“; fehlt eine, fehlt ihr Einstieg.
  final GainerReviews reviews;

  /// Teilen-Links des Kontos; ohne Wert fehlt „Woche als Link teilen“ in der
  /// Wochenrückschau.
  final ShareLinkFeature? shareLinks;

  /// Erscheint der Tab wieder, lädt sein Inhalt neu: Kalender und
  /// Jahresrückblick der Übersicht können Trainings geändert haben.
  final TrainingTab? tab;

  @override
  State<TrainingHomeScreen> createState() => _TrainingHomeScreenState();
}

class _TrainingHomeScreenState extends State<TrainingHomeScreen> {
  late final TrainingHomeViewModel _viewModel;
  TrainingSegment _segment = TrainingSegment.diary;
  bool _editing = false;

  /// Ob das Segment „Pläne“ Pläne zum Bearbeiten hat; meldet die Planliste.
  bool _plansEditable = false;

  /// Hält die Karte „Heute“ aktuell, wenn die App zurückkehrt; ein neuer Tag
  /// oder ein anderswo geänderter Rhythmus zeigt sonst „Starten“ für einen
  /// erledigten oder anderen Tag.
  late final AppLifecycleListener _lifecycle;
  late bool _visible;

  /// Steigt, wenn der Tab wieder erscheint; das offene Segment lädt dann neu.
  int _revision = 0;
  Timer? _midnight;

  @override
  void initState() {
    super.initState();
    _viewModel = TrainingHomeViewModel(
      repository: widget.repository,
      activeWorkout: widget.activeWorkout,
      cardio: widget.cardio?.repository,
    );
    WidgetsBinding.instance.addPostFrameCallback((_) => _viewModel.loadDiary());
    _lifecycle = AppLifecycleListener(onResume: _refreshToday);
    _scheduleMidnight();
    // Cardio-Einheiten ändern sich auch außerhalb dieses Screens: Beenden in
    // der Live-Ansicht (auch über die Live Activity geöffnet), Löschen in der
    // Detailansicht, Sync von anderen Geräten. Das Repository wechselt nicht:
    // Die Shell ist je Konto und Generation geschlüsselt, ein Kontowechsel
    // baut diesen Screen samt View-Model neu.
    widget.cardio?.repository.changes.addListener(_onCardioChanged);
    _visible = widget.tab?.isVisible() ?? true;
    widget.tab?.changes.addListener(_onTabChanged);
  }

  void _onTabChanged() {
    final visible = widget.tab?.isVisible() ?? true;
    if (visible == _visible) return;
    _visible = visible;
    if (!visible) return;
    setState(() => _revision++);
    unawaited(_viewModel.loadDiary());
  }

  void _onCardioChanged() {
    if (mounted) _viewModel.loadDiary();
  }

  void _refreshToday() {
    if (mounted) _viewModel.refreshToday();
  }

  /// Um Mitternacht wechselt „Heute“ auf den neuen Tag.
  void _scheduleMidnight() {
    _midnight?.cancel();
    final now = DateTime.now();
    final next = DateTime(now.year, now.month, now.day + 1);
    _midnight = Timer(next.difference(now) + const Duration(seconds: 1), () {
      _refreshToday();
      _scheduleMidnight();
    });
  }

  @override
  void dispose() {
    _midnight?.cancel();
    _lifecycle.dispose();
    widget.cardio?.repository.changes.removeListener(_onCardioChanged);
    widget.tab?.changes.removeListener(_onTabChanged);
    _viewModel.dispose();
    super.dispose();
  }

  /// Startet das heute geplante Training wie die Karte in den Plänen.
  Future<void> _startPlan(String planId) async {
    await startPlanWorkout(
      context,
      repository: widget.repository,
      activeWorkout: widget.activeWorkout,
      planId: planId,
    );
    if (mounted) await _viewModel.loadDiary();
  }

  Future<void> _openTodayActions(
    ScheduledTraining training, {
    ScheduledTrainingChoice? choice,
  }) async {
    final projection = _viewModel.projection;
    if (projection == null) return;
    final changed = await showScheduledTrainingActions(
      context,
      repository: widget.repository,
      projection: projection,
      training: training,
      choice: choice,
    );
    if (changed && mounted) await _viewModel.refreshToday();
  }

  Future<void> _applySequenceAction(SequenceAction action) async {
    final changed = await applySequenceAction(
      context,
      repository: widget.repository,
      action: action,
    );
    if (changed && mounted) await _viewModel.refreshToday();
  }

  Future<void> _applyBreakChoice(TrainingBreakChoice choice) async {
    final projection = _viewModel.projection;
    if (projection == null) return;
    final changed = await applyTrainingBreakChoice(
      context,
      repository: widget.repository,
      projection: projection,
      choice: choice,
    );
    if (changed && mounted) await _viewModel.refreshToday();
  }

  Future<void> _open(Workout workout) => _openById(workout.workoutId);

  Future<void> _openById(String workoutId) async {
    await openWorkoutScreen(
      context,
      repository: widget.repository,
      activeWorkout: widget.activeWorkout,
      workoutId: workoutId,
    );
    if (mounted) await _viewModel.loadDiary();
  }

  // Nach Cardio-Ansichten lädt [_onCardioChanged] das Tagebuch, sobald sich
  // eine Einheit geändert hat; ein zweites Laden hier liefe parallel.
  Future<void> _startCardio() async {
    final cardio = widget.cardio;
    if (cardio == null) return;
    await startOrOpenCardio(context, cardio);
  }

  Future<void> _openCardio(CardioSession session) async {
    final cardio = widget.cardio;
    if (cardio == null) return;
    await openCardioDetail(context, cardio, session.sessionId);
  }

  Future<void> _openRunningCardio() async {
    final cardio = widget.cardio;
    if (cardio == null) return;
    await openCardioLive(context, cardio);
  }

  Future<void> _startWorkout() async {
    final active = widget.activeWorkout.active;
    if (active != null) {
      final resume = await showGainerStackedDialog<bool>(
        context: context,
        title: 'Aktives Training',
        message:
            'Es kann nur ein aktives Training geben. „${active.title}“ läuft noch.',
        actions: const [
          GainerDialogAction(label: 'Aktives Training fortsetzen', value: true),
          GainerDialogAction(label: 'Abbrechen', value: false),
        ],
      );
      if (resume == true && mounted) await _openById(active.workoutId);
      return;
    }
    final workoutId = await _viewModel.startEmptyWorkout();
    if (workoutId != null && mounted) await _openById(workoutId);
  }

  /// „+“ in allen Segmenten: Pull-down mit leerem Krafttraining oder
  /// Cardio. Trainings aus einem Plan starten über die Karte „Heute“ und die
  /// Planliste. Ohne Cardio startet „+“ direkt ein leeres Training.
  Widget _addButton() {
    final cardio = widget.cardio;
    if (cardio == null) {
      return GainerToolbarButton(
        icon: CupertinoIcons.add,
        semanticLabel: 'Leeres Training starten',
        onPressed: _startWorkout,
      );
    }
    return GainerMenuButton(
      buttonKey: const ValueKey('training-add-menu'),
      icon: CupertinoIcons.add,
      semanticLabel: 'Training hinzufügen',
      items: [
        GainerMenuItem(
          label: 'Leeres Training starten',
          icon: CupertinoIcons.add_circled,
          onPressed: _startWorkout,
        ),
        GainerMenuItem(
          label: 'Cardio starten',
          icon: CupertinoIcons.heart,
          // Eine laufende Einheit öffnet sich statt einer zweiten.
          subtitle: cardio.session.isRunning ? 'Läuft gerade' : null,
          onPressed: _startCardio,
        ),
      ],
    );
  }

  /// „Bearbeiten“ bzw. „Fertig“ links in der Leiste, in jedem Segment an
  /// derselben Stelle und nur, wo der Inhalt bearbeitbar ist: Einträge im
  /// Tagebuch, Pläne in „Pläne“. Die Statistik hat nichts zu bearbeiten.
  Widget? _editButton() {
    final key = switch (_segment) {
      TrainingSegment.diary when _viewModel.items.isNotEmpty => const ValueKey(
        'training-edit-toggle',
      ),
      TrainingSegment.plans when _plansEditable => const ValueKey(
        'training-plans-edit-toggle',
      ),
      _ => null,
    };
    if (key == null) return null;
    // Tonale Kopftaste (Spec 3.4): 36 hoch, Trefferfläche 44.
    return GainerHeaderActionScope(
      child: GainerPillButton(
        key: key,
        label: _editing ? 'Fertig' : 'Bearbeiten',
        variant: GainerPillVariant.tonal,
        onPressed: () => setState(() => _editing = !_editing),
      ),
    );
  }

  void _onPlansEditableChanged(bool editable) {
    if (!mounted || editable == _plansEditable) return;
    setState(() {
      _plansEditable = editable;
      // Ohne Pläne gibt es nichts mehr zu bearbeiten.
      if (!editable && _segment == TrainingSegment.plans) _editing = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final isDiary = _segment == TrainingSegment.diary;
    return ListenableBuilder(
      listenable: _viewModel,
      builder: (context, _) => GainerScaffold(
        title: 'Training',
        leading: _editButton(),
        trailing: [_addButton()],
        children: [
          GainerSegmentedControl<TrainingSegment>(
            options: const {
              TrainingSegment.diary: 'Tagebuch',
              TrainingSegment.plans: 'Pläne',
              TrainingSegment.statistics: 'Statistik',
            },
            value: _segment,
            onChanged: (segment) {
              setState(() {
                _segment = segment;
                _editing = false;
              });
              // „Pläne“ kann den heutigen Tag ändern (Überspringen,
              // Verschieben), „Statistik“ über den Jahresrückblick
              // Trainings; das Tagebuch lädt deshalb neu.
              if (segment == TrainingSegment.diary) {
                unawaited(_viewModel.loadDiary());
              }
            },
          ),
          const SizedBox(height: GainerSpacing.m),
          if (isDiary && widget.cardio != null)
            CardioRunningCard(
              session: widget.cardio!.session,
              onOpen: _openRunningCardio,
            ),
          switch (_segment) {
            TrainingSegment.diary => TrainingDiarySection(
              viewModel: _viewModel,
              // Ohne Einträge gibt es nichts zu bearbeiten; ein neuer Eintrag
              // erscheint dann nicht im Bearbeitungsmodus.
              editing: _editing && _viewModel.items.isNotEmpty,
              onOpen: _open,
              onStart: _startWorkout,
              onOpenCardio: _openCardio,
              onStartPlan: _startPlan,
              onTodayActions: _openTodayActions,
              dayActions: (
                onSequence: _applySequenceAction,
                onBreak: _applyBreakChoice,
              ),
            ),
            TrainingSegment.plans => TrainingPlansSection(
              repository: widget.repository,
              activeWorkout: widget.activeWorkout,
              editing: _editing && _plansEditable,
              onEditableChanged: _onPlansEditableChanged,
              revision: _revision,
            ),
            TrainingSegment.statistics => TrainingStatisticsSection(
              repository: widget.repository,
              cardio: widget.cardio?.repository,
              onOpenCalendarDay: widget.tab?.openCalendarDay,
              reviews: widget.reviews,
              revision: _revision,
              shareLinks: widget.shareLinks,
            ),
          },
        ],
      ),
    );
  }
}
