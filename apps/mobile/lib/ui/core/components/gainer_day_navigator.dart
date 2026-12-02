import 'package:flutter/cupertino.dart';

import '../german_date_time.dart';
import '../theme.dart';
import 'gainer_pressable.dart';

/// Tagesnavigator „‹ Heute ›“ (Spec 6.2): ein Feld mit Radius 12 und 44 pt
/// Höhe. Die Pfeile wechseln den Tag, der Text in `headline` in der Mitte
/// öffnet die Tagesauswahl.
class GainerDayNavigator extends StatelessWidget {
  const GainerDayNavigator({
    required this.label,
    required this.onPrevious,
    required this.onNext,
    required this.onPick,
    this.pillKey,
    this.date,
    super.key,
  });

  final String label;
  final VoidCallback onPrevious;
  final VoidCallback onNext;
  final VoidCallback onPick;

  /// Schlüssel des Textes in der Mitte, z. B. für Tests.
  final Key? pillKey;

  /// Gezeigter Tag; VoiceOver liest dann das volle Datum zum kurzen Label
  /// („Heute, Dienstag, 1. Dezember“).
  final DateTime? date;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    // Druck wie bei Werkzeugtasten (Spec 6.1): Im gemeinsamen Feld geht nur
    // das Stück unter dem Finger zum Druckschatten.
    final shape = BorderRadius.circular(GainerRadii.toolKey);
    // Die Pfeile sind Werkzeugsymbole im gemeinsamen Feld.
    Widget arrow(IconData icon, String semanticLabel, VoidCallback onTap) =>
        Semantics(
          button: true,
          label: semanticLabel,
          excludeSemantics: true,
          onTap: onTap,
          child: GainerKeyPress(
            enabled: true,
            builder: (context, pressed, _) => CupertinoButton(
              padding: EdgeInsets.zero,
              minimumSize: const Size.square(GainerSizes.toolKey),
              pressedOpacity: null,
              onPressed: onTap,
              child: GainerKeyFace(
                pressed: pressed,
                borderRadius: shape,
                child: SizedBox.square(
                  dimension: GainerSizes.toolKey,
                  child: Center(
                    child: Icon(icon, size: 22, color: colors.accent),
                  ),
                ),
              ),
            ),
          ),
        );
    Widget pill() => Semantics(
      button: true,
      // Das Datum steht im Label, auch wenn der Text gekürzt ist.
      label: switch (date) {
        final day? => '$label, ${formatGermanLongDate(day)}, Tag auswählen',
        null => '$label, Tag auswählen',
      },
      excludeSemantics: true,
      onTap: onPick,
      child: GainerKeyPress(
        enabled: true,
        builder: (context, pressed, _) => CupertinoButton(
          key: pillKey,
          padding: EdgeInsets.zero,
          minimumSize: const Size(0, GainerSizes.toolKey),
          pressedOpacity: null,
          onPressed: onPick,
          child: GainerKeyFace(
            pressed: pressed,
            borderRadius: shape,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: GainerSizes.toolKey),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: GainerSpacing.xs,
                ),
                child: Center(
                  widthFactor: 1,
                  heightFactor: 1,
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GainerTypography.headline.copyWith(
                      color: colors.primaryText,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        // Die Pfeile behalten ihre 44 pt. Der Text bekommt den Rest, bei zu
        // wenig Platz entfällt er; unter unbegrenzter Breite zeigt er sich ganz.
        final bounded = constraints.hasBoundedWidth;
        final room =
            constraints.maxWidth -
            2 * GainerSizes.toolKey -
            2 * GainerSpacing.xs;
        final showPill = !bounded || room >= _minPillTextWidth;
        return DecoratedBox(
          decoration: BoxDecoration(
            color: colors.elevatedSurface,
            border: Border.all(color: colors.fieldBorder),
            borderRadius: BorderRadius.circular(GainerRadii.toolKey),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              arrow(CupertinoIcons.chevron_left, 'Vorheriger Tag', onPrevious),
              if (showPill)
                if (bounded) Flexible(child: pill()) else pill(),
              arrow(CupertinoIcons.chevron_right, 'Nächster Tag', onNext),
            ],
          ),
        );
      },
    );
  }
}

/// Kleinste Textbreite, ab der sich die Datumspille noch lohnt.
const _minPillTextWidth = 24.0;

/// „Heute“, „Gestern“, „Morgen“ oder kurzes Datum wie „Mo. 12. Okt.“.
String gainerDayLabel(DateTime date, DateTime today) {
  final now = today;
  final difference = DateTime.utc(
    date.year,
    date.month,
    date.day,
  ).difference(DateTime.utc(now.year, now.month, now.day)).inDays;
  if (difference == 0) return 'Heute';
  if (difference == -1) return 'Gestern';
  if (difference == 1) return 'Morgen';
  const weekdays = ['Mo.', 'Di.', 'Mi.', 'Do.', 'Fr.', 'Sa.', 'So.'];
  const months = [
    'Jan.',
    'Feb.',
    'März',
    'Apr.',
    'Mai',
    'Juni',
    'Juli',
    'Aug.',
    'Sept.',
    'Okt.',
    'Nov.',
    'Dez.',
  ];
  return '${weekdays[date.weekday - 1]} ${date.day}. ${months[date.month - 1]}';
}
