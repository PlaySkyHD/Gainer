import 'dart:async';

import 'package:flutter/cupertino.dart';

import '../../../domain/models/cardio/cardio_analysis.dart';
import '../../../domain/models/cardio/cardio_draft.dart';
import '../../../domain/models/cardio/cardio_session.dart';
import '../../../domain/models/cardio/cardio_template.dart';
import '../../../domain/models/training/cardio_block.dart';
import '../../../domain/models/training/workout_model.dart';
import '../../core/components/components.dart';
import '../../core/theme.dart';
import '../cardio/cardio_block_preset.dart';
import '../cardio/cardio_detail_screen.dart';
import '../cardio/cardio_feature.dart';
import '../cardio/cardio_format.dart';
import '../cardio/cardio_live_screen.dart';
import '../cardio/cardio_start_sheet.dart';
import 'cardio_block_row.dart';
import 'cardio_block_sheet.dart';
import 'workout_view_model.dart';

/// Karte „Cardio vorher“ über den Übungen oder „Cardio danach“ darunter, mit
/// den Cardio-Blöcken des Trainings dieser Lage. Ohne Blöcke dieser Lage
/// erscheint sie nicht. Ein Tipp hakt einen Block ab oder öffnet ihn wieder;
/// eine Cardio-Einheit hakt ihn fest ab, dann öffnet der Tipp die Einheit.
/// Im laufenden Training startet [cardio] offene Blöcke als Cardio-Einheit.
class CardioBlockCard extends StatefulWidget {
  const CardioBlockCard({
    required this.viewModel,
    required this.workout,
    required this.placement,
    this.cardio,
    super.key,
  });

  final WorkoutViewModel viewModel;
  final Workout workout;
  final CardioBlockPlacement placement;

  /// Ohne Cardio bleibt nur der Haken.
  final CardioFeature? cardio;

  /// Ob die Karte für [placement] etwas zu zeigen hat.
  static bool showsFor(Workout workout, CardioBlockPlacement placement) =>
      workout.cardioBlocks.any((block) => block.placement == placement);

  @override
  State<CardioBlockCard> createState() => _CardioBlockCardState();
}

class _CardioBlockCardState extends State<CardioBlockCard> {
  @override
  void initState() {
    super.initState();
    // Namen eigener Vorlagen; bis dahin steht „Vorlage“.
    widget.cardio?.repository.preferences.templates.load().ignore();
  }

  @override
  Widget build(BuildContext context) {
    final cardio = widget.cardio;
    // Die laufende Einheit meldet sich mit jeder Abfrage, also jede Sekunde.
    return ListenableBuilder(
      listenable: Listenable.merge([
        cardio?.session,
        cardio?.repository.preferences.templates.own,
      ]),
      builder: (context, _) => GainerGroupedSection(
        key: ValueKey('cardio-blocks-${widget.placement.wireName}'),
        header: switch (widget.placement) {
          CardioBlockPlacement.before => 'Cardio vorher',
          CardioBlockPlacement.after => 'Cardio danach',
        },
        children: [
          for (final block in widget.workout.cardioBlocks)
            if (block.placement == widget.placement) _row(context, block),
        ],
      ),
    );
  }

  Widget _row(BuildContext context, WorkoutCardioBlock block) {
    final key = ValueKey('cardio-block-${block.cardioBlockId}');
    final title = cardioBlockTitle(
      activityType: block.activityType,
      targetMinutes: block.targetMinutes,
    );
    final cardio = widget.cardio;
    if (widget.viewModel.cardioSessionOf(block) case final session?) {
      return Semantics(
        key: key,
        checked: true,
        child: CardioBlockRow(
          title: title,
          subtitle: _sessionText(session),
          onTap: cardio == null
              ? null
              : () => openCardioDetail(context, cardio, session.sessionId),
          showChevron: cardio != null,
          trailing: _tick(context, block, done: true),
        ),
      );
    }
    if (_running(block) case final running?) {
      return CardioBlockRow(
        key: key,
        title: title,
        subtitle: _runningText(cardio!, running),
        onTap: () => openCardioLive(context, cardio),
        action: (
          label: 'Öffnen',
          semanticLabel: '${block.activityType.label} öffnen',
          icon: null,
          onPressed: () => openCardioLive(context, cardio),
        ),
      );
    }
    final done = block.completed;
    return Semantics(
      key: key,
      checked: done,
      child: CardioBlockRow(
        title: title,
        subtitle: [
          block.kind.label,
          ?cardioBlockTargetLabel(
            block.target,
            cardio?.repository.preferences.templates.allTemplates ??
                CardioTemplate.builtIns,
          ),
          ?block.intensity,
        ].join(' · '),
        onTap: () =>
            unawaited(widget.viewModel.toggleCardioBlock(block.cardioBlockId)),
        action: cardio == null || done || !widget.workout.isActive
            ? null
            : cardioBlockStartAction(
                activityType: block.activityType,
                minutes: block.targetMinutes,
                onPressed: () => startOrOpenCardio(
                  context,
                  cardio,
                  block: CardioBlockPreset.workout(block, widget.workout.title),
                ),
              ),
        trailing: _tick(context, block, done: done),
      ),
    );
  }

  /// Die laufende Einheit, wenn sie aus [block] oder am Tag des Trainings aus
  /// seinem Planblock gestartet wurde.
  CardioDraft? _running(WorkoutCardioBlock block) {
    final draft = widget.cardio?.session.active;
    final id = draft?.block?.cardioBlockId;
    if (draft == null || id == null) return null;
    if (id == block.cardioBlockId) return draft;
    return id == block.planCardioBlockId &&
            localDayOf(draft.startedAtUtc) ==
                localDayOf(widget.workout.startedAtUtc)
        ? draft
        : null;
  }

  static String _runningText(CardioFeature cardio, CardioDraft draft) {
    final session = cardio.session;
    final target = Duration(seconds: draft.block!.targetSeconds);
    return '${session.isPaused ? 'Pausiert' : 'Läuft'} · '
        '${formatClockDuration(session.elapsed)} von '
        '${formatClockDuration(target)}';
  }

  static String _sessionText(CardioSession session) {
    final average =
        CardioAnalysis.of(session).averageBpm?.round() ??
        session.averageHeartRateBpm;
    return [
      'Cardio-Einheit erfasst',
      formatClockDuration(session.duration),
      if (average != null) 'Ø ${formatBpm(average)}',
    ].join(' · ');
  }

  static Widget _tick(
    BuildContext context,
    WorkoutCardioBlock block, {
    required bool done,
  }) {
    final colors = GainerDesign.colorsOf(context);
    return Icon(
      done ? CupertinoIcons.checkmark_circle_fill : CupertinoIcons.circle,
      key: ValueKey('cardio-block-tick-${block.cardioBlockId}'),
      size: GainerDesign.glyph(context, 26),
      color: done ? colors.accent : colors.secondaryText,
      semanticLabel: done ? 'Erledigt' : 'Offen',
    );
  }
}
