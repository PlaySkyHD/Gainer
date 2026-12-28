import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/semantics.dart';

import '../../../data/repositories/training/training_log_repository.dart';
import '../../../domain/models/training/training_plan_model.dart';
import '../../../domain/models/training/training_schedule.dart';
import '../../core/components/components.dart';
import '../../core/theme.dart';
import 'active_workout_controller.dart';
import 'exercise_library_screen.dart';
import 'plan_editor_screen.dart';
import 'plan_start.dart';
import 'schedule_day_actions.dart';
import 'starter_plans_screen.dart';
import 'training_break_actions.dart';
import 'training_plans_view_model.dart';
import 'training_schedule_sheet.dart';
import 'training_today_card.dart';
import 'workout_screen.dart';

/// Pläne-Segment: Karte „Heute“ aus dem Rhythmus (solange ein Training
/// läuft, nur die kurze Zeile „Läuft: Push“; die Zeit zeigt die Leiste über
/// der Tableiste), Zeile „Rhythmus“, Planliste mit „Neuer Plan“ und
/// „Startplan wählen“, Umordnen, Duplizieren und Archivieren sowie der
/// Katalog.
enum _PlanAction { start, duplicate, archive }

class TrainingPlansSection extends StatefulWidget {
  const TrainingPlansSection({
    required this.repository,
    required this.activeWorkout,
    this.editing = false,
    this.onEditableChanged,
    this.revision = 0,
    super.key,
  });

  final TrainingLogRepository repository;
  final ActiveWorkoutController activeWorkout;

  /// Bearbeiten-Modus der Planliste (Archivieren, Umordnen). Geschaltet wird
  /// er über „Bearbeiten“ in der Leiste des Trainings-Tabs, an derselben
  /// Stelle wie im Tagebuch.
  final bool editing;

  /// Meldet, ob es Pläne zum Bearbeiten gibt; ohne Pläne fehlt „Bearbeiten“.
  final ValueChanged<bool>? onEditableChanged;

  /// Ein neuer Wert lädt neu, wenn sich Trainings anderswo geändert haben
  /// können.
  final int revision;

  @override
  State<TrainingPlansSection> createState() => _TrainingPlansSectionState();
}

class _TrainingPlansSectionState extends State<TrainingPlansSection> {
  late final TrainingPlansViewModel _viewModel = TrainingPlansViewModel(
    repository: widget.repository,
  );
  bool get _editing => widget.editing;

  /// Zuletzt gemeldeter Stand für [TrainingPlansSection.onEditableChanged].
  bool? _reportedEditable;

  /// Reihenfolge während eines Umordnens, bis das Speichern abgeschlossen ist.
  List<String>? _pendingOrder;

  /// Zuletzt gesehenes aktives Training. Endet ein Plan-Training, rückt die
  /// Rotation weiter; der Vorschlag soll das ohne Neustart zeigen.
  String? _activeWorkoutId;

  @override
  void initState() {
    super.initState();
    _viewModel.addListener(_reportEditable);
    _activeWorkoutId = widget.activeWorkout.active?.workoutId;
    widget.activeWorkout.addListener(_onActiveWorkoutChanged);
    _cardioChanges = widget.repository.cardio?.changes
      ?..addListener(_onCardioChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) => _viewModel.load());
  }

  @override
  void didUpdateWidget(TrainingPlansSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.revision != widget.revision) unawaited(_viewModel.load());
    if (identical(oldWidget.activeWorkout, widget.activeWorkout)) return;
    oldWidget.activeWorkout.removeListener(_onActiveWorkoutChanged);
    widget.activeWorkout.addListener(_onActiveWorkoutChanged);
    _activeWorkoutId = widget.activeWorkout.active?.workoutId;
  }

  /// Cardio-Einheiten können einen Cardio-Plan im Rhythmus erledigen (#1186).
  Listenable? _cardioChanges;

  void _onCardioChanged() => _viewModel.load();

  void _onActiveWorkoutChanged() {
    final workoutId = widget.activeWorkout.active?.workoutId;
    if (workoutId == _activeWorkoutId) return;
    _activeWorkoutId = workoutId;
    _viewModel.load();
  }

  /// Meldet nach jedem Laden, ob es Pläne gibt.
  void _reportEditable() {
    final editable = _viewModel.plans.isNotEmpty;
    if (editable == _reportedEditable) return;
    _reportedEditable = editable;
    widget.onEditableChanged?.call(editable);
  }

  @override
  void dispose() {
    _viewModel.removeListener(_reportEditable);
    _cardioChanges?.removeListener(_onCardioChanged);
    widget.activeWorkout.removeListener(_onActiveWorkoutChanged);
    _viewModel.dispose();
    super.dispose();
  }

  Future<void> _openEditor(String? planId) async {
    await Navigator.of(context).push<void>(
      CupertinoPageRoute<void>(
        builder: (_) => PlanEditorScreen(
          repository: widget.repository,
          activeWorkout: widget.activeWorkout,
          planId: planId,
        ),
      ),
    );
    if (mounted) await _viewModel.load();
  }

  Future<void> _openStarterPlans() async {
    await openStarterPlans(
      context,
      repository: widget.repository,
      activeWorkout: widget.activeWorkout,
    );
    if (mounted) await _viewModel.load();
  }

  Future<void> _start(String planId) async {
    await startPlanWorkout(
      context,
      repository: widget.repository,
      activeWorkout: widget.activeWorkout,
      planId: planId,
    );
    if (mounted) await _viewModel.load();
  }

  Future<void> _resume() async {
    final running = widget.activeWorkout.active;
    if (running == null) return;
    await openWorkoutScreen(
      context,
      repository: widget.repository,
      activeWorkout: widget.activeWorkout,
      workoutId: running.workoutId,
    );
    if (mounted) await _viewModel.load();
  }

  Future<void> _openSchedule() async {
    final changed = await showTrainingScheduleSheet(
      context,
      repository: widget.repository,
    );
    if (changed && mounted) await _viewModel.load();
  }

  Future<void> _openDayActions(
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
    if (changed && mounted) await _viewModel.load();
  }

  Future<void> _applySequenceAction(SequenceAction action) async {
    final changed = await applySequenceAction(
      context,
      repository: widget.repository,
      action: action,
    );
    if (changed && mounted) await _viewModel.load();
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
    if (changed && mounted) await _viewModel.load();
  }

  Future<void> _openExerciseLibrary() async {
    await Navigator.of(context).push<void>(
      CupertinoPageRoute<void>(
        builder: (_) => ExerciseLibraryScreen(repository: widget.repository),
      ),
    );
  }

  Widget _buildCatalogSection() {
    return GainerGroupedSection(
      header: 'Katalog',
      children: [
        GainerListRow(
          key: const ValueKey('training-plans-exercises'),
          title: 'Übungen verwalten',
          leadingIcon: CupertinoIcons.list_bullet,
          showChevron: true,
          onTap: _openExerciseLibrary,
        ),
      ],
    );
  }

  Future<void> _archive(TrainingPlanModel plan) async {
    if (!await _confirmArchive(plan) || !mounted) return;
    await _archiveConfirmed(plan, viaSwipe: false);
  }

  /// Archiviert nach erfolgter Rückfrage. Beim Wischen gibt die Zeile die
  /// Haptik schon selbst, dann bleibt es bei der Ansage.
  Future<void> _archiveConfirmed(
    TrainingPlanModel plan, {
    required bool viaSwipe,
  }) async {
    final error = await _viewModel.archive(plan.planId);
    if (!mounted) return;
    if (error != null) return _showError(error);
    final message = '„${plan.name}“ archiviert';
    if (viaSwipe) {
      await gainerAnnounce(context, message);
    } else {
      await showGainerConfirmation(
        context,
        message,
        kind: GainerConfirmationKind.deleted,
      );
    }
  }

  Future<bool> _confirmArchive(TrainingPlanModel plan) async {
    final confirmed = await showGainerStackedDialog<bool>(
      context: context,
      title: 'Plan archivieren?',
      message:
          '„${plan.name}“ verschwindet aus der Planliste. Trainings, die daraus entstanden sind, bleiben erhalten.',
      actions: const [
        GainerDialogAction(
          label: 'Archivieren',
          value: true,
          destructive: true,
        ),
        GainerDialogAction(label: 'Abbrechen', value: false),
      ],
    );
    return confirmed == true;
  }

  Future<void> _duplicate(TrainingPlanModel plan) async {
    final result = await _viewModel.duplicate(plan.planId);
    if (!mounted) return;
    if (result.error != null) return _showError(result.error!);
    await _openEditor(result.plan!.planId);
  }

  /// Kontext-Sheet eines Plans per langem Drücken.
  Future<void> _showPlanActions(TrainingPlanModel plan) async {
    final action = await showGainerActionSheet<_PlanAction>(
      context: context,
      title: plan.name,
      groups: const [
        [
          GainerSheetAction(
            label: 'Training beginnen',
            icon: CupertinoIcons.play_fill,
            value: _PlanAction.start,
          ),
          GainerSheetAction(
            label: 'Duplizieren',
            icon: CupertinoIcons.doc_on_doc,
            value: _PlanAction.duplicate,
          ),
        ],
        [
          GainerSheetAction(
            label: 'Archivieren',
            icon: CupertinoIcons.archivebox,
            value: _PlanAction.archive,
            destructive: true,
          ),
        ],
      ],
    );
    if (!mounted) return;
    switch (action) {
      case _PlanAction.start:
        await _start(plan.planId);
      case _PlanAction.duplicate:
        await _duplicate(plan);
      case _PlanAction.archive:
        await _archive(plan);
      case null:
    }
  }

  Future<void> _reorder(
    List<TrainingPlanModel> plans,
    int oldIndex,
    int newIndex,
  ) async {
    final ids = [for (final plan in plans) plan.planId];
    ids.insert(newIndex, ids.removeAt(oldIndex));
    setState(() => _pendingOrder = ids);
    final error = await _viewModel.reorder(ids);
    if (!mounted) return;
    setState(() => _pendingOrder = null);
    if (error != null) await _showError(error);
  }

  Future<void> _showError(String message) {
    return showGainerStackedDialog<bool>(
      context: context,
      title: 'Hinweis',
      message: message,
      actions: const [GainerDialogAction(label: 'OK', value: true)],
    ).then((_) {});
  }

  /// Planliste in Nutzerreihenfolge; während eines Umordnens die neue Reihenfolge.
  List<TrainingPlanModel> _orderedPlans() {
    final plans = _viewModel.plans;
    final pending = _pendingOrder;
    if (pending == null) return plans;
    final byId = {for (final plan in plans) plan.planId: plan};
    return [
      for (final id in pending)
        if (byId[id] != null) byId[id]!,
    ];
  }

  List<Widget> _stateChildren(
    List<TrainingPlanModel> plans,
    GainerColors colors,
  ) {
    if (_viewModel.isLoading && _viewModel.plans.isEmpty) {
      return const [Center(child: CupertinoActivityIndicator())];
    }
    if (_viewModel.errorMessage case final message?) {
      return [
        GainerCard(
          child: GainerLoadError(
            message: message,
            retryKey: const ValueKey('training-plans-retry'),
            isLoading: _viewModel.isLoading,
            onRetry: _viewModel.load,
          ),
        ),
      ];
    }
    final projection = _viewModel.projection;
    final showToday =
        !_editing &&
        projection != null &&
        (plans.isNotEmpty || projection.schedule != null);
    return [
      if (showToday) ...[
        TrainingTodayCard(
          projection: projection,
          onStart: _start,
          onSetup: _openSchedule,
          onActions: _openDayActions,
          dayActions: (
            onSequence: _applySequenceAction,
            onBreak: _applyBreakChoice,
          ),
          activeWorkout: widget.activeWorkout,
          onResume: _resume,
          exerciseNamesOf: _viewModel.exerciseNamesOf,
        ),
        const SizedBox(height: GainerSpacing.m),
      ],
      if (!_editing && projection != null) ...[
        _buildScheduleRow(),
        const SizedBox(height: GainerSpacing.l),
      ],
      const GainerSectionHeader(title: 'Pläne'),
      const SizedBox(height: GainerSpacing.xs),
      if (_editing) _buildEditableList(plans) else _buildList(plans),
      if (plans.isEmpty)
        Padding(
          padding: const EdgeInsets.fromLTRB(
            GainerSpacing.m,
            GainerSpacing.xs,
            GainerSpacing.m,
            0,
          ),
          child: Text(
            'Lege einen Plan an, z. B. „Push“, um Trainings schneller zu starten.',
            style: GainerTypography.caption.copyWith(
              color: colors.secondaryText,
            ),
          ),
        ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _viewModel,
      builder: (context, _) {
        final plans = _orderedPlans();
        final colors = GainerDesign.colorsOf(context);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ..._stateChildren(plans, colors),
            const SizedBox(height: GainerSpacing.l),
            _buildCatalogSection(),
          ],
        );
      },
    );
  }

  /// Zeile „Rhythmus“ mit der gewählten Art; ohne Rhythmus „Einrichten“.
  Widget _buildScheduleRow() {
    final schedule = _viewModel.projection?.schedule;
    final value = switch (schedule?.mode) {
      null => 'Einrichten',
      TrainingScheduleMode.cycle => 'Zyklus',
      TrainingScheduleMode.weekly => 'Feste Tage',
      TrainingScheduleMode.sequence => 'Reihenfolge',
    };
    // Bei großer Schrift steht die Art unter dem Titel statt daneben.
    final stacked = MediaQuery.textScalerOf(context).scale(1) >= 1.5;
    return GainerGroupedSection(
      children: [
        GainerListRow(
          key: const ValueKey('training-plans-schedule'),
          title: 'Rhythmus',
          leadingIcon: CupertinoIcons.calendar,
          value: stacked ? null : value,
          subtitle: stacked ? value : null,
          showChevron: true,
          onTap: _openSchedule,
        ),
      ],
    );
  }

  /// „Neuer Plan“ als Zeilenaktion 500 am Ende der Planliste (R5 E #6).
  Widget _newPlanRow() {
    return Padding(
      key: const ValueKey('training-plans-new'),
      padding: const EdgeInsets.symmetric(horizontal: GainerSpacing.m),
      child: GainerTextAction(
        label: 'Neuer Plan',
        glyph: CupertinoIcons.add,
        onPressed: () => _openEditor(null),
      ),
    );
  }

  Widget _starterPlansRow() {
    return Padding(
      key: const ValueKey('training-plans-starter'),
      padding: const EdgeInsets.symmetric(horizontal: GainerSpacing.m),
      child: GainerTextAction(
        label: 'Startplan wählen',
        glyph: CupertinoIcons.square_list,
        onPressed: _openStarterPlans,
      ),
    );
  }

  Widget _buildList(List<TrainingPlanModel> plans) {
    final next = _viewModel.nextPlanId;
    // Bei sehr großer Schrift steht „Als Nächstes“ im Untertitel statt
    // rechts, sonst bliebe dem Plannamen kein Platz.
    final stacked = MediaQuery.textScalerOf(context).scale(1) >= 1.5;
    return GainerGroupedSection(
      children: [
        for (final plan in plans)
          GainerSwipeToDelete(
            key: ValueKey('training-plan-${plan.planId}'),
            dismissKey: ValueKey('training-plan-swipe-${plan.planId}'),
            label: 'Archivieren',
            confirm: () => _confirmArchive(plan),
            onDeleted: () => _archiveConfirmed(plan, viaSwipe: true),
            // Planname als Inhaltszeile in 600 (R5 E #6); der Plan, der als
            // Nächstes dran ist, trägt die Kennung „ALS NÄCHSTES“.
            child: GainerListRow(
              title: plan.name,
              subtitle: [
                if (plan.planId == next && stacked) _nextLabel,
                _subtitle(plan),
              ].join(' · '),
              prominent: true,
              trailing: plan.planId == next && !stacked
                  ? const _NextPlanTag()
                  : null,
              showChevron: true,
              onTap: () => _openEditor(plan.planId),
              onLongPress: () => _showPlanActions(plan),
              longPressLabel: 'Aktionen',
            ),
          ),
        // Ohne Pläne ist der Startplan der schnellere Anfang.
        if (plans.isEmpty) _starterPlansRow(),
        _newPlanRow(),
        if (plans.isNotEmpty) _starterPlansRow(),
      ],
    );
  }

  Widget _buildEditableList(List<TrainingPlanModel> plans) {
    final colors = GainerDesign.colorsOf(context);
    return CustomScrollView(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      slivers: [
        SliverReorderableList(
          itemCount: plans.length,
          onReorderItem: (oldIndex, newIndex) =>
              _reorder(plans, oldIndex, newIndex),
          itemBuilder: (context, index) {
            final plan = plans[index];
            return Padding(
              key: ValueKey(plan.planId),
              padding: const EdgeInsets.only(bottom: GainerSpacing.xs),
              child: GainerCard(
                padding: EdgeInsets.zero,
                child: GainerListRow(
                  title: plan.name,
                  subtitle: _subtitle(plan),
                  prominent: true,
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      CupertinoButton(
                        padding: EdgeInsets.zero,
                        minimumSize: const Size.square(GainerSizes.toolKey),
                        onPressed: () => _archive(plan),
                        child: Icon(
                          CupertinoIcons.archivebox,
                          color: colors.destructive,
                          semanticLabel: '${plan.name} archivieren',
                        ),
                      ),
                      Semantics(
                        label: '${plan.name} verschieben',
                        customSemanticsActions: {
                          if (index > 0)
                            const CustomSemanticsAction(
                              label: 'Nach oben',
                            ): () =>
                                _reorder(plans, index, index - 1),
                          if (index < plans.length - 1)
                            const CustomSemanticsAction(
                              label: 'Nach unten',
                            ): () =>
                                _reorder(plans, index, index + 1),
                        },
                        excludeSemantics: true,
                        child: ReorderableDragStartListener(
                          index: index,
                          child: SizedBox(
                            width: GainerSizes.toolKey,
                            height: GainerSizes.toolKey,
                            child: Icon(
                              CupertinoIcons.line_horizontal_3,
                              color: colors.secondaryText,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ],
    );
  }

  String _subtitle(TrainingPlanModel plan) {
    final count = plan.entries.length;
    final exercises = count == 1 ? '1 Übung' : '$count Übungen';
    final scheduled = _viewModel.scheduledPlanIds.contains(plan.planId);
    return [exercises, if (scheduled) 'Im Rhythmus'].join(' · ');
  }
}

/// Kennzeichen des Plans, der laut Rhythmus als Nächstes dran ist.
const _nextLabel = 'Als Nächstes';

/// Kennung „ALS NÄCHSTES“ im 1-px-Rahmen (Panel-Chip, kein Signal) am Plan,
/// der laut Rhythmus als Nächstes dran ist (R5 E #8).
class _NextPlanTag extends StatelessWidget {
  const _NextPlanTag();

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: GainerSpacing.xs - 2,
        vertical: 3,
      ),
      decoration: BoxDecoration(
        border: Border.all(color: colors.control),
        borderRadius: BorderRadius.circular(GainerRadii.setLabel),
      ),
      child: const GainerKennung(_nextLabel),
    );
  }
}
