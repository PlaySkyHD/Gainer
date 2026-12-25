import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';

import '../../../domain/models/cardio/cardio_session.dart';
import '../../../domain/models/cardio/cardio_zones.dart';
import '../../core/components/components.dart';
import '../../core/theme.dart';

const zoneRangeError =
    'Der Zielbereich liegt zwischen 40 und 230 bpm, „von“ muss kleiner als „bis“ sein.';

/// Eingabe des Zielbereichs von–bis in bpm, darunter optional Zonen-Chips.
/// [onChanged] meldet den gültigen Bereich oder null, solange die Eingabe
/// ungültig ist.
class CardioZoneFields extends StatefulWidget {
  const CardioZoneFields({
    required this.initial,
    required this.onChanged,
    this.zones = const [],
    this.onOpenSettings,
    this.suggestZones = true,
    this.explainEmpty = false,
    super.key,
  });

  final CardioTargetZone initial;
  final List<CardioZone> zones;
  final ValueChanged<CardioTargetZone?> onChanged;

  /// Öffnet die Cardio-Einstellungen; erscheint im Hinweis ohne Zonen.
  final VoidCallback? onOpenSettings;

  /// false: nur die Felder, ohne Zonen-Chips und Hinweis.
  final bool suggestZones;

  /// true: Auch ein leeres Feld zeigt den erlaubten Bereich, weil es das
  /// Sichern sperrt.
  final bool explainEmpty;

  @override
  State<CardioZoneFields> createState() => CardioZoneFieldsState();
}

class CardioZoneFieldsState extends State<CardioZoneFields> {
  late final TextEditingController _low = TextEditingController(
    text: '${widget.initial.lowBpm}',
  );
  late final TextEditingController _high = TextEditingController(
    text: '${widget.initial.highBpm}',
  );

  @override
  void dispose() {
    _low.dispose();
    _high.dispose();
    super.dispose();
  }

  CardioTargetZone? get _zone {
    final low = int.tryParse(_low.text.trim());
    final high = int.tryParse(_high.text.trim());
    if (low == null || high == null) return null;
    final zone = CardioTargetZone(lowBpm: low, highBpm: high);
    return zone.isValid ? zone : null;
  }

  /// Setzt neue Werte, z. B. aus der Vorbelegung nach dem Laden.
  void setZone(CardioTargetZone zone) {
    _low.text = '${zone.lowBpm}';
    _high.text = '${zone.highBpm}';
    setState(() {});
    widget.onChanged(_zone);
  }

  void _changed() {
    setState(() {});
    widget.onChanged(_zone);
  }

  @override
  Widget build(BuildContext context) {
    final zone = _zone;
    final typed = _low.text.isNotEmpty && _high.text.isNotEmpty;
    final formatters = [
      FilteringTextInputFormatter.digitsOnly,
      LengthLimitingTextInputFormatter(3),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        GainerGroupedSection(
          header: 'Zielbereich',
          children: [
            GainerTextFieldRow(
              label: 'Von',
              unit: 'bpm',
              controller: _low,
              fieldKey: const ValueKey('cardio-zone-low'),
              keyboardType: TextInputType.number,
              inputFormatters: formatters,
              onChanged: (_) => _changed(),
            ),
            GainerTextFieldRow(
              label: 'Bis',
              unit: 'bpm',
              controller: _high,
              fieldKey: const ValueKey('cardio-zone-high'),
              keyboardType: TextInputType.number,
              inputFormatters: formatters,
              onChanged: (_) => _changed(),
            ),
          ],
        ),
        // Fehler mit Achteck unter den Feldern (Spec 3.4); er wechselt beim
        // Tippen, deshalb ohne Haptik, nur angesagt.
        if (zone == null && (typed || widget.explainEmpty))
          const GainerErrorText(
            zoneRangeError,
            key: ValueKey('cardio-zone-error'),
            haptic: false,
            padding: EdgeInsets.fromLTRB(
              GainerSpacing.m,
              GainerSpacing.xs,
              GainerSpacing.m,
              0,
            ),
          ),
        if (widget.suggestZones) ..._suggestions(zone),
      ],
    );
  }

  List<Widget> _suggestions(CardioTargetZone? zone) => [
    const SizedBox(height: GainerSpacing.s),
    if (widget.zones.isNotEmpty)
      _ZoneChips(
        zones: widget.zones,
        selected: zone,
        onSelect: (entry) {
          GainerHaptics.selection();
          setZone(
            CardioTargetZone(lowBpm: entry.lowBpm, highBpm: entry.highBpm),
          );
        },
      )
    else
      _ZoneHint(onOpenSettings: widget.onOpenSettings),
  ];
}

/// Hinweis ohne Zonen: Erklärung in Sekundärtext und, falls möglich, der
/// Verweis „Persönliche Daten ›“. Kein tippbarer Text ohne Form (Spec 3.4).
class _ZoneHint extends StatelessWidget {
  const _ZoneHint({required this.onOpenSettings});

  final VoidCallback? onOpenSettings;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final open = onOpenSettings;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: GainerSpacing.m),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Max. Herzfrequenz oder Geburtsdatum unter „Persönliche '
            'Daten“ angeben, um Zonen vorzuschlagen',
            key: const ValueKey('cardio-zone-hint'),
            style: GainerTypography.footnote.copyWith(
              color: colors.secondaryText,
            ),
          ),
          if (open != null)
            GainerTextAction(
              key: const ValueKey('cardio-zone-hint-button'),
              label: 'Persönliche Daten',
              chevron: true,
              onPressed: open,
            ),
        ],
      ),
    );
  }
}

/// Zonen als eine Reihe gleich breiter Chips; bei großer Schrift brechen sie
/// in Zeilen um, statt zu schrumpfen.
class _ZoneChips extends StatelessWidget {
  const _ZoneChips({
    required this.zones,
    required this.selected,
    required this.onSelect,
  });

  final List<CardioZone> zones;
  final CardioTargetZone? selected;
  final ValueChanged<CardioZone> onSelect;

  @override
  Widget build(BuildContext context) {
    final wrap = MediaQuery.textScalerOf(context).scale(1) > 1.3;
    Widget chip(CardioZone entry) => _ZoneChip(
      zone: entry,
      fill: !wrap,
      selected:
          selected != null &&
          selected!.lowBpm == entry.lowBpm &&
          selected!.highBpm == entry.highBpm,
      onTap: () => onSelect(entry),
    );
    if (wrap) {
      return Wrap(
        spacing: GainerSpacing.xs,
        runSpacing: GainerSpacing.xs,
        children: [for (final entry in zones) chip(entry)],
      );
    }
    return Row(
      children: [
        for (var i = 0; i < zones.length; i++) ...[
          if (i > 0) const SizedBox(width: GainerSpacing.xs),
          Expanded(child: chip(zones[i])),
        ],
      ],
    );
  }
}

class _ZoneChip extends StatelessWidget {
  const _ZoneChip({
    required this.zone,
    required this.selected,
    required this.onTap,
    this.fill = false,
  });

  final CardioZone zone;
  final bool selected;

  /// Füllt die Breite der Spalte; Texte schrumpfen dann statt umzubrechen.
  final bool fill;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final name = colors.primaryText;
    final range = colors.secondaryText;
    final nameStyle = GainerTypography.label.copyWith(
      fontWeight: FontWeight.w600,
      color: name,
    );
    // Auswahl mit Fläche und Rahmen und Häkchen wie ein Chip (R5 D.7), frei
    // Panelfläche mit 1-px-Kante. Nie Signal: Auswahl ist keine Aktion.
    return Semantics(
      inMutuallyExclusiveGroup: true,
      child: GainerPressable(
        key: ValueKey('cardio-zone-chip-${zone.number}'),
        selected: selected,
        semanticLabel:
            'Zone ${zone.number}, ${zone.lowBpm} bis ${zone.highBpm} bpm',
        effect: GainerPressEffect.press,
        fill: selected ? colors.selectionFill : colors.surface,
        border: selected
            ? Border.all(
                color: colors.selectionFrame,
                width: GainerSelection.frameWidth,
              )
            : Border.all(color: colors.edge),
        borderRadius: BorderRadius.circular(GainerRadii.chip),
        onTap: onTap,
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: fill ? GainerSpacing.xxs : GainerSpacing.s,
            vertical: GainerSpacing.xs,
          ),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (selected) ...[
                      Icon(
                        CupertinoIcons.checkmark_alt,
                        key: const ValueKey('cardio-zone-chip-check'),
                        size: GainerDesign.glyph(context, 13),
                        color: name,
                      ),
                      const SizedBox(width: 2),
                    ],
                    Text('Zone ${zone.number}', maxLines: 1, style: nameStyle),
                  ],
                ),
                Text(
                  '${zone.lowBpm}–${zone.highBpm}',
                  maxLines: 1,
                  style: GainerTypography.caption.copyWith(
                    color: range,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
