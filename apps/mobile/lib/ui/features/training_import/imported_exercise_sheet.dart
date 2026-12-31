import 'package:flutter/cupertino.dart';

import '../../../data/repositories/training/training_log_repository.dart';
import '../../../domain/models/training/training_import_draft.dart';
import '../../../domain/models/training/training_statistics.dart';
import '../../../domain/models/training/workout_input.dart';
import '../../../domain/models/training/workout_model.dart';
import '../../core/components/components.dart';
import '../../core/theme.dart';
import '../training/exercise_picker_sheet.dart';
import 'training_import_format.dart';

/// Bearbeitete Übung; ohne Übung lässt der Nutzer sie weg.
typedef ImportedExerciseChoice = ({ImportedExercise? exercise});

/// Öffnet die Sätze einer zugeordneten Übung zum Ergänzen und Ändern.
Future<ImportedExerciseChoice?> showImportedExerciseSheet(
  BuildContext context, {
  required TrainingLogRepository repository,
  required ImportedExercise item,
  required bool withWorkout,
}) => showGainerSheet<ImportedExerciseChoice>(
  context: context,
  heightFactor: 0.85,
  builder: (_) => _ImportedExerciseSheet(
    repository: repository,
    item: item,
    withWorkout: withWorkout,
  ),
);

class _ImportedExerciseSheet extends StatefulWidget {
  const _ImportedExerciseSheet({
    required this.repository,
    required this.item,
    required this.withWorkout,
  });

  final TrainingLogRepository repository;
  final ImportedExercise item;
  final bool withWorkout;

  @override
  State<_ImportedExerciseSheet> createState() => _ImportedExerciseSheetState();
}

class _ImportedExerciseSheetState extends State<_ImportedExerciseSheet> {
  late ImportedExercise _item = widget.item;

  /// Felder mit ungültiger Eingabe; „Fertig“ wartet auf sie.
  final Set<(int, ImportedValue)> _invalid = {};

  WeightUnit get _unit => widget.repository.preferences.weightUnit.value;

  ExerciseKind get _kind => _item.exercise!.exerciseType;

  Future<void> _changeExercise() async {
    final picked = await showExercisePicker(
      context,
      repository: widget.repository,
      allowSuperset: false,
      allowCreate: false,
    );
    if (picked == null || !mounted) return;
    final exercise = picked.exercises.single;
    // Dieselbe Übung behält ihre Felder, auch mit ungültiger Eingabe.
    if (exercise.id == _item.exercise!.id) return;
    setState(() {
      _item = _item.withExercise(exercise);
      _invalid.clear();
    });
  }

  void _setValue(int index, ImportedValue field, String text) {
    final set = _item.sets[index];
    setState(() {
      try {
        final values = _withInput(set.values, field, text, _unit);
        _invalid.remove((index, field));
        _item = _item.withSets(
          [..._item.sets]..[index] = set.withValues(values),
        );
      } on FormatException {
        _invalid.add((index, field));
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final note = GainerTypography.meta.copyWith(color: colors.secondaryText);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        GainerSheetHeader(title: _item.exercise!.name),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.all(GainerSpacing.m),
            children: [
              GainerGroupedSection(
                children: [
                  GainerListRow(
                    key: const ValueKey('imported-exercise-change'),
                    title: 'Übung ändern',
                    subtitle: switch (_item.differingName) {
                      final name? => 'Im Bild: $name',
                      null => null,
                    },
                    showChevron: true,
                    onTap: _changeExercise,
                  ),
                ],
              ),
              if (widget.withWorkout) ...[
                ..._table('Aufwärmsätze', warmup: true),
                ..._table('Arbeitssätze', warmup: false),
                if (_item.missingValues > 0) ...[
                  const SizedBox(height: GainerSpacing.s),
                  Text(
                    'Bleibt ein Wert leer, fehlt nur dieser Satz im letzten '
                    'Training. Der Plan behält '
                    '${setsLabel(_item.workingSets)}.',
                    style: note,
                  ),
                ],
              ],
              if (_invalid.isNotEmpty)
                const GainerErrorText(
                  'Prüfe die markierten Werte.',
                  haptic: false,
                  padding: EdgeInsets.only(top: GainerSpacing.s),
                ),
              const SizedBox(height: GainerSpacing.l),
              GainerPillButton(
                key: const ValueKey('imported-exercise-done'),
                label: 'Fertig',
                expand: true,
                onPressed: _invalid.isEmpty
                    ? () => Navigator.of(context).pop((exercise: _item))
                    : null,
              ),
              const SizedBox(height: GainerSpacing.xs),
              GainerPillButton(
                key: const ValueKey('imported-exercise-omit'),
                label: 'Übung weglassen',
                variant: GainerPillVariant.destructive,
                expand: true,
                onPressed: () => Navigator.of(context).pop((exercise: null)),
              ),
            ],
          ),
        ),
      ],
    );
  }

  List<Widget> _table(String title, {required bool warmup}) {
    final rows = [
      for (final (index, set) in _item.sets.indexed)
        if (set.isWarmup == warmup) (index: index, set: set),
    ];
    if (rows.isEmpty) return const [];
    return [
      const SizedBox(height: GainerSpacing.l),
      GainerSectionHeader(title: title),
      const SizedBox(height: GainerSpacing.xs),
      GainerCard(
        child: _SetTable(
          // Nach „Übung ändern“ zeigen die Felder wieder die geltenden Werte.
          key: ValueKey('$title-${_item.exercise!.id}'),
          rows: rows,
          kind: _kind,
          unit: _unit,
          invalid: _invalid,
          onChanged: _setValue,
        ),
      ),
    ];
  }
}

List<ImportedValue> _fieldsOf(ExerciseKind kind) => [
  if (kind.hasWeight) ImportedValue.weight,
  if (kind.hasRepetitions) ImportedValue.repetitions,
  if (!kind.hasRepetitions) ImportedValue.duration,
  if (kind.measure == SetMeasure.carry) ImportedValue.distance,
];

String _columnLabel(ImportedValue field, WeightUnit unit) => switch (field) {
  ImportedValue.weight => unit == WeightUnit.kg ? 'Kg' : 'Lbs',
  ImportedValue.repetitions => 'Wdh.',
  ImportedValue.duration => 'Sek.',
  ImportedValue.distance => 'Meter',
};

String _spokenField(ImportedValue field) => switch (field) {
  ImportedValue.weight => 'Gewicht',
  ImportedValue.repetitions => 'Wiederholungen',
  ImportedValue.duration => 'Sekunden',
  ImportedValue.distance => 'Meter',
};

String _textOf(SetValues values, ImportedValue field, WeightUnit unit) =>
    switch (field) {
      ImportedValue.weight =>
        values.weightKg == null ? '' : formatWeight(values.weightKg!, unit),
      ImportedValue.repetitions => '${values.repetitions ?? ''}',
      ImportedValue.duration => '${values.durationSeconds ?? ''}',
      ImportedValue.distance => '${values.distanceMeters ?? ''}',
    };

SetValues _withInput(
  SetValues values,
  ImportedValue field,
  String text,
  WeightUnit unit,
) {
  final weight = field == ImportedValue.weight
      ? parseWeightInput(text, unit)
      : values.weightKg;
  return (
    weightKg: weight == null ? null : roundToTwoDecimals(weight),
    repetitions: field == ImportedValue.repetitions
        ? parseWholeInput(text, maxRepetitions)
        : values.repetitions,
    durationSeconds: field == ImportedValue.duration
        ? parseWholeInput(text, maxSetDurationSeconds)
        : values.durationSeconds,
    distanceMeters: field == ImportedValue.distance
        ? parseWholeInput(text, maxSetDistanceMeters)
        : values.distanceMeters,
  );
}

typedef _SetRow = ({int index, ImportedSet set});

/// Tabelle „Satz, Kg, Wdh.“; bei großer Schrift stehen die Felder eines Satzes
/// untereinander.
class _SetTable extends StatelessWidget {
  const _SetTable({
    required this.rows,
    required this.kind,
    required this.unit,
    required this.invalid,
    required this.onChanged,
    super.key,
  });

  final List<_SetRow> rows;
  final ExerciseKind kind;
  final WeightUnit unit;
  final Set<(int, ImportedValue)> invalid;
  final void Function(int index, ImportedValue field, String text) onChanged;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final caption = GainerTypography.meta.copyWith(color: colors.secondaryText);
    final fields = _fieldsOf(kind);
    final stacked = MediaQuery.textScalerOf(context).scale(1) >= 1.5;
    if (stacked) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (position, row) in rows.indexed) ...[
            if (position > 0) const SizedBox(height: GainerSpacing.m),
            Text('Satz ${position + 1}', style: caption),
            for (final field in fields) ...[
              const SizedBox(height: GainerSpacing.xs),
              ExcludeSemantics(
                child: Text(_columnLabel(field, unit), style: caption),
              ),
              _field(row, field, position + 1),
            ],
          ],
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ExcludeSemantics(
          child: _line(Text('Satz', style: caption), [
            for (final field in fields)
              Text(
                _columnLabel(field, unit),
                textAlign: TextAlign.center,
                style: caption,
              ),
          ]),
        ),
        for (final (position, row) in rows.indexed)
          Padding(
            padding: const EdgeInsets.only(top: GainerSpacing.setGap),
            child: _line(
              Text(
                '${position + 1}',
                style: GainerTypography.body.copyWith(
                  color: colors.primaryText,
                ),
              ),
              [for (final field in fields) _field(row, field, position + 1)],
            ),
          ),
      ],
    );
  }

  static Widget _line(Widget label, List<Widget> cells) => Row(
    children: [
      SizedBox(width: 52, child: label),
      for (final (index, cell) in cells.indexed) ...[
        if (index > 0) const SizedBox(width: GainerSpacing.xs),
        Expanded(child: cell),
      ],
    ],
  );

  Widget _field(_SetRow row, ImportedValue field, int position) => _ValueField(
    // Eine andere Übungsart zeigt andere Felder mit eigenem Text.
    key: ValueKey('imported-set-${row.index}-${field.name}'),
    initial: _textOf(row.set.values, field, unit),
    label:
        '${row.set.isWarmup ? 'Aufwärmsatz' : 'Satz'} $position, '
        '${_spokenField(field)}',
    missing: row.set.missing(kind).contains(field),
    invalid: invalid.contains((row.index, field)),
    decimal: field == ImportedValue.weight,
    onChanged: (text) => onChanged(row.index, field, text),
  );
}

/// Zahlenfeld einer Tabelle; ein fehlender Pflichtwert zeigt „Fehlt“.
class _ValueField extends StatefulWidget {
  const _ValueField({
    required this.initial,
    required this.label,
    required this.missing,
    required this.invalid,
    required this.decimal,
    required this.onChanged,
    super.key,
  });

  final String initial;
  final String label;
  final bool missing;
  final bool invalid;
  final bool decimal;
  final ValueChanged<String> onChanged;

  @override
  State<_ValueField> createState() => _ValueFieldState();
}

class _ValueFieldState extends State<_ValueField> {
  late final _controller = TextEditingController(text: widget.initial);
  final _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    _focus.addListener(_focusChanged);
  }

  @override
  void dispose() {
    _focus.dispose();
    _controller.dispose();
    super.dispose();
  }

  void _focusChanged() {
    if (mounted) setState(() {});
  }

  String get _semanticLabel => switch (widget) {
    _ when widget.invalid => '${widget.label}, ungültig',
    _ when widget.missing => '${widget.label}, fehlt',
    _ => widget.label,
  };

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final radius = BorderRadius.circular(GainerRadii.field);
    return Semantics(
      label: _semanticLabel,
      child: GainerFieldFrame(
        focused: _focus.hasFocus,
        borderRadius: radius,
        child: CupertinoTextField(
          controller: _controller,
          focusNode: _focus,
          keyboardType: TextInputType.numberWithOptions(
            decimal: widget.decimal,
          ),
          textAlign: TextAlign.center,
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 11),
          decoration: BoxDecoration(
            color: colors.elevatedSurface,
            borderRadius: radius,
          ),
          cursorColor: colors.primaryText,
          style: GainerTypography.body.copyWith(
            color: widget.invalid ? colors.destructive : colors.primaryText,
          ),
          placeholder: widget.missing ? 'Fehlt' : '–',
          placeholderStyle: GainerTypography.body.copyWith(
            color: widget.missing ? colors.warning : colors.placeholderText,
          ),
          onChanged: widget.onChanged,
        ),
      ),
    );
  }
}
