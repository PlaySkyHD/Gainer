import 'package:flutter/cupertino.dart';

import '../theme.dart';
import 'gainer_haptics.dart';
import 'gainer_pressable.dart';
import 'gainer_selection.dart';

/// Rand über und unter der Spur: Er gehört zur Trefferfläche (44 pt), die
/// Spur selbst ist 40 pt hoch.
const double _hitMargin = (GainerSizes.minHit - 40) / 2;

/// Innenabstand der Spur um den Daumen.
const double _trackInset = 2;

/// Segment-Steuerung (Spec 6.2), etwa „Tagebuch | Pläne | Statistik“.
///
/// - Spur `segmentTrack` mit Radius 10, 40 pt hoch, Trefferfläche 44 pt.
/// - Daumen als Auswahlform (R5 D.7): mit Tönung `selectionFill`, sonst
///   `segmentThumb`, Radius 8 und 1,5-pt-Rahmen `selectionFrame`; er blendet
///   beim Wechsel in 120 ms über, statt zu gleiten.
/// - Gewähltes Label in Textfarbe 600; freie Labels in Sekundärtext 400,
///   mit „Kontrast erhöhen“ in Textfarbe 400 (Sekundärtext erreicht auf der
///   HC-Spur nicht 4,5:1). Die Auswahl erkennt man dort am Daumen.
/// - VoiceOver: jedes Segment ist ein Button in einer exklusiven Gruppe mit
///   „ausgewählt“. Mit [semanticsGroupLabel] steht der Name der Gruppe vor
///   jedem Segment („Erscheinungsbild, Automatisch, ausgewählt“).
/// - Beim Aufsetzen liegt der Druckschatten auf dem Segment unter dem
///   Finger; gewählt wird erst beim Loslassen.
class GainerSegmentedControl<T extends Object> extends StatefulWidget {
  const GainerSegmentedControl({
    required this.options,
    required this.value,
    required this.onChanged,
    this.semanticsGroupLabel,
    super.key,
  });

  /// Reihenfolge der Map bestimmt die Reihenfolge der Segmente.
  final Map<T, String> options;

  /// Gewähltes Segment; `null` zeigt keins als gewählt (Angabe fehlt noch).
  final T? value;
  final ValueChanged<T> onChanged;

  /// Name der Gruppe für VoiceOver, etwa „Erscheinungsbild“: Jedes Segment
  /// liest dann „Erscheinungsbild, Automatisch“ als ein Element. Sichtbar
  /// bleibt nur der Name des Segments. Ohne Wert liest jedes Segment nur
  /// seinen Namen.
  final String? semanticsGroupLabel;

  @override
  State<GainerSegmentedControl<T>> createState() =>
      _GainerSegmentedControlState<T>();
}

class _GainerSegmentedControlState<T extends Object>
    extends State<GainerSegmentedControl<T>> {
  /// Segment, auf dem gerade ein Finger liegt.
  T? _pressed;

  void _select(T option) {
    if (option == widget.value) return;
    GainerHaptics.selection();
    widget.onChanged(option);
  }

  /// Segment unter [position]; der Tipp zählt auf der ganzen Breite und im
  /// Rand über und unter der Spur.
  T? _optionAt(
    BuildContext context,
    BoxConstraints constraints,
    Offset position,
  ) {
    final keys = widget.options.keys.toList();
    final width = constraints.hasBoundedWidth
        ? constraints.maxWidth
        : (context.size?.width ?? 0);
    if (keys.isEmpty || width <= 0) return null;
    final segment = (width - 2 * _trackInset) / keys.length;
    final index = ((position.dx - _trackInset) / segment).floor().clamp(
      0,
      keys.length - 1,
    );
    return keys[index];
  }

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final highContrast = MediaQuery.maybeHighContrastOf(context) ?? false;
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final options = widget.options;
    return LayoutBuilder(
      builder: (context, constraints) => GestureDetector(
        behavior: HitTestBehavior.opaque,
        // Die Segmente melden sich einzeln bei VoiceOver.
        excludeFromSemantics: true,
        onTapDown: (details) => setState(
          () =>
              _pressed = _optionAt(context, constraints, details.localPosition),
        ),
        onTapCancel: () => setState(() => _pressed = null),
        onTapUp: (details) {
          setState(() => _pressed = null);
          final option = _optionAt(context, constraints, details.localPosition);
          if (option != null) _select(option);
        },
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: _hitMargin),
          child: Container(
            width: double.infinity,
            constraints: const BoxConstraints(minHeight: 40),
            padding: const EdgeInsets.all(_trackInset),
            decoration: BoxDecoration(
              color: colors.segmentTrack,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              children: [
                for (final option in options.keys)
                  Expanded(
                    child: _Segment(
                      label: options[option]!,
                      semanticsGroupLabel: widget.semanticsGroupLabel,
                      selected: option == widget.value,
                      pressed: option == _pressed,
                      highContrast: highContrast,
                      duration: reduceMotion
                          ? Duration.zero
                          : const Duration(milliseconds: 120),
                      onTap: () => _select(option),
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

class _Segment extends StatelessWidget {
  const _Segment({
    required this.label,
    required this.semanticsGroupLabel,
    required this.selected,
    required this.pressed,
    required this.highContrast,
    required this.duration,
    required this.onTap,
  });

  final String label;
  final String? semanticsGroupLabel;
  final bool selected;
  final bool pressed;
  final bool highContrast;
  final Duration duration;
  final VoidCallback onTap;

  static const _radius = BorderRadius.all(Radius.circular(8));

  /// Fläche des Daumens: getönt, wo die Welt Auswahlflächen tönt.
  static Color _thumb(GainerColors colors) =>
      colors.style.selectionTint ? colors.selectionFill : colors.segmentThumb;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final free = highContrast ? colors.primaryText : colors.secondaryText;
    final group = semanticsGroupLabel;
    return Semantics(
      button: true,
      selected: selected,
      inMutuallyExclusiveGroup: true,
      label: group == null ? label : '$group, $label',
      excludeSemantics: true,
      onTap: onTap,
      child: AnimatedContainer(
        duration: duration,
        curve: Curves.easeOut,
        constraints: const BoxConstraints(minHeight: 40 - 2 * _trackInset),
        padding: const EdgeInsets.symmetric(
          horizontal: GainerSpacing.xs,
          vertical: GainerSpacing.xxs,
        ),
        // Nicht gewählt bleibt derselbe Daumen, nur durchsichtig: so blendet
        // die Auswahl über. Gedrückt liegt der Druckschatten darüber.
        decoration: BoxDecoration(
          color: Color.alphaBlend(
            GainerPressFeedback.pressedOverlay(
              colors.pressShade,
              pressed ? 1 : 0,
            ),
            selected ? _thumb(colors) : _thumb(colors).withValues(alpha: 0),
          ),
          borderRadius: _radius,
        ),
        foregroundDecoration: GainerSelection.frame(
          colors,
          selected: selected,
          radius: _radius,
        ),
        // Mittig, ohne in der Höhe zu wachsen.
        child: Center(
          heightFactor: 1,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              label,
              maxLines: 1,
              textAlign: TextAlign.center,
              style: GainerTypography.label.copyWith(
                fontSize: 14,
                fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                color: selected ? colors.primaryText : free,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
