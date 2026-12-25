import 'package:flutter/cupertino.dart';

import '../../../domain/models/cardio/cardio_session.dart';
import '../../../domain/models/cardio/cardio_template.dart';
import '../../../domain/models/training/cardio_block.dart';
import '../../core/components/components.dart';
import '../../core/theme.dart';
import '../cardio/cardio_format.dart';
import '../cardio/cardio_zone_fields.dart';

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

/// Lage, Zweck, Ziel und Intensität, z. B. „Vorher · Aufwärmen · Zone 2 ·
/// locker“.
String cardioBlockSubtitle({
  required CardioBlockPlacement placement,
  required CardioBlockKind kind,
  String? target,
  String? intensity,
}) => [placement.label, kind.label, ?target, ?intensity].join(' · ');

/// Neuer Block mit sinnvollen Vorgaben: 5 min Crosstrainer zum Aufwärmen.
PlanCardioBlock newPlanCardioBlock(String id) => PlanCardioBlock(
  cardioBlockId: id,
  placement: CardioBlockPlacement.before,
  kind: CardioBlockKind.warmup,
  activityType: CardioActivityType.elliptical,
  targetMinutes: 5,
);

/// Zeigt den Editor eines Cardio-Blocks. [isNew] blendet „Entfernen“ aus.
/// [templates] sind die wählbaren Intervall-Vorlagen. Liefert null, wenn ohne
/// Änderung geschlossen wird.
Future<CardioBlockEdit?> showCardioBlockEditor(
  BuildContext context, {
  required PlanCardioBlock block,
  required bool isNew,
  required List<CardioTemplate> templates,
}) {
  return showCupertinoModalPopup<CardioBlockEdit>(
    context: context,
    builder: (_) => GainerKeyboardInset(
      child: _CardioBlockSheet(
        block: block,
        isNew: isNew,
        templates: templates,
      ),
    ),
  );
}

class _CardioBlockSheet extends StatefulWidget {
  const _CardioBlockSheet({
    required this.block,
    required this.isNew,
    required this.templates,
  });

  final PlanCardioBlock block;
  final bool isNew;
  final List<CardioTemplate> templates;

  @override
  State<_CardioBlockSheet> createState() => _CardioBlockSheetState();
}

/// Auswahl im Abschnitt „Ziel“.
enum _TargetKind {
  none('Ohne'),
  zone('Zone'),
  range('Bereich'),
  template('Vorlage');

  const _TargetKind(this.label);

  final String label;
}

class _CardioBlockSheetState extends State<_CardioBlockSheet> {
  late CardioBlockPlacement _placement = widget.block.placement;
  late CardioBlockKind _kind = widget.block.kind;
  late CardioActivityType _activity = widget.block.activityType;
  late int _minutes = widget.block.targetMinutes;
  late final _intensityController = TextEditingController(
    text: widget.block.intensity ?? '',
  );

  _TargetKind _targetKind = _TargetKind.none;
  int _zoneNumber = 2;

  /// Eingegebener Bereich; null, solange er ungültig ist.
  CardioTargetZone? _range = const CardioTargetZone(lowBpm: 120, highBpm: 140);
  late CardioTargetZone _initialRange = _range!;
  String? _templateId;

  /// Stand beim Öffnen, gegen den „ungesichert“ zählt.
  late final PlanCardioBlock _opened;

  @override
  void initState() {
    super.initState();
    _applyTarget(widget.block.target);
    _opened = _edited();
  }

  void _applyTarget(CardioBlockTarget? target) {
    switch (target) {
      case CardioBlockRange(target: CardioZoneTarget(:final number)):
        _targetKind = _TargetKind.zone;
        _zoneNumber = number;
      case CardioBlockRange(target: CardioBpmTarget(:final low, :final high)):
        _targetKind = _TargetKind.range;
        _range = _initialRange = CardioTargetZone(lowBpm: low, highBpm: high);
      case CardioBlockTemplate(:final templateId):
        _targetKind = _TargetKind.template;
        _templateId = templateId;
      case CardioBlockRange() || null:
        break;
    }
  }

  /// Gewählte Vorlage; null ohne Vorlage oder wenn es sie nicht mehr gibt.
  CardioTemplate? get _template => _targetKind == _TargetKind.template
      ? widget.templates
            .where((template) => template.id == _templateId)
            .firstOrNull
      : null;

  /// Mit Vorlage bestimmt sie die Dauer.
  int get _effectiveMinutes => switch (_template) {
    final template? => CardioBlockTemplate.minutesOf(template),
    null => _minutes,
  };

  CardioBlockTarget? get _target => switch (_targetKind) {
    _TargetKind.none => null,
    _TargetKind.zone => CardioBlockRange(CardioZoneTarget(_zoneNumber)),
    _TargetKind.range => switch (_range) {
      final range? => CardioBlockRange(
        CardioBpmTarget(range.lowBpm, range.highBpm),
      ),
      null => null,
    },
    _TargetKind.template => switch (_templateId) {
      final id? => CardioBlockTemplate(id),
      null => null,
    },
  };

  bool get _targetValid => _targetKind != _TargetKind.range || _range != null;

  void _selectTargetKind(_TargetKind kind) => setState(() {
    _targetKind = kind;
    // Das Feld wird neu aufgebaut; es beginnt mit dem letzten gültigen Wert.
    if (_range case final range?) _initialRange = range;
    _range = _initialRange;
    if (kind == _TargetKind.template) {
      _templateId ??= widget.templates.first.id;
    }
  });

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
      targetMinutes: _effectiveMinutes,
      intensity: () => intensity.isEmpty ? null : intensity,
      target: () => _target,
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
      isDirty: () => widget.isNew || !_targetValid || _edited() != _opened,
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
                ..._buildTarget(),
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
                          onPressed: tooLong || !_targetValid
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
    final fixed = _template != null;
    final minutes = _effectiveMinutes;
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
                  fixed ? 'Dauer der Vorlage' : '$min–$max min',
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
            onStep: !fixed && minutes > min
                ? () => setState(() => _minutes--)
                : null,
          ),
          Flexible(
            child: ConstrainedBox(
              constraints: const BoxConstraints(minWidth: 64),
              child: Text(
                '$minutes min',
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
            onStep: !fixed && minutes < max
                ? () => setState(() => _minutes++)
                : null,
          ),
        ],
      ),
    );
  }

  /// Abschnitt „Ziel“: Ohne, Zone, Bereich oder Intervall-Vorlage.
  List<Widget> _buildTarget() => [
    // Bündig mit „Gerät“ darunter.
    const Padding(
      padding: EdgeInsets.only(
        left: GainerSpacing.m - GainerSpacing.xxs,
        bottom: GainerSpacing.xs,
      ),
      child: GainerSectionHeader(title: 'Ziel'),
    ),
    GainerSegmentedControl<_TargetKind>(
      key: const ValueKey('cardio-block-target'),
      semanticsGroupLabel: 'Ziel',
      options: {for (final kind in _TargetKind.values) kind: kind.label},
      value: _targetKind,
      onChanged: _selectTargetKind,
    ),
    ...switch (_targetKind) {
      _TargetKind.none => const [],
      _TargetKind.zone => _buildZone(),
      _TargetKind.range => [
        const SizedBox(height: GainerSpacing.s),
        CardioZoneFields(
          key: const ValueKey('cardio-block-range'),
          initial: _initialRange,
          suggestZones: false,
          explainEmpty: true,
          onChanged: (zone) => setState(() => _range = zone),
        ),
      ],
      _TargetKind.template => [
        const SizedBox(height: GainerSpacing.s),
        _buildTemplates(),
      ],
    },
  ];

  List<Widget> _buildZone() => [
    const SizedBox(height: GainerSpacing.xs),
    GainerSegmentedControl<int>(
      key: const ValueKey('cardio-block-zone'),
      semanticsGroupLabel: 'Pulszone',
      options: {for (var zone = 1; zone <= 5; zone++) zone: 'Zone $zone'},
      value: _zoneNumber,
      onChanged: (zone) => setState(() => _zoneNumber = zone),
    ),
    const SizedBox(height: GainerSpacing.xs),
    Padding(
      padding: const EdgeInsets.symmetric(horizontal: GainerSpacing.m),
      child: Text(
        'Beim Start gelten die bpm deiner Zone an diesem Tag.',
        style: GainerTypography.footnote.copyWith(
          color: GainerDesign.colorsOf(context).secondaryText,
        ),
      ),
    ),
  ];

  Widget _buildTemplates() => GainerGroupedSection(
    footer: _template == null
        ? 'Die Vorlage aus dem Plan gibt es nicht mehr.'
        : null,
    children: [
      for (final template in widget.templates)
        GainerListRow(
          key: ValueKey('cardio-block-template-${template.id}'),
          title: template.name,
          subtitle: formatTemplateTotal(template.totalSeconds),
          selected: template.id == _templateId,
          onTap: () => setState(() => _templateId = template.id),
        ),
    ],
  );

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
