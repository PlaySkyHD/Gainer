import 'package:flutter/cupertino.dart';

import '../../../data/repositories/training/training_log_repository.dart';
import '../../../domain/models/training/exercise_alternatives.dart';
import '../../../domain/models/training/exercise_catalog_model.dart';
import '../../../domain/models/training/exercise_drawings.dart';
import '../../../domain/models/training/workout_model.dart';
import '../../../domain/models/training/workout_rules.dart';
import '../../../domain/models/training/workout_validation.dart';
import '../../core/components/components.dart';
import '../../core/theme.dart';
import 'contrast_tones.dart';
import 'exercise_catalog_format.dart';
import 'exercise_drawing_view.dart';

/// Ergebnis der Übungsauswahl. Im Normalmodus liefert sie genau eine Übung,
/// im Supersatz-Modus mehrere in gewählter Reihenfolge.
class ExercisePickerResult {
  const ExercisePickerResult({
    required this.exercises,
    required this.asSuperset,
  });

  final List<CatalogExercise> exercises;
  final bool asSuperset;
}

/// Zeigt die Übungsauswahl als Sheet. Liefert null, wenn ohne Auswahl geschlossen wird.
Future<ExercisePickerResult?> showExercisePicker(
  BuildContext context, {
  required TrainingLogRepository repository,
  bool allowSuperset = true,
  bool allowCreate = true,
  String title = 'Übung auswählen',
  String? excludedExerciseId,
  String? replacingExerciseId,
}) {
  return showCupertinoModalPopup<ExercisePickerResult>(
    context: context,
    builder: (_) => GainerSwipeToDismiss(
      child: _ExercisePickerSheet(
        repository: repository,
        allowSuperset: allowSuperset,
        allowCreate: allowCreate,
        title: title,
        excludedExerciseId: excludedExerciseId,
        replacingExerciseId: replacingExerciseId,
      ),
    ),
  );
}

enum _PickerMode { normal, superset }

const _recentLimit = 5;

/// Vorschlag beim Ersetzen mit dem Grund, warum er passt.
typedef _Alternative = ({CatalogExercise exercise, String reason});

class _PickerData {
  _PickerData({
    required this.exercises,
    required this.recent,
    this.alternatives = const [],
  }) : regions = ExerciseRegionIndex(exercises);

  final List<CatalogExercise> exercises;
  final List<CatalogExercise> recent;

  /// Beim Ersetzen: schon trainierte Übungen mit ähnlichen Muskeln, in der
  /// Rangfolge von `get_exercise_alternatives`, je mit gemeinsamem
  /// Hauptmuskel und Gerät als Grund. Sonst leer.
  final List<_Alternative> alternatives;

  /// Regionen je Übung, einmal beim Laden berechnet.
  final ExerciseRegionIndex regions;

  /// Regionen der Liste; „Ohne Muskelzuordnung“ nur, wenn es solche gibt.
  late final List<ExerciseRegionGroup> regionGroups = regions.groups(exercises);
}

class _ExercisePickerSheet extends StatefulWidget {
  const _ExercisePickerSheet({
    required this.repository,
    required this.allowSuperset,
    required this.allowCreate,
    required this.title,
    this.excludedExerciseId,
    this.replacingExerciseId,
  });

  final TrainingLogRepository repository;
  final bool allowSuperset;

  /// „+“ legt eine eigene Übung an und speichert sie sofort.
  final bool allowCreate;
  final String title;

  /// Übung, die nicht wählbar ist, z. B. die Quelle einer Zusammenführung.
  final String? excludedExerciseId;

  /// Übung, die ersetzt wird. Mit Wert stehen passende Alternativen oben.
  final String? replacingExerciseId;

  @override
  State<_ExercisePickerSheet> createState() => _ExercisePickerSheetState();
}

class _ExercisePickerSheetState extends State<_ExercisePickerSheet> {
  final _searchController = TextEditingController();
  final List<CatalogExercise> _selected = [];
  _PickerData? _data;
  bool _failed = false;
  _PickerMode _mode = _PickerMode.normal;
  String _query = '';

  /// Region, deren Übungen gerade angezeigt werden. Ohne Auswahl steht die
  /// Regionsliste; „Alle Übungen“ ist [_browsing] ohne Region.
  bool _browsing = false;
  ExerciseRegionGroup? _region;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final exercises = [
        for (final exercise in await widget.repository.readExercises())
          if (exercise.id != widget.excludedExerciseId) exercise,
      ];
      final diary = await widget.repository.readDiary();
      final alternatives = await _alternatives(exercises, diary);
      final recent = _recentExercises(
        exercises,
        diary,
        skip: [for (final alternative in alternatives) alternative.exercise],
      );
      if (!mounted) return;
      setState(() {
        _data = _PickerData(
          exercises: exercises,
          recent: recent,
          alternatives: alternatives,
        );
      });
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  /// Zuletzt verwendete Übungen aus dem Tagebuch, neueste zuerst, ohne
  /// Dubletten und ohne die schon als Alternative gezeigten.
  List<CatalogExercise> _recentExercises(
    List<CatalogExercise> exercises,
    List<Workout> diary, {
    required List<CatalogExercise> skip,
  }) {
    final byId = {for (final exercise in exercises) exercise.id: exercise};
    final recent = <CatalogExercise>[];
    for (final workout in diary) {
      for (final block in workout.exercises) {
        final exercise = byId[block.sourceExerciseId];
        if (exercise == null ||
            recent.any((item) => item.id == exercise.id) ||
            skip.any((item) => item.id == exercise.id)) {
          continue;
        }
        recent.add(exercise);
        if (recent.length == _recentLimit) return recent;
      }
    }
    return recent;
  }

  /// Beim Ersetzen: Übungen aus dem eigenen Tagebuch, die dieselben
  /// Hauptmuskeln trainieren, in der Rangfolge von
  /// `get_exercise_alternatives`. Nur schon trainierte Übungen, damit gleich
  /// Vorwerte da sind und der große Katalog keine zufällig wirkende Auswahl
  /// liefert. Ohne Muskelzuordnung der Übung bleibt die Liste leer.
  Future<List<_Alternative>> _alternatives(
    List<CatalogExercise> exercises,
    List<Workout> diary,
  ) async {
    final targetId = widget.replacingExerciseId;
    if (targetId == null) return const [];
    // Auch archiviert: Die ersetzte Übung fehlt sonst in der Auswahl.
    final all = ExerciseCatalogIndex.of(
      await widget.repository.readExercises(includeArchived: true),
    );
    final target = all.find(targetId);
    if (target == null || target.hasNoMuscles) return const [];
    // Nur Übungen mit mindestens einem erfassten Satz: Sonst gäbe es für
    // sie keinen Vorwert.
    final logged = <String>{
      targetId,
      for (final workout in diary)
        for (final block in workout.exercises)
          if (block.sets.any(
            (set) => isSetRecorded(set, block.exerciseTypeSnapshot),
          ))
            block.sourceExerciseId,
    };
    final ranked = rankExerciseAlternatives(
      target,
      ExerciseCatalogIndex.of([for (final id in logged) ?all.find(id)]),
      limit: contextAlternatives,
    );
    final selectable = {
      for (final exercise in exercises) exercise.id: exercise,
    };
    return [
      for (final alternative in ranked)
        if (selectable[alternative.exerciseId] case final exercise?)
          (
            exercise: exercise,
            reason: _alternativeReason(alternative, exercise),
          ),
    ];
  }

  /// Erster Hauptmuskel und Gerät, etwa „Quadrizeps · Langhantel“; leer ohne
  /// beides.
  static String _muscleAndEquipment(CatalogExercise exercise) {
    final equipment = exercise.equipment?.trim() ?? '';
    return [
      ?exercise.primaryMuscles.firstOrNull?.label,
      if (equipment.isNotEmpty) equipment,
    ].join(' · ');
  }

  /// Warum eine Alternative passt, aus der vorhandenen Muskelzuordnung:
  /// gemeinsamer Hauptmuskel und Gerät, etwa „Brust · Kurzhantel“. Ohne
  /// gemeinsamen Hauptmuskel ein gemeinsamer anderer Muskel.
  static String _alternativeReason(
    ExerciseAlternative alternative,
    CatalogExercise exercise,
  ) {
    final muscle =
        alternative.sharedPrimaryMuscles.firstOrNull ??
        alternative.sharedOtherMuscles.firstOrNull ??
        exercise.primaryMuscles.firstOrNull;
    final equipment = exercise.equipment?.trim() ?? '';
    return [?muscle?.label, if (equipment.isNotEmpty) equipment].join(' · ');
  }

  List<CatalogExercise> _visibleExercises(_PickerData data) {
    final query = _query.trim();
    if (query.isNotEmpty) {
      return [
        for (final exercise in data.exercises)
          if (matchesCatalogSearch(exercise, query)) exercise,
      ];
    }
    final region = _region;
    return [
      for (final exercise in data.exercises)
        if (region == null || data.regions.contains(region, exercise)) exercise,
    ];
  }

  void _onTap(CatalogExercise exercise) {
    if (_mode == _PickerMode.normal) {
      Navigator.of(context)
          .pop(ExercisePickerResult(exercises: [exercise], asSuperset: false));
      return;
    }
    setState(() {
      final index = _selected.indexWhere((item) => item.id == exercise.id);
      if (index >= 0) {
        _selected.removeAt(index);
      } else {
        _selected.add(exercise);
      }
    });
  }

  void _confirmSuperset() {
    Navigator.of(context).pop(
      ExercisePickerResult(exercises: List.of(_selected), asSuperset: true),
    );
  }

  Future<void> _createExercise() async {
    final created = await showCupertinoModalPopup<CatalogExercise>(
      context: context,
      builder: (_) => GainerSwipeToDismiss(
        child: _QuickCreateSheet(repository: widget.repository),
      ),
    );
    final data = _data;
    if (created == null || data == null || !mounted) return;
    setState(() {
      _data = _PickerData(
        exercises: [...data.exercises, created]..sort(_byName),
        recent: data.recent,
      );
    });
    _onTap(created);
  }

  void _setMode(_PickerMode mode) {
    setState(() {
      _mode = mode;
      if (mode == _PickerMode.normal) _selected.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    return GainerSheetFrame(
      heightFactor: 0.9,
      child: Builder(
        builder: (context) => _buildContent(GainerDesign.colorsOf(context)),
      ),
    );
  }

  Widget _createButton() => GainerToolbarButton(
    icon: CupertinoIcons.add,
    semanticLabel: 'Eigene Übung anlegen',
    onPressed: _data == null ? null : _createExercise,
  );

  Widget _buildContent(GainerColors colors) {
    return Column(
      children: [
        GainerSheetHeader(
          title: widget.title,
          trailing: widget.allowCreate ? _createButton() : null,
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(
            GainerSpacing.m,
            GainerSpacing.s,
            GainerSpacing.m,
            GainerSpacing.xs,
          ),
          child: GainerSearchField(
            controller: _searchController,
            placeholder: 'Übung suchen',
            onChanged: (value) => setState(() => _query = value),
          ),
        ),
        // Die Art der Auswahl steht vor der Liste, wie ein Filter; unten
        // bleibt nur die Bestätigung des Supersets.
        if (widget.allowSuperset)
          Padding(
            padding: const EdgeInsets.fromLTRB(
              GainerSpacing.m,
              GainerSpacing.xxs,
              GainerSpacing.m,
              GainerSpacing.xs,
            ),
            child: GainerSegmentedControl<_PickerMode>(
              options: const {
                _PickerMode.normal: 'Normal',
                _PickerMode.superset: 'Superset',
              },
              value: _mode,
              onChanged: _setMode,
            ),
          ),
        Expanded(child: _buildBody(colors)),
        if (widget.allowSuperset && _mode == _PickerMode.superset)
          _buildFooter(),
      ],
    );
  }

  Widget _buildBody(GainerColors colors) {
    final data = _data;
    if (_failed) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(GainerSpacing.l),
          child: GainerLoadError(
            message: 'Die Übungen konnten nicht geladen werden.',
            retryKey: const ValueKey('exercise-picker-retry'),
            onRetry: () {
              setState(() => _failed = false);
              _load();
            },
          ),
        ),
      );
    }
    if (data == null) return const Center(child: CupertinoActivityIndicator());

    if (_query.trim().isNotEmpty) return _searchBody(colors, data);
    if (_browsing) return _regionBody(colors, data);

    return _list([
      if (data.alternatives.isNotEmpty) ...[
        _sectionHeader(colors, 'Alternativen'),
        for (final alternative in data.alternatives)
          _exerciseRow(alternative.exercise, reason: alternative.reason),
      ],
      if (data.recent.isNotEmpty) ...[
        _sectionHeader(colors, 'Zuletzt verwendet'),
        for (final exercise in data.recent) _exerciseRow(exercise),
      ],
      _sectionHeader(colors, 'Regionen'),
      GainerListRow(
        title: 'Alle Übungen',
        showChevron: true,
        onTap: () => setState(() => _browsing = true),
      ),
      for (final group in data.regionGroups)
        GainerListRow(
          key: ValueKey('exercise-picker-region-${group.key}'),
          title: group.label,
          showChevron: true,
          onTap: () => setState(() {
            _browsing = true;
            _region = group;
          }),
        ),
    ]);
  }

  Widget _searchBody(GainerColors colors, _PickerData data) {
    final matches = _visibleExercises(data);
    if (matches.isEmpty) {
      return _message(colors, 'Keine Treffer für „${_query.trim()}“.');
    }
    return _list([for (final exercise in matches) _exerciseRow(exercise)]);
  }

  Widget _regionBody(GainerColors colors, _PickerData data) {
    final exercises = _visibleExercises(data);
    return _list([
      GainerListRow(
        title: 'Regionen',
        leadingIcon: CupertinoIcons.chevron_back,
        onTap: () => setState(() {
          _browsing = false;
          _region = null;
        }),
      ),
      _sectionHeader(colors, _region?.label ?? 'Alle Übungen'),
      if (exercises.isEmpty)
        _messageRow(colors, 'Keine Übungen in dieser Region.')
      else
        for (final exercise in exercises) _exerciseRow(exercise),
    ]);
  }

  Widget _list(List<Widget> rows) {
    return ListView(
      padding: const EdgeInsets.only(bottom: GainerSpacing.m),
      children: rows,
    );
  }

  /// [reason]: Untertitel einer Alternative, warum sie passt
  /// („Brust · Kurzhantel“); so fällt auch eine ohne das belegte Gerät auf.
  /// Beim Ersetzen zeigen auch die übrigen Zeilen Hauptmuskel und Gerät, damit
  /// sich Passendes von Unpassendem unterscheiden lässt; sonst die Übungsart.
  Widget _exerciseRow(CatalogExercise exercise, {String? reason}) {
    final index = _selected.indexWhere((item) => item.id == exercise.id);
    final replacing = widget.replacingExerciseId != null;
    final described =
        reason ?? (replacing ? _muscleAndEquipment(exercise) : '');
    return GainerListRow(
      title: exercise.name,
      subtitle: described.isNotEmpty
          ? described
          : _kindLabel(exercise.exerciseType),
      trailing: _rowTrailing(exercise, selected: index >= 0),
      onTap: () => _onTap(exercise),
    );
  }

  /// Rechts, damit Titel mit und ohne Zeichnung in einer Flucht stehen.
  Widget? _rowTrailing(CatalogExercise exercise, {required bool selected}) {
    final drawing = ExerciseDrawing.forExercise(exercise.id);
    final thumbnail = drawing == null
        ? null
        : ExerciseDrawingThumbnail(drawing);
    if (_mode != _PickerMode.superset) return thumbnail;
    final mark = _SelectionMark(selected: selected);
    if (thumbnail == null) return mark;
    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: GainerSpacing.xs,
      children: [thumbnail, mark],
    );
  }

  Widget _sectionHeader(GainerColors colors, String text) => Padding(
    padding: const EdgeInsets.fromLTRB(
      GainerSpacing.m,
      GainerSpacing.m,
      GainerSpacing.m,
      GainerSpacing.xs,
    ),
    child: Text(
      text,
      style: GainerTypography.label.copyWith(color: colors.secondaryText),
    ),
  );

  Widget _message(GainerColors colors, String text) => Center(
    child: Padding(
      padding: const EdgeInsets.all(GainerSpacing.l),
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: GainerTypography.body.copyWith(color: colors.secondaryText),
      ),
    ),
  );

  Widget _messageRow(GainerColors colors, String text) => Padding(
    padding: const EdgeInsets.all(GainerSpacing.m),
    child: Text(
      text,
      style: GainerTypography.body.copyWith(color: colors.secondaryText),
    ),
  );

  /// Im Superset-Modus unten die Bestätigung, erst ab zwei Übungen aktiv.
  Widget _buildFooter() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        GainerSpacing.m,
        GainerSpacing.xs,
        GainerSpacing.m,
        GainerSpacing.s,
      ),
      child: GainerPillButton(
        label: 'Als Superset hinzufügen',
        expand: true,
        onPressed: _selected.length >= 2 ? _confirmSuperset : null,
      ),
    );
  }
}

/// Haken im Supersatz-Modus; ohne Auswahl ein leeres Quadrat.
class _SelectionMark extends StatelessWidget {
  const _SelectionMark({required this.selected});

  final bool selected;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    // Haken-Quadrat (Spec 5.3): gewählt als Umkehrung mit Häkchen, frei als
    // Rahmen in Steuerfarbe.
    final radius = BorderRadius.circular(GainerRadii.actionGlyph);
    if (selected) {
      return Semantics(
        label: 'ausgewählt',
        child: Container(
          width: 24,
          height: 24,
          margin: const EdgeInsets.all(1),
          alignment: Alignment.center,
          decoration: BoxDecoration(color: colors.accent, borderRadius: radius),
          child: GainerGlyphIcon(
            GainerGlyph.squareCheck,
            size: 18,
            color: colors.onAccent,
          ),
        ),
      );
    }
    return Container(
      width: 24,
      height: 24,
      margin: const EdgeInsets.all(1),
      decoration: BoxDecoration(
        borderRadius: radius,
        // Bedienrand: mindestens 3:1 (WCAG 1.4.11), mit „Kontrast erhöhen“
        // 4,5:1; die Trennlinienfarbe erreichte nur 1,4:1.
        border: Border.all(
          color: quietGraphic(
            colors,
            highContrast: MediaQuery.highContrastOf(context),
          ),
          width: 1.5,
        ),
      ),
    );
  }
}

/// Schnelles Anlegen einer eigenen Übung mit Name und Typ.
class _QuickCreateSheet extends StatefulWidget {
  const _QuickCreateSheet({required this.repository});

  final TrainingLogRepository repository;

  @override
  State<_QuickCreateSheet> createState() => _QuickCreateSheetState();
}

class _QuickCreateSheetState extends State<_QuickCreateSheet> {
  final _nameController = TextEditingController();
  ExerciseKind _kind = ExerciseKind.strength;
  String? _error;
  bool _saving = false;

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final exercise = await widget.repository.createCustomExercise(
        CatalogExercise(
          id: widget.repository.newId(),
          name: _nameController.text.trim(),
          exerciseType: _kind,
          isBase: false,
        ),
      );
      if (mounted) Navigator.of(context).pop(exercise);
    } on WorkoutValidationException catch (error) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = error.fields.values.isEmpty
            ? 'Die Übung ist ungültig.'
            : error.fields.values.first;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = 'Die Übung konnte nicht angelegt werden.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return GainerSheetFrame(child: Builder(builder: _buildContent));
  }

  Widget _buildContent(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(
        GainerSpacing.m,
        0,
        GainerSpacing.m,
        GainerSpacing.m,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          GainerSheetHeader(
            title: 'Neue Übung',
            trailing: GainerPillButton(
              label: 'Anlegen',
              isLoading: _saving,
              onPressed: _saving ? null : _save,
            ),
          ),
          const SizedBox(height: GainerSpacing.xs),
          CupertinoTextField(
            key: const ValueKey('quick-create-name'),
            controller: _nameController,
            autofocus: true,
            placeholder: 'Name der Übung',
            placeholderStyle: GainerTypography.body.copyWith(
              color: colors.placeholderText,
            ),
            style: GainerTypography.body.copyWith(color: colors.primaryText),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 15),
            decoration: BoxDecoration(
              color: colors.surface,
              borderRadius: BorderRadius.circular(GainerRadii.field),
            ),
          ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(top: GainerSpacing.xs),
              child: Text(
                _error!,
                style: GainerTypography.caption.copyWith(
                  color: colors.destructive,
                ),
              ),
            ),
          const SizedBox(height: GainerSpacing.m),
          GainerGroupedSection(
            header: 'Art',
            children: [
              for (final kind in ExerciseKind.values)
                GainerListRow(
                  title: _kindLabel(kind),
                  selected: kind == _kind,
                  onTap: () => setState(() => _kind = kind),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

int _byName(CatalogExercise a, CatalogExercise b) =>
    a.name.toLowerCase().compareTo(b.name.toLowerCase());

String _kindLabel(ExerciseKind kind) => switch (kind) {
  ExerciseKind.strength => 'Kraft',
  ExerciseKind.bodyweightLoaded => 'Körpergewicht mit Zusatzlast',
  ExerciseKind.bodyweightOnly => 'Reines Körpergewicht',
  ExerciseKind.assisted => 'Assistiert',
  ExerciseKind.duration => 'Auf Zeit',
  ExerciseKind.durationLoaded => 'Auf Zeit mit Gewicht',
  ExerciseKind.carry => 'Tragen (Strecke oder Zeit)',
};
