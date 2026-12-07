import 'package:flutter/widgets.dart';

import 'gainer_scale.dart';

/// Schmaler Fortschritt zum Ziel als Nebenskala (`GainerScale(secondary)`,
/// Spec 6.1): Spur 4 pt, Füllung `macro`, Zeiger in Textfarbe. Über dem Ziel
/// füllt sie sich in Warnfarbe mit Kerbe am Ende.
class GainerProgressBar extends StatelessWidget {
  const GainerProgressBar({
    super.key,
    required this.consumed,
    required this.target,
    this.warnWhenExceeded = true,
    this.animateFromZero = false,
  });

  final double? consumed;
  final double target;

  /// False für Mindestziele wie Ballaststoffe: Darüber bleibt die Skala voll
  /// statt in Warnfarbe.
  final bool warnWhenExceeded;

  /// Beim ersten Aufbau einmal von 0 an füllen (`GainerScale.animateFromZero`).
  final bool animateFromZero;

  @override
  Widget build(BuildContext context) {
    final value = consumed ?? 0;
    final ratio = target <= 0 ? 0.0 : value / target;
    final exceeded = warnWhenExceeded && target > 0 && value > target;
    // Rein grafisch: Zahl und Beschriftung daneben tragen die Information.
    return ExcludeSemantics(
      child: GainerScale(
        progress: exceeded ? ratio : ratio.clamp(0.0, 1.0),
        emphasis: GainerScaleEmphasis.secondary,
        semanticsLabel: '',
        animateFromZero: animateFromZero,
      ),
    );
  }
}
