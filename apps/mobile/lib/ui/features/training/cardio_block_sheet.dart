import 'package:flutter/cupertino.dart';

import '../../../domain/models/cardio/cardio_session.dart';
import '../../../domain/models/training/cardio_block.dart';
import '../../core/components/components.dart';
import '../../core/theme.dart';

/// Ergebnis des Cardio-Block-Editors. [block] null bedeutet „Entfernen“.
final class CardioBlockEdit {
  const CardioBlockEdit(PlanCardioBlock this.block);

  const CardioBlockEdit.removed() : block = null;

  final PlanCardioBlock? block;
}

/// Kurzform eines Cardio-Blocks, z. B. „Crosstrainer · 5 min“.
String cardioBlockTitle({
  required CardioActivityType activityType,
  required int targetMinutes,
}) => '${activityType.label} · $targetMinutes min';

/// Lage, Zweck und Intensität, z. B. „Vorher · Aufwärmen · locker“.
String cardioBlockSubtitle({
  required CardioBlockPlacement placement,
  required CardioBlockKind kind,
  String? intensity,
}) => [placement.label, kind.label, ?intensity].join(' · ');

/// Neuer Block mit sinnvollen Vorgaben: 5 min Crosstrainer zum Aufwärmen.
PlanCardioBlock newPlanCardioBlock(String id) => PlanCardioBlock(
  cardioBlockId: id,
  placement: CardioBlockPlacement.before,
  kind: CardioBlockKind.warmup,
  activityType: CardioActivityType.elliptical,
  targetMinutes: 5,
);

/// Zeigt den Editor eines Cardio-Blocks. [isNew] blendet „Entfernen“ aus.
/// Liefert null, wenn ohne Änderung geschlossen wird.
Future<CardioBlockEdit?> showCardioBlockEditor(
  BuildContext context, {
  required PlanCardioBlock block,
  required bool isNew,
}) {
  return showCupertinoModalPopup<CardioBlockEdit>(
    context: context,
    builder: (_) => GainerKeyboardInset(
      child: _CardioBlockSheet(block: block, isNew: isNew),
    ),
  );
}

class _CardioBlockSheet extends StatefulWidget {
  const _CardioBlockSheet({required this.block, required this.isNew});

  final PlanCardioBlock block;
  final bool isNew;

  @override
  State<_CardioBlockSheet> createState() => _CardioBlockSheetState();
}

class _CardioBlockSheetState extends State<_CardioBlockSheet> {
  late CardioBlockPlacement _placement = widget.block.placement;
  late CardioBlockKind _kind = widget.block.kind;
  late CardioActivityType _activity = widget.block.activityType;
  late int _minutes = widget.block.targetMinutes;
  late final _intensityController = TextEditingController(
    text: widget.block.intensity ?? '',
  );

  @override
  void dispose() {
    _intensityController.dispose();
    super.dispose();
  }

  PlanCardioBlock _edited() {
    final intensity = _intensityController.text.trim();
    return widget.block.copyWith(
      placement: _placement,
      kind: _kind,
      activityType: _activity,
      targetMinutes: _minutes,
      intensity: () => intensity.isEmpty ? null : intensity,
    );
  }

  /// Wählt den Zweck und rückt die Lage mit: Aufwärmen steht vorher,
  /// Cool-down danach. Eigenständig lässt die Lage, wie sie ist.
  void _selectKind(CardioBlockKind kind) => setState(() {
    _kind = kind;
    switch (kind) {
      case CardioBlockKind.warmup:
        _placement = CardioBlockPlacement.before;
      case CardioBlockKind.cooldown:
        _placement = CardioBlockPlacement.after;
      case CardioBlockKind.standalone:
        break;
    }
  });

  @override
  Widget build(BuildContext context) => GainerDesign.elevated(
    context: context,
    child: Builder(builder: _sheet),
  );

  Widget _sheet(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    return GainerSheetDiscardGuard(
      listenable: _intensityController,
      isDirty: () => widget.isNew || _edited() != widget.block,
      child: SafeArea(
        top: false,
        child: Container(
          margin: const EdgeInsets.all(GainerSpacing.xs),
          padding: const EdgeInsets.fromLTRB(
            GainerSpacing.m,
            GainerSpacing.s,
            GainerSpacing.m,
            GainerSpacing.m,
          ),
          decoration: BoxDecoration(
            color: colors.background,
            borderRadius: BorderRadius.circular(GainerRadii.sheet),
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _header(context, colors),
                const SizedBox(height: GainerSpacing.s),
                GainerSegmentedControl<CardioBlockKind>(
                  key: const ValueKey('cardio-block-kind'),
                  semanticsGroupLabel: 'Zweck',
                  options: {
                    for (final kind in CardioBlockKind.values) kind: kind.label,
                  },
                  value: _kind,
                  onChanged: _selectKind,
                ),
                const SizedBox(height: GainerSpacing.xs),
                GainerSegmentedControl<CardioBlockPlacement>(
                  key: const ValueKey('cardio-block-placement'),
                  semanticsGroupLabel: 'Lage',
                  options: {
                    for (final placement in CardioBlockPlacement.values)
                      placement: placement.label,
                  },
                  value: _placement,
                  onChanged: (value) => setState(() => _placement = value),
                ),
                const SizedBox(height: GainerSpacing.m),
                _buildMinutes(colors),
                const SizedBox(height: GainerSpacing.m),
                _buildActivities(),
                const SizedBox(height: GainerSpacing.m),
                _buildIntensity(colors),
                ListenableBuilder(
                  listenable: _intensityController,
                  builder: (context, _) {
                    // Wie der Server nach Trim in UTF-16-Einheiten; zu langer
                    // Text bleibt stehen, nur „Fertig“ ist gesperrt.
                    const limit = CardioBlockLimits.maxIntensityLength;
                    final count = serverTextLength(_intensityController.text);
                    final tooLong = GainerLengthHint.isOverLimit(count, limit);
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        GainerLengthHint(
                          key: const ValueKey('cardio-block-intensity-length'),
                          count: count,
                          limit: limit,
                        ),
                        const SizedBox(height: GainerSpacing.m),
                        GainerPillButton(
                          key: const ValueKey('cardio-block-done'),
                          label: 'Fertig',
                          expand: true,
                          onPressed: tooLong
                              ? null
                              : () =>
                                    Navigator.of(context)
                                        .pop(CardioBlockEdit(_edited())),
                        ),
                      ],
                    );
                  },
                ),
                if (!widget.isNew) ...[
                  const SizedBox(height: GainerSpacing.xs),
                  GainerPillButton(
                    key: const ValueKey('cardio-block-remove'),
                    label: 'Entfernen',
                    variant: GainerPillVariant.destructive,
                    expand: true,
                    onPressed: () =>
                        Navigator.of(context)
                            .pop(const CardioBlockEdit.removed()),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Sheet-Kopf: X links, Titel mittig.
  Widget _header(BuildContext context, GainerColors colors) => Row(
    children: [
      GainerToolbarButton(
        icon: CupertinoIcons.xmark,
        semanticLabel: 'Schließen',
        onPressed: () => Navigator.of(context).pop(),
      ),
      Expanded(
        child: Text(
          'Cardio',
          textAlign: TextAlign.center,
          style: GainerTypography.headline.copyWith(color: colors.primaryText),
        ),
      ),
      const SizedBox(width: GainerSizes.toolKey),
    ],
  );

  Widget _buildMinutes(GainerColors colors) {
    const min = CardioBlockLimits.minTargetMinutes;
    const max = CardioBlockLimits.maxTargetMinutes;
    return GainerCard(
      padding: const EdgeInsets.symmetric(
        horizontal: GainerSpacing.m,
        vertical: GainerSpacing.xs,
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Zieldauer',
                  style: GainerTypography.body.copyWith(
                    color: colors.primaryText,
                  ),
                ),
                Text(
                  '$min–$max min',
                  style: GainerTypography.caption.copyWith(
                    color: colors.secondaryText,
                  ),
                ),
              ],
            ),
          ),
          GainerStepperButton(
            key: const ValueKey('cardio-block-minutes-minus'),
            icon: CupertinoIcons.minus,
            semanticLabel: 'Zieldauer verringern',
            onStep: _minutes > min ? () => setState(() => _minutes--) : null,
          ),
          Flexible(
            child: ConstrainedBox(
              constraints: const BoxConstraints(minWidth: 64),
              child: Text(
                '$_minutes min',
                key: const ValueKey('cardio-block-minutes'),
                textAlign: TextAlign.center,
                style: GainerTypography.value.copyWith(
                  color: colors.primaryText,
                ),
              ),
            ),
          ),
          GainerStepperButton(
            key: const ValueKey('cardio-block-minutes-plus'),
            icon: CupertinoIcons.plus,
            semanticLabel: 'Zieldauer erhöhen',
            onStep: _minutes < max ? () => setState(() => _minutes++) : null,
          ),
        ],
      ),
    );
  }

  /// Gerät oder Sportart als Auswahlzeilen mit Haken, wie bei Cardio-Einheiten.
  Widget _buildActivities() => GainerGroupedSection(
    header: 'Gerät',
    children: [
      for (final type in CardioActivityType.values)
        GainerListRow(
          key: ValueKey('cardio-block-activity-${type.wireName}'),
          title: type.label,
          selected: type == _activity,
          onTap: () => setState(() => _activity = type),
        ),
    ],
  );

  Widget _buildIntensity(GainerColors colors) => CupertinoTextField(
    key: const ValueKey('cardio-block-intensity'),
    controller: _intensityController,
    placeholder: 'Intensität, z. B. locker',
    placeholderStyle: GainerTypography.body.copyWith(
      color: colors.placeholderText,
    ),
    style: GainerTypography.body.copyWith(color: colors.primaryText),
    minLines: 1,
    maxLines: 3,
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: colors.surface,
      borderRadius: BorderRadius.circular(GainerRadii.field),
    ),
  );
}
