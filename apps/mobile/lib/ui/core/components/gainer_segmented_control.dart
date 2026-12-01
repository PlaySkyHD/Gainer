import 'package:flutter/cupertino.dart';

import '../theme.dart';

/// Umschalter mit Rollenfarben, z. B. „Tagebuch | Pläne | Statistik“.
class GainerSegmentedControl<T extends Object> extends StatelessWidget {
  const GainerSegmentedControl({
    required this.options,
    required this.value,
    required this.onChanged,
    super.key,
  });

  /// Reihenfolge der Map bestimmt die Reihenfolge der Segmente.
  final Map<T, String> options;

  /// Gewähltes Segment; `null` zeigt keins als gewählt (Angabe fehlt noch).
  final T? value;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    // Wie iOS: Die Auswahl liegt heller auf der Spur, dunkel als graue
    // Kapsel, hell als weiße.
    final dark = colors.primaryText.computeLuminance() > 0.5;
    final track = dark ? colors.elevatedSurface : const Color(0xFFE3E3E8);
    final thumb = dark ? const Color(0xFF636366) : const Color(0xFFFFFFFF);
    return SizedBox(
      width: double.infinity,
      child: CupertinoSlidingSegmentedControl<T>(
        groupValue: value,
        backgroundColor: track,
        thumbColor: thumb,
        onValueChanged: (selected) {
          if (selected != null) onChanged(selected);
        },
        children: {
          for (final entry in options.entries)
            entry.key: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: GainerSpacing.xs,
                vertical: GainerSpacing.xs,
              ),
              child: Text(
                entry.value,
                textAlign: TextAlign.center,
                style: GainerTypography.label.copyWith(
                  fontSize: 14,
                  fontWeight: entry.key == value
                      ? FontWeight.w600
                      : FontWeight.w400,
                  color: colors.primaryText,
                ),
              ),
            ),
        },
      ),
    );
  }
}
