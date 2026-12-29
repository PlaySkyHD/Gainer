import 'dart:async';

import 'package:flutter/cupertino.dart';

import '../../../data/repositories/body/body_repository.dart';
import '../../../data/repositories/cardio/cardio_repository.dart';
import '../../../data/repositories/health/health_body_composition_sync.dart';
import '../../../data/repositories/health/health_measurement_imports.dart';
import '../../../data/repositories/health/health_steps_sync.dart';
import '../../../data/repositories/insights/day_hint_source.dart';
import '../../../data/repositories/nutrition/nutrition_repository.dart';
import '../../../data/repositories/training/training_log_repository.dart';
import '../../../domain/models/cardio/cardio_session.dart';
import '../../../domain/models/training/day_hint.dart';
import '../../../domain/models/training/training_analysis.dart';
import '../../../domain/models/training/training_schedule.dart';
import '../../../domain/models/training/workout_input.dart';
import '../../../domain/models/training/workout_model.dart';
import '../../core/components/components.dart';
import '../../core/theme.dart';
import '../../core/view_models/mobile_shell_view_model.dart';
import '../cardio/cardio_detail_screen.dart';
import '../cardio/cardio_feature.dart';
import '../nutrition/energy_calculator_sheet.dart';
import '../nutrition/nutrition_day_kind.dart';
import '../profile/personal_data_hint_card.dart';
import '../progress/progress_view_model.dart';
import '../sharing/share_link_feature.dart';
import '../sharing/share_link_sheet.dart' show showMonthShareLinkSheet;
import '../training/active_workout_controller.dart';
import '../training/plan_start.dart';
import '../training/schedule_day_actions.dart';
import '../training/starter_plans_screen.dart';
import '../training/training_analysis_screen.dart';
import '../training/training_break_actions.dart';
import '../training/training_schedule_sheet.dart';
import '../training/training_statistics_view_model.dart'
    show readStatisticsWeightUnit;
import '../training/workout_screen.dart';
import '../week_review/week_review_card.dart';
import '../week_review/week_review_sheet.dart';
import '../week_review/week_review_view_model.dart';
import '../year_review/year_review_entry_card.dart';
import '../year_review/year_review_feature.dart';
import '../year_review/year_review_view_model.dart';
import 'calendar_day_view.dart';
import 'calendar_format.dart';
import 'calendar_month_grid.dart';
import 'calendar_view_model.dart';
import 'day_hint_card.dart';
import 'day_hint_view_model.dart';
import 'first_steps_card.dart';
import 'first_steps_view_model.dart';

/// Nach so langer Zeit im Hintergrund zeigt die Übersicht wieder heute.
const _returnToTodayAfter = Duration(minutes: 30);

/// Tab „Kalender“: Monatsraster mit Markierungen und darunter die
/// Tagesansicht des gewählten Tages. Rechnet nur mit lokalen Daten.
class CalendarScreen extends StatefulWidget {
  const CalendarScreen({
    required this.training,
    required this.activeWorkout,
    this.cardioSessions,
    this.cardio,
    this.nutrition,
    this.overview,
    this.onOpenArea,
    this.onOpenNutritionDay,
    this.onOpenCheckInDay,
    this.steps,
    this.bodyComposition,
    this.measurementImports,
    this.body,
    this.visibility,
    this.isVisible,
    this.takeRequestedDay,
    this.refresh,
    this.onboarding,
    this.reviews = noGainerReviews,
    this.shareLinks,
    this.clock,
    super.key,
  });

  final TrainingLogRepository training;
  final ActiveWorkoutController activeWorkout;

  /// Cardio-Einheiten für die Markierungen.
  final CardioRepository? cardioSessions;

  /// Öffnet die Detailansicht einer Cardio-Einheit; ohne Wert nicht antippbar.
  final CardioFeature? cardio;
  final NutritionRepository? nutrition;

  /// Dashboard-Daten des früheren Heute-Tabs für die Ansicht von heute.
  final ProgressViewModel? overview;

  /// Wechselt in einen anderen Tab.
  final ValueChanged<MobileArea>? onOpenArea;

  /// Öffnet den Tab „Essen“ für den Tag `JJJJ-MM-TT`.
  final ValueChanged<String>? onOpenNutritionDay;

  /// Öffnet den Check-in des Tages `JJJJ-MM-TT`; ohne Wert nur den Tab.
  final ValueChanged<String>? onOpenCheckInDay;

  /// Schritte aus Apple Health: heute live, vergangene Tage nachgezogen.
  final HealthStepsSync? steps;

  /// Körperfett und fettfreie Masse aus Apple Health, in die Check-ins übernommen.
  final HealthBodyCompositionSync? bodyComposition;

  /// Gewicht und Taille aus Apple Health, automatisch übernommen. Läuft beim
  /// Laden mit; jedes übernommene Gewicht (auch beim Öffnen der App) lädt die
  /// Tage neu.
  final HealthMeasurementImports? measurementImports;

  /// Lokale Körperdaten für das aktive Ziel im Gewichtsverlauf von heute.
  /// Ohne Wert gilt das Repository der Apple-Health-Abgleiche, das in der
  /// App dasselbe ist; ohne beides zeigt der Verlauf das Ziel des Dashboards.
  final BodyRepository? body;

  /// Meldet Tab-Wechsel; zusammen mit [isVisible] lädt der Kalender neu,
  /// sobald der Tab wieder sichtbar wird.
  final Listenable? visibility;
  final bool Function()? isVisible;

  /// Liefert einen von außen angefragten Tag einmal (etwa aus der Heatmap der
  /// Trainingsstatistik); geprüft bei jeder Meldung von [visibility].
  final LocalDay? Function()? takeRequestedDay;

  /// Meldet geänderte Daten, etwa nach einem Sync; der Kalender lädt dann
  /// neu, wenn er sichtbar ist.
  final Listenable? refresh;

  /// Hinweis ganz oben, solange Pflichtangaben fehlen, und „Erste Schritte“
  /// für neue Konten; ohne Wert fehlt beides.
  final CalendarOnboarding? onboarding;

  /// „Deine Woche“ und „Dein Jahr“; fehlt eine, fehlt ihr Einstieg.
  final GainerReviews reviews;

  /// Teilen-Links des Kontos; ohne Wert fehlen „Woche als Link teilen“ in der
  /// Wochenrückschau und das Teilen-Symbol vergangener Monate.
  final ShareLinkFeature? shareLinks;

  /// Uhr für die Dauer im Hintergrund; Tests setzen sie. Standard:
  /// [DateTime.now].
  final DateTime Function()? clock;

  @override
  State<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends State<CalendarScreen> {
  late final CalendarViewModel _viewModel = CalendarViewModel(
    training: widget.training,
    cardio: widget.cardioSessions ?? widget.cardio?.repository,
    nutrition: widget.nutrition,
  );
  late final AppLifecycleListener _lifecycle;

  /// Karte „Deine Woche“; null ohne Quelle in [CalendarScreen.reviews].
  late final WeekReviewViewModel? _weekReview = switch (widget.reviews.week) {
    final source? => WeekReviewViewModel(
      source: source,
      // Heute wie der Kalender: aus der Uhr der Trainingsdaten.
      clock: () => widget.training.nowUtc().toLocal(),
    ),
    null => null,
  };

  /// Karte „Dein Jahr“ im Januar; null ohne [CalendarScreen.reviews].
  late final YearReviewEntryViewModel? _yearReview =
      switch (widget.reviews.year) {
        final feature? => YearReviewEntryViewModel(
          source: feature.source,
          clock: feature.clock,
        ),
        null => null,
      };

  /// Karte „Heute wichtig“ aus den lokalen Trainingsdaten des Kontos.
  late final DayHintViewModel _dayHint = DayHintViewModel(
    source: LocalDayHintSource(
      training: widget.training,
      restSettings: widget.activeWorkout.restSettings,
    ),
    activeWorkout: widget.activeWorkout,
    today: widget.training.schedule.today,
  );

  /// Karte „Erste Schritte“; null ohne [CalendarScreen.onboarding].
  late final FirstStepsViewModel? _firstSteps = switch (widget.onboarding) {
    final onboarding? => FirstStepsViewModel(
      firstSteps: onboarding.firstSteps,
      personalData: onboarding.personalData,
    ),
    null => null,
  };

  /// Der Weg zum Ernährungsziel liest erst das Körperziel; ein zweiter Tipp
  /// währenddessen öffnet nichts doppelt.
  bool _openingTarget = false;

  /// Tag, für den [_dayHint] zuletzt geladen wurde.
  late LocalDay _dayHintDay;
  Timer? _midnight;
  bool _wasVisible = true;

  /// Monatskalender unten; Ziel für „Tag auswählen“.
  final _monthGrid = GlobalKey();

  /// Schritte von heute aus Apple Health; null ohne Zugriff oder Daten.
  int? _todaySteps;

  /// Zielgewicht des lokal gesicherten aktiven Körperziels. Wie im
  /// Check-in-Tab gilt ein gerade geändertes Ziel sofort, auch bevor das
  /// Dashboard es kennt; null ohne Ziel oder ohne lokale Körperdaten.
  double? _goalWeightKg;

  BodyRepository? get _body =>
      widget.body ?? widget.bodyComposition?.body ?? widget.steps?.body;

  bool get _visible => widget.isVisible?.call() ?? true;

  /// Ob [_showRequestedDayAfterFrame] schon auf das nächste Bild wartet.
  bool _requestedDayScheduled = false;

  /// Seit wann die App im Hintergrund ist; null, solange sie sichtbar ist.
  DateTime? _hiddenAt;

  /// Nach der Rückkehr auf heute gewechselt, aber der Tab war verdeckt: Beim
  /// nächsten Anzeigen springt die Liste nach oben.
  bool _scrollToTopOnShow = false;

  DateTime _now() => (widget.clock ?? DateTime.now)();

  @override
  void initState() {
    super.initState();
    _dayHintDay = _viewModel.today;
    _viewModel.addListener(_onCalendarDay);
    widget.visibility?.addListener(_onVisibility);
    widget.refresh?.addListener(_onRefresh);
    widget.measurementImports?.weight?.changes.addListener(_onWeightImported);
    _lifecycle = AppLifecycleListener(onHide: _onHide, onResume: _onResume);
    _wasVisible = _visible;
    _scheduleMidnight();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _showRequestedDay();
      _reloadAll();
    });
  }

  /// Wählt einen von außen angefragten Tag und scrollt zu seinen Werten.
  void _showRequestedDay() {
    if (widget.takeRequestedDay?.call() case final day?) _selectFromGrid(day);
  }

  @override
  void didUpdateWidget(CalendarScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.visibility, widget.visibility)) {
      oldWidget.visibility?.removeListener(_onVisibility);
      widget.visibility?.addListener(_onVisibility);
    }
    if (!identical(oldWidget.refresh, widget.refresh)) {
      oldWidget.refresh?.removeListener(_onRefresh);
      widget.refresh?.addListener(_onRefresh);
    }
    if (!identical(oldWidget.measurementImports, widget.measurementImports)) {
      oldWidget.measurementImports?.weight?.changes.removeListener(
        _onWeightImported,
      );
      widget.measurementImports?.weight?.changes.addListener(_onWeightImported);
    }
  }

  @override
  void dispose() {
    widget.visibility?.removeListener(_onVisibility);
    widget.refresh?.removeListener(_onRefresh);
    widget.measurementImports?.weight?.changes.removeListener(
      _onWeightImported,
    );
    _lifecycle.dispose();
    _midnight?.cancel();
    _viewModel.dispose();
    _dayHint.dispose();
    _firstSteps?.dispose();
    _weekReview?.dispose();
    _yearReview?.dispose();
    super.dispose();
  }

  /// Lädt Kalender, Dashboard und Schritte neu.
  Future<void> _reloadAll() => Future.wait([
    _viewModel.load(),
    // Veröffentlicht die Kontoeinheit im Notifier der Einstellungen.
    readStatisticsWeightUnit(widget.training.preferences),
    if (widget.overview case final overview?) overview.load(),
    _refreshSteps(),
    _refreshBodyComposition(),
    ?widget.measurementImports?.runIfDue(),
    _refreshGoal(),
    ?_weekReview?.load(),
    ?_yearReview?.load(),
    _dayHint.load(),
    ?_firstSteps?.load(),
  ]);

  /// Zählt der Kalender einen neuen Tag als heute (Mitternacht, Rückkehr in
  /// die App, Zeitzone), braucht auch der Tageshinweis dessen Analyse, und
  /// „Dein Jahr“ gehört zum neuen Tag.
  void _onCalendarDay() {
    final today = _viewModel.today;
    if (today == _dayHintDay) return;
    _dayHintDay = today;
    unawaited(_dayHint.load());
    unawaited(_yearReview?.load());
  }

  /// Liest das lokal gesicherte Ziel. Ein Fehler lässt das Ziel des
  /// Dashboards stehen, statt das Neuladen abzubrechen.
  Future<void> _refreshGoal() async {
    final body = _body;
    if (body == null) return;
    double? goal;
    try {
      goal = (await body.read()).activeGoal?.value.targetWeightKg;
    } catch (_) {
      goal = null;
    }
    if (mounted && goal != _goalWeightKg) setState(() => _goalWeightKg = goal);
  }

  /// Liest die Schritte von heute live und zieht vergangene Check-ins nach;
  /// hat sich dabei etwas geändert, lädt der Kalender die Tage neu.
  Future<void> _refreshSteps() async {
    final steps = widget.steps;
    if (steps == null) return;
    final today = await steps.today();
    if (mounted && today != _todaySteps) setState(() => _todaySteps = today);
    if (await steps.syncRecent() > 0 && mounted) await _viewModel.load();
  }

  /// Zieht neue Waagenwerte aus Apple Health in die Check-ins; hat sich dabei
  /// etwas geändert, lädt der Kalender die Tage neu.
  Future<void> _refreshBodyComposition() async {
    final sync = widget.bodyComposition;
    if (sync == null) return;
    if (await sync.syncRecent() > 0 && mounted) await _viewModel.load();
  }

  /// Neue Gewichte aus Apple Health: nur die Tage neu laden, ohne erneuten
  /// Abgleich.
  void _onWeightImported() {
    unawaited(_reload());
  }

  /// Zeigt einen angefragten Tag erst nach dem nächsten Bild. Ein Tab-Wechsel
  /// schaltet Offstage und TickerMode erst dann um; vorher scrollte der
  /// Kalender unsichtbar mit stummgeschalteten Tickern.
  void _showRequestedDayAfterFrame() {
    if (_requestedDayScheduled) return;
    _requestedDayScheduled = true;
    WidgetsBinding.instance
      ..addPostFrameCallback((_) {
        _requestedDayScheduled = false;
        if (mounted && _visible) _showRequestedDay();
      })
      ..ensureVisualUpdate();
  }

  void _onVisibility() {
    final visible = _visible;
    if (visible && _scrollToTopOnShow) {
      _scrollToTopOnShow = false;
      WidgetsBinding.instance
        ..addPostFrameCallback((_) {
          if (mounted && _visible) _jumpToTop();
        })
        ..ensureVisualUpdate();
    }
    if (visible) _showRequestedDayAfterFrame();
    if (visible && !_wasVisible) _reloadAll();
    _wasVisible = visible;
  }

  void _onRefresh() {
    // Ein verdeckter Kalender lädt beim nächsten Anzeigen ohnehin neu.
    if (_visible) _reloadAll();
  }

  void _onHide() => _hiddenAt = _now();

  void _onResume() {
    final hiddenAt = _hiddenAt;
    _hiddenAt = null;
    // Face ID, Mitteilungen und Systemdialoge machen die App nur inaktiv,
    // nie verborgen; sie setzen den Tag daher nie zurück.
    if (hiddenAt != null &&
        _now().difference(hiddenAt) >= _returnToTodayAfter) {
      _returnToToday();
    }
    // Nach der Rückkehr in die App kann ein neuer Tag begonnen haben.
    if (_visible) {
      _reloadAll();
    } else {
      _viewModel.checkToday();
    }
    _scheduleMidnight();
  }

  /// Nach längerer Pause zählt wieder heute: Ein gestern angesehener Tag
  /// soll morgens nicht „Starten“ und die heutigen Werte verdecken. Liegt
  /// ein Vollbild oder Sheet über der Übersicht, bleibt alles, wie es ist.
  void _returnToToday() {
    final model = _viewModel;
    if (model.selected == model.today && model.isCurrentMonth) return;
    final route = ModalRoute.of(context);
    if (route != null && !route.isCurrent) return;
    if (Navigator.of(context, rootNavigator: true).canPop()) return;
    unawaited(model.goToToday());
    if (_visible) {
      _jumpToTop();
    } else {
      // Verdeckt laufen keine Ticker; erst beim Anzeigen springen.
      _scrollToTopOnShow = true;
    }
  }

  void _jumpToTop() {
    final scroll = PrimaryScrollController.maybeOf(context);
    if (scroll != null && scroll.hasClients) scroll.jumpTo(0);
  }

  /// Weckt kurz nach Mitternacht, damit „heute“ mitwandert, auch wenn die App
  /// über Nacht geöffnet bleibt.
  void _scheduleMidnight() {
    _midnight?.cancel();
    final now = DateTime.now();
    final next = DateTime(now.year, now.month, now.day + 1, 0, 0, 5);
    _midnight = Timer(next.difference(now), () {
      if (!mounted) return;
      _viewModel.checkToday();
      _scheduleMidnight();
    });
  }

  Future<void> _reload() async {
    if (!mounted) return;
    await Future.wait([
      _viewModel.load(),
      _dayHint.load(),
      ?_firstSteps?.load(),
    ]);
  }

  Future<void> _start(String planId) async {
    await startPlanWorkout(
      context,
      repository: widget.training,
      activeWorkout: widget.activeWorkout,
      planId: planId,
    );
    await _reload();
  }

  /// Öffnet das laufende Training aus der Karte „Heute“.
  Future<void> _resume() async {
    final running = widget.activeWorkout.active;
    if (running == null) return;
    await openWorkoutScreen(
      context,
      repository: widget.training,
      activeWorkout: widget.activeWorkout,
      workoutId: running.workoutId,
    );
    await _reload();
  }

  /// „Zählt als“ für einen Tag; ändert nur das Ernährungsziel.
  Future<void> _chooseDayKind(CalendarDay day) async {
    final nutrition = widget.nutrition;
    final target = day.nutritionTarget;
    if (nutrition == null || target == null || target.kind == null) return;
    final result = await showDayKindSheet(
      context,
      automatic: target.automaticKind,
      current: target.manual ? target.kind : null,
    );
    if (!result.changed || !mounted) return;
    try {
      await nutrition.setDayKind(day.date.toIso(), result.kind);
    } catch (_) {
      if (!mounted) return;
      await showGainerStackedDialog<bool>(
        context: context,
        title: 'Hinweis',
        message: 'Die Tagesart konnte nicht gespeichert werden.',
        actions: const [GainerDialogAction(label: 'OK', value: true)],
      );
      return;
    }
    if (mounted) await _viewModel.load();
  }

  Future<void> _openSchedule() async {
    final changed = await showTrainingScheduleSheet(
      context,
      repository: widget.training,
    );
    if (changed) await _reload();
  }

  Future<void> _openActions(
    ScheduledTraining training, {
    ScheduledTrainingChoice? choice,
  }) async {
    final projection = _viewModel.projection;
    if (projection == null) return;
    final changed = await showScheduledTrainingActions(
      context,
      repository: widget.training,
      projection: projection,
      training: training,
      choice: choice,
    );
    if (changed) await _reload();
  }

  Future<void> _applySequenceAction(SequenceAction action) async {
    final changed = await applySequenceAction(
      context,
      repository: widget.training,
      action: action,
    );
    if (changed) await _reload();
  }

  Future<void> _applyBreakChoice(TrainingBreakChoice choice) async {
    final projection = _viewModel.projection;
    if (projection == null) return;
    final changed = await applyTrainingBreakChoice(
      context,
      repository: widget.training,
      projection: projection,
      choice: choice,
    );
    if (changed) await _reload();
  }

  Future<void> _openWorkout(Workout workout) async {
    await openWorkoutScreen(
      context,
      repository: widget.training,
      activeWorkout: widget.activeWorkout,
      workoutId: workout.workoutId,
    );
    await _reload();
  }

  Future<void> _openCardio(CardioSession session) async {
    final cardio = widget.cardio;
    if (cardio == null) return;
    await openCardioDetail(context, cardio, session.sessionId);
    await _reload();
  }

  static const _scrollDuration = Duration(milliseconds: 300);

  Duration _scrollDurationOf(BuildContext context) =>
      MediaQuery.disableAnimationsOf(context) ? Duration.zero : _scrollDuration;

  /// Scrollt zum Kalender unten. Er ist das letzte Element; die Liste baut
  /// ihn womöglich erst beim Scrollen, daher erst ans Ende, dann ausrichten.
  Future<void> _scrollToCalendar() async {
    final scroll = PrimaryScrollController.maybeOf(context);
    if (scroll == null || !scroll.hasClients) return;
    // Bei reduzierter Bewegung springt die Liste, statt zu gleiten.
    final duration = _scrollDurationOf(context);
    if (duration == Duration.zero) {
      scroll.jumpTo(scroll.position.maxScrollExtent);
    } else {
      await scroll.animateTo(
        scroll.position.maxScrollExtent,
        duration: duration,
        curve: Curves.easeOutCubic,
      );
    }
    if (_monthGrid.currentContext case final grid? when grid.mounted) {
      await Scrollable.ensureVisible(grid, duration: duration);
    }
  }

  /// „Heute“ am Kalender: wählt heute und zeigt oben seine Werte.
  void _goToToday() {
    GainerHaptics.selection();
    _viewModel.goToToday();
    _scrollToTop();
  }

  /// Tag im Kalender unten gewählt: zurück nach oben zu seinen Werten.
  void _selectFromGrid(LocalDay date) {
    _viewModel.select(date);
    _scrollToTop();
  }

  void _scrollToTop() {
    final scroll = PrimaryScrollController.maybeOf(context);
    if (scroll == null || !scroll.hasClients) return;
    final duration = _scrollDurationOf(context);
    if (duration == Duration.zero) {
      scroll.jumpTo(0);
    } else {
      scroll.animateTo(0, duration: duration, curve: Curves.easeOutCubic);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _viewModel,
      builder: (context, _) {
        final model = _viewModel;
        return GainerScaffold(
          title: 'Übersicht',
          // Wochentag und Datum des gewählten Tages als Kennung über dem
          // Titel; der Tagesnavigator nennt ihn relativ („Heute“).
          eyebrow: calendarEyebrow(model.selected, model.today),
          // Eingeklappt steht neben dem Tagesnavigator kein zweiter Titel.
          collapsedTitle: false,
          onRefresh: _reloadAll,
          leading: GainerDayNavigator(
            pillKey: const ValueKey('calendar-date-pill'),
            date: model.selected.toDateTime(),
            label: gainerDayLabel(
              model.selected.toDateTime(),
              model.today.toDateTime(),
            ),
            onPrevious: () => model.select(model.selected.addDays(-1)),
            onNext: () => model.select(model.selected.addDays(1)),
            onPick: _scrollToCalendar,
          ),
          trailing: [
            GainerToolbarButton(
              key: const ValueKey('calendar-schedule'),
              // Öffnet direkt den Rhythmus, kein Mehr-Menü: daher kein „…“.
              // Nummerierte Liste wie die Reihenfolge „Tag 1, Tag 2 …“ im
              // Rhythmus; Pfeil-Symbole lasen sich wie Sync.
              icon: CupertinoIcons.list_number,
              semanticLabel: 'Trainingsrhythmus',
              onPressed: _openSchedule,
            ),
          ],
          children: _children(model),
        );
      },
    );
  }

  List<Widget> _children(CalendarViewModel model) {
    final colors = GainerDesign.colorsOf(context);
    final projection = model.projection;
    final day = model.selectedDay;
    final isToday = model.selected == model.today;
    return [
      if ((widget.onboarding, _firstSteps) case (
        final onboarding?,
        final steps?,
      ))
        _personalDataHint(onboarding, steps, isToday: isToday),
      if (model.errorMessage case final message?) ...[
        Text(
          message,
          style: GainerTypography.body.copyWith(color: colors.warning),
        ),
        const SizedBox(height: GainerSpacing.m),
      ],
      if ((widget.reviews.year, _yearReview) case (
        final feature?,
        final entry?,
      ))
        _yearReviewCard(feature, entry, model.selected),
      if (_weekReview case final review?)
        _weekReviewCard(review, model.selected),
      if ((widget.onboarding, _firstSteps)
          case (final onboarding?, final steps?) when isToday)
        _firstStepsCard(onboarding, steps, model),
      if (projection == null || day == null)
        if (model.isLoading)
          const Center(child: CupertinoActivityIndicator())
        else
          const SizedBox.shrink()
      else
        // Die Einheit folgt Änderungen in den Einstellungen sofort.
        ListenableBuilder(
          listenable: Listenable.merge([
            widget.training.preferences.weightUnit,
            _dayHint,
          ]),
          builder: (context, _) => _dayView(
            model,
            day,
            projection,
            widget.training.preferences.weightUnit.value,
          ),
        ),
      // Der Kalender steht unten: Meist interessiert der heutige Tag.
      const SizedBox(height: GainerSpacing.l),
      CalendarMonthGrid(
        key: _monthGrid,
        month: model.month,
        today: model.today,
        selected: model.selected,
        markersOf: (date) =>
            model.day(date)?.markersFor(model.today) ?? const [],
        onSelect: _selectFromGrid,
        onChangeMonth: model.changeMonth,
        // Das Datum steht oben im Tagesnavigator. Zurück zu heute führt
        // wie im iOS-Kalender „Heute“ am Kalender; in der Kopfzeile hätte der
        // Knopf den eingeklappten Titel verdrängt.
        onToday: model.selected == model.today && model.isCurrentMonth
            ? null
            : _goToToday,
        onShare: _monthShare(model),
      ),
    ];
  }

  /// Teilt den angezeigten Monat, wenn er vor dem laufenden liegt; den
  /// laufenden gibt es erst nach seinem Ende.
  VoidCallback? _monthShare(CalendarViewModel model) {
    final feature = widget.shareLinks;
    final current = LocalDay(model.today.year, model.today.month, 1);
    if (feature == null || !model.month.isBefore(current)) return null;
    return () => unawaited(
      showMonthShareLinkSheet(context, feature: feature, month: model.month),
    );
  }

  /// Karte „Dein Jahr“ über „Deine Woche“, vom 1. bis 31. Januar für heute.
  Widget _yearReviewCard(
    YearReviewFeature feature,
    YearReviewEntryViewModel entry,
    LocalDay selected,
  ) => ListenableBuilder(
    listenable: entry,
    builder: (context, _) {
      final review = entry.reviewOn(selected);
      if (review == null) return const SizedBox.shrink();
      return Padding(
        padding: const EdgeInsets.only(bottom: GainerSpacing.m),
        child: YearReviewEntryCard(
          review: review,
          onOpen: () => _openYearReview(feature),
          onDismiss: entry.dismiss,
        ),
      );
    },
  );

  /// Nach dem Rückblick laden Kalender und Karte neu: Eine Korrektur kann
  /// Trainings geändert haben.
  Future<void> _openYearReview(YearReviewFeature feature) async {
    await openYearReview(context, feature);
    if (mounted) await _reloadAll();
  }

  /// Karte „Deine Woche“ über den Tagespanels von heute, solange die
  /// Vorwoche Daten hat und auf diesem Gerät nicht gesehen wurde.
  Widget _weekReviewCard(WeekReviewViewModel review, LocalDay selected) =>
      ListenableBuilder(
        listenable: review,
        builder: (context, _) {
          if (!review.showCardOn(selected)) return const SizedBox.shrink();
          return Padding(
            padding: const EdgeInsets.only(bottom: GainerSpacing.m),
            child: WeekReviewCard(
              model: review,
              onOpen: () => showWeekReviewSheet(
                context,
                review,
                shareLinks: widget.shareLinks,
              ),
              onDismiss: () {
                GainerHaptics.selection();
                review.markSeen();
              },
            ),
          );
        },
      );

  /// Zeile „Persönliche Daten fehlen“; heute nicht neben „Erste Schritte“.
  Widget _personalDataHint(
    CalendarOnboarding onboarding,
    FirstStepsViewModel steps, {
    required bool isToday,
  }) => ListenableBuilder(
    listenable: steps,
    builder: (context, _) => isToday && steps.replacesPersonalDataHint
        ? const SizedBox.shrink()
        : PersonalDataHintCard(
            personalData: onboarding.personalData,
            onOpen: onboarding.openPersonalData,
          ),
  );

  Widget _firstStepsCard(
    CalendarOnboarding onboarding,
    FirstStepsViewModel steps,
    CalendarViewModel model,
  ) => ListenableBuilder(
    listenable: steps,
    builder: (context, _) {
      if (!steps.visible) return const SizedBox.shrink();
      return Padding(
        padding: const EdgeInsets.only(bottom: GainerSpacing.m),
        child: FirstStepsCard(
          done: steps.done,
          onOpen: (step) => _openFirstStep(step, onboarding, model),
          onDismiss: () {
            GainerHaptics.selection();
            unawaited(onboarding.firstSteps.finish());
          },
        ),
      );
    },
  );

  void _openFirstStep(
    FirstStep step,
    CalendarOnboarding onboarding,
    CalendarViewModel model,
  ) {
    switch (step) {
      case FirstStep.personalData:
        onboarding.openPersonalData();
      case FirstStep.plan:
        unawaited(_openStarterPlans());
      case FirstStep.weight:
        _openCheckIn(model)?.call();
      case FirstStep.nutritionTarget:
        unawaited(_openNutritionTarget(onboarding));
    }
  }

  Future<void> _openStarterPlans() async {
    await openStarterPlans(
      context,
      repository: widget.training,
      activeWorkout: widget.activeWorkout,
    );
    await _reload();
  }

  /// Der Rechner braucht ein Körperziel; ohne führt der Weg über den
  /// Zieleditor.
  Future<void> _openNutritionTarget(CalendarOnboarding onboarding) async {
    if (_openingTarget) return;
    _openingTarget = true;
    try {
      final calculator = onboarding.calculator;
      final ready = calculator != null && await calculator.hasActiveGoal();
      if (!mounted) return;
      if (!ready) {
        onboarding.openGoalEditor();
        return;
      }
      await showEnergyCalculatorSheet(context, feature: calculator);
    } finally {
      _openingTarget = false;
    }
    await _reload();
  }

  /// Karte „Heute wichtig“; null ohne Hinweis. Fehlen die Trainings, gälten
  /// erledigte Tage als verpasst, daher dann keine Karte.
  Widget? _dayHintCard(
    CalendarViewModel model,
    TrainingScheduleProjection projection,
    WeightUnit unit,
  ) {
    if (model.failedSources.contains(CalendarSource.training)) return null;
    final hint = _dayHint.hintFor(projection);
    if (hint == null) return null;
    return DayHintCard(
      hint: hint,
      today: projection.today,
      weightUnit: unit,
      onOpen: () => _openDayHint(hint, unit),
      onDismiss: () {
        GainerHaptics.selection();
        unawaited(_dayHint.dismiss(projection.today));
      },
    );
  }

  Future<void> _openDayHint(DayHint hint, WeightUnit unit) => switch (hint) {
    DeloadHint(:final exercise) ||
    StagnationHint(:final exercise) => _openExerciseAnalysis(exercise, unit),
    ShortNightHint() || RecoveryHint() => openTrainingAnalysis(
      context,
      repository: widget.training,
    ),
    MissedTrainingHint(:final training) => _openActions(training),
  };

  Future<void> _openExerciseAnalysis(
    ExerciseAnalysis exercise,
    WeightUnit unit,
  ) => Navigator.of(context).push<void>(
    CupertinoPageRoute<void>(
      builder: (_) =>
          TrainingAnalysisExerciseScreen(exercise: exercise, weightUnit: unit),
    ),
  );

  /// Öffnet den Check-in des gewählten Tages, ersatzweise den Körper-Tab;
  /// null, wenn es keins von beiden gibt.
  VoidCallback? _openCheckIn(CalendarViewModel model) {
    if (widget.onOpenCheckInDay case final open?) {
      return () => open(model.selected.toIso());
    }
    if (widget.onOpenArea case final open?) {
      return () => open(MobileArea.body);
    }
    return null;
  }

  Widget _dayView(
    CalendarViewModel model,
    CalendarDay day,
    TrainingScheduleProjection projection,
    WeightUnit unit,
  ) => CalendarDayView(
    day: day,
    today: model.today,
    projection: projection,
    overview: widget.overview,
    weightUnit: unit,
    onStart: _start,
    running: (controller: widget.activeWorkout, onResume: _resume),
    dayHint: _dayHintCard(model, projection, unit),
    onSetup: _openSchedule,
    onActions: _openActions,
    dayActions: (onSequence: _applySequenceAction, onBreak: _applyBreakChoice),
    onOpenWorkout: _openWorkout,
    onOpenCardio: widget.cardio == null ? null : _openCardio,
    onOpenNutrition: () =>
        widget.onOpenNutritionDay?.call(model.selected.toIso()),
    // Ohne Ziel null: Die Karten zeigen dann nur an, ohne Pfeil.
    onOpenCheckIn: _openCheckIn(model),
    onDayKind: () => _chooseDayKind(day),
    onOpenTraining: switch (widget.onOpenArea) {
      final open? => () => open(MobileArea.training),
      null => null,
    },
    liveSteps: _todaySteps,
    goalWeightKg: _goalWeightKg,
    exerciseNamesOf: model.exerciseNamesOf,
  );
}
