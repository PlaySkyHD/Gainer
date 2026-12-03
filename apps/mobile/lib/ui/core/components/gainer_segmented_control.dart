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

/// Mindesthöhe eines Segments nebeneinander: Spur 40 pt ohne Innenabstand;
/// der Rand über und unter der Spur ergänzt die Trefferfläche auf 44 pt.
const double _rowSegmentMinHeight = 40 - 2 * _trackInset;

/// Innenabstand der Beschriftung links und rechts im Segment.
const double _labelInset = GainerSpacing.xxs;

/// Schrift der Beschriftung; gemessen wird in 600 wie gewählt, damit ein
/// Wechsel der Auswahl die Anordnung nie umwirft.
final TextStyle _labelStyle = GainerTypography.label.copyWith(fontSize: 14);

/// Ob die Textgröße über der Standardgröße liegt: Dann wachsen die
/// Beschriftungen und schrumpfen nie.
bool _enlarged(BuildContext context) =>
    MediaQuery.textScalerOf(context).scale(1) > 1;

/// Segment-Steuerung (Spec 6.2), etwa „Tagebuch | Pläne | Statistik“.
///
/// - Spur `segmentTrack` mit Radius 10, mindestens 40 pt hoch,
///   Trefferfläche 44 pt.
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
/// - Große Schrift (Council R4 S1): Ab vergrößerter Textgröße wachsen die
///   Beschriftungen mit und schrumpfen nie. Sie brechen nur zwischen Wörtern
///   um, die Spur wird dann höher. Passt ein Wort nicht mehr in sein
///   Segment, stehen die Segmente untereinander. In Standardgröße verkleinert
///   sich eine zu lange Beschriftung wie bei iOS leicht, damit etwa vier
///   Mahlzeiten auf dem iPhone SE nebeneinander bleiben.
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

  /// Ob jedes Wort jeder Beschriftung in 600 in sein Segment passt; sonst
  /// stehen die Segmente untereinander.
  bool _wordsFit(BuildContext context, double width) {
    final options = widget.options;
    if (options.isEmpty || !width.isFinite) return true;
    final inner = (width - 2 * _trackInset) / options.length - 2 * _labelInset;
    final painter = TextPainter(
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
      maxLines: 1,
    );
    try {
      return options.values.expand((label) => label.split(' ')).every((word) {
        painter
          ..text = TextSpan(
            text: word,
            style: _labelStyle.copyWith(fontWeight: FontWeight.w600),
          )
          ..layout();
        return painter.width <= inner;
      });
    } finally {
      painter.dispose();
    }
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
    return LayoutBuilder(
      builder: (context, constraints) =>
          !_enlarged(context) || _wordsFit(context, constraints.maxWidth)
          ? _row(context, constraints)
          : _stacked(context),
    );
  }

  /// Segmente nebeneinander; der Tipp zählt auf der ganzen Breite und im
  /// Rand über und unter der Spur.
  Widget _row(BuildContext context, BoxConstraints constraints) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      // Die Segmente melden sich einzeln bei VoiceOver.
      excludeFromSemantics: true,
      onTapDown: (details) => setState(
        () => _pressed = _optionAt(context, constraints, details.localPosition),
      ),
      onTapCancel: () => setState(() => _pressed = null),
      onTapUp: (details) {
        setState(() => _pressed = null);
        final option = _optionAt(context, constraints, details.localPosition);
        if (option != null) _select(option);
      },
      child: _track(
        context,
        // Bricht eine Beschriftung um, wachsen alle Segmente mit.
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final option in widget.options.keys)
                Expanded(child: _segment(context, option)),
            ],
          ),
        ),
      ),
    );
  }

  /// Segmente untereinander, jedes mit eigener Trefferfläche von
  /// mindestens 44 pt; der Rand um die Spur hilft hier nur dem ersten und
  /// letzten Segment.
  Widget _stacked(BuildContext context) {
    return _track(
      context,
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final option in widget.options.keys)
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              excludeFromSemantics: true,
              onTapDown: (_) => setState(() => _pressed = option),
              onTapCancel: () => setState(() => _pressed = null),
              onTapUp: (_) {
                setState(() => _pressed = null);
                _select(option);
              },
              child: _segment(context, option, minHeight: GainerSizes.minHit),
            ),
        ],
      ),
    );
  }

  /// Spur mit Rand für die Trefferfläche.
  Widget _track(BuildContext context, Widget child) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: _hitMargin),
      child: Container(
        width: double.infinity,
        constraints: const BoxConstraints(minHeight: 40),
        padding: const EdgeInsets.all(_trackInset),
        decoration: BoxDecoration(
          color: GainerDesign.colorsOf(context).segmentTrack,
          borderRadius: BorderRadius.circular(10),
        ),
        child: child,
      ),
    );
  }

  Widget _segment(
    BuildContext context,
    T option, {
    double minHeight = _rowSegmentMinHeight,
  }) {
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    return _Segment(
      label: widget.options[option]!,
      minHeight: minHeight,
      semanticsGroupLabel: widget.semanticsGroupLabel,
      selected: option == widget.value,
      pressed: option == _pressed,
      highContrast: MediaQuery.maybeHighContrastOf(context) ?? false,
      duration: reduceMotion
          ? Duration.zero
          : const Duration(milliseconds: 120),
      onTap: () => _select(option),
    );
  }
}

class _Segment extends StatelessWidget {
  const _Segment({
    required this.label,
    required this.minHeight,
    required this.semanticsGroupLabel,
    required this.selected,
    required this.pressed,
    required this.highContrast,
    required this.duration,
    required this.onTap,
  });

  final String label;

  /// Mindesthöhe des Segments samt Daumen.
  final double minHeight;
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
        constraints: BoxConstraints(minHeight: minHeight),
        padding: const EdgeInsets.symmetric(
          horizontal: _labelInset,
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
        child: Center(
          heightFactor: 1,
          child: _label(
            context,
            _labelStyle.copyWith(
              fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
              color: selected ? colors.primaryText : free,
            ),
          ),
        ),
      ),
    );
  }

  /// Vergrößert wächst die Beschriftung und bricht nur zwischen Wörtern um
  /// (die Spur prüft, dass jedes Wort passt); in Standardgröße bleibt sie
  /// einzeilig und verkleinert sich bei Bedarf.
  Widget _label(BuildContext context, TextStyle style) {
    if (_enlarged(context)) {
      return Text(label, textAlign: TextAlign.center, style: style);
    }
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Text(
        label,
        maxLines: 1,
        textAlign: TextAlign.center,
        style: style,
      ),
    );
  }
}
