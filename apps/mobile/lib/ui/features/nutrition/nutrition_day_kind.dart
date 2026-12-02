import 'package:flutter/cupertino.dart';

import '../../../domain/models/nutrition/nutrition.dart';
import '../../core/components/components.dart';
import '../../core/theme.dart';

String dayKindLabel(NutritionDayKind kind) => switch (kind) {
  NutritionDayKind.training => 'Trainingstag',
  NutritionDayKind.rest => 'Ruhetag',
};

/// Chip „Trainingstag“ bzw. „Ruhetag · manuell“ über dem Tagesziel. Antippen
/// öffnet die Auswahl „Zählt als“.
///
/// Mit Aktion ein Panel-Chip (Spec 3.4, 9.1): Panelfläche mit 1-px-Kante,
/// Radius 8 und Symbol in Textfarbe, keine Tönung und kein Signal. Ohne
/// Aktion steht die Tagesart als ruhige Zeile mit Symbol, damit nichts wie
/// eine Taste aussieht, das keine ist.
class NutritionDayKindChip extends StatelessWidget {
  const NutritionDayKindChip({
    required this.kind,
    required this.manual,
    required this.onTap,
    super.key,
  });

  final NutritionDayKind kind;
  final bool manual;
  final VoidCallback? onTap;

  IconData get _icon => kind == NutritionDayKind.training
      ? CupertinoIcons.bolt_fill
      : CupertinoIcons.moon_fill;

  @override
  Widget build(BuildContext context) {
    final text = manual
        ? '${dayKindLabel(kind)} · manuell'
        : dayKindLabel(kind);
    final label =
        'Tagesart: ${dayKindLabel(kind)}'
        '${manual ? ', manuell festgelegt' : ''}'
        '${onTap != null ? '. Ändern' : ''}';
    final tap = onTap;
    // Eigener Knoten: Die Tageskarte ist selbst ein Button und würde den Chip
    // sonst in ihre Beschriftung übernehmen.
    return Semantics(
      key: const ValueKey('nutrition-day-kind-chip'),
      container: true,
      button: tap != null,
      label: label,
      onTap: tap,
      excludeSemantics: true,
      child: tap == null
          ? _DayKindLabel(icon: _icon, text: text)
          : GainerChoiceChip(
              label: text,
              selected: null,
              expand: false,
              leadingIcon: _icon,
              onTap: tap,
            ),
    );
  }
}

/// Tagesart ohne Aktion: Symbol und Text in Sekundärfarbe.
class _DayKindLabel extends StatelessWidget {
  const _DayKindLabel({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          icon,
          size: GainerDesign.glyph(context, 13),
          color: colors.secondaryText,
        ),
        const SizedBox(width: GainerSpacing.xxs),
        Flexible(
          child: Text(
            text,
            style: GainerTypography.footnote.copyWith(
              color: colors.secondaryText,
            ),
          ),
        ),
      ],
    );
  }
}

enum _DayKindChoice { automatic, training, rest }

/// Auswahl „Zählt als“. Liefert die neue Festlegung (null heißt automatisch)
/// oder [current], wenn der Nutzer nichts wählt.
Future<({bool changed, NutritionDayKind? kind})> showDayKindSheet(
  BuildContext context, {
  required NutritionDayKind automatic,
  required NutritionDayKind? current,
}) async {
  String mark(bool selected) => selected ? 'Ausgewählt' : '';
  final choice = await showGainerActionSheet<_DayKindChoice>(
    context: context,
    title: 'Zählt als',
    groups: [
      [
        GainerSheetAction(
          label: 'Automatisch (${dayKindLabel(automatic)})',
          icon: current == null
              ? CupertinoIcons.checkmark_circle_fill
              : CupertinoIcons.wand_stars,
          hint: current == null ? mark(true) : 'Aus Training und Rhythmus',
          value: _DayKindChoice.automatic,
        ),
        GainerSheetAction(
          label: 'Trainingstag',
          icon: current == NutritionDayKind.training
              ? CupertinoIcons.checkmark_circle_fill
              : CupertinoIcons.bolt,
          hint: current == NutritionDayKind.training ? mark(true) : null,
          value: _DayKindChoice.training,
        ),
        GainerSheetAction(
          label: 'Ruhetag',
          icon: current == NutritionDayKind.rest
              ? CupertinoIcons.checkmark_circle_fill
              : CupertinoIcons.moon,
          hint: current == NutritionDayKind.rest ? mark(true) : null,
          value: _DayKindChoice.rest,
        ),
      ],
    ],
  );
  final kind = switch (choice) {
    null => current,
    _DayKindChoice.automatic => null,
    _DayKindChoice.training => NutritionDayKind.training,
    _DayKindChoice.rest => NutritionDayKind.rest,
  };
  return (changed: choice != null && kind != current, kind: kind);
}
