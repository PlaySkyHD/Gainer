import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/semantics.dart';

import '../../../data/repositories/training/training_log_repository.dart';
import '../../../domain/models/training/training_break.dart';
import '../../../domain/models/training/training_plan_model.dart';
import '../../../domain/models/training/training_schedule.dart';
import '../../../domain/models/training/week_streak.dart';
import '../../../domain/models/training/workout_model.dart';
import '../../core/components/components.dart';
import '../../core/theme.dart';
import 'training_break_sheet.dart';
import 'training_plans_view_model.dart';
import 'training_schedule_format.dart';

/// Hinweis an Zeilen, deren Plan archiviert ist.
const _archivedHint = 'Plan archiviert';

/// Öffnet den Rhythmus-Editor (D6). Liefert true, wenn der Rhythmus
/// gespeichert oder gelöscht oder eine Pause geändert wurde.
Future<bool> showTrainingScheduleSheet(
  BuildContext context, {
  required TrainingLogRepository repository,
}) async {
  // Pausen gelten sofort, auch wenn der Editor ohne „Sichern“ schließt.
  var breaksChanged = false;
  final changed = await showGainerSheet<bool>(
    context: context,
    heightFactor: 0.92,
    builder: (_) => TrainingScheduleEditor(
      repository: repository,
      onBreaksChanged: () => breaksChanged = true,
    ),
  );
  return (changed ?? false) || breaksChanged;
}

/// Inhalt des Rhythmus-Editors; öffentlich für Tests und Vorschauen.
class TrainingScheduleEditor extends StatefulWidget {
  const TrainingScheduleEditor({
    required this.repository,
    this.onBreaksChanged,
    super.key,
  });

  final TrainingLogRepository repository;

  /// Meldet jede im Sheet „Pausen“ gespeicherte Änderung.
  final VoidCallback? onBreaksChanged;

  @override
  State<TrainingScheduleEditor> createState() => _TrainingScheduleEditorState();
}

class _Slot {
  _Slot(this.key, this.planId);

  final int key;
  String? planId;
}

/// Auswahl im Plan-Picker; `planId == null` ist ein Ruhetag.
class _Pick {
  const _Pick(this.planId);

  final String? planId;
}

class _TrainingScheduleEditorState extends State<TrainingScheduleEditor> {
  bool _loading = true;
  String? _loadError;
  bool _saving = false;
  bool _dirty = false;
  String? _saveError;

  List<TrainingPlanModel> _plans = const [];
  TrainingSchedule? _existing;
  late LocalDay _today;

  TrainingScheduleMode _mode = TrainingScheduleMode.cycle;
  List<_Slot> _cycle = [];
  int? _todayKey;
  List<String?> _weekly = List<String?>.filled(7, null);
  var _nextKey = 0;

  /// Reihenfolge: Pläne in Ordnung, ausdrücklich gewählter Plan „als
  /// Nächstes“ (null = abgeleitet bzw. bisherige Festlegung) und Wochenziel.
  List<_Slot> _sequence = [];
  String? _nextChoice;
  int? _weeklyGoal;

  /// Beendete Trainings und durch Cardio erledigte Pläne, um „als Nächstes“
  /// abzuleiten.
  List<Workout> _workouts = const [];
  List<ScheduleCardioCompletion> _cardioCompletions = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final plans = await widget.repository.readPlans(includeArchived: true);
      final schedule = await widget.repository.schedule.read();
      final workouts = await widget.repository.readDiary();
      final cardio = await widget.repository.readCardioCompletions();
      if (!mounted) return;
      setState(() {
        _today = widget.repository.schedule.today();
        _plans = plans;
        _workouts = workouts;
        _cardioCompletions = cardio;
        _existing = schedule;
        _initDraft(schedule);
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loadError = 'Der Rhythmus konnte nicht geladen werden.';
        _loading = false;
      });
    }
  }

  void _initDraft(TrainingSchedule? schedule) {
    _initCycleDraft(schedule);
    if (schedule != null &&
        schedule.mode == TrainingScheduleMode.weekly &&
        schedule.slots.length == 7) {
      _mode = TrainingScheduleMode.weekly;
      _weekly = [for (final slot in schedule.slots) slot.planId];
    }
    _initSequenceDraft(schedule);
    _dirty = schedule == null;
  }

  /// Übernimmt einen gespeicherten Zyklus, sonst den Vorschlag.
  void _initCycleDraft(TrainingSchedule? schedule) {
    if (schedule != null && schedule.isCycle) {
      _mode = TrainingScheduleMode.cycle;
      _cycle = [
        for (final slot in schedule.slots) _Slot(_nextKey++, slot.planId),
      ];
      final index = schedule.effectiveCycleIndex(_today) ?? 0;
      _todayKey = _cycle.isEmpty ? null : _cycle[index].key;
    } else {
      _suggestCycle();
    }
  }

  /// Übernimmt eine gespeicherte Reihenfolge, sonst den Vorschlag.
  void _initSequenceDraft(TrainingSchedule? schedule) {
    if (schedule != null && schedule.isSequence) {
      _mode = TrainingScheduleMode.sequence;
      _sequence = [
        for (final slot in schedule.slots) _Slot(_nextKey++, slot.planId),
      ];
      _weeklyGoal = schedule.weeklyGoal;
    } else {
      // Vorschlag: alle aktiven Pläne in ihrer Reihenfolge.
      _sequence = [
        for (final plan
            in _plans.where((plan) => !plan.isArchived).take(maxSequencePlans))
          _Slot(_nextKey++, plan.planId),
      ];
    }
  }

  /// Vorschlag: alle aktiven Pläne nacheinander, danach ein Ruhetag.
  void _suggestCycle() {
    final active = [
      for (final plan in _plans)
        if (!plan.isArchived) plan,
    ];
    _cycle = [
      for (final plan in active.take(maxCycleSlots - 1))
        _Slot(_nextKey++, plan.planId),
      if (active.isNotEmpty) _Slot(_nextKey++, null),
    ];
    _todayKey = _cycle.isEmpty ? null : _cycle.first.key;
  }

  Set<String> get _activePlanIds => {
    for (final plan in _plans)
      if (!plan.isArchived) plan.planId,
  };

  TrainingPlanModel? _planOf(String? planId) {
    if (planId == null) return null;
    for (final plan in _plans) {
      if (plan.planId == planId) return plan;
    }
    return null;
  }

  bool _isArchived(String? planId) {
    if (planId == null) return false;
    final plan = _planOf(planId);
    return plan == null || plan.isArchived;
  }

  String _slotName(String? planId) {
    if (planId == null) return 'Ruhetag';
    return _planOf(planId)?.name ?? 'Plan';
  }

  List<TrainingScheduleSlot> get _draftSlots => switch (_mode) {
    TrainingScheduleMode.cycle => [
      for (final slot in _cycle) TrainingScheduleSlot(planId: slot.planId),
    ],
    TrainingScheduleMode.weekly => [
      for (final planId in _weekly) TrainingScheduleSlot(planId: planId),
    ],
    TrainingScheduleMode.sequence => [
      for (final slot in _sequence) TrainingScheduleSlot(planId: slot.planId),
    ],
  };

  /// Entwurf der Reihenfolge mit der bisherigen Festlegung, solange ihr Plan
  /// in der Liste bleibt, und mit der Wahl im Editor.
  TrainingScheduleProjection _sequenceProjection({bool withChoice = true}) {
    final base =
        (_existing ??
                TrainingSchedule.create(
                  scheduleId: 'draft',
                  mode: TrainingScheduleMode.sequence,
                  slots: const [],
                  today: _today,
                ))
            .withRhythm(
              mode: TrainingScheduleMode.sequence,
              slots: _draftSlots,
              today: _today,
            );
    final choice = _nextChoice;
    return TrainingScheduleProjection(
      schedule: withChoice && choice != null
          ? base.withNextPlan(choice, DateTime.now())
          : base,
      plans: _plans,
      workouts: _workouts,
      cardioCompletions: _cardioCompletions,
      today: _today,
    );
  }

  int get _todayIndex {
    final index = _cycle.indexWhere((slot) => slot.key == _todayKey);
    return index < 0 ? 0 : index;
  }

  String? get _validation =>
      validateScheduleSlots(_mode, _draftSlots, _activePlanIds);

  /// Stand für die Vorschau: unverändert der gespeicherte Rhythmus mit seinen
  /// Verschiebungen, sonst der Entwurf ab heute.
  TrainingSchedule? get _previewSchedule {
    if (!_dirty && _existing != null) return _existing;
    if (_validation != null) return null;
    return TrainingSchedule.create(
      scheduleId: 'preview',
      mode: _mode,
      slots: _draftSlots,
      today: _today,
      todaySlotIndex: _mode == TrainingScheduleMode.cycle ? _todayIndex : 0,
    ).withContinuity(_existing?.continuity ?? ScheduleContinuity.empty);
  }

  /// Öffnet die Liste der Pausen; der ungesicherte Entwurf bleibt stehen.
  Future<void> _openBreaks() => showTrainingBreaksSheet(
    context,
    repository: widget.repository,
    onChanged: () {
      widget.onBreaksChanged?.call();
      unawaited(_refreshBreaks());
    },
  );

  Future<void> _refreshBreaks() async {
    try {
      final schedule = await widget.repository.schedule.read();
      if (mounted) setState(() => _existing = schedule);
    } catch (_) {
      // Die Zeile zeigt dann bis zum nächsten Öffnen den alten Stand.
    }
  }

  /// „Bis So., 3. Jan.“ in einer Pause, sonst die nächste geplante, sonst die
  /// Zahl der vergangenen.
  String _breaksValue(List<TrainingBreak> breaks) {
    for (final item in breaks) {
      if (item.contains(_today)) return trainingBreakUntil(item, _today);
      if (item.from.isAfter(_today)) {
        return 'Ab ${scheduleDateLabel(item.from, today: _today)}';
      }
    }
    return breaks.isEmpty ? 'Keine' : '${breaks.length} vergangen';
  }

  void _edit(VoidCallback change) {
    setState(() {
      change();
      _dirty = true;
      _saveError = null;
    });
  }

  Future<_Pick?> _pick({required bool allowRest, String? title}) {
    final active = [
      for (final plan in _plans)
        if (!plan.isArchived) plan,
    ];
    return showGainerActionSheet<_Pick>(
      context: context,
      title: title ?? 'Plan wählen',
      groups: [
        if (allowRest)
          const [
            GainerSheetAction(
              label: 'Ruhetag',
              icon: CupertinoIcons.moon_zzz,
              value: _Pick(null),
            ),
          ],
        if (active.isNotEmpty)
          [
            for (final plan in active)
              GainerSheetAction(
                label: plan.name,
                icon: CupertinoIcons.flame,
                value: _Pick(plan.planId),
              ),
          ],
      ],
    );
  }

  Future<void> _addPlan() async {
    final pick = await _pick(allowRest: false);
    if (pick == null || !mounted) return;
    _edit(() {
      final slot = _Slot(_nextKey++, pick.planId);
      _cycle = [..._cycle, slot];
      _todayKey ??= slot.key;
    });
  }

  void _addRest() => _edit(() {
    final slot = _Slot(_nextKey++, null);
    _cycle = [..._cycle, slot];
    _todayKey ??= slot.key;
  });

  Future<void> _changeCycleSlot(_Slot slot) async {
    final pick = await _pick(allowRest: true);
    if (pick == null || !mounted) return;
    _edit(() => slot.planId = pick.planId);
  }

  void _removeCycleSlot(_Slot slot) => _edit(() {
    final index = _cycle.indexOf(slot);
    _cycle = [..._cycle]..remove(slot);
    if (_todayKey == slot.key) {
      _todayKey = _cycle.isEmpty
          ? null
          : _cycle[index.clamp(0, _cycle.length - 1)].key;
    }
  });

  void _reorder(int oldIndex, int newIndex) => _edit(() {
    final slots = [..._cycle];
    slots.insert(newIndex, slots.removeAt(oldIndex));
    _cycle = slots;
  });

  Future<void> _chooseToday() async {
    final key = await showGainerActionSheet<int>(
      context: context,
      title: 'Heute ist',
      groups: [
        [
          for (var i = 0; i < _cycle.length; i++)
            GainerSheetAction(
              label: 'Tag ${i + 1} · ${_slotName(_cycle[i].planId)}',
              icon: _cycle[i].key == _todayKey
                  ? CupertinoIcons.checkmark
                  : CupertinoIcons.circle,
              value: _cycle[i].key,
            ),
        ],
      ],
    );
    if (key == null || !mounted) return;
    _edit(() => _todayKey = key);
  }

  Future<void> _changeWeekday(int index) async {
    final pick = await _pick(
      allowRest: true,
      title: scheduleWeekdayLong(index),
    );
    if (pick == null || !mounted) return;
    _edit(() => _weekly = [..._weekly]..[index] = pick.planId);
  }

  Future<void> _save() async {
    setState(() {
      _saving = true;
      _saveError = null;
    });
    try {
      final sequence = _mode == TrainingScheduleMode.sequence;
      await widget.repository.schedule.saveRhythm(
        mode: _mode,
        slots: _draftSlots,
        todaySlotIndex: _mode == TrainingScheduleMode.cycle ? _todayIndex : 0,
        nextPlanId: sequence ? _nextChoice : null,
        weeklyGoal: sequence ? _weeklyGoal : null,
      );
      if (mounted) Navigator.of(context).pop(true);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _saveError = planErrorMessage(
          error,
          'Der Rhythmus konnte nicht gespeichert werden.',
        );
      });
    }
  }

  /// „Rhythmus löschen“ als rote Zeile am Ende des Inhalts, mit Rückfrage.
  Future<void> _delete() async {
    final confirmed = await confirmGainerDelete(
      context,
      title: 'Rhythmus löschen?',
      message:
          'Geplante Trainings, Pausen und frühere Wochenziele verschwinden. '
          'Deine beendeten Trainings bleiben erhalten.',
    );
    if (!confirmed || !mounted) return;
    try {
      await widget.repository.schedule.delete();
      if (mounted) Navigator.of(context).pop(true);
    } catch (error) {
      if (!mounted) return;
      setState(
        () => _saveError = planErrorMessage(
          error,
          'Der Rhythmus konnte nicht gelöscht werden.',
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final validation = _loading ? null : _validation;
    final canSave = !_loading && !_saving && _dirty && validation == null;
    return Column(
      children: [
        GainerSheetHeader(
          title: 'Rhythmus',
          leading: GainerToolbarButton(
            icon: CupertinoIcons.xmark,
            semanticLabel: 'Schließen',
            onPressed: () => Navigator.of(context).pop(false),
          ),
          trailing: GainerPillButton(
            key: const ValueKey('schedule-save'),
            label: 'Sichern',
            isLoading: _saving,
            onPressed: canSave ? _save : null,
          ),
        ),
        Expanded(child: _body(colors, validation)),
      ],
    );
  }

  Widget _body(GainerColors colors, String? validation) {
    if (_loading) return const Center(child: CupertinoActivityIndicator());
    if (_loadError case final message?) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(GainerSpacing.m),
          child: Text(
            message,
            textAlign: TextAlign.center,
            style: GainerTypography.body.copyWith(color: colors.secondaryText),
          ),
        ),
      );
    }
    final existing = _existing;
    final resetsDayChanges =
        _dirty &&
        existing != null &&
        (existing.shifts.isNotEmpty || existing.exceptions.isNotEmpty);
    return ListView(
      padding: const EdgeInsets.fromLTRB(
        GainerSpacing.m,
        GainerSpacing.s,
        GainerSpacing.m,
        GainerSpacing.l,
      ),
      children: [
        _modeControl(),
        const SizedBox(height: GainerSpacing.m),
        ..._planEditor(colors),
        if (validation != null && _activePlanIds.isNotEmpty)
          _Hint(
            key: const ValueKey('schedule-validation'),
            text: validation,
            color: colors.warning,
          ),
        if (resetsDayChanges)
          _Hint(
            text:
                'Beim Sichern entfallen Verschiebungen und übersprungene Tage.',
            color: colors.secondaryText,
          ),
        if (_saveError case final message?)
          _Hint(text: message, color: colors.destructive),
        if (_mode != TrainingScheduleMode.sequence)
          if (_previewSchedule case final preview?) ...[
            const SizedBox(height: GainerSpacing.l),
            _preview(preview, colors),
          ],
        if (existing != null) ...[
          const SizedBox(height: GainerSpacing.l),
          GainerGroupedSection(
            children: [
              _valueRow(
                const ValueKey('schedule-breaks'),
                'Pausen',
                _breaksValue(existing.continuity.breaks),
                _openBreaks,
              ),
            ],
          ),
          const SizedBox(height: GainerSpacing.l),
          _deleteSection(colors),
        ],
      ],
    );
  }

  Widget _modeControl() {
    return GainerSegmentedControl<TrainingScheduleMode>(
      options: const {
        TrainingScheduleMode.cycle: 'Zyklus',
        TrainingScheduleMode.weekly: 'Feste Tage',
        TrainingScheduleMode.sequence: 'Reihenfolge',
      },
      value: _mode,
      onChanged: (mode) {
        if (mode != _mode) _edit(() => _mode = mode);
      },
    );
  }

  /// Ohne aktiven Plan ein Hinweis, sonst der Editor der gewählten Art.
  List<Widget> _planEditor(GainerColors colors) {
    if (_activePlanIds.isEmpty) {
      return [
        _Hint(
          text: 'Lege zuerst einen Plan an, z. B. „Push“.',
          color: colors.secondaryText,
        ),
      ];
    }
    return switch (_mode) {
      TrainingScheduleMode.cycle => _cycleEditor(colors),
      TrainingScheduleMode.weekly => [_weeklyEditor()],
      TrainingScheduleMode.sequence => _sequenceEditor(colors),
    };
  }

  /// „Rhythmus löschen“ für einen gespeicherten Rhythmus.
  Widget _deleteSection(GainerColors colors) {
    return GainerGroupedSection(
      children: [
        GainerListRow(
          key: const ValueKey('schedule-delete'),
          title: 'Rhythmus löschen',
          isDestructive: true,
          trailing: Icon(
            CupertinoIcons.trash,
            size: 20,
            color: colors.destructive,
          ),
          onTap: _saving ? null : _delete,
        ),
      ],
    );
  }

  List<Widget> _cycleEditor(GainerColors colors) {
    final full = _cycle.length >= maxCycleSlots;
    return [
      Padding(
        padding: const EdgeInsets.fromLTRB(
          GainerSpacing.m,
          0,
          GainerSpacing.m,
          GainerSpacing.xs,
        ),
        child: Text(
          'Reihenfolge',
          style: GainerTypography.label.copyWith(color: colors.secondaryText),
        ),
      ),
      if (_cycle.isNotEmpty)
        CustomScrollView(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          slivers: [
            SliverReorderableList(
              itemCount: _cycle.length,
              onReorderItem: _reorder,
              itemBuilder: (context, index) => _cycleRow(index, colors),
            ),
          ],
        ),
      Wrap(
        spacing: GainerSpacing.xs,
        runSpacing: GainerSpacing.xs,
        children: [
          GainerPillButton(
            key: const ValueKey('schedule-add-plan'),
            label: 'Plan',
            icon: CupertinoIcons.add,
            variant: GainerPillVariant.tonal,
            onPressed: full ? null : _addPlan,
          ),
          GainerPillButton(
            key: const ValueKey('schedule-add-rest'),
            label: 'Ruhetag',
            icon: CupertinoIcons.add,
            variant: GainerPillVariant.tonal,
            onPressed: full ? null : _addRest,
          ),
        ],
      ),
      if (_cycle.isNotEmpty) ...[
        const SizedBox(height: GainerSpacing.m),
        GainerGroupedSection(
          children: [
            GainerListRow(
              key: const ValueKey('schedule-today'),
              title:
                  'Heute ist: Tag ${_todayIndex + 1} · '
                  '${_slotName(_cycle[_todayIndex].planId)}',
              showChevron: true,
              onTap: _chooseToday,
            ),
          ],
        ),
      ],
    ];
  }

  Widget _cycleRow(int index, GainerColors colors) {
    final slot = _cycle[index];
    final archived = _isArchived(slot.planId);
    final subtitle = [
      'Tag ${index + 1}',
      if (slot.key == _todayKey) 'heute',
      if (archived) _archivedHint,
    ].join(' · ');
    return Padding(
      key: ValueKey('slot-${slot.key}'),
      padding: const EdgeInsets.only(bottom: GainerSpacing.xs),
      child: GainerCard(
        padding: EdgeInsets.zero,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(GainerRadii.card),
          child: GainerSwipeToDelete(
            dismissKey: ValueKey('slot-dismiss-${slot.key}'),
            label: 'Entfernen',
            confirm: () async => true,
            onDeleted: () => _removeCycleSlot(slot),
            child: GainerListRow(
              title: _slotName(slot.planId),
              subtitle: subtitle,
              leadingIcon: slot.planId == null
                  ? CupertinoIcons.moon_zzz
                  : CupertinoIcons.flame,
              onTap: () => _changeCycleSlot(slot),
              trailing: ReorderableDragStartListener(
                index: index,
                child: SizedBox(
                  width: GainerSizes.toolKey,
                  height: GainerSizes.toolKey,
                  child: Icon(
                    CupertinoIcons.line_horizontal_3,
                    color: colors.secondaryText,
                    semanticLabel: 'Verschieben',
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  // Reihenfolge

  /// Aktive Pläne, die noch nicht in der Reihenfolge stehen.
  List<TrainingPlanModel> get _addablePlans {
    final listed = {for (final slot in _sequence) slot.planId};
    return [
      for (final plan in _plans)
        if (!plan.isArchived && !listed.contains(plan.planId)) plan,
    ];
  }

  Future<void> _addSequencePlan() async {
    final addable = _addablePlans;
    final planId = await showGainerActionSheet<String>(
      context: context,
      title: 'Plan hinzufügen',
      groups: [
        [
          for (final plan in addable)
            GainerSheetAction(
              label: plan.name,
              icon: CupertinoIcons.flame,
              value: plan.planId,
            ),
        ],
      ],
    );
    if (planId == null || !mounted) return;
    _edit(() => _sequence = [..._sequence, _Slot(_nextKey++, planId)]);
  }

  void _removeSequencePlan(_Slot slot) => _edit(() {
    _sequence = [..._sequence]..remove(slot);
    if (_nextChoice == slot.planId) _nextChoice = null;
  });

  void _reorderSequence(int oldIndex, int newIndex) => _edit(() {
    final slots = [..._sequence];
    slots.insert(newIndex, slots.removeAt(oldIndex));
    _sequence = slots;
  });

  void _moveSequencePlan(int index, int offset) =>
      _reorderSequence(index, index + offset);

  Future<void> _chooseNext() async {
    final projection = _sequenceProjection();
    final current = projection.nextInSequence();
    final planId = await showGainerActionSheet<String>(
      context: context,
      title: 'Als Nächstes',
      groups: [
        [
          for (final id in projection.sequencePlans)
            GainerSheetAction(
              label: projection.planName(id),
              icon: id == current
                  ? CupertinoIcons.checkmark
                  : CupertinoIcons.circle,
              value: id,
            ),
        ],
      ],
    );
    if (planId == null || !mounted) return;
    final derived = _sequenceProjection(withChoice: false).nextInSequence();
    _edit(() => _nextChoice = planId == derived ? null : planId);
  }

  Future<void> _chooseWeeklyGoal() async {
    final goal = await showGainerActionSheet<int>(
      context: context,
      title: 'Wochenziel',
      groups: [
        [
          for (var value = 0; value <= maxWeeklyGoal; value++)
            GainerSheetAction(
              label: _weeklyGoalLabel(value == 0 ? null : value),
              icon: (_weeklyGoal ?? 0) == value
                  ? CupertinoIcons.checkmark
                  : CupertinoIcons.circle,
              value: value,
            ),
        ],
      ],
    );
    if (goal == null || !mounted) return;
    _edit(() => _weeklyGoal = goal == 0 ? null : goal);
  }

  static String _weeklyGoalLabel(int? goal) => switch (goal) {
    null => 'Aus',
    1 => '1 Trainingstag pro Woche',
    final days => '$days Trainingstage pro Woche',
  };

  /// Zeile mit Wert; bei großer Schrift steht er unter dem Titel statt
  /// daneben.
  Widget _valueRow(Key key, String title, String value, VoidCallback onTap) {
    final stacked = MediaQuery.textScalerOf(context).scale(1) >= 1.5;
    return GainerListRow(
      key: key,
      title: title,
      value: stacked ? null : value,
      subtitle: stacked ? value : null,
      showChevron: true,
      onTap: onTap,
    );
  }

  List<Widget> _sequenceEditor(GainerColors colors) {
    final full = _sequence.length >= maxSequencePlans;
    final addable = _addablePlans;
    final next = _sequence.isEmpty
        ? null
        : _sequenceProjection().nextInSequence();
    return [
      Padding(
        padding: const EdgeInsets.fromLTRB(
          GainerSpacing.m,
          0,
          GainerSpacing.m,
          GainerSpacing.s,
        ),
        child: Text(
          'Ohne feste Tage: Gainer zeigt nur, was als Nächstes dran ist.',
          key: const ValueKey('schedule-sequence-hint'),
          style: GainerTypography.label.copyWith(color: colors.secondaryText),
        ),
      ),
      if (_sequence.isNotEmpty)
        CustomScrollView(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          slivers: [
            SliverReorderableList(
              itemCount: _sequence.length,
              onReorderItem: _reorderSequence,
              itemBuilder: (context, index) => _sequenceRow(index, colors),
            ),
          ],
        ),
      Wrap(
        children: [
          GainerPillButton(
            key: const ValueKey('schedule-add-plan'),
            label: 'Plan',
            icon: CupertinoIcons.add,
            variant: GainerPillVariant.tonal,
            onPressed: full || addable.isEmpty ? null : _addSequencePlan,
          ),
        ],
      ),
      if (_sequence.isNotEmpty) ...[
        const SizedBox(height: GainerSpacing.m),
        GainerGroupedSection(
          children: [
            _valueRow(
              const ValueKey('schedule-sequence-next'),
              'Als Nächstes',
              next == null ? 'Kein aktiver Plan' : _slotName(next),
              _chooseNext,
            ),
            _valueRow(
              const ValueKey('schedule-weekly-goal'),
              'Wochenziel',
              _weeklyGoalLabel(_weeklyGoal),
              _chooseWeeklyGoal,
            ),
          ],
        ),
      ],
    ];
  }

  Widget _sequenceRow(int index, GainerColors colors) {
    final slot = _sequence[index];
    final name = _slotName(slot.planId);
    final subtitle = [
      'Position ${index + 1}',
      if (_isArchived(slot.planId)) _archivedHint,
    ].join(' · ');
    return Padding(
      key: ValueKey('sequence-${slot.key}'),
      padding: const EdgeInsets.only(bottom: GainerSpacing.xs),
      child: GainerCard(
        padding: EdgeInsets.zero,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(GainerRadii.card),
          child: GainerSwipeToDelete(
            dismissKey: ValueKey('sequence-dismiss-${slot.key}'),
            label: 'Entfernen',
            confirm: () async => true,
            onDeleted: () => _removeSequencePlan(slot),
            semanticsActions: {
              if (index > 0)
                const CustomSemanticsAction(label: 'Nach oben'): () =>
                    _moveSequencePlan(index, -1),
              if (index < _sequence.length - 1)
                const CustomSemanticsAction(label: 'Nach unten'): () =>
                    _moveSequencePlan(index, 1),
            },
            child: GainerListRow(
              title: name,
              subtitle: subtitle,
              leadingIcon: CupertinoIcons.flame,
              trailing: ReorderableDragStartListener(
                index: index,
                child: SizedBox(
                  width: GainerSizes.toolKey,
                  height: GainerSizes.toolKey,
                  child: Icon(
                    CupertinoIcons.line_horizontal_3,
                    color: colors.secondaryText,
                    semanticLabel: 'Verschieben',
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _weeklyEditor() {
    return GainerGroupedSection(
      header: 'Wochentage',
      children: [
        for (var i = 0; i < 7; i++)
          GainerListRow(
            key: ValueKey('schedule-weekday-$i'),
            title: scheduleWeekdayLong(i),
            subtitle: [
              if (_today.weekday - 1 == i) 'heute',
              if (_isArchived(_weekly[i])) _archivedHint,
            ].join(' · ').nullIfEmpty,
            value: _slotName(_weekly[i]),
            showChevron: true,
            onTap: () => _changeWeekday(i),
          ),
      ],
    );
  }

  String _previewDayLabel(int index, LocalDay date) => switch (index) {
    0 => 'Heute',
    1 => 'Morgen',
    _ => scheduleDateLabel(date, today: _today),
  };

  Widget _preview(TrainingSchedule schedule, GainerColors colors) {
    final projection = TrainingScheduleProjection(
      schedule: schedule,
      plans: _plans,
      workouts: const [],
      today: _today,
    );
    final days = projection.days(_today, _today.addDays(13));
    return GainerGroupedSection(
      header: 'Nächste 14 Tage',
      children: [
        for (var i = 0; i < days.length; i++)
          _PreviewRow(
            day: _previewDayLabel(i, days[i].date),
            value: _previewValue(days[i]),
            highlight: days[i].effective.isNotEmpty,
          ),
      ],
    );
  }

  String _previewValue(ScheduleDay day) {
    final plans = day.effective;
    if (plans.isNotEmpty) return plans.map((t) => t.planName).join(' · ');
    if (day.isBreak) return 'Pause';
    if (day.baseKind == ScheduleBaseKind.paused) return scheduleShiftedLabel;
    final away = day.trainings.firstOrNull;
    if (away != null) return scheduledStatusLabel(away, _today);
    return 'Ruhetag';
  }
}

extension on String {
  String? get nullIfEmpty => isEmpty ? null : this;
}

class _Hint extends StatelessWidget {
  const _Hint({required this.text, required this.color, super.key});

  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        GainerSpacing.m,
        GainerSpacing.s,
        GainerSpacing.m,
        0,
      ),
      child: Text(text, style: GainerTypography.label.copyWith(color: color)),
    );
  }
}

/// Kompakte Zeile der Vorschau: Tag links, Plan rechts.
class _PreviewRow extends StatelessWidget {
  const _PreviewRow({
    required this.day,
    required this.value,
    required this.highlight,
  });

  final String day;
  final String value;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: GainerSpacing.m,
        vertical: GainerSpacing.xs,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Text(
              day,
              style: GainerTypography.label.copyWith(
                color: colors.secondaryText,
              ),
            ),
          ),
          const SizedBox(width: GainerSpacing.xs),
          Expanded(
            flex: 2,
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: GainerTypography.label.copyWith(
                color: highlight ? colors.primaryText : colors.secondaryText,
                fontWeight: highlight ? FontWeight.w600 : FontWeight.w400,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
