import 'package:flutter/cupertino.dart';

import '../../../data/repositories/training/mobility_catalog_provider.dart';
import '../../../domain/models/training/mobility_exercise.dart';
import '../../../domain/models/training/muscle_regions.dart';
import '../../core/components/components.dart';
import '../../core/theme.dart';
import 'mobility_catalog_view_model.dart';

/// Platzhalter für „Alle“ im Auswahl-Sheet, da null dort „abbrechen“ bedeutet.
const _all = '';

/// Nur lesbarer Katalog für Dehnen, Mobilität und Faszienrolle mit Suche,
/// Filter nach Art und Region und Detail-Sheet mit Anleitung.
///
/// Mit [onSelect] dient er als Auswahl im Training: Die Art wählt ein Segment,
/// ein Tipp auf einen Eintrag wählt ihn statt das Detail zu öffnen.
class MobilityCatalogView extends StatefulWidget {
  const MobilityCatalogView({required this.provider, this.onSelect, super.key});

  final MobilityCatalogProvider provider;
  final ValueChanged<MobilityExercise>? onSelect;

  @override
  State<MobilityCatalogView> createState() => _MobilityCatalogViewState();
}

class _MobilityCatalogViewState extends State<MobilityCatalogView> {
  late final MobilityCatalogViewModel _viewModel = MobilityCatalogViewModel(
    provider: widget.provider,
  );
  final _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _viewModel.load();
  }

  @override
  void dispose() {
    _viewModel.dispose();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _pickKind() async {
    final picked = await showGainerActionSheet<String>(
      context: context,
      title: 'Art',
      groups: [
        [
          const GainerSheetAction(
            label: 'Alle Arten',
            icon: CupertinoIcons.square_grid_2x2,
            value: _all,
          ),
        ],
        [
          for (final kind in MobilityKind.values)
            GainerSheetAction(
              label: kind.label,
              icon: CupertinoIcons.circle_grid_hex,
              value: kind.wireValue,
            ),
        ],
      ],
    );
    if (picked == null || !mounted) return;
    _viewModel.setKind(
      MobilityKind.values.where((kind) => kind.wireValue == picked).firstOrNull,
    );
  }

  Future<void> _pickRegion() async {
    final picked = await showGainerActionSheet<String>(
      context: context,
      title: 'Region',
      groups: [
        [
          const GainerSheetAction(
            label: 'Alle Regionen',
            icon: CupertinoIcons.square_grid_2x2,
            value: _all,
          ),
        ],
        [
          for (final region in MuscleRegion.values)
            GainerSheetAction(
              label: region.label,
              icon: CupertinoIcons.circle_grid_hex,
              value: region.wireValue,
            ),
        ],
      ],
    );
    if (picked == null || !mounted) return;
    _viewModel.setRegion(
      MuscleRegion.values
          .where((region) => region.wireValue == picked)
          .firstOrNull,
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _viewModel,
      builder: (context, _) {
        final colors = GainerDesign.colorsOf(context);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (widget.onSelect != null) ...[
              GainerSegmentedControl<String>(
                key: const ValueKey('mobility-catalog-kind-segment'),
                options: {
                  _all: 'Alle',
                  for (final kind in MobilityKind.values)
                    kind.wireValue: kind.label,
                },
                value: _viewModel.kind?.wireValue ?? _all,
                onChanged: (value) => _viewModel.setKind(
                  MobilityKind.values
                      .where((kind) => kind.wireValue == value)
                      .firstOrNull,
                ),
              ),
              const SizedBox(height: GainerSpacing.m),
            ],
            GainerSearchField(
              controller: _searchController,
              placeholder: 'Dehnung oder Mobilität suchen',
              onChanged: _viewModel.setQuery,
            ),
            const SizedBox(height: GainerSpacing.m),
            GainerGroupedSection(
              children: [
                if (widget.onSelect == null)
                  GainerListRow(
                    key: const ValueKey('mobility-catalog-kind'),
                    title: 'Art',
                    value: _viewModel.kind?.label ?? 'Alle',
                    showChevron: true,
                    onTap: _pickKind,
                  ),
                GainerListRow(
                  key: const ValueKey('mobility-catalog-region'),
                  title: 'Region',
                  value: _viewModel.region?.label ?? 'Alle',
                  showChevron: true,
                  onTap: _pickRegion,
                ),
              ],
            ),
            const SizedBox(height: GainerSpacing.m),
            ..._content(colors),
            const SizedBox(height: GainerSpacing.l),
          ],
        );
      },
    );
  }

  List<Widget> _content(GainerColors colors) {
    if (_viewModel.isLoading && _viewModel.exercises.isEmpty) {
      return const [Center(child: CupertinoActivityIndicator())];
    }
    final error = _viewModel.errorMessage;
    if (error != null) {
      return [
        GainerCard(
          child: GainerLoadError(
            message: error,
            retryKey: const ValueKey('mobility-catalog-retry'),
            isLoading: _viewModel.isLoading,
            onRetry: _viewModel.load,
          ),
        ),
      ];
    }
    final items = _viewModel.visibleExercises;
    if (items.isEmpty) {
      return [
        GainerCard(
          padding: const EdgeInsets.all(GainerSpacing.l),
          child: Text(
            'Keine Einträge gefunden.',
            textAlign: TextAlign.center,
            style: GainerTypography.body.copyWith(color: colors.secondaryText),
          ),
        ),
      ];
    }
    return [
      GainerGroupedSection(
        header: 'Einträge',
        footer: _viewModel.isStale
            ? 'Stand aus dem lokalen Speicher, ohne Verbindung geladen.'
            : null,
        children: [
          for (final exercise in items)
            if (widget.onSelect case final select?)
              GainerListRow(
                key: ValueKey('mobility-row-${exercise.id}'),
                title: exercise.name,
                subtitle: [
                  formatMobilityDuration(exercise),
                  for (final region in exercise.regionValues) region.label,
                ].join(' · '),
                // Hinzufügen als Aktionssymbol rechts (Spec 3.4) statt
                // eines Kreissymbols vor dem Namen.
                trailing: const GainerActionGlyph(CupertinoIcons.add),
                onTap: () => select(exercise),
                onLongPress: () => _showDetail(exercise),
                longPressLabel: 'Anleitung',
              )
            else
              GainerListRow(
                key: ValueKey('mobility-row-${exercise.id}'),
                title: exercise.name,
                subtitle: [
                  exercise.kind.label,
                  for (final region in exercise.regionValues) region.label,
                ].join(' · '),
                showChevron: true,
                onTap: () => _showDetail(exercise),
              ),
        ],
      ),
    ];
  }

  Future<void> _showDetail(MobilityExercise exercise) =>
      showMobilityExerciseSheet(context, exercise);
}

/// Detail-Sheet mit Anleitung, „je Seite“ und Standarddauer.
Future<void> showMobilityExerciseSheet(
  BuildContext context,
  MobilityExercise exercise,
) {
  return showGainerSheet<void>(
    context: context,
    builder: (sheetContext) {
      final colors = GainerDesign.colorsOf(sheetContext);
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          GainerSheetHeader(title: exercise.name),
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(GainerSpacing.m),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    exercise.instructions,
                    key: const ValueKey('mobility-detail-instructions'),
                    style: GainerTypography.body.copyWith(
                      color: colors.primaryText,
                    ),
                  ),
                  const SizedBox(height: GainerSpacing.m),
                  GainerGroupedSection(
                    children: [
                      GainerListRow(title: 'Art', value: exercise.kind.label),
                      GainerListRow(
                        title: 'Dauer',
                        value: formatMobilityDuration(exercise),
                      ),
                      GainerListRow(
                        title: 'Je Seite',
                        value: exercise.perSide ? 'Ja' : 'Nein',
                      ),
                      GainerListRow(
                        title: 'Regionen',
                        value: [
                          for (final region in exercise.regionValues)
                            region.label,
                        ].join(', '),
                      ),
                      if (exercise.equipment != MobilityExercise.noEquipment)
                        GainerListRow(
                          title: 'Equipment',
                          value: exercise.equipment,
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      );
    },
  );
}

/// Standarddauer, z. B. „30 s“ oder „30 s je Seite“.
String formatMobilityDuration(MobilityExercise exercise) =>
    '${exercise.defaultDurationSeconds} s${exercise.perSide ? ' je Seite' : ''}';
