import 'package:flutter/cupertino.dart';

import '../../../domain/models/training/workout_model.dart';
import '../../core/components/components.dart';
import '../../core/theme.dart';

/// Eintrag im Neuordnen-Sheet: stabile ID und angezeigter Übungsname.
typedef ReorderItem = ({String id, String name});

/// Sheet zum Umordnen und Entfernen der Übungsblöcke. Änderungen gelten erst
/// mit „Fertig“. Liefert die Block-IDs in neuer Reihenfolge ohne entfernte
/// Blöcke, bei Abbrechen oder Schließen `null`.
Future<List<String>?> showReorderBlocksSheet(
  BuildContext context, {
  required List<WorkoutBlock> blocks,
}) {
  return showReorderItemsSheet(
    context,
    items: [
      for (final block in blocks)
        (id: block.workoutExerciseId, name: block.exerciseNameSnapshot),
    ],
    removalNote: 'und seine Sätze werden aus dem Training entfernt, sobald du fertig bist.',
    emptyNote: 'Keine Übungen mehr. Mit „Fertig“ wird das Training leer.',
  );
}

/// Allgemeine Form von [showReorderBlocksSheet]. [removalNote] folgt im
/// Bestätigungsdialog auf den Übungsnamen, [emptyNote] steht in der leeren
/// Liste.
Future<List<String>?> showReorderItemsSheet(
  BuildContext context, {
  required List<ReorderItem> items,
  required String removalNote,
  required String emptyNote,
}) {
  return showCupertinoModalPopup<List<String>>(
    context: context,
    builder: (_) => GainerSwipeToDismiss(
      respectPopScope: true,
      child: _ReorderItemsSheet(
        items: items,
        removalNote: removalNote,
        emptyNote: emptyNote,
      ),
    ),
  );
}

class _ReorderItemsSheet extends StatefulWidget {
  const _ReorderItemsSheet({
    required this.items,
    required this.removalNote,
    required this.emptyNote,
  });

  final List<ReorderItem> items;
  final String removalNote;
  final String emptyNote;

  @override
  State<_ReorderItemsSheet> createState() => _ReorderItemsSheetState();
}

class _ReorderItemsSheetState extends State<_ReorderItemsSheet> {
  late final List<ReorderItem> _items = [...widget.items];

  Future<void> _confirmRemove(ReorderItem item) async {
    final confirmed = await showGainerStackedDialog<bool>(
      context: context,
      title: 'Übung entfernen?',
      message: '„${item.name}“ ${widget.removalNote}',
      actions: const [
        GainerDialogAction(label: 'Entfernen', value: true, destructive: true),
        GainerDialogAction(label: 'Abbrechen', value: false),
      ],
    );
    if (confirmed != true || !mounted) return;
    setState(() => _items.remove(item));
  }

  /// Umgeordnet oder entfernt: Schließen ohne „Fertig“ fragt nach.
  bool _dirty() =>
      _items.length != widget.items.length ||
      [
        for (var i = 0; i < _items.length; i++)
          _items[i].id != widget.items[i].id,
      ].any((changed) => changed);

  void _move(int oldIndex, int newIndex) {
    setState(() => _items.insert(newIndex, _items.removeAt(oldIndex)));
  }

  @override
  Widget build(BuildContext context) {
    final maxListHeight = MediaQuery.sizeOf(context).height * 0.7;
    return GainerSheetDiscardGuard(
      isDirty: _dirty,
      // Sheet-Palette (Spec 5.1): Seite eine Stufe heller als die App, damit
      // Panels und tonale Kopftasten darauf als Flächen lesen.
      child: GainerDesign.elevated(
        context: context,
        child: Builder(
          builder: (context) =>
              _sheet(context, GainerDesign.colorsOf(context), maxListHeight),
        ),
      ),
    );
  }

  Widget _sheet(
    BuildContext context,
    GainerColors colors,
    double maxListHeight,
  ) {
    return SafeArea(
      top: false,
      child: Container(
        margin: const EdgeInsets.all(GainerSpacing.xs),
        // Kopf und Liste stehen auf dem 16-pt-Rand des Sheet-Kopfs.
        padding: const EdgeInsets.only(
          top: GainerSpacing.s,
          bottom: GainerSpacing.m,
        ),
        decoration: BoxDecoration(
          color: colors.background,
          borderRadius: BorderRadius.circular(GainerRadii.sheet),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Center(child: GainerSheetGrabber()),
            const SizedBox(height: GainerSpacing.xs),
            // Sheet-Kopf mit tonalen Kopftasten (Spec 3.4); er wächst wie
            // eine Navigationsleiste nur bis 1,3 mit der Schrift.
            GainerSheetHeader(
              title: 'Übungen anordnen',
              leading: GainerHeaderActionScope(
                child: GainerPillButton(
                  label: 'Abbrechen',
                  variant: GainerPillVariant.tonal,
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ),
              trailing: GainerPillButton(
                label: 'Fertig',
                variant: GainerPillVariant.tonal,
                onPressed: () =>
                    Navigator.of(context)
                        .pop([for (final item in _items) item.id]),
              ),
            ),
            const SizedBox(height: GainerSpacing.s),
            if (_items.isEmpty)
              Padding(
                padding: const EdgeInsets.all(GainerSpacing.m),
                child: Text(
                  widget.emptyNote,
                  textAlign: TextAlign.center,
                  style: GainerTypography.label.copyWith(
                    color: colors.secondaryText,
                  ),
                ),
              )
            else
              ConstrainedBox(
                constraints: BoxConstraints(maxHeight: maxListHeight),
                child: CustomScrollView(
                  shrinkWrap: true,
                  slivers: [
                    SliverPadding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: GainerSpacing.m,
                      ),
                      sliver: SliverReorderableList(
                        itemCount: _items.length,
                        onReorderItem: _move,
                        itemBuilder: (context, index) =>
                            _row(context, _items[index], index),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _row(BuildContext context, ReorderItem item, int index) {
    final colors = GainerDesign.colorsOf(context);
    return Padding(
      key: ValueKey(item.id),
      padding: const EdgeInsets.only(bottom: GainerSpacing.xs),
      child: GainerCard(
        child: Row(
          children: [
            GainerDeleteMinusButton(
              semanticLabel: 'Entfernen ${item.name}',
              onPressed: () => _confirmRemove(item),
            ),
            const SizedBox(width: GainerSpacing.xs),
            Expanded(
              child: Text(
                item.name,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: GainerTypography.cardTitle.copyWith(
                  color: colors.primaryText,
                ),
              ),
            ),
            ReorderableDragStartListener(
              index: index,
              child: Semantics(
                label: 'Ziehen zum Umordnen',
                child: Padding(
                  padding: const EdgeInsets.all(GainerSpacing.xxs),
                  child: Icon(
                    CupertinoIcons.line_horizontal_3,
                    size: 22,
                    color: colors.secondaryText,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
