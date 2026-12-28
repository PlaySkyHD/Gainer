import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';

import '../../../data/repositories/training/training_log_repository.dart';
import '../../../domain/models/cardio/cardio_template.dart';
import '../../../domain/models/training/cardio_block.dart';
import '../../../domain/models/training/exercise_catalog_model.dart';
import '../../../domain/models/training/muscle_volume.dart';
import '../../../domain/models/training/training_plan_model.dart';
import '../../../domain/models/training/workout_model.dart';
import '../../../domain/models/training/workout_validation.dart';
import '../../core/components/components.dart';
import '../../core/theme.dart';
import '../cardio/cardio_block_preset.dart';
import '../cardio/cardio_start_sheet.dart';
import 'active_workout_controller.dart';
import 'cardio_block_row.dart';
import 'cardio_block_sheet.dart';
import 'exercise_picker_sheet.dart';
import 'muscle_map_widgets.dart';
import 'plan_entry_editor_sheet.dart';
import 'plan_start.dart';
import 'reorder_blocks_sheet.dart';
import 'training_plans_view_model.dart';
import 'training_save_action.dart';

/// Planeditor. Ohne [planId] entsteht ein neuer Plan; die ID ist ab dem Öffnen stabil.
class PlanEditorScreen extends StatefulWidget {
  const PlanEditorScreen({
    required this.repository,
    required this.activeWorkout,
    this.planId,
    super.key,
  });

  final TrainingLogRepository repository;
  final ActiveWorkoutController activeWorkout;
  final String? planId;

  @override
  State<PlanEditorScreen> createState() => _PlanEditorScreenState();
}

enum _LeaveChoice { save, discard, cancel }

enum _EntryAction { move, replace, delete, edit }

class _PlanEditorScreenState extends State<PlanEditorScreen> {
  final _nameController = TextEditingController();
  final _notesController = TextEditingController();
  late final String _planId = widget.planId ?? widget.repository.newId();
  final Map<String, CatalogExercise> _exercises = {};

  /// Zuletzt gespeicherter Stand; null, solange der Plan noch nicht angelegt ist.
  TrainingPlanModel? _persisted;
  List<PlanEntry> _entries = const [];
  List<PlanCardioBlock> _cardioBlocks = const [];
  PreviousValueSource _source = PreviousValueSource.exercise;
  Map<String, String> _errors = const {};
  String? _saveError;
  String? _loadError;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    unawaited(_loadTemplates());
    if (widget.planId == null) {
      _loading = false;
    } else {
      _load();
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final plan = await widget.repository.readPlan(_planId);
      final exercises = await widget.repository.readExercises(
        includeArchived: true,
      );
      if (!mounted) return;
      setState(() {
        _exercises
          ..clear()
          ..addAll({for (final exercise in exercises) exercise.id: exercise});
        if (plan == null) {
          _loadError = 'Der Plan ist nicht verfügbar.';
        } else {
          _applyPlan(plan);
        }
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loadError = 'Der Plan konnte nicht geladen werden.';
        _loading = false;
      });
    }
  }

  /// Intervall-Vorlagen für das Ziel eines Cardio-Blocks: mitgelieferte und,
  /// sobald geladen, eigene.
  List<CardioTemplate> _templates = CardioTemplate.builtIns;

  /// Als Ziel wählbar: ohne Vorlagen, die der Server noch nicht kennt.
  List<CardioTemplate> get _targetTemplates => [
    for (final template in _templates)
      if (CardioBlockTemplate(template.id).isValid) template,
  ];

  Future<void> _loadTemplates() async {
    final templates =
        widget.activeWorkout.cardio?.repository.preferences.templates;
    if (templates == null) return;
    try {
      await templates.load();
    } on Object {
      // Ohne eigene Vorlagen bleiben die mitgelieferten.
      return;
    }
    if (mounted) setState(() => _templates = templates.allTemplates);
  }

  void _applyPlan(TrainingPlanModel plan) {
    _persisted = plan;
    _nameController.text = plan.name;
    _notesController.text = plan.notes ?? '';
    _source = plan.previousValueSource;
    _entries = List.of(plan.entries);
    _cardioBlocks = List.of(plan.cardioBlocks);
  }

  TrainingPlanModel _draft() {
    final notes = _notesController.text.trim();
    return TrainingPlanModel(
      planId: _planId,
      name: _nameController.text.trim(),
      notes: notes.isEmpty ? null : notes,
      previousValueSource: _source,
      entries: _entries,
      cardioBlocks: _cardioBlocks,
      sortOrder: _persisted?.sortOrder ?? 0,
    );
  }

  TrainingPlanModel get _baseline =>
      _persisted ??
      TrainingPlanModel(
        planId: _planId,
        name: '',
        previousValueSource: PreviousValueSource.exercise,
      );

  bool get _dirty => _draft() != _baseline;

  /// Jede Änderung blendet alte Fehler und Hinweise aus.
  void _changed(VoidCallback change) {
    setState(() {
      change();
      _errors = const {};
      _saveError = null;
    });
  }

  /// Laufendes Speichern. Ein zweiter Tipp (oder „Sichern“ beim Verlassen)
  /// bekommt dasselbe Ergebnis, statt bei einem neuen Plan zwei
  /// `create`-Mutationen mit derselben ID zu erzeugen. Wurde der Entwurf seit
  /// dem Start des laufenden Speicherns geändert, speichert der zweite Aufruf
  /// danach den neuen Stand, statt Erfolg für den alten zu melden.
  Future<bool>? _saving;

  Future<bool> _save() {
    final running = _saving;
    if (running != null) {
      return running.then((saved) {
        if (saved && mounted && _dirty) return _save();
        return saved;
      });
    }
    late final Future<bool> future;
    future = _persist().whenComplete(() {
      if (!identical(_saving, future)) return;
      _saving = null;
      if (mounted) setState(() {});
    });
    _saving = future;
    setState(() {});
    return future;
  }

  Future<bool> _persist() async {
    final draft = _draft();
    try {
      validateTrainingPlan(draft);
    } on WorkoutValidationException catch (error) {
      setState(() {
        _errors = error.fields;
        _saveError = null;
      });
      return false;
    }
    try {
      final saved = _persisted == null
          ? await widget.repository.createPlan(draft)
          : await widget.repository.updatePlan(draft);
      if (!mounted) return false;
      setState(() {
        _persisted = saved;
        _errors = const {};
        _saveError = null;
      });
      unawaited(showGainerConfirmation(context, 'Plan gespeichert'));
      return true;
    } on WorkoutValidationException catch (error) {
      if (!mounted) return false;
      setState(() => _errors = error.fields);
      return false;
    } catch (error) {
      if (!mounted) return false;
      setState(() {
        _saveError = planErrorMessage(
          error,
          'Der Plan konnte nicht gespeichert werden. Der vorherige Stand bleibt erhalten.',
        );
      });
      return false;
    }
  }

  Future<void> _addExercise() async {
    final result = await showExercisePicker(
      context,
      repository: widget.repository,
    );
    if (result == null || !mounted) return;
    final supersetId = result.asSuperset ? widget.repository.newId() : null;
    _changed(() {
      for (final exercise in result.exercises) {
        _exercises[exercise.id] = exercise;
        _entries = [
          ..._entries,
          PlanEntry(
            entryId: widget.repository.newId(),
            exerciseId: exercise.id,
            supersetId: supersetId,
          ),
        ];
      }
    });
  }

  Future<void> _editEntry(int index) async {
    final entry = _entries[index];
    final edit = await showPlanEntryEditor(
      context,
      entry: entry,
      exerciseName: _nameOf(entry.exerciseId),
      exerciseKind: _kindOf(entry.exerciseId),
    );
    if (edit == null || !mounted) return;
    _changed(() {
      final updated = edit.entry;
      if (updated == null) {
        _entries = _arranged([
          for (final other in _entries)
            if (other.entryId != entry.entryId) other.entryId,
        ]);
        return;
      }
      _entries = _entriesWithEdit(
        index,
        updated,
        supersetId: entry.supersetId,
        unlinkSuperset: edit.unlinkSuperset,
      );
    });
  }

  List<PlanEntry> _entriesWithEdit(
    int index,
    PlanEntry updated, {
    required String? supersetId,
    required bool unlinkSuperset,
  }) {
    final unlink = unlinkSuperset && supersetId != null;
    return [
      for (var i = 0; i < _entries.length; i++)
        if (i == index)
          unlink ? updated.copyWith(supersetId: () => null) : updated
        else if (unlink && _entries[i].supersetId == supersetId)
          _entries[i].copyWith(supersetId: () => null)
        else
          _entries[i],
    ];
  }

  /// Eintragsmenü wie im Training: Verschieben, Ersetzen und Löschen oben,
  /// darunter die Sätze des Eintrags.
  Future<void> _showEntryMenu(int index) async {
    final entry = _entries[index];
    final action = await showGainerActionSheet<_EntryAction>(
      context: context,
      title: _nameOf(entry.exerciseId),
      quickActions: [
        if (_entries.length > 1)
          const GainerSheetAction(
            label: 'Verschieben',
            icon: CupertinoIcons.arrow_up_arrow_down,
            value: _EntryAction.move,
          ),
        const GainerSheetAction(
          label: 'Ersetzen',
          icon: CupertinoIcons.arrow_2_circlepath,
          value: _EntryAction.replace,
        ),
        const GainerSheetAction(
          label: 'Löschen',
          icon: CupertinoIcons.trash,
          value: _EntryAction.delete,
          destructive: true,
        ),
      ],
      groups: const [
        [
          GainerSheetAction(
            label: 'Sätze bearbeiten',
            icon: CupertinoIcons.pencil,
            value: _EntryAction.edit,
          ),
        ],
      ],
    );
    if (!mounted) return;
    switch (action) {
      case _EntryAction.move:
        await _reorderEntries();
      case _EntryAction.replace:
        await _replaceEntry(entry.entryId);
      case _EntryAction.delete:
        _changed(() {
          _entries = _arranged([
            for (final other in _entries)
              if (other.entryId != entry.entryId) other.entryId,
          ]);
        });
      case _EntryAction.edit:
        await _editEntry(index);
      case null:
    }
  }

  Future<void> _reorderEntries() async {
    final ids = await showReorderItemsSheet(
      context,
      items: [
        for (final entry in _entries)
          (id: entry.entryId, name: _nameOf(entry.exerciseId)),
      ],
      removalNote: 'wird aus dem Plan entfernt, sobald du fertig bist.',
      emptyNote: 'Keine Übungen mehr. Mit „Fertig“ wird der Plan leer.',
    );
    if (ids == null || !mounted) return;
    final arranged = _arranged(ids);
    if (listEquals(arranged, _entries)) return;
    _changed(() => _entries = arranged);
  }

  /// Ersetzt die Übung des Eintrags; Sätze, Notiz und Superset bleiben.
  Future<void> _replaceEntry(String entryId) async {
    final result = await showExercisePicker(
      context,
      repository: widget.repository,
      allowSuperset: false,
      title: 'Übung ersetzen',
    );
    if (result == null || result.exercises.isEmpty || !mounted) return;
    final exercise = result.exercises.first;
    _changed(() {
      _exercises[exercise.id] = exercise;
      _entries = [
        for (final entry in _entries)
          entry.entryId == entryId
              ? entry.copyWith(exerciseId: exercise.id)
              : entry,
      ];
    });
  }

  /// Einträge in der Reihenfolge von [orderedEntryIds]; fehlende entfallen.
  /// Ein Superset, das danach nicht mehr zusammenhängt, wird aufgelöst.
  List<PlanEntry> _arranged(List<String> orderedEntryIds) {
    final byId = {for (final entry in _entries) entry.entryId: entry};
    final kept = [
      for (final id in orderedEntryIds)
        if (byId[id] != null) byId[id]!,
    ];
    bool connected(int i, String supersetId) =>
        (i > 0 && kept[i - 1].supersetId == supersetId) ||
        (i + 1 < kept.length && kept[i + 1].supersetId == supersetId);
    return [
      for (var i = 0; i < kept.length; i++)
        if (kept[i].supersetId != null && !connected(i, kept[i].supersetId!))
          kept[i].copyWith(supersetId: () => null)
        else
          kept[i],
    ];
  }

  Future<void> _startPlan() async {
    await startPlanWorkout(
      context,
      repository: widget.repository,
      activeWorkout: widget.activeWorkout,
      planId: _planId,
    );
    if (mounted) await widget.activeWorkout.load();
  }

  Future<void> _requestLeave() async {
    final choice = await showGainerStackedDialog<_LeaveChoice>(
      context: context,
      title: 'Ungespeicherte Änderungen',
      message: 'Willst du den Plan sichern, bevor du ihn verlässt?',
      actions: const [
        GainerDialogAction(label: trainingSaveLabel, value: _LeaveChoice.save),
        GainerDialogAction(
          label: 'Verwerfen',
          value: _LeaveChoice.discard,
          destructive: true,
        ),
        GainerDialogAction(label: 'Abbrechen', value: _LeaveChoice.cancel),
      ],
    );
    if (!mounted) return;
    switch (choice) {
      case _LeaveChoice.save:
        if (await _save() && mounted) Navigator.of(context).pop();
      case _LeaveChoice.discard:
        Navigator.of(context).pop();
      case _LeaveChoice.cancel:
      case null:
        break;
    }
  }

  String _nameOf(String exerciseId) =>
      _exercises[exerciseId]?.name ?? 'Unbekannte Übung';

  ExerciseKind _kindOf(String exerciseId) =>
      _exercises[exerciseId]?.exerciseType ?? ExerciseKind.strength;

  /// Ziel des Eintrags; auf Zeit oder Strecke zählen keine Wiederholungen.
  RepetitionRange? _targetOf(PlanEntry entry) =>
      _kindOf(entry.exerciseId).hasRepetitions ? entry.repetitionTarget : null;

  /// Buchstabe der Superset-Gruppe, zu der der Eintrag gehört.
  String? _supersetLetter(int index) {
    final supersetId = _entries[index].supersetId;
    if (supersetId == null) return null;
    var position = 0;
    for (
      var i = index - 1;
      i >= 0 && _entries[i].supersetId == supersetId;
      i--
    ) {
      position++;
    }
    return String.fromCharCode(
      'A'.codeUnitAt(0) + (position < 25 ? position : 25),
    );
  }

  @override
  Widget build(BuildContext context) {
    final name = _nameController.text.trim();
    final canStart = _persisted != null && !_dirty;
    // Bei bestehenden Plänen ist _persisted bis zum Laden null; nur neue
    // Pläne (ohne planId) gelten dann als speicherbar.
    final canSave =
        _saving == null &&
        !_loading &&
        _loadError == null &&
        (_dirty || _persisted == null);
    return PopScope(
      canPop: !_dirty,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _requestLeave();
      },
      child: GainerScaffold(
        title: name.isEmpty ? 'Neuer Plan' : name,
        trailing: [
          TrainingSaveAction(
            isLoading: _saving != null,
            onPressed: canSave ? _save : null,
          ),
        ],
        children: _buildChildren(canStart),
      ),
    );
  }

  List<Widget> _buildChildren(bool canStart) {
    if (_loading) {
      return const [Center(child: CupertinoActivityIndicator())];
    }
    if (_loadError != null) return [_buildMessage(_loadError!)];
    // Fehler stehen oben, nahe am Speichern-Button in der Toolbar.
    final saveError = _saveError ?? _errors['entries'];
    // Bearbeiten steht im Vordergrund: zuerst die Übungen, dann Name und
    // Notizen kompakt, die Übernahme-Regel und am Ende der Start.
    return [
      if (saveError != null) ...[
        GainerErrorText(saveError),
        const SizedBox(height: GainerSpacing.m),
      ],
      const GainerSectionHeader(title: 'Übungen'),
      const SizedBox(height: GainerSpacing.xs),
      ..._buildEntries(),
      const SizedBox(height: GainerSpacing.s),
      // Zeilenaktion mit Aktionssymbol wie im Training (Spec 3.4).
      GainerTextAction(
        key: const ValueKey('plan-add-exercise'),
        label: 'Übung hinzufügen',
        glyph: CupertinoIcons.add,
        onPressed: _addExercise,
      ),
      const SizedBox(height: GainerSpacing.l),
      _buildCardioSection(canStart),
      const SizedBox(height: GainerSpacing.l),
      _buildDetailsCard(),
      const SizedBox(height: GainerSpacing.l),
      _buildSourceSection(),
      if (_entries.isNotEmpty) ..._buildMuscles(),
      const SizedBox(height: GainerSpacing.l),
      _buildStartCard(canStart),
    ];
  }

  /// Körperkarte des aktuellen, auch ungespeicherten Stands.
  List<Widget> _buildMuscles() {
    final colors = GainerDesign.colorsOf(context);
    final volume = MuscleVolume.fromPlans([_draft()], _exercises);
    final missing = [
      for (final exercise in volume.exercisesWithoutMuscles) exercise.name,
    ];
    return [
      const SizedBox(height: GainerSpacing.m),
      const GainerSectionHeader(title: 'Muskeln'),
      const SizedBox(height: GainerSpacing.xs),
      MuscleVolumeCard(
        key: const ValueKey('plan-muscle-map'),
        volume: volume,
        mapHeight: 260,
        onMuscleTap: (muscle) =>
            showMuscleDetailSheet(context, muscle: muscle, volume: volume),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(
          GainerSpacing.m,
          GainerSpacing.xs,
          GainerSpacing.m,
          0,
        ),
        child: Text(
          missing.isEmpty
              ? 'Arbeitssätze je Muskel. Hilfsmuskeln zählen einen halben Satz.'
              : 'Ohne Muskeln: ${missing.join(', ')}. Ergänze sie im Übungseditor.',
          style: GainerTypography.caption.copyWith(color: colors.secondaryText),
        ),
      ),
    ];
  }

  /// „Training beginnen“ als ruhige Pille: Bearbeiten ist die Hauptaufgabe
  /// des Screens, „Sichern“ oben die einzige gefüllte Aktion. Der Hinweis
  /// erscheint nur, solange der Start nicht geht.
  Widget _buildStartCard(bool canStart) {
    final colors = GainerDesign.colorsOf(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        GainerPillButton(
          key: const ValueKey('plan-editor-start'),
          label: 'Training beginnen',
          icon: CupertinoIcons.play_fill,
          variant: GainerPillVariant.tonal,
          expand: true,
          onPressed: canStart ? _startPlan : null,
        ),
        if (!canStart)
          Padding(
            padding: const EdgeInsets.fromLTRB(
              GainerSpacing.m,
              GainerSpacing.xs,
              GainerSpacing.m,
              0,
            ),
            child: Text(
              'Speichere den Plan, um ein Training zu beginnen.',
              textAlign: TextAlign.center,
              style: GainerTypography.caption.copyWith(
                color: colors.secondaryText,
              ),
            ),
          ),
      ],
    );
  }

  /// Cardio-Blöcke vor oder nach dem Kraftteil; sie zählen nicht in Sätze,
  /// Volumen oder Rekorde. Tippen bearbeitet, Wischen entfernt. „Starten“
  /// beginnt einen Block als Cardio-Einheit, sobald der Plan gesichert ist.
  Widget _buildCardioSection(bool canStart) {
    final canAdd = _cardioBlocks.length < CardioBlockLimits.maxBlocks;
    final error = [
      _errors['cardioBlocks'],
      for (var index = 0; index < _cardioBlocks.length; index++) ...[
        _errors['cardioBlocks[$index].targetMinutes'],
        _errors['cardioBlocks[$index].intensity'],
        _errors['cardioBlocks[$index].target'],
      ],
    ].whereType<String>().firstOrNull;
    return GainerGroupedSection(
      header: 'Cardio',
      footer: error ?? _cardioFooter(canStart: canStart, canAdd: canAdd),
      children: [
        for (final block in _cardioBlocks)
          GainerSwipeToDelete(
            key: ValueKey('plan-cardio-${block.cardioBlockId}'),
            dismissKey: ValueKey('plan-cardio-dismiss-${block.cardioBlockId}'),
            label: 'Entfernen',
            confirm: () async => true,
            onDeleted: () => _removeCardioBlock(block.cardioBlockId),
            child: CardioBlockRow(
              title: cardioBlockTitle(
                activityType: block.activityType,
                targetMinutes: block.targetMinutes,
              ),
              subtitle: cardioBlockSubtitle(
                placement: block.placement,
                kind: block.kind,
                target: cardioBlockTargetLabel(block.target, _templates),
                intensity: block.intensity,
              ),
              showChevron: widget.activeWorkout.cardio == null,
              onTap: () => _editCardioBlock(block),
              action: _cardioStart(block, canStart: canStart),
            ),
          ),
        GainerListRow(
          key: const ValueKey('plan-add-cardio'),
          title: 'Cardio hinzufügen',
          leadingIcon: CupertinoIcons.add,
          isAction: true,
          enabled: canAdd,
          onTap: canAdd ? _addCardioBlock : null,
        ),
      ],
    );
  }

  String _cardioFooter({required bool canStart, required bool canAdd}) {
    if (!canStart &&
        _cardioBlocks.isNotEmpty &&
        widget.activeWorkout.cardio != null) {
      return 'Speichere den Plan, um Cardio zu starten.';
    }
    return canAdd
        ? 'Zählt nicht in Sätze, Volumen oder Rekorde.'
        : 'Höchstens ${CardioBlockLimits.maxBlocks} Cardio-Blöcke.';
  }

  /// „Starten“ eines Blocks, ohne ein Krafttraining zu beginnen; null ohne
  /// Cardio.
  CardioBlockAction? _cardioStart(
    PlanCardioBlock block, {
    required bool canStart,
  }) {
    final cardio = widget.activeWorkout.cardio;
    if (cardio == null) return null;
    return cardioBlockStartAction(
      activityType: block.activityType,
      minutes: block.targetMinutes,
      onPressed: canStart
          ? () => startOrOpenCardio(
              context,
              cardio,
              block: CardioBlockPreset.plan(block, _persisted!.name),
            )
          : null,
    );
  }

  Future<void> _addCardioBlock() async {
    final edit = await showCardioBlockEditor(
      context,
      block: newPlanCardioBlock(widget.repository.newId()),
      isNew: true,
      templates: _targetTemplates,
    );
    final block = edit?.block;
    if (!mounted || block == null) return;
    _changed(() => _cardioBlocks = [..._cardioBlocks, block]);
  }

  Future<void> _editCardioBlock(PlanCardioBlock block) async {
    final edit = await showCardioBlockEditor(
      context,
      block: block,
      isNew: false,
      templates: _targetTemplates,
    );
    if (!mounted || edit == null) return;
    final edited = edit.block;
    if (edited == null) {
      _removeCardioBlock(block.cardioBlockId);
      return;
    }
    _changed(
      () => _cardioBlocks = [
        for (final item in _cardioBlocks)
          item.cardioBlockId == block.cardioBlockId ? edited : item,
      ],
    );
  }

  void _removeCardioBlock(String id) => _changed(
    () => _cardioBlocks = [
      for (final item in _cardioBlocks)
        if (item.cardioBlockId != id) item,
    ],
  );

  /// Woher Gewicht und Wiederholungen beim Start kommen, als Auswahlzeilen
  /// mit Haken: Die Beschriftungen bleiben auch bei großer Schrift lesbar.
  Widget _buildSourceSection() {
    final fromPlan = _source == PreviousValueSource.plan;
    return GainerGroupedSection(
      header: 'Gewichte übernehmen',
      footer: 'Gilt für Gewicht und Wiederholungen beim Start.',
      children: [
        GainerListRow(
          key: const ValueKey('plan-source-exercise'),
          title: 'Aus letztem Training der Übung',
          selected: !fromPlan,
          onTap: () => _changed(() => _source = PreviousValueSource.exercise),
        ),
        GainerListRow(
          key: const ValueKey('plan-source-plan'),
          title: 'Aus letztem Training mit diesem Plan',
          selected: fromPlan,
          onTap: () => _changed(() => _source = PreviousValueSource.plan),
        ),
      ],
    );
  }

  /// Name und Notizen als kompakte Formularzeilen mit Beschriftung links;
  /// bei großer Schrift steht die Beschriftung über dem Feld.
  Widget _buildDetailsCard() {
    final colors = GainerDesign.colorsOf(context);
    final stacked = MediaQuery.textScalerOf(context).scale(1) >= 1.5;
    Widget field({
      required String label,
      required Widget input,
      String? error,
    }) {
      final caption = Text(
        label,
        style: GainerTypography.body.copyWith(color: colors.secondaryText),
      );
      return Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: GainerSpacing.m,
          vertical: GainerSpacing.xxs,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (stacked) ...[
              const SizedBox(height: GainerSpacing.xs),
              caption,
              input,
            ] else
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 11),
                    child: SizedBox(width: 84, child: caption),
                  ),
                  Expanded(child: input),
                ],
              ),
            if (error != null)
              Padding(
                padding: const EdgeInsets.only(bottom: GainerSpacing.xs),
                child: _fieldError(error),
              ),
          ],
        ),
      );
    }

    CupertinoTextField input({
      required Key key,
      required TextEditingController controller,
      required String placeholder,
      int? maxLines = 1,
    }) => CupertinoTextField(
      key: key,
      controller: controller,
      placeholder: placeholder,
      placeholderStyle: GainerTypography.body.copyWith(
        color: colors.placeholderText,
      ),
      style: GainerTypography.body.copyWith(color: colors.primaryText),
      minLines: 1,
      maxLines: maxLines,
      padding: const EdgeInsets.symmetric(vertical: 11),
      decoration: null,
      onChanged: (_) => _changed(() {}),
    );

    return GainerGroupedSection(
      header: 'Plan',
      children: [
        field(
          label: 'Name',
          error: _errors['name'],
          input: input(
            key: const ValueKey('plan-name-field'),
            controller: _nameController,
            placeholder: 'z. B. Push',
          ),
        ),
        field(
          label: 'Notizen',
          error: _errors['notes'],
          input: input(
            key: const ValueKey('plan-notes-field'),
            controller: _notesController,
            placeholder: 'Optional',
            maxLines: 5,
          ),
        ),
      ],
    );
  }

  List<Widget> _buildEntries() {
    final colors = GainerDesign.colorsOf(context);
    if (_entries.isEmpty) {
      return [
        GainerCard(
          child: Text(
            'Noch keine Übungen. Füge die erste Übung hinzu.',
            textAlign: TextAlign.center,
            style: GainerTypography.body.copyWith(color: colors.secondaryText),
          ),
        ),
      ];
    }
    return [
      for (var index = 0; index < _entries.length; index++)
        Padding(
          padding: const EdgeInsets.only(bottom: GainerSpacing.xs),
          child: _buildEntryCard(index, colors),
        ),
    ];
  }

  Widget _buildEntryCard(int index, GainerColors colors) {
    final entry = _entries[index];
    final letter = _supersetLetter(index);
    final entryErrors = [
      _errors['entries[$index].workingSets'],
      _errors['entries[$index].warmupSets'],
      _errors['entries[$index].repetitionTarget'],
      _errors['entries[$index].notes'],
    ].whereType<String>();
    final setCount = entry.warmupSets + entry.workingSets;
    final sets = [
      '$setCount Sätze',
      if (entry.warmupSets > 0) '${entry.warmupSets} Aufwärmsätze',
    ].join(' · ');
    final target = _targetOf(entry);
    final details = target == null
        ? sets
        : '$sets · Ziel ${repetitionRangeLabel(target)}';
    return GainerCard(
      padding: EdgeInsets.zero,
      child: GainerPressable(
        key: ValueKey('plan-entry-$index'),
        onTap: () => _editEntry(index),
        onLongPress: () => _showEntryMenu(index),
        longPressLabel: 'Übungsmenü',
        semanticLabel: [
          _nameOf(entry.exerciseId),
          if (letter != null) 'Superset $letter',
          sets,
          if (target != null) 'Ziel ${spokenRepetitionRange(target)}',
          ?entry.notes,
          ...entryErrors,
        ].join(', '),
        borderRadius: BorderRadius.circular(GainerRadii.card),
        child: Padding(
          padding: const EdgeInsets.all(GainerSpacing.m),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      _nameOf(entry.exerciseId),
                      style: GainerTypography.cardTitle.copyWith(
                        color: colors.primaryText,
                      ),
                    ),
                  ),
                  if (letter != null) ...[
                    _SupersetBadge(letter: letter),
                    const SizedBox(width: GainerSpacing.xs),
                  ],
                  // „…“ als Werkzeugtaste: 36 pt Feld, 44 pt Trefferfläche.
                  GainerToolbarButton(
                    icon: CupertinoIcons.ellipsis,
                    semanticLabel: 'Übungsmenü',
                    compact: true,
                    onPressed: () => _showEntryMenu(index),
                  ),
                ],
              ),
              const SizedBox(height: GainerSpacing.xxs),
              Text(
                details,
                style: GainerTypography.caption.copyWith(
                  color: colors.secondaryText,
                ),
              ),
              if (entry.notes != null) ...[
                const SizedBox(height: GainerSpacing.xxs),
                Text(
                  entry.notes!,
                  style: GainerTypography.caption.copyWith(
                    color: colors.secondaryText,
                  ),
                ),
              ],
              for (final message in entryErrors) _fieldError(message),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMessage(String text) {
    final colors = GainerDesign.colorsOf(context);
    return GainerCard(
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: GainerTypography.body.copyWith(color: colors.secondaryText),
      ),
    );
  }

  Widget _fieldError(String text) {
    final colors = GainerDesign.colorsOf(context);
    return Padding(
      padding: const EdgeInsets.only(top: GainerSpacing.xxs),
      child: Text(
        text,
        style: GainerTypography.caption.copyWith(color: colors.destructive),
      ),
    );
  }
}

class _SupersetBadge extends StatelessWidget {
  const _SupersetBadge({required this.letter});

  final String letter;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    return Container(
      width: 24,
      height: 24,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: colors.accent,
        borderRadius: BorderRadius.circular(GainerRadii.setLabel),
      ),
      child: Text(
        letter,
        style: GainerTypography.label.copyWith(color: colors.onAccent),
      ),
    );
  }
}
