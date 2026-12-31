import 'dart:async';

import 'package:flutter/cupertino.dart';

import '../../../data/repositories/training/training_log_repository.dart';
import '../../../domain/models/timer/rest_timer_state.dart';
import '../../../domain/models/training/cardio_block.dart';
import '../../../domain/models/training/previous_values.dart';
import '../../../domain/models/training/timed_sets.dart';
import '../../../domain/models/training/workout_input.dart';
import '../../../domain/models/training/workout_model.dart';
import '../../../domain/models/training/workout_rules.dart';
import '../../core/components/components.dart';
import '../../core/german_date_time.dart';
import '../../core/navigation/single_instance_route.dart';
import '../../core/theme.dart';
import '../profile/personal_data_screen.dart';
import '../sharing/share_link_sheet.dart';
import 'active_workout_controller.dart';
import 'cardio_block_card.dart';
import 'completed_block_card.dart';
import 'exercise_picker_sheet.dart';
import 'mobility_block_card.dart';
import 'reorder_blocks_sheet.dart';
import 'repeat_workout_sheet.dart';
import 'rest_kind_quick_start_bar.dart';
import 'rest_timer_bar.dart';
import 'rest_timer_controller.dart';
import 'rest_timer_format.dart';
import 'rest_timer_sheet.dart';
import 'save_workout_as_plan.dart';
import 'set_outlier_hint.dart';
import 'set_row.dart';
import 'warmup_settings_sheet.dart';
import 'workout_block_card.dart';
import 'workout_elapsed_text.dart';
import 'workout_heart_rate_section.dart';
import 'workout_heart_rate_text.dart';
import 'workout_menu_sheet.dart';
import 'workout_metadata_card.dart';
import 'workout_summary_screen.dart';
import 'workout_text_sheet.dart';
import 'workout_view_model.dart';

/// Öffnet ein Training als Vollbild-Modal über der Shell.
Future<void> openWorkoutScreen(
  BuildContext context, {
  required TrainingLogRepository repository,
  required ActiveWorkoutController activeWorkout,
  required String workoutId,
}) {
  // Ist das Training schon offen, kommt es nach vorn statt doppelt.
  return pushSingleInstance(
    context,
    key: 'workout:$workoutId',
    builder: (_) => WorkoutScreen(
      repository: repository,
      activeWorkout: activeWorkout,
      workoutId: workoutId,
    ),
  );
}

/// Trainingsscreen. Aktive Trainings lassen sich minimieren oder beenden,
/// historische Trainings nur schließen.
class WorkoutScreen extends StatefulWidget {
  const WorkoutScreen({
    required this.repository,
    required this.activeWorkout,
    required this.workoutId,
    super.key,
  });

  final TrainingLogRepository repository;
  final ActiveWorkoutController activeWorkout;
  final String workoutId;

  @override
  State<WorkoutScreen> createState() => _WorkoutScreenState();
}

/// Antwort im Fehlwerte-Dialog beim Beenden.
enum _FinishChoice { previousValues, anyway, continueTraining }

class _WorkoutScreenState extends State<WorkoutScreen>
    with WidgetsBindingObserver {
  late final WorkoutViewModel _viewModel;

  /// Zahl der Zahlenfelder mit Fokus; die Leiste über der Tastatur hängt daran.
  int _numericFocusCount = 0;
  final ValueNotifier<bool> _editingNumber = ValueNotifier(false);
  final SetFieldFocus _fieldFocus = SetFieldFocus();

  /// Liste des Trainings. Ihre Position merkt sich [ActiveWorkoutController],
  /// denn Minimieren verwirft diesen Screen.
  final ScrollController _scroll = ScrollController();

  /// Je Übungsgruppe (Einzelübung oder Superset) ein Schlüssel, um beim
  /// Öffnen zur ersten unvollständigen Übung zu springen.
  final Map<int, GlobalKey> _groupKeys = {};

  /// Hat der Nutzer selbst gescrollt, rührt das Öffnen die Position nicht an.
  bool _userScrolled = false;

  /// Je Übung ein Schlüssel, um sie beim Zuklappen darüber an ihrer Stelle
  /// zu halten.
  final Map<String, GlobalKey> _blockKeys = {};

  /// Erledigte Übungen, die trotzdem offen stehen: die, in der zuletzt
  /// gearbeitet wurde, und aufgetippte. Alle anderen erledigten Übungen eines
  /// laufenden Trainings sind zu einer Zeile zusammengeklappt. Eine Übung
  /// klappt so nie im Moment ihres letzten Hakens zu, sondern erst, wenn in
  /// einer anderen gearbeitet wird oder das Training wieder geöffnet wird.
  final Set<String> _keptOpen = {};

  /// Seit der letzten Pause ist ein Satz erfasst: „Pause starten“ ist dann
  /// die Aktion des Moments, gefüllt und auch über der Zahlenleiste.
  final ValueNotifier<bool> _restSuggested = ValueNotifier(false);

  /// Pausentimer, auf dessen Phasenwechsel der Screen hört.
  RestTimerController? _observedTimer;
  RestTimerPhase? _observedPhase;

  @override
  void initState() {
    super.initState();
    _viewModel = WorkoutViewModel(
      repository: widget.repository,
      activeWorkout: widget.activeWorkout,
      workoutId: widget.workoutId,
      setConfirmations: widget.activeWorkout.setConfirmations,
    );
    _viewModel.addListener(_keepHintedOpen);
    _viewModel.onSetRecorded = _onSetRecorded;
    _viewModel.onBlockEdited = _onBlockEdited;
    // Minimieren verwirft den Screen; der Vorschlag gilt danach weiter.
    _restSuggested.value = widget.activeWorkout.restSuggestedFor(
      widget.workoutId,
    );
    _restSuggested.addListener(
      () => widget.activeWorkout.rememberRestSuggested(
        widget.workoutId,
        _restSuggested.value,
      ),
    );
    WidgetsBinding.instance.addObserver(this);
    _scroll.addListener(_rememberOffset);
    _load().then((_) => _restorePosition());
  }

  /// Einziger Weg, das Training für diesen Screen zu lesen: beim Öffnen, bei
  /// „Erneut laden“ und nach „Training fortsetzen“.
  Future<void> _load() => _viewModel.loadForScreen(_attachScreenLink);

  /// Befehle der Apple Watch für dieses Training.
  late final WorkoutScreenLink _screenLink = WorkoutScreenLink(
    workoutId: widget.workoutId,
    applyPreviousValues: (blockId, setId) =>
        _viewModel.applyPreviousValues(blockId, setId, lastTime: true),
    applySetValues: _viewModel.applySetValues,
    finish: _finishFromWatch,
  );

  /// „Beenden“ der Uhr. Schließt die App den Fehlwerte-Dialog ohne Wahl, etwa
  /// beim Nach-vorn-Holen nach der Rückkehr aus dem Hintergrund, bleibt die
  /// Anfrage vorgemerkt und der Dialog erscheint erneut.
  Future<void> _finishFromWatch() => _finish(repeatIfDismissed: true);

  /// Nach dem Laden für Befehle der Uhr anmelden. Wartet „Beenden“ der Uhr,
  /// fragt der Screen jetzt wie beim Tipp auf „Beenden“.
  void _attachScreenLink() {
    if (!mounted || !(_viewModel.workout?.isActive ?? false)) return;
    widget.activeWorkout.attachScreen(_screenLink);
    if (widget.activeWorkout.takeFinishRequest(widget.workoutId)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) unawaited(_finishFromWatch());
      });
    }
  }

  /// Merkt die Position laufend: Beim Verwerfen des Screens hängt die Liste
  /// schon nicht mehr am Controller.
  void _rememberOffset() {
    if (!_hasSingleList || !(_viewModel.workout?.isActive ?? false)) return;
    widget.activeWorkout.rememberScrollOffset(widget.workoutId, _scroll.offset);
  }

  /// Nur die Liste hängt am Controller. Ein offenes Satzmenü scrollt über
  /// denselben primären Controller; dann bliebe offen, welche Position gilt.
  bool get _hasSingleList => _scroll.positions.length == 1;

  bool _restoreCancelled() =>
      !mounted || _userScrolled || _numericFocusCount > 0 || !_hasSingleList;

  /// Beim Öffnen eines laufenden Trainings steht die Liste wieder dort, wo
  /// sie beim Minimieren war. Ohne gemerkte Position (Kaltstart, Öffnen über
  /// die Live Activity) springt sie zur ersten unvollständigen Übung, sofern
  /// schon ein Satz erfasst ist. Ebenso, wenn beim Öffnen eine erledigte
  /// Übung zuklappt, die beim Verlassen noch offen stand: Die gemerkte
  /// Position gehört dann zu einer anderen Anordnung. Ein frischer Start, ein
  /// beendetes Training und jede eigene Bewegung oder Eingabe bleiben
  /// unberührt.
  Future<void> _restorePosition() async {
    final workout = _viewModel.workout;
    if (!mounted || workout == null || !workout.isActive) return;
    // Erst nach dem Frame mit allen Zusatzdaten (Vorwerte, Hinweise) messen.
    await WidgetsBinding.instance.endOfFrame;
    final saved = widget.activeWorkout.scrollOffsetFor(workout.workoutId);
    final openAtLeave = widget.activeWorkout.openCompleteBlocksFor(
      workout.workoutId,
    );
    final layoutChanged = workout.exercises.any(
      (block) =>
          openAtLeave.contains(block.workoutExerciseId) &&
          _isCollapsed(workout, block),
    );
    if (saved != null && !layoutChanged) {
      await _jumpTo(saved);
    } else {
      await _revealFirstOpenGroup(workout);
    }
  }

  /// Die Liste baut Kinder erst nahe dem Bild; ihre Länge wächst daher beim
  /// Springen. Gesprungen wird, bis die Position erreicht ist oder die Liste
  /// nicht länger wird.
  Future<void> _jumpTo(double offset) async {
    for (var attempt = 0; attempt < 30; attempt++) {
      if (_restoreCancelled()) return;
      final position = _scroll.position;
      final target = offset.clamp(0.0, position.maxScrollExtent);
      _scroll.jumpTo(target);
      if (target >= offset) return;
      final extent = position.maxScrollExtent;
      await WidgetsBinding.instance.endOfFrame;
      if (!_hasSingleList || _scroll.position.maxScrollExtent <= extent) {
        return;
      }
    }
  }

  /// Springt zur Gruppe der ersten unvollständigen Übung, wie die Live
  /// Activity sie nennt. Liegt sie außerhalb des Bildes, ist sie noch nicht
  /// gebaut: Erst seitenweise vorspringen, bis sie existiert, dann sie mit
  /// etwas Abstand oben ins Bild holen.
  Future<void> _revealFirstOpenGroup(Workout workout) async {
    final blocks = workout.exercises;
    final anyRecorded = blocks.any(
      (block) => block.sets.any(
        (set) => isSetRecorded(set, block.exerciseTypeSnapshot),
      ),
    );
    final open = blocks.indexWhere((block) => !isBlockComplete(block));
    if (!anyRecorded || open < 0) return;
    final groups = supersetGroups(blocks);
    final group = groups.indexWhere(
      (group) => group.blockIndexes.contains(open),
    );
    if (group < 0) return;
    for (var attempt = 0; attempt < 30; attempt++) {
      if (_restoreCancelled()) return;
      final target = _groupKeys[group]?.currentContext;
      if (target != null && target.mounted) {
        await Scrollable.ensureVisible(target, alignment: 0.1);
        return;
      }
      final position = _scroll.position;
      if (position.pixels >= position.maxScrollExtent) return;
      _scroll.jumpTo(
        (position.pixels + position.viewportDimension).clamp(
          0.0,
          position.maxScrollExtent,
        ),
      );
      await WidgetsBinding.instance.endOfFrame;
    }
  }

  /// Ein Satz ist erfasst: spürbar und für VoiceOver angesagt. Sichtbar
  /// wird er über den gefüllten Satzkreis. Schließt eine laufende Eingabe
  /// erst nach dem Abbau des Screens ab, bleibt nur der Vorschlag „Pause
  /// starten“ für das Wiederöffnen.
  void _onSetRecorded(String blockId, String setId) {
    if (!mounted) {
      widget.activeWorkout.rememberRestSuggested(widget.workoutId, true);
      return;
    }
    _restSuggested.value = true;
    final blocks = _viewModel.workout?.exercises ?? const <WorkoutBlock>[];
    for (final block in blocks) {
      if (block.workoutExerciseId != blockId) continue;
      final index = block.sets.indexWhere((set) => set.setId == setId);
      if (index < 0) return;
      final label = setLabels(block.sets)[index];
      showGainerConfirmation(
        context,
        [
          '${block.exerciseNameSnapshot}: Satz $label erfasst',
          if (_viewModel.openOutlierOf(setId) case final outlier?)
            spokenUsualValues(outlier, _viewModel.weightUnit),
        ].join('. '),
        showHud: false,
      );
      return;
    }
  }

  /// Zuletzt gemeldeter Lebenszustand. Entsteht der Screen im Hintergrund
  /// (Kaltstart über die Live Activity), zählt der erste Wechsel nicht als
  /// Verlassen.
  AppLifecycleState _lifecycleState =
      WidgetsBinding.instance.lifecycleState ?? AppLifecycleState.resumed;

  /// Ob beim Verlassen der App (Sperren, App-Wechsel) eine Tastatur offen war.
  bool _keyboardOpenOnLeave = false;

  /// Kehrt die App zurück, ohne dass vorher eine Tastatur sichtbar war, hat kein
  /// Feld den Fokus; sonst öffnet iOS die Tastatur ungefragt.
  ///
  /// Ob die Tastatur offen war, zählt beim Verlassen: Beim Zurückkehren meldet
  /// iOS sie erst nach `resumed` wieder. Würde der Fokus dann genommen, blendete
  /// iOS die Tastatur trotzdem ein, aber ohne Feld, das sie wieder schließen kann.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final previous = _lifecycleState;
    _lifecycleState = state;
    if (!mounted) return;
    // Im Hintergrund ist eine laufende Eingabe abgeschlossen (#816); das Feld
    // behält dabei den Fokus.
    if (state == AppLifecycleState.hidden ||
        state == AppLifecycleState.paused) {
      _viewModel.settlePending();
    }
    if (previous == AppLifecycleState.resumed &&
        state != AppLifecycleState.resumed) {
      _keyboardOpenOnLeave = View.of(context).viewInsets.bottom > 0;
      return;
    }
    if (state != AppLifecycleState.resumed) return;
    if (!_keyboardOpenOnLeave && View.of(context).viewInsets.bottom <= 0) {
      _unfocus();
    }
  }

  /// Hört auf den Pausentimer des Trainings; er entsteht erst nach dem
  /// Laden und kann wechseln.
  void _observeTimer(RestTimerController? timer) {
    if (identical(timer, _observedTimer)) return;
    _observedTimer?.removeListener(_onTimerChanged);
    _observedTimer = timer;
    _observedPhase = timer?.phase;
    timer?.addListener(_onTimerChanged);
  }

  /// Beginnt eine neue Pause, ist der Vorschlag eingelöst. Fortsetzen nach
  /// dem Anhalten und das Ticken zählen nicht.
  void _onTimerChanged() {
    final phase = _observedTimer?.phase;
    final previous = _observedPhase;
    _observedPhase = phase;
    if (phase == RestTimerPhase.running &&
        previous != RestTimerPhase.running &&
        previous != RestTimerPhase.paused) {
      _restSuggested.value = false;
    }
  }

  /// Eine Änderung in einer Übung: Erledigte Übungen, die noch offen
  /// standen, klappen zu. Die bearbeitete Übung bleibt dabei an ihrer Stelle
  /// im Bild, auch wenn darüber etwas kürzer wird.
  void _onBlockEdited(String blockId) {
    final workout = _viewModel.workout;
    if (!mounted || workout == null || !workout.isActive) return;
    final collapsing = workout.exercises.where(
      (block) =>
          block.workoutExerciseId != blockId &&
          _keptOpen.contains(block.workoutExerciseId) &&
          isBlockComplete(block) &&
          !_viewModel.hasOpenOutlier(block),
    );
    if (collapsing.isEmpty) {
      _keepOnlyOpen(blockId);
      return;
    }
    // Ein Feld mit Fokus verschwände beim Zuklappen, ohne den Fokus
    // abzugeben: Die Zahlenleiste bliebe stehen, ein halb getippter Wert ginge
    // verloren. Erst gibt das Feld den Fokus ab und speichert seinen Wert,
    // dann klappt die Übung zu. Die Fokusänderung gilt erst im nächsten
    // Microtask.
    if (collapsing.any(_hasFieldFocus)) {
      _unfocus();
      scheduleMicrotask(() => _onBlockEdited(blockId));
      return;
    }
    final before = _topOfBlock(blockId);
    setState(() => _keepOnlyOpen(blockId));
    if (before == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final after = _topOfBlock(blockId);
      if (!mounted || after == null || !_hasSingleList) return;
      final position = _scroll.position;
      _scroll.jumpTo(
        (position.pixels + after - before).clamp(
          position.minScrollExtent,
          position.maxScrollExtent,
        ),
      );
    });
  }

  /// Offen bleiben die bearbeitete Übung und die mit offenem Hinweis.
  void _keepOnlyOpen(String blockId) {
    _keptOpen
      ..clear()
      ..add(blockId);
    _keepHintedOpen();
  }

  /// Eine Übung mit offenem Hinweis (#1334) bleibt offen, auch nach der
  /// Antwort: Sonst klappte sie unter dem Finger zu.
  void _keepHintedOpen() {
    final workout = _viewModel.workout;
    if (workout == null || !workout.isActive) return;
    _keptOpen.addAll([
      for (final block in workout.exercises)
        if (_viewModel.hasOpenOutlier(block)) block.workoutExerciseId,
    ]);
  }

  /// Ob ein Zahlenfeld der Übung den Fokus hat.
  bool _hasFieldFocus(WorkoutBlock block) =>
      block.sets.any((set) => _fieldFocus.hasFocusIn(set.setId));

  /// Oberkante der Übung auf dem Bildschirm; null, solange sie nicht gebaut ist.
  double? _topOfBlock(String blockId) {
    final box = _blockKeys[blockId]?.currentContext?.findRenderObject();
    if (box is! RenderBox || !box.attached) return null;
    return box.localToGlobal(Offset.zero).dy;
  }

  /// Zugeklappt sind erledigte Übungen eines laufenden Trainings, außer der
  /// zuletzt bearbeiteten und aufgetippten. Beendete Trainings zeigen alles.
  bool _isCollapsed(Workout workout, WorkoutBlock block) =>
      workout.isActive &&
      isBlockComplete(block) &&
      !_keptOpen.contains(block.workoutExerciseId);

  @override
  void dispose() {
    // Beim Wiederöffnen klappen diese Übungen zu; die gemerkte Position gilt
    // dann nicht mehr.
    final workout = _viewModel.workout;
    if (workout != null && workout.isActive) {
      widget.activeWorkout.rememberOpenCompleteBlocks(widget.workoutId, {
        for (final block in workout.exercises)
          if (isBlockComplete(block) &&
              _keptOpen.contains(block.workoutExerciseId))
            block.workoutExerciseId,
      });
    }
    widget.activeWorkout.detachScreen(_screenLink);
    WidgetsBinding.instance.removeObserver(this);
    _observedTimer?.removeListener(_onTimerChanged);
    _scroll.dispose();
    _viewModel.dispose();
    _restSuggested.dispose();
    _editingNumber.dispose();
    _fieldFocus.dispose();
    super.dispose();
  }

  /// Schließt den Screen. Ein fokussiertes Feld gibt den Fokus vorher ab,
  /// damit seine Eingabe noch mit Rückmeldung abgeschlossen wird (#816).
  void _close() {
    _unfocus();
    Navigator.of(context).pop();
  }

  /// Ab dieser Schriftgröße zieht der Titel aus dem Kopf in den Inhalt.
  bool get _largeText => MediaQuery.textScalerOf(context).scale(1) >= 1.5;

  /// Der Titel steht über dem Inhalt statt im Kopf: im laufenden Training,
  /// weil der Kopf dort Timer, Menü und „Beenden“ trägt, und bei großer
  /// Schrift.
  bool _titleInContent(Workout? workout) =>
      _largeText || (workout?.isActive ?? false);

  /// Fragt bei fehlenden Pflichtwerten nach, beendet dann und zeigt die
  /// Zusammenfassung. „Training fortsetzen“ öffnet das Training wieder.
  Future<void> _finish({bool repeatIfDismissed = false}) async {
    // Ein zweiter Tipp während Rückfrage, Speichern oder Zusammenfassung
    // würde das Training doppelt beenden.
    if (_finishing) return;
    _finishing = true;
    try {
      await _finishOnce(repeatIfDismissed: repeatIfDismissed);
    } finally {
      _finishing = false;
    }
  }

  bool _finishing = false;

  Future<void> _finishOnce({required bool repeatIfDismissed}) async {
    // Eine laufende Eingabe zuerst abschließen: Rückmeldung und Pausenvorwahl
    // gehören vor das Trainingsende, nicht danach (#816). Den Fokus behält das
    // Feld; „Weitertrainieren“ kehrt so mit der Tastatur zurück.
    _viewModel.settlePending();
    var applyPreviousValues = false;
    final missing = _viewModel.missingValues;
    if (missing.count > 0) {
      // Wie ein iOS-Alert mit kurzer Frage: Die Aktionen nennen ihre Folge.
      // Keine ist Signal (die Signalfläche gehört „Pause starten“): Mit
      // Vorwerten zu beenden ist tonal, ohne Werte zu beenden verwirft
      // Eingaben und ist destruktiv, Weitertrainieren bricht ab.
      final choice = await showGainerStackedDialog<_FinishChoice>(
        context: context,
        title: 'Training beenden?',
        message: _missingValuesMessage(missing.count),
        actions: const [
          GainerDialogAction(
            label: 'Mit Vorwerten beenden',
            value: _FinishChoice.previousValues,
          ),
          GainerDialogAction(
            label: 'Ohne Werte beenden',
            value: _FinishChoice.anyway,
            destructive: true,
          ),
          GainerDialogAction(
            label: 'Weitertrainieren',
            value: _FinishChoice.continueTraining,
            isCancel: true,
          ),
        ],
      );
      if (!mounted) return;
      if (choice == null) {
        // Ohne Wahl schließt den Dialog nur die App (er hat keinen
        // Hintergrund-Abbruch); „Beenden“ der Uhr gilt dann weiter.
        if (repeatIfDismissed) {
          widget.activeWorkout.requestFinish(widget.workoutId);
        }
        return;
      }
      if (choice == _FinishChoice.continueTraining) return;
      applyPreviousValues = choice == _FinishChoice.previousValues;
    }
    final outcome = await _viewModel.requestFinish(
      applyPreviousValues: applyPreviousValues,
    );
    if (outcome != WorkoutFinishOutcome.finished) return;
    // Der Stand hier ist beendet. Setzt die Zusammenfassung das Training fort,
    // meldet sich der Screen nach dem Laden neu an.
    widget.activeWorkout.detachScreen(_screenLink);
    if (!mounted) return;
    unawaited(GainerHaptics.success());
    final result = await openWorkoutSummary(
      context,
      repository: widget.repository,
      workoutId: widget.workoutId,
      cardio: widget.activeWorkout.cardio,
      restSettings: widget.activeWorkout.restSettings,
    );
    if (!mounted) return;
    if (result == WorkoutSummaryResult.resumed) {
      await widget.activeWorkout.load();
      await _load();
    } else {
      _close();
    }
  }

  Future<void> _reorderBlocks(Workout workout) async {
    final ids = await showReorderBlocksSheet(
      context,
      blocks: workout.exercises,
    );
    if (ids != null) await _viewModel.arrangeBlocks(ids);
  }

  /// Öffnet die Übungsauswahl; Supersatz-Auswahl legt die Blöcke verbunden an.
  Future<void> _addExercise() async {
    final result = await showExercisePicker(
      context,
      repository: widget.repository,
    );
    if (result == null || !mounted) return;
    await _viewModel.addExercises(
      result.exercises,
      asSuperset: result.asSuperset,
    );
  }

  void _onEditingChanged(bool focused) {
    _numericFocusCount = (_numericFocusCount + (focused ? 1 : -1)).clamp(
      0,
      1 << 20,
    );
    _editingNumber.value = _numericFocusCount > 0;
  }

  /// Alle Wertfelder eines Satzes, dann die des nächsten, in Lesereihenfolge.
  void _moveFocus({required bool forward}) {
    final workout = _viewModel.workout;
    if (workout == null) return;
    if (_fieldFocus.move(_fieldOrder(workout), forward: forward)) {
      _revealFocusedField();
    }
  }

  /// Scrollt das neu fokussierte Feld in den sichtbaren Bereich der Liste. Die
  /// Liste endet oberhalb von Timer- und Zubehörleiste, daher liegt es danach
  /// nicht hinter ihnen.
  void _revealFocusedField() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final focusContext = FocusManager.instance.primaryFocus?.context;
      if (!mounted || focusContext == null) return;
      Scrollable.ensureVisible(
        focusContext,
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : const Duration(milliseconds: 200),
      );
    });
  }

  /// Zugeklappte Übungen haben keine Felder; „Weiter“ springt über sie.
  Iterable<(String, SetField)> _fieldOrder(Workout workout) sync* {
    for (final block in workout.exercises) {
      if (_isCollapsed(workout, block)) continue;
      for (final set in block.sets) {
        for (final field in setFieldsOf(
          block.exerciseTypeSnapshot,
          showRir: _viewModel.showRir,
        )) {
          yield (set.setId, field);
        }
      }
    }
  }

  void _unfocus() => FocusManager.instance.primaryFocus?.unfocus();

  /// Pausentimer des Trainings. Er existiert nur für das aktive Training.
  RestTimerController? _restTimerFor(Workout workout) {
    final timer = widget.activeWorkout.restTimer;
    if (!workout.isActive || timer?.workoutId != workout.workoutId) return null;
    return timer;
  }

  Future<void> _showMenu(Workout workout) async {
    final shareLinks = widget.activeWorkout.shareLinks;
    final choice = await showWorkoutMenuSheet(
      context,
      viewModel: _viewModel,
      workout: workout,
      canShareLink: shareLinks != null,
    );
    if (!mounted) return;
    switch (choice) {
      case WorkoutMenuAction.startTime:
        await editWorkoutStart(context, _viewModel, workout);
      case WorkoutMenuAction.notes:
        await editWorkoutNotes(context, _viewModel, workout);
      case WorkoutMenuAction.repeat:
        await showRepeatWorkoutSheet(
          context,
          repository: widget.repository,
          activeWorkout: widget.activeWorkout,
          source: workout,
        );
      case WorkoutMenuAction.savePlan:
        await saveWorkoutAsPlanFlow(
          context,
          repository: widget.repository,
          workout: workout,
        );
      case WorkoutMenuAction.reorder:
        await _reorderBlocks(workout);
      case WorkoutMenuAction.rename:
        await _editTitle(workout);
      case WorkoutMenuAction.shareLink:
        if (shareLinks != null) {
          await showWorkoutShareLinkSheet(
            context,
            feature: shareLinks,
            workout: workout,
          );
        }
      case WorkoutMenuAction.weightUnit:
        if (_viewModel.personalData case final personalData?) {
          await openPersonalData(context, personalData, rootNavigator: true);
        }
      case WorkoutMenuAction.warmupHint:
        await showWarmupSettingsSheet(context, _viewModel);
      case WorkoutMenuAction.delete:
        await _confirmDelete();
      case null:
    }
  }

  Future<void> _editTitle(Workout workout) async {
    final text = await showWorkoutTextSheet(
      context: context,
      title: 'Titel',
      initialText: workout.title,
      placeholder: 'Trainingstitel',
      validate: _viewModel.validateTitle,
    );
    if (text != null) await _viewModel.setTitle(text);
  }

  Future<void> _confirmDelete() async {
    final confirmed = await showGainerStackedDialog<bool>(
      context: context,
      title: 'Training löschen?',
      message: 'Das Training verschwindet sofort aus dem Tagebuch und wird beim nächsten Sync entfernt.',
      actions: const [
        GainerDialogAction(label: 'Löschen', value: true, destructive: true),
        GainerDialogAction(label: 'Abbrechen', value: false),
      ],
    );
    if (confirmed != true || !mounted) return;
    if (await _viewModel.deleteWorkout() && mounted) _close();
  }

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    return ListenableBuilder(
      listenable: _viewModel,
      builder: (context, _) {
        final workout = _viewModel.workout;
        // Die eigene Liste bleibt die primäre: Ein Tipp auf die Statusleiste
        // scrollt sie nach oben.
        return PrimaryScrollController(
          controller: _scroll,
          child: CupertinoPageScaffold(
            backgroundColor: colors.background,
            child: SafeArea(
              bottom: false,
              child: Column(
                children: [
                  _header(workout),
                  Expanded(child: _contentList(workout)),
                  if (_viewModel.errorMessage case final message?)
                    _notice(message, workout),
                  ListenableBuilder(
                    listenable: widget.activeWorkout,
                    builder: (context, _) => _bottomBar(_viewModel.workout),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _notice(String message, Workout? workout) {
    return _NoticeCard(
      message: message,
      retryLabel: _retryLabel(workout),
      onRetry: _retryAction(workout),
    );
  }

  Future<void> Function()? _retryAction(Workout? workout) {
    if (_viewModel.hasUnsavedChanges) return _viewModel.retrySave;
    if (workout == null) return _load;
    return null;
  }

  String? _retryLabel(Workout? workout) {
    if (_viewModel.hasUnsavedChanges) return 'Erneut speichern';
    if (workout == null && !_viewModel.isLoading) return 'Erneut laden';
    return null;
  }

  /// Kopf (Spec 9.3, Punkt 1): links ⌄ Minimieren als Werkzeugtaste, daneben
  /// die Trainingszeit in `timer` (Mono); rechts die Gruppe Timer und „…“
  /// und die tonale Kopftaste „Beenden“. Ein beendetes Training zeigt X,
  /// Titel und Datum.
  /// Laufzeit und, mit verbundener Pulsquelle, der aktuelle Puls; mit
  /// gezählter Energie der Apple Watch auch diese (#831).
  Widget _elapsedWithHeartRate(Workout workout) {
    final elapsed = WorkoutElapsedText(
      startedAtUtc: workout.startedAtUtc,
      now: widget.repository.nowUtc,
    );
    final heartRate = widget.activeWorkout.cardio?.session.platform;
    if (heartRate == null) return elapsed;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        elapsed,
        const SizedBox(width: GainerSpacing.s),
        WorkoutHeartRateText(
          platform: heartRate,
          energyKcal: widget.activeWorkout.watchEnergyFor(workout.workoutId),
        ),
      ],
    );
  }

  Widget _header(Workout? workout) {
    final active = workout?.isActive ?? false;
    final timer = workout == null ? null : _restTimerFor(workout);
    return _Header(
      leading: active
          ? GainerToolbarButton(
              icon: CupertinoIcons.chevron_down,
              semanticLabel: 'Minimieren',
              onPressed: _close,
            )
          // Ein beendetes Training schließt wie jedes Sheet über das runde X;
          // ein gefüllter Haken läse sich wie eine Bestätigung.
          : GainerToolbarButton(
              icon: CupertinoIcons.xmark,
              semanticLabel: 'Schließen',
              onPressed: _close,
            ),
      // Im laufenden Training und bei großer Schrift steht der Titel über dem
      // Inhalt; im Kopf bliebe neben Timer, Menü und „Beenden“ nur ein
      // gekürzter Rest. Der Kopf zeigt dann die Laufzeit.
      title: _titleInContent(workout) ? null : workout?.title ?? '',
      subtitle: switch (workout) {
        null => null,
        final workout when workout.isActive => _elapsedWithHeartRate(workout),
        // Datumsregel: mit Wochentag („Do., 15. Okt.“).
        final workout => Text(
          formatGermanWeekdayDate(
            workout.startedAtUtc,
            today: widget.repository.nowUtc(),
          ),
        ),
      },
      onTitleTap: workout == null ? null : () => _editTitle(workout),
      timeAtStart: active,
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          GainerToolbarGroup(
            actions: [
              if (active)
                GainerToolbarAction(
                  icon: CupertinoIcons.timer,
                  semanticLabel: 'Timer',
                  onPressed: timer == null ? null : () => _openTimer(workout!),
                ),
              GainerToolbarAction(
                icon: CupertinoIcons.ellipsis,
                semanticLabel: 'Weitere Aktionen',
                onPressed: workout == null ? null : () => _showMenu(workout),
              ),
            ],
          ),
          if (active) ...[
            const SizedBox(width: GainerSpacing.xs),
            // Tonale Kopftaste: Der Ausgang ist nicht die Aktion des
            // Moments. Die Signalfläche gehört „Pause starten“.
            GainerHeaderActionScope(
              child: GainerPillButton(
                label: 'Beenden',
                variant: GainerPillVariant.tonal,
                onPressed: _finish,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _contentList(Workout? workout) {
    return NotificationListener<ScrollStartNotification>(
      onNotification: (notification) {
        // Nur ein Ziehen mit dem Finger zählt; eigene Sprünge haben keins.
        if (notification.dragDetails != null) _userScrolled = true;
        return false;
      },
      child: ListView(
        controller: _scroll,
        // Ohne Pausenleiste endet die Liste über dem Home-Indikator.
        padding: EdgeInsets.fromLTRB(
          GainerSpacing.m,
          GainerSpacing.xs,
          GainerSpacing.m,
          GainerSpacing.l + MediaQuery.paddingOf(context).bottom,
        ),
        children: [
          if (workout == null && _viewModel.isLoading)
            const Center(child: CupertinoActivityIndicator()),
          if (workout != null) ..._content(workout),
        ],
      ),
    );
  }

  /// Timer-Leiste und Zahlenleiste liegen in derselben Tap-Region wie die
  /// Felder: Ein Tipp auf die Leiste nimmt dem Feld den Fokus nicht.
  ///
  /// Die Pausenleiste erscheint nur, solange eine Pause läuft, angehalten oder
  /// abgelaufen ist. Ohne Pause steht unten „Pause starten“: ruhig, bis ein
  /// Satz erfasst ist, danach gefüllt als Hauptaktion des Screens und auch
  /// über der Zahlenleiste, damit die Pause nach dem Satz mit einem Tipp
  /// beginnt.
  Widget _bottomBar(Workout? workout) {
    final timer = workout == null ? null : _restTimerFor(workout);
    _observeTimer(timer);
    return ListenableBuilder(
      listenable: Listenable.merge([
        _editingNumber,
        _restSuggested,
        _viewModel,
        ?timer,
      ]),
      builder: (context, _) {
        final editing = _editingNumber.value;
        final showTimer = timer != null && timer.phase != RestTimerPhase.ready;
        final suggested = _restSuggested.value;
        // Startet die Pause nicht von selbst, startet sie mit einem Tipp.
        final quickStart =
            timer != null &&
            !showTimer &&
            !timer.autoStartEnabled &&
            (!editing || suggested);
        if (!showTimer && !editing && !quickStart) {
          return const SizedBox.shrink();
        }
        return SafeArea(
          top: false,
          child: TextFieldTapRegion(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // „Pause starten“ wird im selben Platz zur Pausenleiste:
                // Größe und Inhalt blenden in 220 ms über (Spec 7).
                GainerAnimatedSize(
                  duration: _pauseMorphDuration,
                  curve: Curves.easeOutCubic,
                  alignment: Alignment.bottomCenter,
                  child: AnimatedSwitcher(
                    duration: _pauseMorph(context),
                    child: _pauseSlot(
                      workout!,
                      timer,
                      showTimer: showTimer,
                      quickStart: quickStart,
                      suggested: suggested,
                    ),
                  ),
                ),
                if (editing)
                  GainerNumericAccessoryBar(
                    onPrevious: () => _moveFocus(forward: false),
                    onNext: () => _moveFocus(forward: true),
                    onDone: _unfocus,
                    onHideKeyboard: _unfocus,
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  static const _pauseMorphDuration = Duration(milliseconds: 220);

  static Duration _pauseMorph(BuildContext context) =>
      MediaQuery.disableAnimationsOf(context)
      ? Duration.zero
      : _pauseMorphDuration;

  /// Pausenleiste, „Pause starten“ oder nichts. Die Leiste nennt den
  /// nächsten offenen Satz; die Trainingszeit steht schon im Kopf.
  Widget _pauseSlot(
    Workout workout,
    RestTimerController? timer, {
    required bool showTimer,
    required bool quickStart,
    required bool suggested,
  }) {
    if (timer != null && showTimer) {
      final next = _nextSetLabel(workout);
      return RestTimerBar(
        key: const ValueKey('rest-timer-bar'),
        controller: timer,
        // Solange die Pause läuft, trägt das Pausenfenster den Glow.
        glow: true,
        next: next,
      );
    }
    if (timer == null || !quickStart) {
      return const SizedBox(key: ValueKey('rest-timer-none'), width: 0);
    }
    return Padding(
      key: const ValueKey('rest-timer-quick-start-slot'),
      padding: const EdgeInsets.fromLTRB(
        GainerSpacing.m,
        GainerSpacing.xs,
        GainerSpacing.m,
        GainerSpacing.xs,
      ),
      child: _viewModel.restKindButtons
          ? RestKindQuickStartBar(timer: timer, suggested: suggested)
          : _singleQuickStart(timer, suggested: suggested),
    );
  }

  /// Eine Taste „Pause starten“ mit der vorgewählten Art, wenn die zwei
  /// Pausentasten in den Optionen ausgeschaltet sind.
  Widget _singleQuickStart(
    RestTimerController timer, {
    required bool suggested,
  }) {
    return GainerPillButton(
      key: const ValueKey('rest-timer-quick-start'),
      icon: CupertinoIcons.timer,
      // Tonal, bis seit der letzten Pause ein Satz erfasst ist; danach
      // die Signaltaste des Screens (Farbe blendet in 160 ms über).
      variant: suggested ? GainerPillVariant.filled : GainerPillVariant.tonal,
      expand: true,
      label:
          'Pause starten · '
          '${formatRestTimerCountdown(timer.remainingSeconds)}',
      onPressed: () {
        unawaited(GainerHaptics.confirm());
        unawaited(timer.start());
      },
    );
  }

  /// „Bankdrücken · Satz 3“ und „75 kg × 8“ für „ALS NÄCHSTES“: eingetragene
  /// Werte oder sonst die angezeigten Platzhalter (Vorschlag oder Vorwert);
  /// ohne beides nur der Name.
  RestTimerNextSet? _nextSetLabel(Workout workout) {
    final next = nextOpenSet(workout, pendingSetId: _viewModel.pendingSetId);
    if (next == null) return null;
    final block = next.block;
    final index = next.position - 1;
    final set = block.sets[index];
    final previous =
        _viewModel.placeholderValues[block.workoutExerciseId] ?? const [];
    final before = index < previous.length ? previous[index] : null;
    final values = nextSetValues(
      withPreviousValues(set, before),
      kind: block.exerciseTypeSnapshot,
      unit: _viewModel.weightUnit,
    );
    return RestTimerNextSet(
      name: '${block.exerciseNameSnapshot} · Satz ${next.position}',
      values: values?.text,
      spokenValues: values?.spoken,
    );
  }

  Future<void> _openTimer(Workout workout) async {
    final timer = _restTimerFor(workout);
    if (timer != null) await showRestTimerSheet(context, timer);
  }

  List<Widget> _content(Workout workout) {
    // Bei großer Schrift rückt der erste Satz näher: knappere Abstände.
    final compact =
        MediaQuery.textScalerOf(context).scale(1) >=
        WorkoutBlockCard.compactTextScale;
    final gap = compact ? GainerSpacing.xs : GainerSpacing.s;
    return [
      if (workout.isActive)
        ValueListenableBuilder<bool>(
          valueListenable: widget.activeWorkout.liveActivitiesOff,
          builder: (context, off, _) => off
              ? Padding(
                  padding: const EdgeInsets.only(bottom: GainerSpacing.m),
                  child: _LiveActivitiesOffHint(
                    onEnable: widget.activeWorkout.openLiveActivitySettings,
                  ),
                )
              : const SizedBox.shrink(),
        ),
      if (_titleInContent(workout))
        Padding(
          padding: EdgeInsets.only(bottom: gap),
          child: GainerPressable(
            onTap: () => _editTitle(workout),
            semanticLabel: 'Titel bearbeiten: ${workout.title}',
            effect: GainerPressEffect.dim,
            // `titleLarge`; bei großer Schrift begrenzt, damit die Sätze früh
            // ins Bild kommen.
            child: MediaQuery.withClampedTextScaling(
              maxScaleFactor: 1.5,
              child: Text(
                workout.title,
                style: GainerTypography.titleLarge.copyWith(
                  color: GainerDesign.colorsOf(context).primaryText,
                ),
              ),
            ),
          ),
        ),
      // Beendet: Meta-Chips für Start, Ende und Notiz. Laufend stehen
      // Startzeit und Notiz im Menü „…“; eine Notiz bleibt als Zeile.
      WorkoutMetadataCard(viewModel: _viewModel, workout: workout),
      SizedBox(height: compact ? GainerSpacing.xs : GainerSpacing.m),
      // Beendet und mit Pulsreihe: Abschnitt „Puls“ (#804).
      if (_viewModel.heartRateAnalysis case final analysis?) ...[
        WorkoutHeartRateSection(workout: workout, analysis: analysis),
        const SizedBox(height: GainerSpacing.l),
      ],
      if (CardioBlockCard.showsFor(workout, CardioBlockPlacement.before)) ...[
        CardioBlockCard(
          viewModel: _viewModel,
          workout: workout,
          placement: CardioBlockPlacement.before,
          cardio: widget.activeWorkout.cardio,
        ),
        SizedBox(height: compact ? GainerSpacing.xs : GainerSpacing.m),
      ],
      if (workout.exercises.isEmpty)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: GainerSpacing.l),
          child: Text(
            'Noch keine Übungen.',
            textAlign: TextAlign.center,
            style: GainerTypography.body.copyWith(
              color: GainerDesign.colorsOf(context).secondaryText,
            ),
          ),
        ),
      ..._blocks(workout),
      // Zeilenaktion mit Aktionssymbol; bei großer Schrift bricht die
      // Beschriftung um statt überzulaufen.
      GainerTextAction(
        label: 'Übung hinzufügen',
        glyph: CupertinoIcons.add,
        onPressed: _addExercise,
      ),
      if (CardioBlockCard.showsFor(workout, CardioBlockPlacement.after)) ...[
        const SizedBox(height: GainerSpacing.m),
        CardioBlockCard(
          viewModel: _viewModel,
          workout: workout,
          placement: CardioBlockPlacement.after,
          cardio: widget.activeWorkout.cardio,
        ),
      ],
      if (showsMobilityBlock(_viewModel, workout)) ...[
        const SizedBox(height: GainerSpacing.m),
        MobilityBlockCard(viewModel: _viewModel, workout: workout),
      ],
    ];
  }

  /// Benachbarte Blöcke mit gleichem Superset stehen in einer gemeinsamen
  /// Gruppe mit Akzentlinie; die Karten tragen ihre Buchstaben A, B, …
  List<Widget> _blocks(Workout workout) {
    final accent = GainerDesign.colorsOf(context).accent;
    // Der aktuelle Satz ist der erste offene des laufenden Trainings, wie in
    // der Pausenleiste und der minimierten Leiste. Ein Satz mit laufender
    // Eingabe bleibt bis zu deren Abschluss aktuell (#816).
    final next = workout.isActive
        ? nextOpenSet(workout, pendingSetId: _viewModel.pendingSetId)
        : null;
    final currentSetId = next?.block.sets[next.position - 1].setId;
    return [
      for (final (index, group) in supersetGroups(workout.exercises).indexed)
        Padding(
          key: _groupKeys.putIfAbsent(index, GlobalKey.new),
          padding: const EdgeInsets.only(bottom: GainerSpacing.s),
          child: group.isSuperset
              ? _supersetBlock(workout, group, accent, currentSetId)
              : _blockCard(
                  workout,
                  workout.exercises[group.blockIndexes.single],
                  currentSetId: currentSetId,
                ),
        ),
    ];
  }

  Widget _supersetBlock(
    Workout workout,
    SupersetGroup group,
    Color accent,
    String? currentSetId,
  ) {
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(left: BorderSide(color: accent, width: 3)),
      ),
      child: Padding(
        padding: const EdgeInsets.only(left: GainerSpacing.xs),
        child: Column(
          children: [
            for (
              var position = 0;
              position < group.blockIndexes.length;
              position++
            )
              Padding(
                padding: EdgeInsets.only(
                  bottom: position == group.blockIndexes.length - 1
                      ? 0
                      : GainerSpacing.s,
                ),
                child: _blockCard(
                  workout,
                  workout.exercises[group.blockIndexes[position]],
                  supersetLabel: group.labelAt(position),
                  currentSetId: currentSetId,
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _blockCard(
    Workout workout,
    WorkoutBlock block, {
    String? supersetLabel,
    String? currentSetId,
  }) {
    final id = block.workoutExerciseId;
    if (_isCollapsed(workout, block)) {
      return KeyedSubtree(
        key: _blockKeys.putIfAbsent(id, GlobalKey.new),
        child: CompletedBlockCard(
          block: block,
          unit: _viewModel.weightUnit,
          supersetLabel: supersetLabel,
          onExpand: () => setState(() => _keptOpen.add(id)),
        ),
      );
    }
    // Nur die aktive Übung trägt den Glow, und nur ohne Pausenleiste
    // (R5 C.5); sie hört deshalb auf den Pausentimer.
    final active = block.sets.any((set) => set.setId == currentSetId);
    final timer = active ? _restTimerFor(workout) : null;
    return KeyedSubtree(
      key: _blockKeys.putIfAbsent(id, GlobalKey.new),
      child: _RestWindowBuilder(
        timer: timer,
        builder: (context, restShown) => WorkoutBlockCard(
          viewModel: _viewModel,
          block: block,
          fieldFocus: _fieldFocus,
          supersetLabel: supersetLabel,
          current: currentSetId == null
              ? null
              : (setId: currentSetId, glow: !restShown),
          onEditingChanged: _onEditingChanged,
        ),
      ),
    );
  }
}

/// Baut [builder] neu, sobald die Pausenleiste erscheint oder verschwindet
/// (Phase nicht mehr „bereit“); das Ticken des Timers zählt nicht. Ohne
/// [timer] gilt die Leiste als unsichtbar.
class _RestWindowBuilder extends StatefulWidget {
  const _RestWindowBuilder({required this.timer, required this.builder});

  final RestTimerController? timer;
  final Widget Function(BuildContext context, bool restShown) builder;

  @override
  State<_RestWindowBuilder> createState() => _RestWindowBuilderState();
}

class _RestWindowBuilderState extends State<_RestWindowBuilder> {
  late bool _shown = _shownOf(widget.timer);

  static bool _shownOf(RestTimerController? timer) =>
      timer != null && timer.phase != RestTimerPhase.ready;

  @override
  void initState() {
    super.initState();
    widget.timer?.addListener(_changed);
  }

  @override
  void didUpdateWidget(_RestWindowBuilder oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (identical(oldWidget.timer, widget.timer)) return;
    oldWidget.timer?.removeListener(_changed);
    widget.timer?.addListener(_changed);
    _shown = _shownOf(widget.timer);
  }

  @override
  void dispose() {
    widget.timer?.removeListener(_changed);
    super.dispose();
  }

  void _changed() {
    final shown = _shownOf(widget.timer);
    if (shown != _shown && mounted) setState(() => _shown = shown);
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, _shown);
}

/// Werte des nächsten Satzes für „ALS NÄCHSTES“: „95 kg × 8“ und für
/// VoiceOver „95 Kilogramm mal 8“; ohne Gewicht „8 Wdh.“ bzw. „8
/// Wiederholungen“; auf Zeit oder Strecke „32 kg · 40 m“. Ohne Wiederholungen
/// bzw. ohne Werte null.
({String text, String spoken})? nextSetValues(
  LoggedSet set, {
  required ExerciseKind kind,
  required WeightUnit unit,
}) {
  if (!kind.hasRepetitions) {
    final text = timedSetText(set, kind, unit);
    final spoken = spokenTimedSet(set, kind, unit);
    return text == null || spoken == null ? null : (text: text, spoken: spoken);
  }
  final weightKg = kind.hasWeight ? set.weightKg : null;
  final repetitions = set.repetitions;
  if (repetitions == null) return null;
  if (weightKg == null) {
    return (text: '$repetitions Wdh.', spoken: '$repetitions Wiederholungen');
  }
  final weight = formatWeight(weightKg, unit);
  final spokenUnit = unit == WeightUnit.kg ? 'Kilogramm' : 'Pfund';
  return (
    text: '$weight ${unit.label} × $repetitions',
    spoken: '$weight $spokenUnit mal $repetitions',
  );
}

/// Nachricht des Fehlwerte-Dialogs: ein kurzer Satz mit der Zahl der
/// offenen Sätze, etwa „3 Sätze sind noch offen.“ Die Sätze selbst stehen
/// im Training; der Dialog bleibt auch bei großer Schrift kurz.
String _missingValuesMessage(int count) =>
    count == 1 ? '1 Satz ist noch offen.' : '$count Sätze sind noch offen.';

/// Kopfzeile: Titel und Untertitel liegen zwischen den Seitenaktionen und
/// werden bei Platzmangel gekürzt. Ein Tipp auf den Titel ändert ihn.
class _Header extends StatelessWidget {
  const _Header({
    required this.leading,
    required this.title,
    required this.subtitle,
    required this.onTitleTap,
    required this.trailing,
    this.timeAtStart = false,
  });

  final Widget leading;

  /// Laufendes Training: Die Zeit steht links neben dem Minimieren-Knopf.
  final bool timeAtStart;

  /// null: Der Kopf zeigt nur den Untertitel, in Titelgröße.
  final String? title;
  final Widget? subtitle;
  final VoidCallback? onTitleTap;
  final Widget trailing;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final sub = subtitle;
    final text = title;
    final titleBlock = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (text != null)
          Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: GainerTypography.title.copyWith(color: colors.primaryText),
          ),
        if (sub != null)
          DefaultTextStyle(
            style:
                (text == null ? GainerTypography.title : GainerTypography.label)
                    .copyWith(
                      color: text == null
                          ? colors.primaryText
                          : colors.secondaryText,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            child: sub,
          ),
      ],
    );
    final tap = text == null ? null : onTitleTap;
    if (timeAtStart && text == null && sub != null) {
      // Die laufende Trainingszeit ist ein Live-Wert: Akzenttext (R5 D.4),
      // in Graphit hell und Iris gleich der Textfarbe.
      return _row(
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: DefaultTextStyle(
            style: GainerTypography.timer.copyWith(color: colors.accentText),
            maxLines: 1,
            child: FittedBox(fit: BoxFit.scaleDown, child: sub),
          ),
        ),
      );
    }
    return _row(
      tap == null
          ? titleBlock
          : GainerPressable(
              onTap: tap,
              semanticLabel: 'Titel bearbeiten: $title',
              effect: GainerPressEffect.dim,
              child: titleBlock,
            ),
    );
  }

  Widget _row(Widget middle) {
    // Wie eine Navigationsleiste: Bei sehr großer Schrift passen „Beenden“
    // und die Werkzeuge sonst nicht mehr in eine Zeile.
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.3,
      child: Padding(
        // Knöpfe stehen auf demselben 16-pt-Rand wie die Karten darunter.
        padding: const EdgeInsets.symmetric(
          horizontal: GainerSpacing.m,
          vertical: GainerSpacing.xs,
        ),
        child: Row(
          children: [
            leading,
            const SizedBox(width: GainerSpacing.s),
            Expanded(child: middle),
            const SizedBox(width: GainerSpacing.xs),
            trailing,
          ],
        ),
      ),
    );
  }
}

/// Fehler beim Laden oder Speichern. Er steht fest über der Timer-Leiste,
/// damit er auch beim Eintragen weiter unten sichtbar bleibt, und wird
/// angesagt.
class _NoticeCard extends StatelessWidget {
  const _NoticeCard({required this.message, this.retryLabel, this.onRetry});

  final String message;
  final String? retryLabel;
  final Future<void> Function()? onRetry;

  @override
  Widget build(BuildContext context) {
    final retry = onRetry;
    final label = retryLabel;
    return Padding(
      key: const ValueKey('workout-error'),
      padding: const EdgeInsets.fromLTRB(
        GainerSpacing.m,
        GainerSpacing.xs,
        GainerSpacing.m,
        GainerSpacing.xs,
      ),
      child: GainerCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            GainerErrorText(message),
            if (retry != null && label != null) ...[
              const SizedBox(height: GainerSpacing.s),
              GainerPillButton(
                label: label,
                variant: GainerPillVariant.tonal,
                expand: true,
                onPressed: retry,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Hinweis, wenn Live Activities in den iOS-Einstellungen aus sind: Timer und
/// Trainingszeit fehlen dann auf dem Sperrbildschirm und in der Dynamic Island.
class _LiveActivitiesOffHint extends StatelessWidget {
  const _LiveActivitiesOffHint({required this.onEnable});

  final Future<void> Function()? onEnable;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final enable = onEnable;
    return GainerCard(
      child: Row(
        children: [
          Icon(CupertinoIcons.lock_circle, color: colors.warning),
          const SizedBox(width: GainerSpacing.s),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Live-Aktivitäten sind aus',
                  style: GainerTypography.body.copyWith(
                    color: colors.primaryText,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  'Timer und Trainingszeit fehlen auf dem Sperrbildschirm.',
                  style: GainerTypography.label.copyWith(
                    color: colors.secondaryText,
                  ),
                ),
              ],
            ),
          ),
          if (enable != null) ...[
            const SizedBox(width: GainerSpacing.xs),
            GainerPillButton(
              key: const ValueKey('live-activities-enable'),
              label: 'Einschalten',
              variant: GainerPillVariant.tonal,
              onPressed: enable,
            ),
          ],
        ],
      ),
    );
  }
}
