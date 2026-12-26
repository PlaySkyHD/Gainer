import 'package:flutter/cupertino.dart';

import '../../../data/repositories/training/training_log_repository.dart';
import '../../../domain/models/training/exercise_catalog_model.dart';
import '../../core/components/components.dart';
import '../../core/theme.dart';
import 'exercise_catalog_format.dart';
import 'exercise_editor_screen.dart';
import 'exercise_library_view_model.dart';
import 'mobility_catalog_view.dart';

/// Übungsverwaltung: Basis- und eigene Übungen nach Körperregion gruppiert,
/// mit Suche über alle, Regionsfilter, Archiv- und Muskel-Schalter. Tippen
/// öffnet den Editor.
class ExerciseLibraryScreen extends StatefulWidget {
  const ExerciseLibraryScreen({
    required this.repository,
    this.onlyWithoutMuscles = false,
    super.key,
  });

  final TrainingLogRepository repository;

  /// Startet mit „Nur ohne Muskeln“, etwa aus der Muskelübersicht.
  final bool onlyWithoutMuscles;

  @override
  State<ExerciseLibraryScreen> createState() => _ExerciseLibraryScreenState();
}

/// Platzhalter für „Alle Regionen“ im Auswahl-Sheet, da null dort „abbrechen“ bedeutet.
const _allRegions = '';

/// Die zwei Bereiche der Bibliothek.
enum _LibrarySection { strength, mobility }

class _ExerciseLibraryScreenState extends State<ExerciseLibraryScreen> {
  late final ExerciseLibraryViewModel _viewModel = ExerciseLibraryViewModel(
    repository: widget.repository,
    onlyWithoutMuscles: widget.onlyWithoutMuscles,
  );
  final _searchController = TextEditingController();
  _LibrarySection _section = _LibrarySection.strength;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _viewModel.load());
  }

  @override
  void dispose() {
    _viewModel.dispose();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _openEditor(CatalogExercise? exercise) async {
    final changed = await Navigator.of(context).push<ExerciseEditorResult>(
      CupertinoPageRoute<ExerciseEditorResult>(
        builder: (_) => ExerciseEditorScreen(
          repository: widget.repository,
          exercise: exercise,
        ),
      ),
    );
    if (changed != null && mounted) await _viewModel.load();
  }

  Future<void> _pickRegion() async {
    final groups = _viewModel.regionGroups;
    final picked = await showGainerActionSheet<String>(
      context: context,
      title: 'Region',
      groups: [
        [
          const GainerSheetAction(
            label: 'Alle Regionen',
            icon: CupertinoIcons.square_grid_2x2,
            value: _allRegions,
          ),
        ],
        [
          for (final group in groups)
            GainerSheetAction(
              label: group.label,
              icon: CupertinoIcons.circle_grid_hex,
              value: group.key,
            ),
        ],
      ],
    );
    if (picked == null || !mounted) return;
    _viewModel.setRegion(
      groups.where((group) => group.key == picked).firstOrNull,
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    return ListenableBuilder(
      listenable: _viewModel,
      builder: (context, _) {
        final exercises = _viewModel.visibleExercises;
        final mobility = widget.repository.mobilityCatalog;
        final showMobility =
            mobility != null && _section == _LibrarySection.mobility;
        return GainerScaffold(
          title: 'Übungen',
          trailing: [
            if (!showMobility)
              GainerToolbarButton(
                icon: CupertinoIcons.add,
                semanticLabel: 'Übung anlegen',
                onPressed: () => _openEditor(null),
              ),
          ],
          children: [
            if (mobility != null) ...[
              GainerSegmentedControl<_LibrarySection>(
                options: const {
                  _LibrarySection.strength: 'Kraft',
                  _LibrarySection.mobility: 'Dehnen & Mobilität',
                },
                value: _section,
                onChanged: (value) => setState(() => _section = value),
              ),
              const SizedBox(height: GainerSpacing.m),
            ],
            if (showMobility)
              MobilityCatalogView(
                key: const ValueKey('mobility-catalog'),
                provider: mobility,
              )
            else ...[
              GainerSearchField(
                controller: _searchController,
                placeholder: 'Übung suchen',
                onChanged: _viewModel.setQuery,
              ),
              const SizedBox(height: GainerSpacing.m),
              GainerGroupedSection(
                children: [
                  GainerListRow(
                    key: const ValueKey('exercise-library-region'),
                    title: 'Region',
                    value: _viewModel.region?.label ?? 'Alle',
                    showChevron: true,
                    onTap: _pickRegion,
                  ),
                  GainerListRow(
                    title: 'Archivierte anzeigen',
                    trailing: GainerSwitch(
                      key: const ValueKey('exercise-library-archived'),
                      value: _viewModel.showArchived,
                      onChanged: _viewModel.setShowArchived,
                    ),
                  ),
                  GainerListRow(
                    title: 'Nur ohne Muskeln',
                    trailing: GainerSwitch(
                      key: const ValueKey('exercise-library-without-muscles'),
                      value: _viewModel.onlyWithoutMuscles,
                      onChanged: _viewModel.setOnlyWithoutMuscles,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: GainerSpacing.m),
              ..._content(colors, exercises),
              const SizedBox(height: GainerSpacing.l),
            ],
          ],
        );
      },
    );
  }

  List<Widget> _content(GainerColors colors, List<CatalogExercise> exercises) {
    if (_viewModel.isLoading && _viewModel.exercises.isEmpty) {
      return const [Center(child: CupertinoActivityIndicator())];
    }
    final error = _viewModel.errorMessage;
    if (error != null) {
      return [
        GainerCard(
          child: GainerLoadError(
            message: error,
            retryKey: const ValueKey('exercise-library-retry'),
            isLoading: _viewModel.isLoading,
            onRetry: _viewModel.load,
          ),
        ),
      ];
    }
    if (exercises.isEmpty) {
      return [
        _message(
          colors,
          _viewModel.onlyWithoutMuscles
              ? 'Keine Übungen ohne Muskeln gefunden.'
              : 'Keine Übungen gefunden.',
          padding: const EdgeInsets.all(GainerSpacing.l),
        ),
      ];
    }
    if (_viewModel.isSearching) {
      return [
        GainerGroupedSection(
          header: 'Treffer',
          children: [
            for (final exercise in exercises)
              _row(exercise, ValueKey('exercise-row-${exercise.id}')),
          ],
        ),
      ];
    }
    return [
      for (final (index, (group, items))
          in _viewModel.visibleGroups.indexed) ...[
        if (index > 0) const SizedBox(height: GainerSpacing.m),
        GainerGroupedSection(
          key: ValueKey('exercise-region-${group.key}'),
          header: group.label,
          children: [
            for (final exercise in items)
              _row(
                exercise,
                ValueKey('exercise-row-${group.key}-${exercise.id}'),
              ),
          ],
        ),
      ],
    ];
  }

  Widget _message(
    GainerColors colors,
    String text, {
    EdgeInsetsGeometry padding = const EdgeInsets.all(GainerSpacing.m),
  }) => GainerCard(
    padding: padding,
    child: Text(
      text,
      textAlign: TextAlign.center,
      style: GainerTypography.body.copyWith(color: colors.secondaryText),
    ),
  );

  Widget _row(CatalogExercise exercise, Key key) => GainerListRow(
    key: key,
    title: exercise.name,
    subtitle: _subtitle(exercise),
    showChevron: true,
    onTap: () => _openEditor(exercise),
  );

  String _subtitle(CatalogExercise exercise) => [
    exercise.isBase ? 'Katalog' : 'Eigene',
    catalogKindLabel(exercise.exerciseType),
    if (exercise.isArchived) 'Archiviert',
  ].join(' · ');
}
