import 'dart:async';

import 'package:flutter/cupertino.dart';

import '../../../domain/models/timer/training_rest_settings.dart';
import '../../core/components/components.dart';
import '../../core/theme.dart';
import 'rest_timer_controller.dart';
import 'rest_timer_format.dart';

/// Ab dieser Textgröße stehen die Schnellstarts „Aufwärmen“ und „Normal“
/// untereinander, im Timer-Sheet wie unten im Training.
const restKindQuickStartStackTextScale = 1.3;

/// Schnellstarts „Aufwärmen · M:SS“ und „Normal · M:SS“ unten im Training.
///
/// Die vorgewählte Art ([RestTimerController.nextKind]) startet ihre
/// Bereit-Dauer, damit ±15 s aus dem Sheet erhalten bleiben; sie ist gefüllt,
/// wenn [suggested]. Die andere Art bleibt tonal und startet ihre Vorgabe.
class RestKindQuickStartBar extends StatelessWidget {
  const RestKindQuickStartBar({
    super.key,
    required this.timer,
    required this.suggested,
  });

  final RestTimerController timer;
  final bool suggested;

  @override
  Widget build(BuildContext context) {
    final stacked =
        MediaQuery.textScalerOf(context).scale(1) >=
        restKindQuickStartStackTextScale;
    final keys = [for (final kind in RestKind.values) _key(kind)];
    if (stacked) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final (index, key) in keys.indexed) ...[
            if (index > 0) const SizedBox(height: GainerSpacing.xs),
            key,
          ],
        ],
      );
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final (index, key) in keys.indexed) ...[
          if (index > 0) const SizedBox(width: GainerSpacing.xs),
          Expanded(child: key),
        ],
      ],
    );
  }

  Widget _key(RestKind kind) {
    final preselected = kind == timer.nextKind;
    final seconds = preselected
        ? timer.remainingSeconds
        : timer.presetSeconds(kind);
    void start() {
      unawaited(GainerHaptics.confirm());
      unawaited(preselected ? timer.start() : timer.startRest(kind));
    }

    return Semantics(
      button: true,
      label:
          '${restKindPauseName(kind)} ${spokenRestDuration(seconds)} starten',
      onTap: start,
      excludeSemantics: true,
      child: GainerPillButton(
        key: ValueKey('workout-rest-start-${kind.name}'),
        // Tonal, bis seit der letzten Pause ein Satz erfasst ist; danach
        // ist die vorgewählte Art die Signaltaste des Screens.
        variant: preselected && suggested
            ? GainerPillVariant.filled
            : GainerPillVariant.tonal,
        expand: true,
        compact: true,
        label: '${restKindLabel(kind)} · ${formatRestTimerCountdown(seconds)}',
        onPressed: start,
      ),
    );
  }
}
