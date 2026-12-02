import 'package:flutter/cupertino.dart';

import '../../../domain/models/timer/rest_timer_state.dart';
import '../../core/theme.dart';
import 'training_window_keys.dart';

/// Fenstertaste zum Anhalten und Fortsetzen der Pause (Spec 9.3):
/// - läuft sie: neutrale Taste mit ⏸ („Anhalten“)
/// - angehalten: neutrale Taste mit ▶ („Fortsetzen“)
/// - bereit oder abgelaufen: Signaltaste mit ▶ („Pause starten“), die eine
///   Hauptaktion; mit [label] steht daneben der Text, etwa „Start“
///
/// Beendet wird die Pause nie hier, sondern über ✕ bzw. „Pause beenden“; ein
/// ■ läse sich daneben wie ein zweites Beenden. Anhalten ist neutral, nicht
/// orange: Es ist ein Zustandswechsel, keine Warnung.
class RestTimerToggleButton extends StatelessWidget {
  const RestTimerToggleButton({
    required this.phase,
    required this.onPressed,
    this.size = GainerSizes.windowKey,
    this.semanticLabel,
    this.label,
    super.key,
  });

  final RestTimerPhase phase;
  final VoidCallback onPressed;

  /// Kantenlänge der Taste; Standard 52.
  final double size;

  /// VoiceOver-Bezeichnung; ohne Angabe die des Pausentimers je Phase
  /// („Anhalten“, „Fortsetzen“, „Pause starten“). Der Timer für Dehnen und
  /// Mobilität nennt hier seine eigenen Aktionen.
  final String? semanticLabel;

  /// Sichtbarer Text neben ▶ im Bereitzustand, etwa „Start“.
  final String? label;

  @override
  Widget build(BuildContext context) {
    final running = phase == RestTimerPhase.running;
    final ready =
        phase == RestTimerPhase.ready || phase == RestTimerPhase.expired;
    return TrainingWindowKey(
      icon: running ? CupertinoIcons.pause_fill : CupertinoIcons.play_fill,
      label: ready ? label : null,
      size: size,
      kind: ready
          ? TrainingWindowKeyKind.signal
          : TrainingWindowKeyKind.neutral,
      semanticLabel:
          semanticLabel ??
          switch (phase) {
            RestTimerPhase.running => 'Anhalten',
            RestTimerPhase.paused => 'Fortsetzen',
            RestTimerPhase.ready || RestTimerPhase.expired => 'Pause starten',
          },
      onPressed: onPressed,
    );
  }
}
