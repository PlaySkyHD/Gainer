import 'dart:async';

import 'package:flutter/cupertino.dart';

import '../../../data/repositories/training/training_log_repository.dart';
import '../../../domain/models/timer/rest_timer_state.dart';
import '../../../domain/models/training/workout_model.dart';
import '../../../domain/models/training/workout_rules.dart';
import '../../core/components/components.dart';
import '../../core/theme.dart';
import 'active_workout_controller.dart';
import 'rest_timer_bar.dart';
import 'rest_timer_controller.dart';
import 'rest_timer_format.dart';
import 'training_format.dart';
import 'workout_screen.dart';

/// Kompakte Leiste über der Tableiste im Anzeigefenster (Spec 9.3), solange
/// ein Training minimiert läuft. Sie trägt kein Signal: Die Signalflächen
/// gehören dem Screen darunter.
/// Unter dem Titel steht der nächste offene Satz („Kniebeuge · Satz 2 von
/// 3“), damit ein Blick zeigt, wo es weitergeht. Die Trainingszeit kommt aus
/// `startedAtUtc`, nicht aus einem eigenen Zähler. Läuft eine Pause, steht
/// die Restzeit daneben; sie kommt aus demselben Pausentimer wie in der
/// Timeransicht.
class CompactTrainingBar extends StatelessWidget {
  const CompactTrainingBar({
    required this.activeWorkout,
    required this.repository,
    this.clock = _systemNow,
    super.key,
  });

  final ActiveWorkoutController activeWorkout;
  final TrainingLogRepository repository;

  /// Source of the current time; injectable so tests render a stable elapsed time.
  final DateTime Function() clock;

  static DateTime _systemNow() => DateTime.now();

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: activeWorkout,
      builder: (context, _) {
        final workout = activeWorkout.active;
        if (workout == null) return const SizedBox.shrink();
        final timer = activeWorkout.restTimer;
        void open() => openWorkoutScreen(
          context,
          repository: repository,
          activeWorkout: activeWorkout,
          workoutId: workout.workoutId,
        );
        return Padding(
          key: const ValueKey('compact-training-bar'),
          padding: const EdgeInsets.only(bottom: GainerSpacing.xs),
          child: timer == null
              ? _BarBody(
                  workout: workout,
                  timer: null,
                  onOpen: open,
                  clock: clock,
                )
              : ListenableBuilder(
                  listenable: timer,
                  builder: (context, _) => _BarBody(
                    workout: workout,
                    timer: timer,
                    onOpen: open,
                    clock: clock,
                  ),
                ),
        );
      },
    );
  }
}

class _BarBody extends StatefulWidget {
  const _BarBody({
    required this.workout,
    required this.timer,
    required this.onOpen,
    required this.clock,
  });

  final Workout workout;
  final RestTimerController? timer;
  final VoidCallback onOpen;
  final DateTime Function() clock;

  @override
  State<_BarBody> createState() => _BarBodyState();
}

class _BarBodyState extends State<_BarBody> {
  Timer? _ticker;
  RestTimerPhase? _phase;

  @override
  void initState() {
    super.initState();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
    _phase = widget.timer?.phase;
    widget.timer?.addListener(_onTimerChanged);
  }

  @override
  void didUpdateWidget(_BarBody oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.timer != widget.timer) {
      oldWidget.timer?.removeListener(_onTimerChanged);
      widget.timer?.addListener(_onTimerChanged);
      _phase = widget.timer?.phase;
    }
  }

  @override
  void dispose() {
    widget.timer?.removeListener(_onTimerChanged);
    _ticker?.cancel();
    super.dispose();
  }

  /// Läuft die Pause ab, während die Leiste sichtbar ist, sagt VoiceOver es
  /// an. Liegt der Trainingsscreen darüber, übernimmt dessen Pausenleiste.
  void _onTimerChanged() {
    final timer = widget.timer;
    final phase = timer?.phase;
    if (phase == _phase) return;
    _phase = phase;
    if (phase != RestTimerPhase.expired || !mounted) return;
    if (timer?.workoutId != widget.workout.workoutId) return;
    if (!(ModalRoute.of(context)?.isCurrent ?? true)) return;
    gainerAnnounce(context, restTimerExpiredText);
  }

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final elapsed = widget.clock().toUtc().difference(
      widget.workout.startedAtUtc,
    );
    final time = formatElapsed(elapsed);
    final timer = widget.timer;
    final rest = timer != null && timer.workoutId == widget.workout.workoutId
        ? timer
        : null;
    final showsRest =
        rest != null &&
        (rest.phase == RestTimerPhase.running ||
            rest.phase == RestTimerPhase.paused ||
            rest.phase == RestTimerPhase.expired);
    final expired = rest?.phase == RestTimerPhase.expired;
    final next = nextOpenSet(widget.workout);
    final nextText = next == null
        ? null
        : '${next.block.exerciseNameSnapshot} · '
              'Satz ${next.position} von ${next.count}';
    // Wie eine Leiste der Tableiste wächst sie nur begrenzt mit der Schrift;
    // sonst bliebe vom Titel neben der Zeit nur ein gekürzter Rest.
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.4,
      child: _bar(colors, time, next, nextText, showsRest, expired, rest),
    );
  }

  Widget _bar(
    GainerColors colors,
    String time,
    ({WorkoutBlock block, int position, int count})? next,
    String? nextText,
    bool showsRest,
    bool expired,
    RestTimerController? rest,
  ) {
    return GainerPressable(
      onTap: widget.onOpen,
      semanticLabel: [
        widget.workout.title,
        'Trainingszeit $time',
        if (next != null)
          'Nächster Satz: ${next.block.exerciseNameSnapshot}, '
              'Satz ${next.position} von ${next.count}',
        if (showsRest && expired) restTimerExpiredText,
        'öffnen',
      ].join(', '),
      effect: GainerPressEffect.highlight,
      child: GainerDisplayWindow(
        margin: EdgeInsets.zero,
        child: Builder(
          builder: (context) => _content(
            GainerDesign.colorsOf(context),
            time,
            nextText,
            showsRest,
            expired,
            rest,
          ),
        ),
      ),
    );
  }

  /// Inhalt in den Farben des Anzeigefensters.
  Widget _content(
    GainerColors colors,
    String time,
    String? nextText,
    bool showsRest,
    bool expired,
    RestTimerController? rest,
  ) {
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: GainerSpacing.m,
        vertical: GainerSpacing.s,
      ),
      child: Row(
        children: [
          Icon(CupertinoIcons.timer, size: 20, color: colors.primaryText),
          const SizedBox(width: GainerSpacing.s),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  widget.workout.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GainerTypography.headline.copyWith(
                    color: colors.primaryText,
                  ),
                ),
                if (nextText != null)
                  Text(
                    nextText,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: GainerTypography.footnote.copyWith(
                      color: colors.secondaryText,
                    ),
                  ),
              ],
            ),
          ),
          if (showsRest && rest != null) ...[
            _RestState(rest: rest, expired: expired),
            const SizedBox(width: GainerSpacing.s),
          ],
          Text(
            time,
            style: GainerTypography.timer.copyWith(color: colors.primaryText),
          ),
          const SizedBox(width: GainerSpacing.xs),
          Icon(CupertinoIcons.chevron_up, size: 16, color: colors.control),
        ],
      ),
    );
  }
}

/// Restpause neben der Trainingszeit: Kennung „PAUSE“ über der Restzeit,
/// abgelaufen die Kennung „PAUSE VORBEI“.
class _RestState extends StatelessWidget {
  const _RestState({required this.rest, required this.expired});

  final RestTimerController rest;
  final bool expired;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    if (expired) return const GainerKennung(restTimerExpiredText);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        const GainerKennung('Pause'),
        Text(
          formatRestTimerCountdown(rest.remainingSeconds),
          style: GainerTypography.timer.copyWith(color: colors.primaryText),
        ),
      ],
    );
  }
}
