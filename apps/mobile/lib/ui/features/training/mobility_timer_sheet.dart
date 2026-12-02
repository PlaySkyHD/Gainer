import 'package:flutter/cupertino.dart';

import '../../../domain/models/timer/rest_timer_state.dart';
import '../../../domain/models/training/workout_model.dart';
import '../../core/components/components.dart';
import '../../core/theme.dart';
import 'mobility_timer_controller.dart';
import 'rest_timer_sheet.dart';
import 'rest_timer_toggle_button.dart';
import 'training_format.dart';

/// Öffnet den Timer eines Mobilitätseintrags. Er startet sofort; Schließen
/// beendet ihn. Der Pausentimer und die Live Activity bleiben unberührt.
Future<void> showMobilityTimerSheet(
  BuildContext context, {
  required String name,
  required MobilityEntry entry,
}) {
  return showGainerSheet<void>(
    context: context,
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
    final colors = GainerDesign.colorsOf(context);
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
                  children: [
                    Semantics(
                      liveRegion: true,
                      child: Text(
                        status,
                        key: const ValueKey('mobility-timer-phase'),
                        textAlign: TextAlign.center,
                        style: GainerTypography.body.copyWith(
                          color: colors.secondaryText,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const SizedBox(height: GainerSpacing.m),
                    RestTimerRing(
                      progress: controller.progress,
                      seconds: controller.remainingSeconds,
                      semanticPrefix: 'Restzeit',
                    ),
                    const SizedBox(height: GainerSpacing.l),
                    RestTimerToggleButton(
                      key: const ValueKey('mobility-timer-toggle'),
                      phase: controller.phase,
                      diameter: 80,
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
