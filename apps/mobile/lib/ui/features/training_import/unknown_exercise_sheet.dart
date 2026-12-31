import 'package:flutter/cupertino.dart';

import '../../../data/repositories/training/training_log_repository.dart';
import '../../../domain/models/training/exercise_catalog_model.dart';
import '../../../domain/models/training/workout_model.dart';
import '../../../domain/models/training/workout_validation.dart';
import '../../core/components/components.dart';
import '../../core/theme.dart';
import '../training/exercise_catalog_format.dart';
import '../training/exercise_picker_sheet.dart';
import 'training_import_format.dart';

/// Gewählte oder neue eigene Übung; ohne Übung lässt der Nutzer sie weg.
typedef UnknownExerciseChoice = ({CatalogExercise? exercise});

/// Öffnet die Zuordnung einer Übung, die nicht im Katalog steht. Eine eigene
/// Übung speichert erst die Übernahme.
Future<UnknownExerciseChoice?> showUnknownExerciseSheet(
  BuildContext context, {
  required TrainingLogRepository repository,
  required String name,
}) => showGainerSheet<UnknownExerciseChoice>(
  context: context,
  builder: (_) => _UnknownExerciseSheet(repository: repository, name: name),
);

class _UnknownExerciseSheet extends StatefulWidget {
  const _UnknownExerciseSheet({required this.repository, required this.name});

  final TrainingLogRepository repository;
  final String name;

  @override
  State<_UnknownExerciseSheet> createState() => _UnknownExerciseSheetState();
}

class _UnknownExerciseSheetState extends State<_UnknownExerciseSheet> {
  late final _name = TextEditingController(text: widget.name);
  List<CatalogExercise> _similar = const [];
  bool _creating = false;
  ExerciseKind _kind = ExerciseKind.strength;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final similar = similarExercises(
        await widget.repository.readExercises(),
        widget.name,
      );
      if (mounted) setState(() => _similar = similar);
    } on Object {
      // Ohne Katalog fehlen nur die Vorschläge; „Alle Übungen“ meldet es.
    }
  }

  void _choose(CatalogExercise? exercise) =>
      Navigator.of(context).pop((exercise: exercise));

  Future<void> _pick() async {
    final picked = await showExercisePicker(
      context,
      repository: widget.repository,
      allowSuperset: false,
      allowCreate: false,
    );
    if (picked != null && mounted) _choose(picked.exercises.single);
  }

  void _create() => _choose(
    CatalogExercise(
      id: widget.repository.newId(),
      name: _name.text.trim(),
      exerciseType: _kind,
      isBase: false,
    ),
  );

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      GainerSheetHeader(
        title: _creating || widget.name.isEmpty ? 'Neue Übung' : widget.name,
      ),
      Flexible(
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.all(GainerSpacing.m),
          children: _creating ? _creation() : _assignment(),
        ),
      ),
    ],
  );

  List<Widget> _assignment() {
    final colors = GainerDesign.colorsOf(context);
    return [
      Text(
        'Diese Übung steht nicht im Katalog.',
        style: GainerTypography.body.copyWith(color: colors.primaryText),
      ),
      if (_similar.isNotEmpty) ...[
        const SizedBox(height: GainerSpacing.l),
        GainerGroupedSection(
          header: 'Ähnliche Übungen',
          children: [
            for (final exercise in _similar)
              GainerListRow(
                key: ValueKey('similar-exercise-${exercise.id}'),
                title: exercise.name,
                showChevron: true,
                onTap: () => _choose(exercise),
              ),
          ],
        ),
      ],
      const SizedBox(height: GainerSpacing.l),
      GainerGroupedSection(
        children: [
          GainerListRow(
            key: const ValueKey('unknown-exercise-all'),
            title: 'Alle Übungen',
            leadingIcon: CupertinoIcons.search,
            showChevron: true,
            onTap: _pick,
          ),
          GainerListRow(
            key: const ValueKey('unknown-exercise-create'),
            title: 'Als eigene Übung anlegen',
            leadingIcon: CupertinoIcons.add,
            showChevron: true,
            onTap: () => setState(() => _creating = true),
          ),
        ],
      ),
      const SizedBox(height: GainerSpacing.m),
      GainerPillButton(
        key: const ValueKey('unknown-exercise-omit'),
        label: 'Übung weglassen',
        variant: GainerPillVariant.destructive,
        expand: true,
        onPressed: () => _choose(null),
      ),
    ];
  }

  List<Widget> _creation() {
    final length = _name.text.trim().length;
    final tooLong = length > maxPlanNameLength;
    return [
      GainerGroupedSection(
        children: [
          GainerTextFieldRow(
            label: 'Name',
            fieldKey: const ValueKey('own-exercise-name'),
            controller: _name,
            placeholder: 'Name der Übung',
            textAlign: TextAlign.left,
            errorText: tooLong
                ? 'Der Name darf höchstens $maxPlanNameLength Zeichen haben.'
                : null,
            onChanged: (_) => setState(() {}),
          ),
        ],
      ),
      const SizedBox(height: GainerSpacing.l),
      GainerGroupedSection(
        header: 'Art',
        children: [
          for (final kind in ExerciseKind.values)
            GainerListRow(
              title: catalogKindLabel(kind),
              selected: kind == _kind,
              onTap: () => setState(() => _kind = kind),
            ),
        ],
      ),
      const SizedBox(height: GainerSpacing.l),
      GainerPillButton(
        key: const ValueKey('own-exercise-done'),
        label: 'Anlegen',
        expand: true,
        onPressed: length == 0 || tooLong ? null : _create,
      ),
      const SizedBox(height: GainerSpacing.xs),
      GainerPillButton(
        label: 'Zurück',
        variant: GainerPillVariant.plain,
        expand: true,
        onPressed: () => setState(() => _creating = false),
      ),
    ];
  }
}
