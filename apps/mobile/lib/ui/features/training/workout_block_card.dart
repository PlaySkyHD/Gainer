import 'dart:async';

import 'package:flutter/cupertino.dart';

import '../../../domain/models/training/previous_values.dart';
import '../../../domain/models/training/set_outliers.dart';
import '../../../domain/models/training/training_plan_model.dart';
import '../../../domain/models/training/training_suggestion.dart';
import '../../../domain/models/training/warmup.dart';
import '../../../domain/models/training/workout_input.dart';
import '../../../domain/models/training/workout_model.dart';
import '../../../domain/models/training/workout_rules.dart';
import '../../core/components/components.dart';
import '../../core/theme.dart';
import '../profile/personal_data_screen.dart';
import 'exercise_editor_screen.dart';
import 'exercise_picker_sheet.dart';
import 'exercise_statistics_screen.dart';
import 'reorder_blocks_sheet.dart';
import 'set_outlier_hint.dart';
import 'set_row.dart';
import 'set_stopwatch_sheet.dart';
import 'training_window_keys.dart';
import 'workout_heart_rate_section.dart';
import 'workout_text_sheet.dart';
import 'workout_view_model.dart';

/// Aktueller Satz des laufenden Trainings für die Übungskarten: seine Id
/// und ob die aktive Übung den Glow trägt. Läuft die Pause, trägt ihn das
/// Pausenfenster, nicht die Karte (R5 C.5: höchstens ein Glow je Screen).
typedef WorkoutCurrentSet = ({String setId, bool glow});

enum _BlockAction {
  move,
  replace,
  delete,
  note,
  editExercise,
  connect,
  detach,
  history,
  chart,
  records,
  weightUnit,
}

enum _WarmupAction { enter }

/// Übungskarte (Panel, Spec 9.3): Name, Stammnotiz (nur lesend), Blocknotiz,
/// Spaltenköpfe als Kennungen, Satzzeilen und die Zeilenaktion „Satz
/// hinzufügen“. Verlauf, Graphen und Rekorde derselben Übung stehen im
/// Übungsmenü. [supersetLabel] (A, B, …) kennzeichnet Blöcke innerhalb eines
/// Supersets.
///
/// Enthält die Übung den aktuellen Satz ([current]), ist sie die aktive
/// Übung und die Jetzt-Karte des Trainings (R5 D.5, C.5): Kante 1,5 pt in
/// Textfarbe, darüber der Kicker „SATZ 3 VON 4“, der Name groß in
/// `titleLarge` und, solange keine Pause läuft, der Glow.
class WorkoutBlockCard extends StatelessWidget {
  /// Ab dieser Textgröße rückt der erste Satz näher: Aufwärmhinweis
  /// einzeilig, knappere Abstände.
  static const compactTextScale = 1.3;

  const WorkoutBlockCard({
    required this.viewModel,
    required this.block,
    required this.fieldFocus,
    this.supersetLabel,
    this.current,
    this.onEditingChanged,
    super.key,
  });

  final WorkoutViewModel viewModel;
  final WorkoutBlock block;
  final SetFieldFocus fieldFocus;
  final String? supersetLabel;

  /// Erster offener Satz des laufenden Trainings ([WorkoutCurrentSet]);
  /// liegt er in dieser Übung, ist sie die aktive. null ohne laufendes
  /// Training.
  final WorkoutCurrentSet? current;

  String? get _currentSetId => current?.setId;

  /// Meldet, ob ein Zahlenfeld dieser Übung den Fokus hat.
  final ValueChanged<bool>? onEditingChanged;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final position = block.sets.indexWhere((set) => set.setId == _currentSetId);
    final active = position >= 0;
    // Aktiv oder nicht, mit oder ohne Glow: Der Baum bleibt gleich. Sonst
    // baute ein Wechsel (letzter Satz vollständig, Pause startet oder endet)
    // die Satzzeilen neu, und ein fokussiertes Feld verlöre seine
    // Eingabeverbindung samt Tastatur (#816).
    return _ExercisePanel(
      active: active,
      glow: active && (current?.glow ?? false),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Fester erster Platz für den Kicker; inaktiv leer.
          if (active)
            _CurrentSetKicker(position: position + 1, count: block.sets.length)
          else
            const SizedBox.shrink(),
          _buildHeader(context, colors, active: active),
          ..._body(context, colors),
        ],
      ),
    );
  }

  /// Notizen, Aufwärmhinweis, Spaltenköpfe, Satzzeilen und „Satz
  /// hinzufügen“.
  List<Widget> _body(BuildContext context, GainerColors colors) {
    final labels = setLabels(block.sets);
    final previous =
        viewModel.previousValues[block.workoutExerciseId] ?? const [];
    final placeholders =
        viewModel.placeholderValues[block.workoutExerciseId] ?? const [];
    final stammnotiz = viewModel.exerciseNoteFor(block);
    final notes = block.notes;
    final warmupHint = viewModel.warmupHintFor(block, previous);
    final suggestion = viewModel.suggestionHintOf(block);
    final heartRate = viewModel.heartRateAnalysis?.forExercise(
      block.workoutExerciseId,
    );
    return [
      if (heartRate != null) ExerciseHeartRateLine(value: heartRate),
      ?_planTarget(),
      if (stammnotiz != null && stammnotiz.trim().isNotEmpty)
        Padding(
          padding: const EdgeInsets.only(top: GainerSpacing.xxs),
          child: Text(
            stammnotiz,
            style: GainerTypography.label.copyWith(color: colors.secondaryText),
          ),
        ),
      if (notes != null && notes.isNotEmpty)
        _BlockNote(notes: notes, onTap: () => _editBlockNotes(context)),
      const SizedBox(height: GainerSpacing.xxs),
      if (block.sets.isEmpty)
        Padding(
          padding: const EdgeInsets.only(bottom: GainerSpacing.xs),
          child: Text(
            'Noch keine Sätze.',
            style: GainerTypography.label.copyWith(color: colors.secondaryText),
          ),
        ),
      if (suggestion != null) _SuggestionHintRow(hint: suggestion),
      if (warmupHint != null)
        _WarmupHintRow(
          targets: warmupHint,
          unit: viewModel.weightUnit,
          showRepetitions: viewModel.warmupSettings.showRepetitions,
          onTap: () => _showWarmupMenu(context),
        ),
      if (block.sets.isNotEmpty)
        SetGridHeader(
          kind: block.exerciseTypeSnapshot,
          unit: viewModel.weightUnit,
          showRir: viewModel.showRir,
        ),
      for (var index = 0; index < block.sets.length; index++)
        _buildSetRow(context, index, labels, (
          previous: previous,
          placeholders: placeholders,
        )),
      _BlockActions(
        blockId: block.workoutExerciseId,
        onAddSet: () => viewModel.addSet(block.workoutExerciseId),
        onNote: () => _editBlockNotes(context),
      ),
    ];
  }

  /// Wiederholungsziel des Plans; bei einer vollständigen Übung keines mehr.
  Widget? _planTarget() {
    final target = viewModel.planTargetOf(block);
    if (target == null ||
        isBlockComplete(block, pendingSetId: viewModel.pendingSetId)) {
      return null;
    }
    return _PlanTargetRow(range: target.range, workingSets: target.workingSets);
  }

  /// Kopfzeile: Superset-Buchstabe, Name (aktiv groß in `titleLarge`),
  /// Haken-Quadrat einer vollständigen Übung und das Übungsmenü „…“. Der
  /// Name wächst höchstens 1,5-fach wie der Titel des Trainings, damit die
  /// Sätze bei großer Schrift früh ins Bild kommen.
  Widget _buildHeader(
    BuildContext context,
    GainerColors colors, {
    required bool active,
  }) {
    // Wie Haken und Tönung erst nach dem Abschluss der Eingabe (#816).
    final complete = isBlockComplete(
      block,
      pendingSetId: viewModel.pendingSetId,
    );
    final title = active
        ? GainerTypography.titleLarge
        : GainerTypography.titleMedium;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        if (supersetLabel case final letter?) ...[
          _SupersetLetter(letter),
          const SizedBox(width: GainerSpacing.xs),
        ],
        Expanded(
          child: Semantics(
            // Die aktive Übung ist die Überschrift der Jetzt-Karte.
            container: active,
            header: active,
            child: MediaQuery.withClampedTextScaling(
              maxScaleFactor: SetGrid.maxTextScale,
              child: Text(
                block.exerciseNameSnapshot,
                style: title.copyWith(color: colors.primaryText),
              ),
            ),
          ),
        ),
        if (complete)
          Padding(
            padding: const EdgeInsets.only(left: GainerSpacing.xs),
            child: Semantics(
              label: 'Übung vollständig',
              child: const TrainingDoneSquare(size: 20),
            ),
          ),
        const SizedBox(width: GainerSpacing.xs),
        GainerToolbarButton(
          icon: CupertinoIcons.ellipsis,
          semanticLabel: 'Übungsmenü',
          onPressed: () => _showBlockMenu(context),
        ),
      ],
    );
  }

  /// [values]: Vorwerte vom letzten Mal (Fußzeile „zuletzt …“) und die
  /// angezeigten Platzhalter (Vorschlag oder Vorwert) je Satz.
  Widget _buildSetRow(
    BuildContext context,
    int index,
    List<String> labels,
    ({List<LoggedSet?> previous, List<LoggedSet?> placeholders}) values,
  ) {
    final before = index < values.previous.length
        ? values.previous[index]
        : null;
    final shown = index < values.placeholders.length
        ? values.placeholders[index]
        : null;
    final set = block.sets[index];
    final blockId = block.workoutExerciseId;
    // Ein getippter Satz zeigt Haken und Tönung erst mit dem Abschluss der
    // Eingabe, im selben Moment wie Haptik und Ansage (#816).
    final recorded = countsAsRecorded(
      set,
      block.exerciseTypeSnapshot,
      pendingSetId: viewModel.pendingSetId,
    );
    final heartRate = viewModel.heartRateAnalysis?.forSet(set.setId);
    final row = SetRow(
      key: ValueKey(set.setId),
      loggedSet: set,
      label: labels[index],
      kind: block.exerciseTypeSnapshot,
      unit: viewModel.weightUnit,
      showRir: viewModel.showRir,
      focusOf: (field) => fieldFocus.node(set.setId, field),
      previous: before,
      placeholder: shown,
      // Getippt: Ein dadurch vollständiger Satz gilt erst mit dem
      // Verlassen des Feldes als erfasst.
      onChanged: (field, value) => _typeValue(set.setId, field, value),
      onInputSettled: () => viewModel.settleSet(set.setId),
      recorded: recorded,
      status: SetStatusActions(
        applyPrevious: _canApplyPrevious(set, shown)
            ? () => _applyPrevious(context, set.setId)
            : null,
        complete:
            viewModel.pendingSetId == set.setId &&
                isSetRecorded(set, block.exerciseTypeSnapshot)
            ? () => _complete(set.setId)
            : null,
        reopen:
            recorded &&
                _canReopen(set, [shown, before], block.exerciseTypeSnapshot)
            ? () => _reopen(context, set.setId)
            : null,
      ),
      onNotesTap: () => _editSetNotes(context, set),
      onStopwatch: viewModel.isActive && _measuresTime
          ? () => _openStopwatch(context, set.setId)
          : null,
      menuSections: _setMenu(context, index, labels[index]),
      current: set.setId == _currentSetId,
      checkGroup: 'sets-$blockId',
      onEditingChanged: onEditingChanged,
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: GainerSpacing.xs),
      // Immer derselbe Baum: Erscheint ein Hinweis, behält die Zeile Fokus
      // und Tastatur.
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          row,
          // Beendet mit Pulsreihe: Pulsangabe in eigener Zeile (#804).
          if (heartRate != null) SetHeartRateLine(value: heartRate),
          if (viewModel.isActive) _outlierHint(set.setId),
        ],
      ),
    );
  }

  /// Rückfrage unter einem auffälligen Satz (#1334); sonst leer.
  Widget _outlierHint(String setId) {
    final outlier = viewModel.openOutlierOf(setId);
    return SetOutlierHintSlot(
      key: ValueKey('set-outlier-slot-$setId'),
      outlier: outlier,
      unit: viewModel.weightUnit,
      failures: outlier == null ? 0 : viewModel.confirmFailuresOf(outlier),
      onCorrect: () => _correctOutlier(setId),
      onConfirm: () => viewModel.confirmOutlier(setId),
    );
  }

  /// Fokussiert das auffällige Feld und markiert seinen Wert, bei zwei
  /// auffälligen das Gewicht. Hat das Feld den Fokus schon, endet zuerst die
  /// Eingabe; ist der Wert danach üblich, bleibt es dabei.
  Future<void> _correctOutlier(String setId) async {
    SetField? unusualField() => switch (viewModel.openOutlierOf(setId)) {
      null => null,
      SetOutlier(usualWeightKg: _?) => SetField.weight,
      _ => SetField.repetitions,
    };
    var field = unusualField();
    if (field != null && fieldFocus.node(setId, field).hasFocus) {
      await endSetFieldInput();
      field = unusualField();
    }
    if (field != null) fieldFocus.select(setId, field);
  }

  bool get _measuresTime => setFieldsOf(
    block.exerciseTypeSnapshot,
    showRir: false,
  ).contains(SetField.duration);

  /// Übernimmt einen getippten Feldwert; `null` leert das Feld.
  void _typeValue(String setId, SetField field, num? value) {
    final blockId = block.workoutExerciseId;
    unawaited(switch (field) {
      SetField.weight => viewModel.setWeight(
        blockId,
        setId,
        value?.toDouble(),
        typing: true,
      ),
      SetField.repetitions => viewModel.setRepetitions(
        blockId,
        setId,
        value?.toInt(),
        typing: true,
      ),
      SetField.distance => viewModel.setDistance(
        blockId,
        setId,
        value?.toInt(),
        typing: true,
      ),
      SetField.duration => viewModel.setDuration(
        blockId,
        setId,
        value?.toInt(),
        typing: true,
      ),
      SetField.rir => viewModel.setRir(
        blockId,
        setId,
        value?.toDouble(),
        typing: true,
      ),
    });
  }

  /// Misst den Satz mit der Stoppuhr (#1189). Ziel ist die eingetragene, sonst
  /// die vorgeschlagene Dauer. Mit dem Start hat der Satz begonnen, also endet
  /// eine laufende Pause. Die übernommene Zeit gilt wie eine getippte.
  Future<void> _openStopwatch(BuildContext context, String setId) async {
    final settled = await _settledSet(setId);
    if (settled == null || !context.mounted) return;
    final timer = viewModel.activeWorkout.restTimer;
    if (timer != null && timer.workoutId == viewModel.workoutId) {
      unawaited(timer.close());
    }
    final seconds = await showSetStopwatchSheet(
      context,
      name: block.exerciseNameSnapshot,
      targetSeconds: withPreviousValues(
        settled.set,
        settled.previous,
      ).durationSeconds,
    );
    if (seconds == null) return;
    await viewModel.setDuration(block.workoutExerciseId, setId, seconds);
  }

  /// Nur wenn der angezeigte Platzhalter (Vorschlag oder Vorwert) ein leeres
  /// Feld füllen würde, ist das Satzlabel tippbar.
  static bool _canApplyPrevious(LoggedSet set, LoggedSet? previous) =>
      withPreviousValues(set, previous) != set;

  /// Ein erfasster Satz öffnet sich per Haken wieder, solange genau einer
  /// der [candidates] drinsteht, verglichen auf den gespeicherten kg-Werten,
  /// und weder RIR noch Notiz gesetzt sind. Kandidaten sind der angezeigte
  /// Platzhalter (Vorschlag oder Vorwert) und die Werte vom letzten Mal, die
  /// „Satz erledigt“ der Uhr übernimmt. Eigene Werte bleiben so geschützt.
  static bool _canReopen(
    LoggedSet set,
    List<LoggedSet?> candidates,
    ExerciseKind kind,
  ) {
    if (!isSetRecorded(set, kind) ||
        set.rir != null ||
        (set.notes?.trim().isNotEmpty ?? false)) {
      return false;
    }
    return candidates.any(
      (previous) => previous != null && set.values == previous.values,
    );
  }

  /// Hat ein Feld des Satzes den Fokus, wird es zuerst verlassen, damit sein
  /// Text gespeichert ist; sonst schriebe es beim späteren Verlassen seinen
  /// alten Stand über die Änderung. Die Tastatur bleibt danach zu. Liefert
  /// den aktuellen Satz mit seinem angezeigten Platzhalter und den Werten
  /// vom letzten Mal oder null, wenn es ihn nicht mehr
  /// gibt.
  Future<
    ({LoggedSet set, LoggedSet? previous, LoggedSet? lastTime, String label})?
  >
  _settledSet(String setId) async {
    if (fieldFocus.hasFocusIn(setId)) {
      FocusManager.instance.primaryFocus?.unfocus();
      await WidgetsBinding.instance.endOfFrame;
    }
    // [block] ist ein Stand von vor dem Verlassen; gelesen wird der aktuelle.
    for (final current
        in viewModel.workout?.exercises ?? const <WorkoutBlock>[]) {
      if (current.workoutExerciseId != block.workoutExerciseId) continue;
      final index = current.sets.indexWhere((set) => set.setId == setId);
      if (index < 0) return null;
      final previous =
          viewModel.placeholderValues[current.workoutExerciseId] ?? const [];
      final lastTime =
          viewModel.previousValues[current.workoutExerciseId] ?? const [];
      return (
        set: current.sets[index],
        previous: index < previous.length ? previous[index] : null,
        lastTime: index < lastTime.length ? lastTime[index] : null,
        label: setLabels(current.sets)[index],
      );
    }
    return null;
  }

  /// Hakt einen durch Tippen vollständigen Satz ab (#1137): Das Verlassen
  /// des Feldes speichert den Text und schließt die Eingabe ab, mit genau
  /// einer Rückmeldung. Hatte kein Feld mehr den Fokus, schließt
  /// [WorkoutViewModel.settleSet] sie direkt ab.
  Future<void> _complete(String setId) async {
    await _settledSet(setId);
    viewModel.settleSet(setId);
  }

  /// Bestätigt die Übernahme nur, wenn sie gespeichert ist. Macht sie den
  /// Satz vollständig, genügt die Ansage „Satz … erfasst“ des Screens.
  Future<void> _applyPrevious(BuildContext context, String setId) async {
    final settled = await _settledSet(setId);
    if (settled == null || !_canApplyPrevious(settled.set, settled.previous)) {
      return;
    }
    final type = block.exerciseTypeSnapshot;
    final wasRecorded = isSetRecorded(settled.set, type);
    final applied = await viewModel.applyPreviousValues(
      block.workoutExerciseId,
      setId,
    );
    if (!applied || !context.mounted) return;
    final now = await _settledSet(setId);
    if (!context.mounted) return;
    if (!wasRecorded && now != null && isSetRecorded(now.set, type)) return;
    await showGainerConfirmation(
      context,
      'Vorwert für Satz ${settled.label} übernommen',
      showHud: false,
    );
  }

  /// Öffnet einen versehentlich erfassten Satz wieder; die Vorwerte stehen
  /// danach wieder blass in den Feldern. Direkt nach dem Erfassen zählt der
  /// Tipp nicht, damit ein Doppeltipp den Satz nicht gleich wieder öffnet.
  Future<void> _reopen(BuildContext context, String setId) async {
    if (viewModel.wasJustRecorded(setId)) return;
    final settled = await _settledSet(setId);
    if (settled == null ||
        !_canReopen(settled.set, [
          settled.previous,
          settled.lastTime,
        ], block.exerciseTypeSnapshot)) {
      return;
    }
    final cleared = await viewModel.clearSetValues(
      block.workoutExerciseId,
      setId,
    );
    if (!cleared || !context.mounted) return;
    unawaited(GainerHaptics.selection());
    await gainerAnnounce(context, 'Satz ${settled.label} wieder offen');
  }

  Future<void> _showWarmupMenu(BuildContext context) async {
    final action = await showGainerActionSheet<_WarmupAction>(
      context: context,
      title: 'Aufwärmen',
      groups: const [
        [
          GainerSheetAction(
            label: 'Als Aufwärmsätze eintragen',
            icon: CupertinoIcons.flame,
            value: _WarmupAction.enter,
          ),
        ],
      ],
    );
    if (action == _WarmupAction.enter) {
      await viewModel.enterWarmupSets(block.workoutExerciseId);
    }
  }

  void _openStatistics(BuildContext context, ExerciseStatisticsTab tab) {
    openExerciseStatistics(
      context,
      repository: viewModel.repository,
      exerciseId: block.sourceExerciseId,
      initialTab: tab,
    );
  }

  /// Blockmenü als Sheet: Verschieben, Ersetzen und Löschen oben, darunter
  /// Notiz, Superset, Statistik und Gewichtseinheit.
  Future<void> _showBlockMenu(BuildContext context) async {
    final next = viewModel.blockAfter(block.workoutExerciseId);
    final unit = viewModel.weightUnit;
    final action = await showGainerActionSheet<_BlockAction>(
      context: context,
      title: block.exerciseNameSnapshot,
      quickActions: const [
        GainerSheetAction(
          label: 'Verschieben',
          icon: CupertinoIcons.arrow_up_arrow_down,
          value: _BlockAction.move,
        ),
        GainerSheetAction(
          label: 'Ersetzen',
          icon: CupertinoIcons.arrow_2_circlepath,
          value: _BlockAction.replace,
        ),
        GainerSheetAction(
          label: 'Löschen',
          icon: CupertinoIcons.trash,
          value: _BlockAction.delete,
          destructive: true,
        ),
      ],
      groups: _blockMenuGroups(next, unit),
    );
    if (!context.mounted) return;
    await _runBlockAction(context, action, unit);
  }

  List<List<GainerSheetAction<_BlockAction>>> _blockMenuGroups(
    WorkoutBlock? next,
    WeightUnit unit,
  ) {
    final inSuperset = block.supersetId != null;
    final connectedToNext = inSuperset && next?.supersetId == block.supersetId;
    return [
      [
        const GainerSheetAction(
          label: 'Übungsnotiz bearbeiten',
          icon: CupertinoIcons.doc_text,
          value: _BlockAction.note,
        ),
        if (viewModel.hasExercise(block.sourceExerciseId))
          GainerSheetAction(
            label: viewModel.isBaseExercise(block.sourceExerciseId)
                ? 'Übung anzeigen'
                : 'Übung bearbeiten',
            icon: CupertinoIcons.pencil,
            value: _BlockAction.editExercise,
          ),
        if (next != null && !connectedToNext)
          const GainerSheetAction(
            label: 'Mit nächster Übung verbinden',
            icon: CupertinoIcons.link,
            value: _BlockAction.connect,
          ),
        if (inSuperset)
          const GainerSheetAction(
            label: 'Aus Superset lösen',
            icon: CupertinoIcons.link_circle_fill,
            value: _BlockAction.detach,
          ),
      ],
      const [
        GainerSheetAction(
          label: 'Verlauf',
          icon: CupertinoIcons.clock,
          value: _BlockAction.history,
        ),
        GainerSheetAction(
          label: 'Graphen',
          icon: CupertinoIcons.chart_bar,
          value: _BlockAction.chart,
        ),
        GainerSheetAction(
          label: 'Persönliche Rekorde',
          icon: CupertinoIcons.rosette,
          value: _BlockAction.records,
        ),
      ],
      if (viewModel.personalData != null)
        [
          GainerSheetAction(
            label: 'Gewichtseinheit: ${unit.label}',
            icon: CupertinoIcons.person_crop_circle,
            value: _BlockAction.weightUnit,
            hint: 'Unter „Persönliche Daten“ ändern',
          ),
        ],
    ];
  }

  Future<void> _runBlockAction(
    BuildContext context,
    _BlockAction? action,
    WeightUnit unit,
  ) async {
    final blockId = block.workoutExerciseId;
    switch (action) {
      case _BlockAction.move:
        final ids = await showReorderBlocksSheet(
          context,
          blocks: viewModel.workout?.exercises ?? const [],
        );
        if (ids != null) await viewModel.arrangeBlocks(ids);
      case _BlockAction.replace:
        await _replaceExercise(context);
      case _BlockAction.delete:
        await _confirmDelete(context);
      case _BlockAction.note:
        await _editBlockNotes(context);
      case _BlockAction.editExercise:
        final exerciseId = block.sourceExerciseId;
        final changed = await openExerciseEditorById(
          context,
          repository: viewModel.repository,
          exerciseId: exerciseId,
        );
        if (changed != null) {
          await viewModel.refreshExercises(
            exerciseId,
            mergedInto: changed.mergedInto,
          );
        }
      case _BlockAction.connect:
        await viewModel.connectWithNextBlock(blockId);
      case _BlockAction.detach:
        await viewModel.detachFromSuperset(blockId);
      case _BlockAction.history:
        _openStatistics(context, ExerciseStatisticsTab.history);
      case _BlockAction.chart:
        _openStatistics(context, ExerciseStatisticsTab.chart);
      case _BlockAction.records:
        _openStatistics(context, ExerciseStatisticsTab.records);
      case _BlockAction.weightUnit:
        if (viewModel.personalData case final personalData?) {
          await openPersonalData(context, personalData, rootNavigator: true);
        }
      case null:
    }
  }

  /// Notiz der Übung nur für dieses Training. Öffnen lässt sie sich über
  /// die Zeilenaktion „Übungsnotiz“, die Notiz unter dem Namen und das
  /// Übungsmenü; die Stammnotiz aus dem Katalog bleibt lesend.
  Future<void> _editBlockNotes(BuildContext context) async {
    final text = await showWorkoutTextSheet(
      context: context,
      title: 'Notiz zur Übung',
      initialText: block.notes ?? '',
      placeholder: 'Notiz nur für dieses Training',
      multiline: true,
    );
    if (text != null) {
      await viewModel.setBlockNotes(block.workoutExerciseId, text);
    }
  }

  /// Ersetzt die Übung durch eine einzelne Auswahl ohne Supersatz. Die
  /// Auswahl bietet die Übung selbst nicht an und zeigt passende Alternativen
  /// zuerst. Erfasste Werte bleiben.
  Future<void> _replaceExercise(BuildContext context) async {
    final result = await showExercisePicker(
      context,
      repository: viewModel.repository,
      allowSuperset: false,
      // Der Kopf nennt, was ersetzt wird.
      title: '${block.exerciseNameSnapshot} ersetzen',
      excludedExerciseId: block.sourceExerciseId,
      replacingExerciseId: block.sourceExerciseId,
    );
    if (result == null || result.exercises.isEmpty || !context.mounted) return;
    final exercise = result.exercises.first;
    final replaced = await viewModel.replaceExercise(
      block.workoutExerciseId,
      exercise,
    );
    if (!replaced || !context.mounted) return;
    await showGainerConfirmation(context, 'Ersetzt durch ${exercise.name}');
  }

  Future<void> _confirmDelete(BuildContext context) async {
    final confirmed = await showGainerStackedDialog<bool>(
      context: context,
      title: 'Übung entfernen?',
      message:
          '„${block.exerciseNameSnapshot}“ und seine Sätze werden aus diesem Training entfernt.',
      actions: const [
        GainerDialogAction(label: 'Löschen', value: true, destructive: true),
        GainerDialogAction(label: 'Abbrechen', value: false),
      ],
    );
    if (confirmed != true) return;
    await viewModel.removeBlock(block.workoutExerciseId);
  }

  /// Satzmenü als Pull-down: Duplizieren und Verschieben, die Satzart mit
  /// Haken an der aktuellen, die Notiz und „Entfernen“ rot am Ende.
  List<List<GainerMenuItem>> _setMenu(
    BuildContext context,
    int index,
    String label,
  ) {
    final set = block.sets[index];
    final last = block.sets.length - 1;
    final blockId = block.workoutExerciseId;
    return [
      [
        GainerMenuItem(
          label: 'Duplizieren',
          icon: CupertinoIcons.doc_on_doc,
          onPressed: () => viewModel.duplicateSet(blockId, set.setId),
        ),
        if (index > 0)
          GainerMenuItem(
            label: 'Nach oben',
            icon: CupertinoIcons.arrow_up,
            onPressed: () => viewModel.moveSet(blockId, set.setId, -1),
          ),
        if (index < last)
          GainerMenuItem(
            label: 'Nach unten',
            icon: CupertinoIcons.arrow_down,
            onPressed: () => viewModel.moveSet(blockId, set.setId, 1),
          ),
      ],
      [
        for (final type in SetType.values)
          GainerMenuItem(
            label: _setTypeLabel(type),
            // Die aktuelle Satzart trägt einen Haken statt ihres Symbols.
            icon: type == set.setType
                ? CupertinoIcons.checkmark_alt
                : _setTypeIcon(type),
            subtitle: type == set.setType ? 'Aktuell' : null,
            onPressed: type == set.setType
                ? () {}
                : () => viewModel.setSetType(blockId, set.setId, type),
          ),
      ],
      [
        // Eindeutig neben der Übungsnotiz: Die Notiz gilt nur diesem Satz.
        GainerMenuItem(
          key: const ValueKey('set-menu-note'),
          label: setNoteTitle,
          icon: CupertinoIcons.text_bubble,
          onPressed: () => _editSetNotes(context, set),
        ),
      ],
      [
        GainerMenuItem(
          label: 'Entfernen',
          icon: CupertinoIcons.trash,
          destructive: true,
          onPressed: () => _removeSet(context, set, label),
        ),
      ],
    ];
  }

  /// Ein Satz mit Werten oder Notiz wird erst nach Rückfrage entfernt; ein
  /// leerer Satz sofort. Bestätigt wird nur ein gespeichertes Entfernen.
  Future<void> _removeSet(
    BuildContext context,
    LoggedSet set,
    String label,
  ) async {
    final hasContent =
        set.weightKg != null ||
        set.repetitions != null ||
        set.durationSeconds != null ||
        set.distanceMeters != null ||
        set.rir != null ||
        (set.notes?.trim().isNotEmpty ?? false);
    if (hasContent) {
      final confirmed = await confirmGainerDelete(
        context,
        title: 'Satz $label entfernen?',
        message: 'Die eingetragenen Werte dieses Satzes gehen verloren.',
        deleteLabel: 'Entfernen',
      );
      if (!confirmed || !context.mounted) return;
    }
    final removed = await viewModel.removeSet(
      block.workoutExerciseId,
      set.setId,
    );
    if (!removed || !context.mounted) return;
    await showGainerConfirmation(
      context,
      'Satz $label entfernt',
      kind: GainerConfirmationKind.deleted,
    );
  }

  Future<void> _editSetNotes(BuildContext context, LoggedSet set) async {
    final text = await showWorkoutTextSheet(
      context: context,
      title: setNoteTitle,
      initialText: set.notes ?? '',
      placeholder: setNoteTitle,
      multiline: true,
    );
    if (text != null) {
      await viewModel.setSetNotes(block.workoutExerciseId, set.setId, text);
    }
  }
}

String _setTypeLabel(SetType type) => switch (type) {
  SetType.normal => 'Normaler Satz',
  SetType.warmup => 'Aufwärmsatz',
  SetType.dropset => 'Dropsatz',
};

IconData _setTypeIcon(SetType type) => switch (type) {
  SetType.normal => CupertinoIcons.circle,
  SetType.warmup => CupertinoIcons.flame,
  SetType.dropset => CupertinoIcons.arrow_down_circle,
};

/// Buchstabe im Superset als Umkehrung im Quadrat (Radius 6).
class _SupersetLetter extends StatelessWidget {
  const _SupersetLetter(this.letter);

  final String letter;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    return Container(
      width: GainerSizes.setLabel,
      height: GainerSizes.setLabel,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: colors.accent,
        borderRadius: BorderRadius.circular(GainerRadii.setLabel),
      ),
      child: Text(
        letter,
        style: GainerTypography.label.copyWith(
          color: colors.onAccent,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

/// Kicker „SATZ 3 VON 4“ direkt über dem Namen der aktiven Übung (R5 D.3):
/// in Mitternacht farbig. Eigenes Element für VoiceOver, nicht mit den
/// Sätzen verschmolzen.
class _CurrentSetKicker extends StatelessWidget {
  const _CurrentSetKicker({required this.position, required this.count});

  final int position;
  final int count;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: GainerSpacing.xxs),
      child: Semantics(
        container: true,
        child: GainerKennung('Satz $position von $count', kicker: true),
      ),
    );
  }
}

/// Übungskarte als Panel. Aktiv ist sie die Jetzt-Karte (R5 D.5, C.5):
/// Panelfläche mit 1,5-pt-Kante in Textfarbe statt Farbe, darunter der Glow
/// (nur Mitternacht dunkel), der auf die Rundung geschnitten unter dem
/// Inhalt liegt. Inaktiv sieht sie aus wie eine [GainerCard].
///
/// Kante und Glow schalten über Eigenschaften, der Baum bleibt gleich
/// (#816).
class _ExercisePanel extends StatelessWidget {
  const _ExercisePanel({
    required this.active,
    required this.glow,
    required this.child,
  });

  final bool active;
  final bool glow;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    return DecoratedBox(
      position: DecorationPosition.foreground,
      decoration: active
          ? BoxDecoration(
              borderRadius: _panelRadius,
              border: Border.all(color: colors.primaryText, width: 1.5),
            )
          : const BoxDecoration(),
      child: GainerCard(
        padding: EdgeInsets.zero,
        child: GainerGlow(
          enabled: glow,
          child: Padding(padding: GainerSpacing.panelPadding, child: child),
        ),
      ),
    );
  }
}

const _panelRadius = BorderRadius.all(Radius.circular(GainerRadii.panel));

/// Notiz der Übung für dieses Training unter dem Namen; ein Tipp öffnet sie
/// zum Bearbeiten.
class _BlockNote extends StatelessWidget {
  const _BlockNote({required this.notes, required this.onTap});

  final String notes;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    return GainerPressable(
      onTap: onTap,
      semanticLabel: 'Notiz zur Übung: $notes',
      effect: GainerPressEffect.dim,
      minSize: 32,
      child: Padding(
        padding: const EdgeInsets.only(top: GainerSpacing.xxs),
        child: Align(
          alignment: AlignmentDirectional.centerStart,
          child: Text(
            notes,
            style: GainerTypography.label.copyWith(color: colors.primaryText),
          ),
        ),
      ),
    );
  }
}

/// Zeilenaktionen am Ende der Übungskarte: „Satz hinzufügen“ und daneben
/// gleichrangig „Übungsnotiz“ (Sprechblase), beide leise in 500. Der Name
/// grenzt sie von „Notiz zum Satz“ am aktuellen Satz ab. Passen sie nicht
/// nebeneinander (320 pt, große Schrift), steht „Übungsnotiz“ darunter.
class _BlockActions extends StatelessWidget {
  const _BlockActions({
    required this.blockId,
    required this.onAddSet,
    required this.onNote,
  });

  final String blockId;
  final VoidCallback onAddSet;
  final VoidCallback onNote;

  @override
  Widget build(BuildContext context) {
    // Jede Aktion so breit wie ihr Inhalt; sonst füllt die erste die Zeile
    // und die Leiste stapelt immer.
    return OverflowBar(
      spacing: GainerSpacing.l,
      children: [
        IntrinsicWidth(
          child: GainerTextAction(
            label: 'Satz hinzufügen',
            glyph: CupertinoIcons.add,
            onPressed: onAddSet,
          ),
        ),
        IntrinsicWidth(
          child: GainerTextAction(
            key: ValueKey('workout-block-note-$blockId'),
            label: 'Übungsnotiz',
            glyph: CupertinoIcons.text_bubble,
            onPressed: onNote,
          ),
        ),
      ],
    );
  }
}

/// „Ziel 3 × 8–10“ unter dem Übungsnamen; ohne Arbeitssätze im Plan „Ziel
/// 8–10 Wdh.“.
class _PlanTargetRow extends StatelessWidget {
  const _PlanTargetRow({required this.range, required this.workingSets});

  final RepetitionRange range;
  final int workingSets;

  @override
  Widget build(BuildContext context) {
    final repetitions = range.low == range.high
        ? '${range.low}'
        : '${range.low}–${range.high}';
    final spoken = spokenRepetitionRange(range);
    return Semantics(
      key: const ValueKey('plan-target'),
      container: true,
      label: workingSets > 0 ? 'Ziel $workingSets mal $spoken' : 'Ziel $spoken',
      excludeSemantics: true,
      // Wächst wie die Hinweiszeile höchstens 1,5-fach, bricht aber um.
      child: Padding(
        padding: const EdgeInsets.only(top: GainerSpacing.xxs),
        child: Text(
          workingSets > 0
              ? 'Ziel $workingSets × $repetitions'
              : 'Ziel ${repetitionRangeLabel(range)}',
          textScaler: MediaQuery.textScalerOf(context)
              .clamp(maxScaleFactor: 1.5),
          style: GainerTypography.meta.copyWith(
            color: GainerDesign.colorsOf(context).secondaryText,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ),
    );
  }
}

/// Hinweiszeile zum Vorschlag der Trainingsanalyse (#897): „Vorschlag:
/// 92,5 kg × 6“ fett, dahinter „ · “ und die Begründung; ohne Wert nur die
/// Begründung. Gestaltet wie der Aufwärmhinweis, aber nicht tippbar. Bricht
/// bei großer Schrift um und wird nie gekürzt; VoiceOver liest sie als ein
/// Element.
class _SuggestionHintRow extends StatelessWidget {
  const _SuggestionHintRow({required this.hint});

  final SuggestionHint hint;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final style = GainerTypography.meta.copyWith(
      color: colors.secondaryText,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    final value = hint.value;
    return Semantics(
      key: const ValueKey('suggestion-hint'),
      container: true,
      label: hint.semanticsLabel,
      excludeSemantics: true,
      // Wächst wie die Satzzeilen höchstens 1,5-fach, bricht aber um.
      child: Padding(
        padding: const EdgeInsets.only(bottom: GainerSpacing.xs),
        child: Text.rich(
          textScaler: MediaQuery.textScalerOf(context)
              .clamp(maxScaleFactor: 1.5),
          TextSpan(
            style: style,
            children: [
              if (value != null) ...[
                TextSpan(
                  text: value,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                const TextSpan(text: ' · '),
              ],
              TextSpan(text: hint.reason),
            ],
          ),
        ),
      ),
    );
  }
}

/// Aufwärmhinweis über den Satzzeilen in `meta` mit Flammen-Symbol; ein Tipp
/// bietet das Eintragen an. Bei großer Schrift (ab
/// [WorkoutBlockCard.compactTextScale]) steht er einzeilig, wächst höchstens
/// 1,5-fach wie die Satzzeilen und wird gekürzt: zuerst die wiederholte
/// Einheit („Aufwärmen 47,5 · 75 kg“), dann das Wort („47,5 · 75 kg“), erst
/// danach mit Auslassungszeichen. VoiceOver hört immer den ganzen Hinweis.
class _WarmupHintRow extends StatelessWidget {
  const _WarmupHintRow({
    required this.targets,
    required this.unit,
    required this.showRepetitions,
    required this.onTap,
  });

  final List<WarmupTarget> targets;
  final WeightUnit unit;
  final bool showRepetitions;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final full = formatWarmupHint(
      targets,
      unit,
      showRepetitions: showRepetitions,
    );
    final compact =
        MediaQuery.textScalerOf(context).scale(1) >=
        WorkoutBlockCard.compactTextScale;
    return GainerPressable(
      onTap: onTap,
      semanticLabel: 'Aufwärmhinweis: $full',
      effect: GainerPressEffect.dim,
      child: Padding(
        padding: EdgeInsets.only(
          bottom: compact ? GainerSpacing.xs : GainerSpacing.s,
        ),
        child: compact
            ? MediaQuery.withClampedTextScaling(
                maxScaleFactor: SetGrid.maxTextScale,
                child: LayoutBuilder(
                  builder: (context, constraints) =>
                      _line(context, _shortest(context, constraints.maxWidth)),
                ),
              )
            : _line(context, (text: full, single: false)),
      ),
    );
  }

  /// Flamme und Text; einzeilig, sobald der Text gekürzt ist.
  Widget _line(BuildContext context, ({String text, bool single}) hint) {
    final colors = GainerDesign.colorsOf(context);
    return Row(
      children: [
        Icon(
          CupertinoIcons.flame,
          size: GainerDesign.glyph(context, _flameSize),
          color: colors.secondaryText,
        ),
        const SizedBox(width: GainerSpacing.xxs),
        Expanded(
          child: Text(
            hint.text,
            maxLines: hint.single ? 1 : null,
            overflow: hint.single ? TextOverflow.ellipsis : null,
            style: _style(colors),
          ),
        ),
      ],
    );
  }

  /// Der längste Hinweis, der in [width] in eine Zeile passt; sonst der
  /// kürzeste mit Auslassungszeichen.
  ({String text, bool single}) _shortest(BuildContext context, double width) {
    final available =
        width - GainerDesign.glyph(context, _flameSize) - GainerSpacing.xxs;
    final weights = _warmupWeights(
      targets,
      unit,
      showRepetitions: showRepetitions,
    );
    final candidates = ['Aufwärmen $weights', weights];
    final style = _style(GainerDesign.colorsOf(context));
    final scaler = MediaQuery.textScalerOf(context);
    for (final candidate in candidates) {
      final painter = TextPainter(
        text: TextSpan(text: candidate, style: style),
        textScaler: scaler,
        textDirection: TextDirection.ltr,
        maxLines: 1,
      )..layout();
      final fits = painter.width <= available;
      painter.dispose();
      if (fits) return (text: candidate, single: true);
    }
    return (text: candidates.last, single: true);
  }

  static TextStyle _style(GainerColors colors) =>
      GainerTypography.meta.copyWith(
        color: colors.secondaryText,
        fontFeatures: const [FontFeature.tabularFigures()],
      );

  static const double _flameSize = 15;
}

/// Gewichte der Aufwärmstufen knapp: ohne Wiederholungen die Einheit nur
/// einmal am Ende („47,5 · 75 kg“), mit Wiederholungen je Stufe
/// („47,5 kg × 8 · 75 kg × 3“).
String _warmupWeights(
  List<WarmupTarget> targets,
  WeightUnit unit, {
  required bool showRepetitions,
}) {
  final withRepetitions =
      showRepetitions && targets.any((target) => target.repetitions != null);
  if (!withRepetitions) {
    final weights = [
      for (final target in targets) formatWeight(target.weightKg, unit),
    ];
    return '${weights.join(' · ')} ${unit.label}';
  }
  return formatWarmupHint(
    targets,
    unit,
    showRepetitions: true,
  ).replaceFirst('Aufwärmen ', '');
}
