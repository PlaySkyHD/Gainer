import 'package:flutter/cupertino.dart';

import '../../../domain/models/timer/rest_timer_state.dart';
import '../../core/theme.dart';

/// Runder Knopf zum Anhalten und Fortsetzen der Pause, wie in der iOS-Uhr:
/// Läuft sie, zeigt er orange ⏸ („Anhalten“), sonst in Akzentfarbe ▶
/// („Fortsetzen“ bzw. „Pause starten“). Beendet wird die Pause nie hier,
/// sondern über ✕ bzw. „Pause beenden“; ein ■ läse sich daneben wie ein
/// zweites Beenden.
class RestTimerToggleButton extends StatelessWidget {
  const RestTimerToggleButton({
    required this.phase,
    required this.onPressed,
    this.diameter = GainerRadii.iconButtonDiameter,
    super.key,
  });

  final RestTimerPhase phase;
  final VoidCallback onPressed;
  final double diameter;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final running = phase == RestTimerPhase.running;
    final background = running ? colors.warning : colors.accent;
    return Semantics(
      button: true,
      label: switch (phase) {
        RestTimerPhase.running => 'Anhalten',
        RestTimerPhase.paused => 'Fortsetzen',
        RestTimerPhase.ready || RestTimerPhase.expired => 'Pause starten',
      },
      excludeSemantics: true,
      child: CupertinoButton(
        padding: EdgeInsets.zero,
        minimumSize: Size.square(diameter),
        color: background,
        borderRadius: GainerRadii.pill,
        onPressed: onPressed,
        child: Icon(
          running ? CupertinoIcons.pause_fill : CupertinoIcons.play_fill,
          size: diameter * 0.42,
          color: colors.onAccent,
        ),
      ),
    );
  }
}
