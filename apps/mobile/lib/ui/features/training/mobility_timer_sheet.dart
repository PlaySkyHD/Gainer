import 'package:flutter/cupertino.dart';

import '../../../domain/models/timer/rest_timer_state.dart';
import '../../../domain/models/training/workout_model.dart';
import '../../core/components/components.dart';
import '../../core/theme.dart';
import 'mobility_timer_controller.dart';
import 'rest_timer_sheet.dart';
import 'rest_timer_toggle_button.dart';
import 'training_format.dart';

/// Öffnet den Timer eines Mobilitätseintrags im Anzeigefenster, wie das
/// Pausentimer-Sheet (Spec 9.3). Er startet sofort; Schließen beendet ihn.
/// Der Pausentimer und die Live Activity bleiben unberührt.
Future<void> showMobilityTimerSheet(
  BuildContext context, {
  required String name,
  required MobilityEntry entry,
}) {
  return showGainerSheet<void>(
    context: context,
    surface: GainerSheetSurface.window,
    builder: (_) => MobilityTimerSheet(name: name, entry: entry),
  );
}

class MobilityTimerSheet extends StatefulWidget {
  const MobilityTimerSheet({
    required this.name,
    required this.entry,
    this.controller,
    super.key,
  });

  final String name;
  final MobilityEntry entry;

  /// Nur für Tests; sonst legt das Sheet den Controller selbst an.
  final MobilityTimerController? controller;

  @override
  State<MobilityTimerSheet> createState() => _MobilityTimerSheetState();
}

class _MobilityTimerSheetState extends State<MobilityTimerSheet> {
  late final MobilityTimerController _controller =
      widget.controller ??
      MobilityTimerController(
        durationSeconds: widget.entry.durationSeconds,
        perSide: widget.entry.perSide,
      );

  @override
  void initState() {
    super.initState();
    _controller.start();
  }

  @override
  void dispose() {
    if (widget.controller == null) _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _controller,
      builder: (context, _) {
        final controller = _controller;
        final status = controller.isFinished
            ? 'Fertig'
            : controller.phaseLabel ??
                  formatMobilityEntryDuration(widget.entry);
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            GainerSheetHeader(title: widget.name),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(
                  GainerSpacing.m,
                  GainerSpacing.s,
                  GainerSpacing.m,
                  GainerSpacing.l,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Phasenzeile als Kennung („SEITE 1 VON 2“); ein zu
                    // langer Text steht in Geist.
                    Semantics(
                      liveRegion: true,
                      child: Center(
                        key: const ValueKey('mobility-timer-phase'),
                        child: _PhaseLine(status),
                      ),
                    ),
                    const SizedBox(height: GainerSpacing.m),
                    RestTimerCountdown(
                      progress: controller.progress,
                      seconds: controller.remainingSeconds,
                      totalSeconds: widget.entry.durationSeconds,
                      semanticPrefix: 'Restzeit',
                    ),
                    const SizedBox(height: GainerSpacing.l),
                    Center(
                      child: RestTimerToggleButton(
                        key: const ValueKey('mobility-timer-toggle'),
                        phase: controller.phase,
                        semanticLabel: switch (controller.phase) {
                          RestTimerPhase.running => 'Timer anhalten',
                          RestTimerPhase.expired => 'Timer neu starten',
                          RestTimerPhase.ready ||
                          RestTimerPhase.paused => 'Timer fortsetzen',
                        },
                        onPressed: controller.isRunning
                            ? controller.pause
                            : controller.start,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

/// Phase des Mobilitätstimers als Kennung, sonst in Geist `footnote`.
class _PhaseLine extends StatelessWidget {
  const _PhaseLine(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    if (kennungFits(text)) return GainerKennung(text);
    final colors = GainerDesign.colorsOf(context);
    return Text(
      text,
      textAlign: TextAlign.center,
      style: GainerTypography.footnote.copyWith(color: colors.secondaryText),
    );
  }
}
