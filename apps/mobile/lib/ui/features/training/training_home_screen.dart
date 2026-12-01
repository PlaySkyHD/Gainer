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
import 'active_workout_controller.dart';
import 'training_diary_section.dart';
import 'training_home_view_model.dart';
import 'training_plans_section.dart';
import 'training_statistics_section.dart';
import 'workout_screen.dart';

enum TrainingSegment { diary, plans, statistics }

enum _StartChoice { strength, cardio }

/// Trainings-Tab mit Segmenten Tagebuch, Pläne und Statistik.
class TrainingHomeScreen extends StatefulWidget {
  const TrainingHomeScreen({
    required this.repository,
    required this.activeWorkout,
    this.cardio,
    this.onOpenCalendarDay,
    super.key,
  });

  final TrainingLogRepository repository;
  final ActiveWorkoutController activeWorkout;

  /// Cardio mit Pulsgurt; ohne Wert startet „+“ direkt ein leeres Training.
  final CardioFeature? cardio;

  /// Öffnet einen Tag im Kalender, etwa aus der Heatmap der Statistik.
  final ValueChanged<LocalDay>? onOpenCalendarDay;

  @override
  State<TrainingHomeScreen> createState() => _TrainingHomeScreenState();
}

class _TrainingHomeScreenState extends State<TrainingHomeScreen> {
  late final TrainingHomeViewModel _viewModel;
  TrainingSegment _segment = TrainingSegment.diary;
  bool _editing = false;

  @override
  void initState() {
    super.initState();
    _viewModel = TrainingHomeViewModel(
      repository: widget.repository,
      activeWorkout: widget.activeWorkout,
      cardio: widget.cardio?.repository,
    );
    WidgetsBinding.instance.addPostFrameCallback((_) => _viewModel.loadDiary());
    // Cardio-Einheiten ändern sich auch außerhalb dieses Screens: Beenden in
    // der Live-Ansicht (auch über die Live Activity geöffnet), Löschen in der
    // Detailansicht, Sync von anderen Geräten. Das Repository wechselt nicht:
    // Die Shell ist je Konto und Generation geschlüsselt, ein Kontowechsel
    // baut diesen Screen samt View-Model neu.
    widget.cardio?.repository.changes.addListener(_onCardioChanged);
  }

  void _onCardioChanged() {
    if (mounted) _viewModel.loadDiary();
  }

  @override
  void dispose() {
    widget.cardio?.repository.changes.removeListener(_onCardioChanged);
    _viewModel.dispose();
    super.dispose();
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

  /// „+“ im Tagebuch: leeres Krafttraining oder Cardio. Trainings aus einem
  /// Plan starten über die Karte „Heute“ und die Planliste.
  Future<void> _showStartMenu() async {
    final choice = await showGainerActionSheet<_StartChoice>(
      context: context,
      title: 'Neues Training',
      groups: [
        [
          const GainerSheetAction(
            label: 'Leeres Training starten',
            icon: CupertinoIcons.add_circled,
            value: _StartChoice.strength,
            hint: 'Krafttraining ohne Plan',
          ),
          GainerSheetAction(
            label: 'Cardio starten',
            icon: CupertinoIcons.heart,
            value: _StartChoice.cardio,
            hint: widget.cardio?.session.isRunning ?? false
                ? 'Läuft gerade, öffnet die Einheit'
                : 'Mit Pulsgurt',
          ),
        ],
      ],
    );
    if (!mounted) return;
    switch (choice) {
      case _StartChoice.strength:
        await _startWorkout();
      case _StartChoice.cardio:
        await _startCardio();
      case null:
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDiary = _segment == TrainingSegment.diary;
    return ListenableBuilder(
      listenable: _viewModel,
      builder: (context, _) => GainerScaffold(
        title: 'Training',
        leading: isDiary
            ? CupertinoButton(
                key: const ValueKey('training-edit-toggle'),
                padding: const EdgeInsets.symmetric(
                  horizontal: GainerSpacing.xs,
                ),
                minimumSize: const Size.square(GainerRadii.iconButtonDiameter),
                onPressed: () => setState(() => _editing = !_editing),
                child: Text(
                  _editing ? 'Fertig' : 'Bearbeiten',
                  style: GainerTypography.body.copyWith(
                    color: GainerDesign.colorsOf(context).accent,
                    fontWeight: _editing ? FontWeight.w600 : FontWeight.w400,
                  ),
                ),
              )
            : null,
        trailing: [
          if (isDiary)
            widget.cardio == null
                ? GainerToolbarButton(
                    icon: CupertinoIcons.add,
                    semanticLabel: 'Leeres Training starten',
                    onPressed: _startWorkout,
                  )
                : GainerToolbarButton(
                    icon: CupertinoIcons.add,
                    semanticLabel: 'Training hinzufügen',
                    onPressed: _showStartMenu,
                  ),
        ],
        children: [
          GainerSegmentedControl<TrainingSegment>(
            options: const {
              TrainingSegment.diary: 'Tagebuch',
              TrainingSegment.plans: 'Pläne',
              TrainingSegment.statistics: 'Statistik',
            },
            value: _segment,
            onChanged: (segment) => setState(() {
              _segment = segment;
              _editing = false;
            }),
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
              editing: _editing,
              onOpen: _open,
              onStart: _startWorkout,
              onOpenCardio: _openCardio,
            ),
            TrainingSegment.plans => TrainingPlansSection(
              repository: widget.repository,
              activeWorkout: widget.activeWorkout,
            ),
            TrainingSegment.statistics => TrainingStatisticsSection(
              repository: widget.repository,
              cardio: widget.cardio?.repository,
              onOpenCalendarDay: widget.onOpenCalendarDay,
            ),
          },
        ],
      ),
    );
  }
}
