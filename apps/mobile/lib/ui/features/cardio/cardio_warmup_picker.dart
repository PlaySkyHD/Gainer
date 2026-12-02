import 'package:flutter/cupertino.dart';

import '../../core/components/components.dart';
import '../../core/theme.dart';

const cardioWarmupMinutes = [0, 1, 2, 3, 5];

/// Wählt die Aufwärmzeit ohne Alarm in den Stufen 0, 1, 2, 3 und 5 min mit
/// Werkzeugtasten Minus und Plus (44 × 44, Radius 12) statt schmaler
/// Segmente. Die Minuten stehen als Anzeige in Geist Mono, „Ohne“ als Wort.
/// Andere Werte rasten auf die nächste Stufe ein.
class CardioWarmupPicker extends StatelessWidget {
  const CardioWarmupPicker({
    required this.seconds,
    required this.onChanged,
    super.key,
  });

  final int seconds;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final minutes = cardioWarmupMinutes.reduce(
      (best, next) => (next * 60 - seconds).abs() < (best * 60 - seconds).abs()
          ? next
          : best,
    );
    final index = cardioWarmupMinutes.indexOf(minutes);
    final label = minutes == 0 ? 'Ohne' : '$minutes min';
    void step(int delta) => onChanged(cardioWarmupMinutes[index + delta] * 60);
    final Widget value = minutes == 0
        ? Text(
            label,
            maxLines: 1,
            textAlign: TextAlign.center,
            style: GainerTypography.body.copyWith(
              color: colors.primaryText,
              fontWeight: FontWeight.w600,
            ),
          )
        : GainerReadout(
            key: const ValueKey('cardio-warmup-value'),
            value: '$minutes',
            unit: 'min',
            size: GainerReadoutSize.s,
            semanticsLabel: label,
            align: TextAlign.center,
          );
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        GainerStepperButton(
          key: const ValueKey('cardio-warmup-less'),
          icon: CupertinoIcons.minus,
          semanticLabel: 'Kürzer aufwärmen',
          onStep: index > 0 ? () => step(-1) : null,
        ),
        // Bei großer Schrift auf schmalem Gerät wird der Wert kleiner,
        // statt die Tasten hinauszuschieben.
        Flexible(
          child: Semantics(
            label: 'Aufwärmen $label',
            excludeSemantics: true,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minWidth: 64),
              child: FittedBox(fit: BoxFit.scaleDown, child: value),
            ),
          ),
        ),
        GainerStepperButton(
          key: const ValueKey('cardio-warmup-more'),
          icon: CupertinoIcons.plus,
          semanticLabel: 'Länger aufwärmen',
          onStep: index < cardioWarmupMinutes.length - 1 ? () => step(1) : null,
        ),
      ],
    );
  }
}
