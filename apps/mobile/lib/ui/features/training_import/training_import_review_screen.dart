import 'dart:async';

import 'package:flutter/cupertino.dart';

import '../../../data/repositories/training/training_import_repository.dart';
import '../../../domain/models/training/training_import_draft.dart';
import '../../../domain/models/training/workout_validation.dart';
import '../../core/components/components.dart';
import '../../core/theme.dart';
import '../training/superset_badge.dart';
import 'imported_exercise_sheet.dart';
import 'imported_workout_sheet.dart';
import 'training_import_format.dart';
import 'unknown_exercise_sheet.dart';

/// Seite „Vorschlag prüfen“. Bis „Pläne übernehmen“ ist nichts gespeichert;
/// danach schließt sie mit der Zahl der Pläne.
class TrainingImportReviewScreen extends StatefulWidget {
  const TrainingImportReviewScreen({
    required this.repository,
    required this.draft,
    super.key,
  });

  final TrainingImportRepository repository;
  final TrainingImportDraft draft;

  @override
  State<TrainingImportReviewScreen> createState() =>
      _TrainingImportReviewScreenState();
}

class _TrainingImportReviewScreenState
    extends State<TrainingImportReviewScreen> {
  late TrainingImportDraft _draft = widget.draft;
  late final Map<int, TextEditingController> _names = {
    for (final plan in widget.draft.plans)
      plan.id: TextEditingController(text: plan.name),
  };
  bool _saving = false;

  /// Durch Wischen verschobene Pläne, vom Beginn des Wischens bis zum
  /// Entfernen oder Zurückgleiten. So lange wartet die Übernahme.
  final Set<int> _removing = {};

  bool get _canAdopt => _draft.canImport && !_saving && _removing.isEmpty;

  bool _failed = false;
  int _failures = 0;

  @override
  void dispose() {
    for (final controller in _names.values) {
      controller.dispose();
    }
    super.dispose();
  }

  bool _onSwipe(int planId, GainerSwipeNotification swipe) {
    final changed = swipe.atRest
        ? _removing.remove(planId)
        : _removing.add(planId);
    if (changed) setState(() {});
    return true;
  }

  void _change(TrainingImportDraft draft) => setState(() {
    _draft = draft;
    _failed = false;
  });

  Future<void> _adopt() async {
    if (!_canAdopt) return;
    // Ab hier gilt dieser Entwurf; bis zum Ergebnis ist nichts änderbar.
    final draft = _draft;
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _saving = true;
      _failed = false;
    });
    try {
      await widget.repository.adopt(draft);
    } on Object {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _failed = true;
        _failures++;
      });
      return;
    }
    if (mounted) Navigator.of(context).pop(draft.plans.length);
  }

  Future<void> _requestLeave() async {
    if (_saving) return;
    final discard = await showGainerStackedDialog<bool>(
      context: context,
      title: 'Vorschlag verwerfen?',
      message:
          'Es wurde noch nichts gespeichert. Deine Bilder bleiben gewählt.',
      actions: const [
        GainerDialogAction(label: 'Verwerfen', value: true, destructive: true),
        GainerDialogAction(label: 'Abbrechen', value: false, isCancel: true),
      ],
    );
    if ((discard ?? false) && mounted) Navigator.of(context).pop();
  }

  // Eine vor der Übernahme begonnene Geste endet erst danach; darum prüfen
  // auch die Aktionen selbst, ob gespeichert wird.
  Future<void> _editWorkout(ImportedPlan plan) async {
    if (_saving) return;
    final result = await showImportedWorkoutSheet(context, plan: plan);
    if (result == null || !mounted) return;
    _change(
      _draft.withPlan(
        plan.copyWith(
          time: () => result.time ?? plan.time,
          includesWorkout: result.included,
        ),
      ),
    );
  }

  Future<void> _editExercise(ImportedPlan plan, int index) async {
    if (_saving) return;
    final item = plan.exercises[index];
    if (item.isOpen) return _assign(plan, index);
    final result = await showImportedExerciseSheet(
      context,
      repository: widget.repository.training,
      item: item,
      withWorkout: plan.includesWorkout,
    );
    if (result == null || !mounted) return;
    final changed = result.exercise;
    _change(
      changed == null
          ? _draft.withoutExercise(plan.id, index)
          : _draft
                .assign(plan.id, index, changed.exercise!)
                .withSets(plan.id, index, changed.sets),
    );
  }

  Future<void> _assign(ImportedPlan plan, int index) async {
    final result = await showUnknownExerciseSheet(
      context,
      repository: widget.repository.training,
      name: plan.exercises[index].nameInImage,
    );
    if (result == null || !mounted) return;
    final exercise = result.exercise;
    _change(
      exercise == null
          ? _draft.withoutExercise(plan.id, index)
          : _draft.assign(plan.id, index, exercise),
    );
  }

  Future<void> _showPlanMenu(ImportedPlan plan) async {
    if (_saving) return;
    final remove = await showGainerActionSheet<bool>(
      context: context,
      title: plan.name.trim().isEmpty ? 'Plan' : plan.name.trim(),
      groups: const [
        [
          GainerSheetAction(
            label: _removePlan,
            icon: CupertinoIcons.delete,
            value: true,
            destructive: true,
          ),
        ],
      ],
    );
    if ((remove ?? false) && mounted) _change(_draft.withoutPlan(plan.id));
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: false,
    onPopInvokedWithResult: (didPop, _) {
      if (!didPop) unawaited(_requestLeave());
    },
    child: GainerScaffold(
      title: 'Vorschlag prüfen',
      children: [
        Text(
          'Es wurde noch nichts gespeichert.',
          style: GainerTypography.body.copyWith(
            color: GainerDesign.colorsOf(context).primaryText,
          ),
        ),
        for (final number in _draft.unassignedImages)
          GainerWarningText(
            'Bild $number ließ sich keinem Plan zuordnen.',
            padding: const EdgeInsets.only(top: GainerSpacing.s),
          ),
        for (final (index, plan) in _draft.plans.indexed) ...[
          const SizedBox(height: GainerSpacing.l),
          AbsorbPointer(
            key: ValueKey('imported-plan-lock-${plan.id}'),
            absorbing: _saving,
            child: NotificationListener<GainerSwipeNotification>(
              onNotification: (swipe) => _onSwipe(plan.id, swipe),
              child: _planGroup(plan, index + 1),
            ),
          ),
        ],
        const SizedBox(height: GainerSpacing.l),
        ..._adoption(),
      ],
    ),
  );

  Widget _planGroup(ImportedPlan plan, int position) => GainerSwipeToDelete(
    key: ValueKey('imported-plan-${plan.id}'),
    dismissKey: ValueKey('imported-plan-dismiss-${plan.id}'),
    label: _removePlan,
    confirm: () async => !_saving,
    onDeleted: () {
      _removing.remove(plan.id);
      _change(_draft.withoutPlan(plan.id));
    },
    child: GainerGroupedSection(
      header: 'Plan $position',
      children: [
        GainerTextFieldRow(
          label: 'Name',
          fieldKey: ValueKey('imported-plan-name-${plan.id}'),
          controller: _names[plan.id],
          placeholder: 'z. B. Push',
          textAlign: TextAlign.left,
          errorText: switch (plan) {
            _ when plan.needsName => 'Der Plan braucht einen Namen.',
            _ when plan.isNameTooLong =>
              'Der Name darf höchstens $maxPlanNameLength Zeichen haben.',
            _ => null,
          },
          onChanged: (name) => _change(
            _draft.withPlan(_draft.plan(plan.id).copyWith(name: name)),
          ),
        ),
        if (plan.showsWorkout) _workoutRow(plan),
        for (var index = 0; index < plan.exercises.length; index++)
          _exerciseRow(plan, index),
      ],
    ),
  );

  Widget _workoutRow(ImportedPlan plan) {
    void edit() => _editWorkout(plan);
    final time = plan.time;
    return _ReviewRow(
      onTap: edit,
      warning: plan.needsDate ? 'Datum fehlt · Wählen' : null,
      child: GainerListRow(
        key: ValueKey('imported-workout-${plan.id}'),
        title: 'Letztes Training',
        subtitle: switch (time) {
          _ when !plan.addsWorkout => 'Wird nicht übernommen',
          final time? => importedDayLabel(time.day),
          null => null,
        },
        showChevron: true,
        onTap: edit,
        onLongPress: () => _showPlanMenu(plan),
      ),
    );
  }

  Widget _exerciseRow(ImportedPlan plan, int index) {
    final item = plan.exercises[index];
    final letter = plan.supersetLetter(index);
    void edit() => _editExercise(plan, index);
    final summary = importedExerciseSummary(
      item,
      widget.repository.training.preferences.weightUnit.value,
      withWorkout: plan.includesWorkout,
    );
    final missing = plan.includesWorkout ? item.missingValues : 0;
    return _ReviewRow(
      onTap: edit,
      warning: switch (item) {
        _ when item.isOpen => 'Nicht im Katalog · Zuordnen',
        _ when missing > 0 => missingValuesLabel(missing),
        _ => null,
      },
      child: GainerListRow(
        key: ValueKey('imported-exercise-${plan.id}-$index'),
        title: item.exercise?.name ?? item.nameInImage,
        subtitle: [
          summary,
          if (item.differingName case final name?) 'Im Bild: $name',
        ].join('\n'),
        trailing: letter == null
            ? null
            : Semantics(
                label: 'Superset $letter',
                excludeSemantics: true,
                child: SupersetBadge(letter: letter),
              ),
        showChevron: true,
        onTap: edit,
        onLongPress: () => _showPlanMenu(plan),
      ),
    );
  }

  List<Widget> _adoption() {
    final colors = GainerDesign.colorsOf(context);
    final open = _draft.openPoints;
    final reason = switch (open) {
      _ when _draft.plans.isEmpty => 'Kein Plan mehr im Vorschlag.',
      final open? => 'Noch offen: $open',
      null => null,
    };
    return [
      if (_failed)
        GainerErrorText(
          'Der Vorschlag konnte nicht gespeichert werden. Es wurde nichts '
          'übernommen. Versuche es erneut.',
          key: const ValueKey('training-import-save-error'),
          occurrence: _failures,
          padding: const EdgeInsets.only(bottom: GainerSpacing.m),
        ),
      GainerPillButton(
        key: const ValueKey('training-import-adopt'),
        label: '${plansLabel(_draft.plans.length)} übernehmen',
        expand: true,
        isLoading: _saving,
        onPressed: _canAdopt ? _adopt : null,
      ),
      if (reason != null)
        Padding(
          padding: const EdgeInsets.only(top: GainerSpacing.xs),
          child: Text(
            reason,
            key: const ValueKey('training-import-open-points'),
            textAlign: TextAlign.center,
            style: GainerTypography.meta.copyWith(color: colors.secondaryText),
          ),
        ),
    ];
  }
}

const _removePlan = 'Plan entfernen';

/// Zeile mit einem Warntext darunter. Er ist für VoiceOver ein eigenes
/// Element, öffnet beim Tippen aber dasselbe wie die Zeile.
class _ReviewRow extends StatelessWidget {
  const _ReviewRow({required this.onTap, required this.child, this.warning});

  final VoidCallback onTap;
  final Widget child;
  final String? warning;

  @override
  Widget build(BuildContext context) {
    final text = warning;
    if (text == null) return child;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        child,
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          excludeFromSemantics: true,
          onTap: onTap,
          child: GainerWarningText(
            text,
            padding: const EdgeInsets.fromLTRB(
              GainerSpacing.m,
              0,
              GainerSpacing.m,
              GainerSpacing.s,
            ),
          ),
        ),
      ],
    );
  }
}
