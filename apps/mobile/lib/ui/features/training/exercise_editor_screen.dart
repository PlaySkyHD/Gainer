import 'package:flutter/cupertino.dart';

import '../../../data/repositories/training/training_log_repository.dart';
import '../../../domain/models/training/exercise_catalog_model.dart';
import '../../../domain/models/training/exercise_drawings.dart';
import '../../../domain/models/training/muscle_roles.dart';
import '../../../domain/models/training/muscle_suggestion.dart';
import '../../../domain/models/training/muscles.dart';
import '../../../domain/models/training/warmup.dart';
import '../../../domain/models/training/workout_input.dart';
import '../../../domain/models/training/workout_model.dart';
import '../../core/components/components.dart';
import '../../core/privacy/ai_consent_prompt.dart';
import '../../core/theme.dart';
import 'body_map.dart';
import 'exercise_catalog_format.dart';
import 'exercise_drawing_view.dart';
import 'exercise_editor_view_model.dart';
import 'exercise_merge_sheet.dart';
import 'muscle_ai_sheet.dart';
import 'muscle_map_widgets.dart';
import 'muscle_role_editor.dart';
import 'training_save_action.dart';
import 'warmup_steps_editor.dart';

/// Änderung, mit der sich [ExerciseEditorScreen] schließt.
class ExerciseEditorResult {
  const ExerciseEditorResult({this.mergedInto});

  /// Zielübung, wenn die Übung zusammengeführt wurde; sonst null.
  final String? mergedInto;
}

/// Öffnet den Editor der Übung [exerciseId], z. B. aus dem Training oder der
/// Muskelübersicht. Liefert null, wenn nichts gespeichert wurde. Eine
/// unbekannte Übung öffnet nichts.
Future<ExerciseEditorResult?> openExerciseEditorById(
  BuildContext context, {
  required TrainingLogRepository repository,
  required String exerciseId,
}) async {
  final exercises = await repository.readExercises(includeArchived: true);
  final exercise = exercises.where((item) => item.id == exerciseId).firstOrNull;
  if (exercise == null || !context.mounted) return null;
  return Navigator.of(context).push<ExerciseEditorResult>(
    CupertinoPageRoute<ExerciseEditorResult>(
      builder: (_) =>
          ExerciseEditorScreen(repository: repository, exercise: exercise),
    ),
  );
}

/// Editor für eigene Übungen. Basis- und archivierte Übungen werden nur gelesen.
/// Liefert ein [ExerciseEditorResult], wenn etwas gespeichert, archiviert oder
/// zusammengeführt wurde.
class ExerciseEditorScreen extends StatefulWidget {
  const ExerciseEditorScreen({
    required this.repository,
    this.exercise,
    super.key,
  });

  final TrainingLogRepository repository;

  /// Übung zum Bearbeiten oder Anzeigen; null legt eine neue eigene Übung an.
  final CatalogExercise? exercise;

  @override
  State<ExerciseEditorScreen> createState() => _ExerciseEditorScreenState();
}

class _ExerciseEditorScreenState extends State<ExerciseEditorScreen> {
  late final ExerciseEditorViewModel _viewModel = ExerciseEditorViewModel(
    repository: widget.repository,
    exercise: widget.exercise,
  );
  late final TextEditingController _nameController;
  late final TextEditingController _notesController;
  late final TextEditingController _bodyweightController;
  late final TextEditingController _weightController;
  late ExerciseKind _kind;
  late List<Muscle> _primaryMuscles;
  late List<Muscle> _secondaryMuscles;

  /// Hinweis, wenn der letzte Tipp an einer Höchstzahl gescheitert ist.
  String? _muscleHint;

  /// Formularstand beim Öffnen; weicht der aktuelle ab, fragt Zurück nach.
  late final String _initialForm;

  String _formSnapshot() => [
    _nameController.text.trim(),
    _kind.name,
    _notesController.text.trim(),
    _bodyweightController.text.trim(),
    _weightController.text.trim(),
    _primaryMuscles.map((m) => m.name).join(','),
    _secondaryMuscles.map((m) => m.name).join(','),
  ].join('|');

  bool get _dirty => !_viewModel.readOnly && _formSnapshot() != _initialForm;

  @override
  void initState() {
    super.initState();
    final exercise = widget.exercise;
    _nameController = TextEditingController(text: exercise?.name ?? '');
    _notesController = TextEditingController(text: exercise?.notes ?? '');
    _bodyweightController = TextEditingController(
      text: exercise?.bodyweightFactor == null
          ? ''
          : formatBodyweightPercent(exercise!.bodyweightFactor!),
    );
    _weightController = TextEditingController(
      text: exercise?.weightFactor == null
          ? ''
          : formatWeightFactor(exercise!.weightFactor!),
    );
    _kind = exercise?.exerciseType ?? ExerciseKind.strength;
    _nameController.addListener(_nameChanged);
    _primaryMuscles = [...?exercise?.primaryMuscles];
    _secondaryMuscles = [...?exercise?.secondaryMuscles];
    _initialForm = _formSnapshot();
    for (final controller in [
      _notesController,
      _bodyweightController,
      _weightController,
    ]) {
      controller.addListener(_formChanged);
    }
    WidgetsBinding.instance.addPostFrameCallback((_) => _viewModel.load());
  }

  /// Vorschlag und KI-Button folgen dem Namen.
  void _nameChanged() => setState(() {});

  /// Zurück-Rückfrage folgt dem Formularstand.
  void _formChanged() => setState(() {});

  /// Läuft ein Speichern (samt Rückfrage zum Übungstyp)? Dann starten weder
  /// „Sichern“ noch Zurück ein zweites; das laufende schließt den Screen.
  bool _saving = false;

  /// Zurück mit ungespeicherten Änderungen: sichern, verwerfen oder bleiben.
  Future<void> _requestLeave() async {
    if (_saving) return;
    final choice = await showGainerStackedDialog<_LeaveChoice>(
      context: context,
      title: 'Ungespeicherte Änderungen',
      message: 'Willst du die Übung sichern, bevor du sie verlässt?',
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
        await _save();
      case _LeaveChoice.discard:
        Navigator.of(context).pop();
      case _LeaveChoice.cancel:
      case null:
        break;
    }
  }

  @override
  void dispose() {
    _viewModel.dispose();
    _nameController.dispose();
    _notesController.dispose();
    _bodyweightController.dispose();
    _weightController.dispose();
    super.dispose();
  }

  ExerciseEditorInput _input() => ExerciseEditorInput(
    name: _nameController.text,
    kind: _kind,
    notes: _notesController.text,
    bodyweightPercent: _bodyweightController.text,
    weightFactor: _weightController.text,
    primaryMuscles: _primaryMuscles,
    secondaryMuscles: _secondaryMuscles,
  );

  Future<void> _save() async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      await _saveOnce();
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _saveOnce() async {
    if (_viewModel.needsTypeChangeConfirmation(_kind)) {
      final confirmed = await showGainerStackedDialog<bool>(
        context: context,
        title: 'Übungstyp ändern?',
        message: _viewModel.changesMeasure(_kind)
            ? 'Bestehende Sätze behalten ihre Werte und Einheiten. Neue Sätze '
                  'erfasst du im neuen Typ; beides steht getrennt in der '
                  'Statistik.'
            : 'Bestehende Sätze werden nach dem neuen Typ ausgewertet.',
        actions: const [
          GainerDialogAction(label: 'Ändern', value: true),
          GainerDialogAction(label: 'Abbrechen', value: false),
        ],
      );
      if (confirmed != true || !mounted) return;
    }
    final saved = await _viewModel.save(_input());
    if (saved && mounted) {
      Navigator.of(context).pop(const ExerciseEditorResult());
    }
  }

  Future<void> _archive() async {
    final confirmed = await showGainerStackedDialog<bool>(
      context: context,
      title: 'Übung archivieren?',
      message:
          '„${_nameController.text.trim()}“ wird für neue Trainings nicht mehr angeboten. Historie, Pläne und Statistiken bleiben erhalten.',
      actions: const [
        GainerDialogAction(
          label: 'Archivieren',
          value: true,
          destructive: true,
        ),
        GainerDialogAction(label: 'Abbrechen', value: false),
      ],
    );
    if (confirmed != true || !mounted) return;
    final archived = await _viewModel.archive();
    if (archived && mounted) {
      Navigator.of(context).pop(const ExerciseEditorResult());
    }
  }

  Future<void> _merge() async {
    final source = widget.exercise;
    if (source == null) return;
    final target = await showExerciseMergeSheet(
      context,
      repository: widget.repository,
      source: source,
    );
    if (target != null && mounted) {
      Navigator.of(context).pop(ExerciseEditorResult(mergedInto: target));
    }
  }

  /// Abschnitt „Aufwärmen“: Standard, eigene Stufen oder aus, dazu die Rundung.
  /// Wirkt lokal und sofort; nur für bestehende Übungen.
  List<Widget> _warmupSection(BuildContext context) {
    if (_viewModel.isNew) return const [];
    final colors = GainerDesign.colorsOf(context);
    final override = _viewModel.warmupOverride;
    final unit = _viewModel.settings.weightUnit;
    final global = _viewModel.settings.warmup;
    final _WarmupMode mode;
    if (override?.enabled == false) {
      mode = _WarmupMode.off;
    } else if (override?.steps != null) {
      mode = _WarmupMode.custom;
    } else {
      mode = _WarmupMode.standard;
    }
    final rounding = resolveWarmup(global, override, unit).rounding;
    return [
      _Section(
        header: 'Aufwärmen',
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            GainerSegmentedControl<_WarmupMode>(
              options: const {
                _WarmupMode.standard: 'Standard',
                _WarmupMode.custom: 'Eigene Stufen',
                _WarmupMode.off: 'Aus',
              },
              value: mode,
              onChanged: _setWarmupMode,
            ),
            if (mode == _WarmupMode.custom) ...[
              const SizedBox(height: GainerSpacing.s),
              WarmupStepsEditor(
                initialSteps: override?.steps ?? global.steps,
                onChanged: (steps) => _viewModel.updateWarmupOverride(
                  (current) => current.copyWith(steps: () => steps),
                ),
              ),
            ],
            if (mode != _WarmupMode.off) ...[
              const SizedBox(height: GainerSpacing.xs),
              GainerGroupedSection(
                children: [
                  GainerListRow(
                    key: const ValueKey('warmup-rounding'),
                    title: 'Rundung',
                    value:
                        '${formatWeight(unit.toKg(rounding), unit)} ${unit.label}',
                    showChevron: true,
                    onTap: () => _pickRounding(unit),
                  ),
                ],
              ),
            ],
            Padding(
              padding: const EdgeInsets.only(
                top: GainerSpacing.xs,
                left: GainerSpacing.m,
              ),
              child: Text(
                'Standard nutzt die Einstellung „Aufwärmhinweis“ im Trainingsmenü.',
                style: GainerTypography.caption.copyWith(
                  color: colors.secondaryText,
                ),
              ),
            ),
          ],
        ),
      ),
    ];
  }

  Future<void> _setWarmupMode(_WarmupMode mode) {
    final global = _viewModel.settings.warmup;
    return _viewModel.updateWarmupOverride(
      (current) => switch (mode) {
        _WarmupMode.standard => current.copyWith(
          enabled: () => null,
          steps: () => null,
        ),
        _WarmupMode.custom => current.copyWith(
          enabled: () => null,
          steps: () => current.steps ?? global.steps,
        ),
        _WarmupMode.off => current.copyWith(enabled: () => false),
      },
    );
  }

  Future<void> _pickRounding(WeightUnit unit) async {
    final options = warmupRoundingOptions(unit);
    final picked = await showGainerActionSheet<double>(
      context: context,
      title: 'Rundung',
      groups: [
        [
          for (final option in options)
            GainerSheetAction(
              label:
                  '${formatWeight(unit.toKg(option), unit)} ${unit.label}'
                  '${option == defaultWarmupRounding(unit) ? ' (Standard)' : ''}',
              icon: CupertinoIcons.arrow_up_arrow_down,
              value: option,
            ),
        ],
      ],
    );
    if (picked == null) return;
    await _viewModel.updateWarmupOverride(
      (current) => current.copyWith(
        rounding: () => picked == defaultWarmupRounding(unit) ? null : picked,
      ),
    );
  }

  /// Abschnitt „Muskeln“: Karte mit primären (voll) und sekundären Muskeln
  /// (halb). Im Formular schalten Karte und Chips mit einem Tipp
  /// keiner → primär → sekundär → keiner.
  Widget _muscleSection(BuildContext context, {required bool editable}) {
    final colors = GainerDesign.colorsOf(context);
    String names(List<Muscle> muscles) => muscles.isEmpty
        ? 'Keine'
        : muscles.map((muscle) => muscle.label).join(', ');
    return _Section(
      header: 'Muskeln',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (editable) ..._suggestion(colors),
          if (editable && widget.repository.muscleSuggestions != null) ...[
            GainerPillButton(
              key: const ValueKey('exercise-muscle-ai'),
              label: 'Mit KI ermitteln',
              icon: CupertinoIcons.sparkles,
              variant: GainerPillVariant.tonal,
              expand: true,
              onPressed: _nameController.text.trim().isEmpty ? null : _askAi,
            ),
            const SizedBox(height: GainerSpacing.xs),
          ],
          GainerCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: SizedBox(
                    height: 200,
                    child: BodyMap(
                      key: const ValueKey('exercise-muscle-map'),
                      fills: roleFills(
                        _primaryMuscles,
                        _secondaryMuscles,
                        colors,
                        highContrast: MediaQuery.highContrastOf(context),
                      ),
                      onMuscleTap: editable ? _cycleMuscle : null,
                      semanticLabel:
                          'Primär: ${names(_primaryMuscles)}. '
                          'Sekundär: ${names(_secondaryMuscles)}.',
                    ),
                  ),
                ),
                // Direkt unter der Karte: nah an Karte und Chips.
                if (editable && _muscleHint != null)
                  MuscleLimitHintText(_muscleHint!),
                if (editable)
                  MuscleRoleEditor(
                    key: const ValueKey('exercise-muscle-roles'),
                    selection: _muscleSelection,
                    onTap: _cycleMuscle,
                  ),
              ],
            ),
          ),
          const SizedBox(height: GainerSpacing.xs),
          GainerGroupedSection(
            footer: editable
                ? 'Ein Tipp auf Muskel oder Karte: einmal primär, zweimal '
                      'sekundär, dreimal entfernen. Sekundäre Muskeln zählen '
                      'einen halben Satz.'
                : null,
            children: [
              GainerListRow(
                key: const ValueKey('exercise-primary-muscles'),
                title: 'Primär',
                value: names(_primaryMuscles),
              ),
              GainerListRow(
                key: const ValueKey('exercise-secondary-muscles'),
                title: 'Sekundär',
                value: names(_secondaryMuscles),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// Vorschlag aus dem Katalog, solange noch keine Muskeln gewählt sind.
  List<Widget> _suggestion(GainerColors colors) {
    if (_primaryMuscles.isNotEmpty || _secondaryMuscles.isNotEmpty) {
      return const [];
    }
    final source = suggestMuscleSource(
      _nameController.text,
      _viewModel.suggestionSources,
    );
    if (source == null) return const [];
    final muscles = [
      ...source.primaryMuscles,
      ...source.secondaryMuscles,
    ].map((muscle) => muscle.label).join(', ');
    return [
      GainerCard(
        key: const ValueKey('exercise-muscle-suggestion'),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Vorschlag: wie „${source.name}“',
                    style: GainerTypography.body.copyWith(
                      color: colors.primaryText,
                    ),
                  ),
                  const SizedBox(height: GainerSpacing.xxs),
                  Text(
                    muscles,
                    style: GainerTypography.caption.copyWith(
                      color: colors.secondaryText,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: GainerSpacing.xs),
            GainerPillButton(
              key: const ValueKey('exercise-muscle-suggestion-apply'),
              label: 'Übernehmen',
              variant: GainerPillVariant.tonal,
              onPressed: () =>
                  _applyMuscles(source.primaryMuscles, source.secondaryMuscles),
            ),
          ],
        ),
      ),
      const SizedBox(height: GainerSpacing.xs),
    ];
  }

  Future<void> _askAi() async {
    final service = widget.repository.muscleSuggestions;
    if (service == null) return;
    final consent = widget.repository.aiConsent;
    if (!await ensureAiConsent(context, consent) || !mounted) return;
    final notes = _notesController.text.trim();
    final suggestion = await showMuscleAiSheet(
      context,
      service: service,
      name: _nameController.text.trim(),
      kind: _kind,
      notes: notes.isEmpty ? null : notes,
      consent: consent,
    );
    if (suggestion == null || !mounted) return;
    _applyMuscles(suggestion.primary, suggestion.secondary);
  }

  /// Auswahl mit den Plätzen, die unbekannte Schlüssel einer neueren
  /// Version belegen.
  MuscleSelection _selectionOf(List<Muscle> primary, List<Muscle> secondary) =>
      MuscleSelection(
        primary: primary,
        secondary: secondary,
        unknownPrimary: widget.exercise?.unknownPrimaryMuscles.length ?? 0,
        unknownSecondary: widget.exercise?.unknownSecondaryMuscles.length ?? 0,
      );

  MuscleSelection get _muscleSelection =>
      _selectionOf(_primaryMuscles, _secondaryMuscles);

  /// Übernimmt Vorschlag oder KI-Ergebnis normalisiert: ohne Wiederholungen,
  /// Überschneidungen bleiben primär, gekürzt auf die freien Plätze.
  void _applyMuscles(List<Muscle> primary, List<Muscle> secondary) {
    final selection = _selectionOf(primary, secondary);
    setState(() {
      _primaryMuscles = [...selection.primary];
      _secondaryMuscles = [...selection.secondary];
      _muscleHint = null;
    });
  }

  /// Gemeinsamer Zyklus für Karte und Chips, damit beide gleich schalten.
  void _cycleMuscle(Muscle muscle) {
    final result = _muscleSelection.cycle(muscle);
    setState(() {
      _primaryMuscles = [...result.selection.primary];
      _secondaryMuscles = [...result.selection.secondary];
      _muscleHint = switch (result.limit) {
        final limit? => muscleLimitHint(limit, muscle, result.selection),
        null => null,
      };
    });
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _viewModel,
      builder: (context, _) {
        final exercise = widget.exercise;
        return PopScope<Object?>(
          canPop: !_dirty,
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop) _requestLeave();
          },
          child: GainerScaffold(
            title: exercise?.name ?? 'Neue Übung',
            trailing: [
              if (!_viewModel.readOnly)
                TrainingSaveAction(
                  buttonKey: const ValueKey('exercise-save'),
                  isLoading: _viewModel.isSaving,
                  onPressed:
                      _saving || _viewModel.isSaving || !_viewModel.canSave
                      ? null
                      : _save,
                ),
            ],
            children: [
              if (_viewModel.readOnly)
                ..._readOnlyChildren(context)
              else
                ..._formChildren(context),
              const SizedBox(height: GainerSpacing.l),
            ],
          ),
        );
      },
    );
  }

  List<Widget> _formChildren(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final errors = _viewModel.fieldErrors;
    return [
      if (_viewModel.errorMessage != null) _ErrorText(_viewModel.errorMessage!),
      if (_viewModel.loadFailed && !_viewModel.isNew)
        Align(
          alignment: Alignment.centerLeft,
          child: CupertinoButton(
            key: const ValueKey('exercise-reload'),
            padding: EdgeInsets.zero,
            onPressed: _viewModel.isLoading ? null : _viewModel.load,
            child: const Text('Erneut laden'),
          ),
        ),
      _Section(
        header: 'Name',
        child: _textField(
          fieldKey: const ValueKey('exercise-name'),
          controller: _nameController,
          placeholder: 'Name der Übung',
          error: errors['name'],
        ),
      ),
      GainerGroupedSection(
        header: 'Typ',
        children: [
          for (final kind in ExerciseKind.values)
            GainerListRow(
              key: ValueKey('exercise-kind-${kind.name}'),
              title: catalogKindLabel(kind),
              trailing: kind == _kind ? _checkmark(colors) : null,
              onTap: () => setState(() => _kind = kind),
            ),
        ],
      ),
      if (_viewModel.isUsed)
        Padding(
          padding: const EdgeInsets.only(
            top: GainerSpacing.xs,
            left: GainerSpacing.m,
          ),
          child: Text(
            'Die Übung wurde bereits verwendet. Ein Typwechsel wird vor dem Speichern bestätigt.',
            style: GainerTypography.caption.copyWith(
              color: colors.secondaryText,
            ),
          ),
        ),
      GainerGroupedSection(
        header: 'Faktoren',
        footer: 'Leer lassen für den Standard des Übungstyps.',
        children: [
          GainerTextFieldRow(
            fieldKey: const ValueKey('exercise-bodyweight'),
            label: 'Körpergewicht',
            controller: _bodyweightController,
            placeholder: 'Standard',
            unit: '%',
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            errorText: errors['bodyweightFactor'],
          ),
          GainerTextFieldRow(
            fieldKey: const ValueKey('exercise-weight-factor'),
            label: 'Zusatzgewicht-Faktor',
            controller: _weightController,
            placeholder: '1',
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            errorText: errors['weightFactor'],
          ),
        ],
      ),
      const SizedBox(height: GainerSpacing.m),
      _Section(
        header: 'Notiz',
        child: _textField(
          fieldKey: const ValueKey('exercise-notes'),
          controller: _notesController,
          placeholder: 'Notiz zur Übung',
          maxLines: 4,
          error: errors['notes'],
        ),
      ),
      _muscleSection(context, editable: true),
      if (errors['primaryMuscles'] case final error?) _ErrorText(error),
      ..._warmupSection(context),
      if (!_viewModel.isNew) ...[
        const SizedBox(height: GainerSpacing.m),
        GainerPillButton(
          key: const ValueKey('exercise-merge'),
          label: 'Mit anderer Übung zusammenführen',
          variant: GainerPillVariant.tonal,
          expand: true,
          onPressed: _merge,
        ),
        const SizedBox(height: GainerSpacing.xs),
        GainerPillButton(
          key: const ValueKey('exercise-archive'),
          label: 'Archivieren',
          variant: GainerPillVariant.destructive,
          expand: true,
          onPressed: _archive,
        ),
      ],
    ];
  }

  List<Widget> _readOnlyChildren(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final exercise = widget.exercise!;
    final bodyweight = exercise.bodyweightFactor;
    final weight = exercise.weightFactor;
    return [
      Padding(
        padding: const EdgeInsets.only(bottom: GainerSpacing.s),
        child: Text(
          exercise.isBase
              ? 'Basisübung. Sie ist schreibgeschützt.'
              : 'Archiviert. Sie wird nicht mehr zur Auswahl angeboten.',
          style: GainerTypography.body.copyWith(color: colors.secondaryText),
        ),
      ),
      if (ExerciseDrawing.forExercise(exercise.id) case final drawing?)
        ExerciseDrawingCard(drawing: drawing, exerciseName: exercise.name),
      GainerGroupedSection(
        header: 'Übung',
        children: [
          GainerListRow(title: 'Name', value: exercise.name),
          GainerListRow(
            title: 'Typ',
            value: catalogKindLabel(exercise.exerciseType),
          ),
          if (exercise.equipment case final equipment?)
            GainerListRow(title: 'Equipment', value: equipment),
          GainerListRow(
            title: 'Körpergewichtsfaktor',
            value: bodyweight == null
                ? 'Standard'
                : '${formatBodyweightPercent(bodyweight)} %',
          ),
          GainerListRow(
            title: 'Zusatzgewichtsfaktor',
            value: weight == null ? 'Standard' : formatWeightFactor(weight),
          ),
          if (exercise.notes case final notes?)
            GainerListRow(title: 'Notiz', value: notes),
        ],
      ),
      const SizedBox(height: GainerSpacing.m),
      if (exercise.description case final description?)
        _Section(
          header: 'Anleitung',
          child: GainerCard(
            key: const ValueKey('exercise-description'),
            child: Text(
              description,
              style: GainerTypography.body.copyWith(color: colors.primaryText),
            ),
          ),
        ),
      _muscleSection(context, editable: false),
      ..._warmupSection(context),
    ];
  }

  Widget _textField({
    required Key fieldKey,
    required TextEditingController controller,
    required String placeholder,
    String? error,
    int? maxLines = 1,
    TextInputType? keyboardType,
  }) {
    final colors = GainerDesign.colorsOf(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        CupertinoTextField(
          key: fieldKey,
          controller: controller,
          placeholder: placeholder,
          maxLines: maxLines,
          keyboardType: keyboardType,
          placeholderStyle: GainerTypography.body.copyWith(
            color: colors.placeholderText,
          ),
          style: GainerTypography.body.copyWith(color: colors.primaryText),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 15),
          decoration: BoxDecoration(
            color: colors.elevatedSurface,
            borderRadius: BorderRadius.circular(GainerRadii.field),
          ),
        ),
        if (error != null) _ErrorText(error),
      ],
    );
  }

  Widget _checkmark(GainerColors colors) =>
      Icon(CupertinoIcons.checkmark, color: colors.accent, size: 20);
}

enum _WarmupMode { standard, custom, off }

enum _LeaveChoice { save, discard, cancel }

class _Section extends StatelessWidget {
  const _Section({required this.header, required this.child});

  final String header;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: GainerSpacing.m),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              GainerSpacing.m,
              0,
              GainerSpacing.m,
              GainerSpacing.xs,
            ),
            child: Text(
              header,
              style: GainerTypography.label.copyWith(
                color: colors.secondaryText,
              ),
            ),
          ),
          child,
        ],
      ),
    );
  }
}

class _ErrorText extends StatelessWidget {
  const _ErrorText(this.message);

  final String message;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: GainerSpacing.xs),
      child: Text(
        message,
        style: GainerTypography.caption.copyWith(
          color: GainerDesign.colorsOf(context).destructive,
        ),
      ),
    );
  }
}
