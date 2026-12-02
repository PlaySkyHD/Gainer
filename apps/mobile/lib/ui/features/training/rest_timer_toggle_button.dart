import 'package:flutter/cupertino.dart';

import '../../../domain/models/timer/rest_timer_state.dart';
import '../../core/theme.dart';

/// Runder Knopf zum Anhalten und Fortsetzen der Pause, wie in der iOS-Uhr:
/// Läuft sie, zeigt er ⏸ auf oranger Fläche („Anhalten“, `warningFill`
/// mit `onWarningFill`; die Textfarbe `warning` wirkte hell als Fläche
/// senffarben), sonst in Akzentfarbe ▶ („Fortsetzen“ bzw. „Pause
/// starten“). Beendet wird die Pause nie hier, sondern über ✕ bzw. „Pause
/// beenden“; ein ■ läse sich daneben wie ein zweites Beenden.
class RestTimerToggleButton extends StatelessWidget {
  const RestTimerToggleButton({
    required this.phase,
    required this.onPressed,
    this.diameter = GainerRadii.iconButtonDiameter,
    this.semanticLabel,
    super.key,
  });

  final RestTimerPhase phase;
  final VoidCallback onPressed;
  final double diameter;

  /// VoiceOver-Bezeichnung; ohne Angabe die des Pausentimers je Phase
  /// („Anhalten“, „Fortsetzen“, „Pause starten“). Der Timer für Dehnen und
  /// Mobilität nennt hier seine eigenen Aktionen.
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final running = phase == RestTimerPhase.running;
    final background = running ? colors.warningFill : colors.accent;
    final foreground = running ? colors.onWarningFill : colors.onAccent;
    return Semantics(
      button: true,
      label:
          semanticLabel ??
          switch (phase) {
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
          color: foreground,
        ),
      ),
    );
  }
}
