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
    this.height = 4,
    this.warnWhenExceeded = true,
    this.color,
  });

  final double? consumed;
  final double target;

  /// Veraltet (Graphit): entfällt in Paket Z. Die Spur ist immer 4 pt hoch;
  /// der Wert wird ignoriert.
  final double height;

  /// False für Mindestziele wie Ballaststoffe: Darüber bleibt die Skala voll
  /// statt in Warnfarbe.
  final bool warnWhenExceeded;

  /// Veraltet (Graphit): entfällt in Paket Z. Die Füllung ist einfarbig
  /// `macro`; der Wert wird ignoriert.
  final Color? color;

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
      ),
    );
  }
}
