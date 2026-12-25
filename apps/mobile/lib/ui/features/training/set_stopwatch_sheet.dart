import 'dart:math' as math;

import 'package:flutter/cupertino.dart';

import '../../../domain/models/training/timed_sets.dart';
import '../../core/components/components.dart';
import '../../core/theme.dart';
import 'rest_timer_sheet.dart';
import 'set_stopwatch_controller.dart';

/// Öffnet die Stoppuhr eines Satzes im Anzeigefenster, wie der Timer für
/// „Dehnen & Mobilität“. Sie startet sofort. Liefert die übernommenen Sekunden
/// oder `null`, wenn das Sheet ohne Übernehmen schließt.
Future<int?> showSetStopwatchSheet(
  BuildContext context, {
  required String name,
  required int? targetSeconds,
}) => showGainerSheet<int>(
  context: context,
  surface: GainerSheetSurface.window,
  builder: (_) => SetStopwatchSheet(name: name, targetSeconds: targetSeconds),
);

/// Die Leiste zeigt je 30 Sekunden eine Zelle; ab 10 Minuten bleibt es bei 20
/// Zellen, sonst passten sie nicht mehr nebeneinander.
const _maxScaleSeconds = 600;

class SetStopwatchSheet extends StatefulWidget {
  const SetStopwatchSheet({
    required this.name,
    required this.targetSeconds,
    this.controller,
    super.key,
  });

  final String name;

  /// Eingetragene oder vorgeschlagene Dauer; `null` ohne Ziel.
  final int? targetSeconds;

  /// Nur für Tests; sonst legt das Sheet den Controller selbst an.
  final SetStopwatchController? controller;

  @override
  State<SetStopwatchSheet> createState() => _SetStopwatchSheetState();
}

class _SetStopwatchSheetState extends State<SetStopwatchSheet> {
  late final SetStopwatchController _controller =
      widget.controller ??
      SetStopwatchController(targetSeconds: widget.targetSeconds);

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

  String get _status {
    final target = widget.targetSeconds;
    if (target == null) return 'Stoppuhr';
    return _controller.isTargetReached
        ? 'Ziel erreicht'
        : 'Ziel ${formatSetDuration(target)}';
  }

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    return ListenableBuilder(
      listenable: _controller,
      builder: (context, _) {
        final seconds = _controller.elapsedSeconds;
        final target = widget.targetSeconds;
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
                    Semantics(
                      liveRegion: true,
                      child: Text(
                        _status,
                        key: const ValueKey('set-stopwatch-status'),
                        textAlign: TextAlign.center,
                        style: GainerTypography.footnote.copyWith(
                          color: colors.secondaryText,
                        ),
                      ),
                    ),
                    const SizedBox(height: GainerSpacing.m),
                    RestTimerCountdown(
                      // Ohne Ziel zeigt die Leiste die laufende Minute.
                      progress: target == null
                          ? seconds % 60 / 60
                          : (seconds / target).clamp(0, 1).toDouble(),
                      seconds: seconds,
                      totalSeconds: math.min(target ?? 60, _maxScaleSeconds),
                      semanticPrefix: 'Zeit',
                    ),
                    const SizedBox(height: GainerSpacing.l),
                    GainerPillButton(
                      key: const ValueKey('set-stopwatch-toggle'),
                      label: _controller.isRunning ? 'Anhalten' : 'Weiter',
                      variant: GainerPillVariant.tonal,
                      expand: true,
                      onPressed: _controller.isRunning
                          ? _controller.pause
                          : _controller.start,
                    ),
                    const SizedBox(height: GainerSpacing.s),
                    GainerPillButton(
                      key: const ValueKey('set-stopwatch-apply'),
                      expand: true,
                      label: '${formatSetDuration(seconds)} übernehmen',
                      onPressed: seconds < 1
                          ? null
                          : () => Navigator.of(context).pop(seconds),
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
