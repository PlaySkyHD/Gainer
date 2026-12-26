import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:provider/provider.dart';

import '../../../data/repositories/sync/sync_status.dart';
import '../../../domain/models/body/body_goal_progress.dart';
import '../../../domain/models/body/body_tracking.dart';
import '../../../domain/models/body/body_weight_format.dart';
import '../../../domain/models/german_number_format.dart';
import '../../../domain/models/health/recovery_baseline.dart';
import '../../../domain/models/nutrition/recalculation_hint.dart';
import '../../../domain/models/training/training_schedule.dart' show LocalDay;
import '../../../domain/models/training/workout_input.dart' show WeightUnit;
import '../../core/components/components.dart';
import '../../core/german_date_time.dart';
import '../../core/theme.dart';
import '../cardio/cardio_feature.dart';
import '../cardio/cardio_format.dart';
import '../cardio/cardio_hrv_measurement_screen.dart';
import '../nutrition/energy_calculator_labels.dart';
import '../nutrition/energy_calculator_sheet.dart';
import '../nutrition/energy_calculator_view_model.dart';
import '../progress/progress_view_model.dart';
import '../progress/today_overview.dart';
import '../progress/weight_age.dart';
import 'body_goal_progress_view.dart';
import 'body_goal_summary.dart';
import 'body_view_model.dart';
import 'body_weight_hero.dart';
import 'check_in_body_composition.dart';
import 'check_in_date_chips.dart';
import 'check_in_format.dart';
import 'check_in_tiles.dart';
import 'check_in_today_panel.dart';
import 'check_in_weight_panel.dart';
import 'measurements/body_progress_section.dart';
import 'recovery_section.dart';
import 'resting_history_card.dart';

const _checkInTitle = 'Check-in';

/// Platzhalter leerer Zahlenfelder.
const _emptyPlaceholder = 'Eintragen';

/// Geschütztes Leerzeichen zwischen Zahl und Einheit: „82,4 kg“ bricht bei
/// großer Schrift nicht zwischen Zahl und „kg“ um.
const _nbsp = ' ';

const _goalFieldKeys = {'startWeightKg', 'targetWeightKg'};
const _checkInFieldKeys = {
  'weightKg',
  'steps',
  'sleepMinutes',
  'bodyFatPercent',
  'leanBodyMassKg',
};

/// Vorschlag, den das erste Antippen einer leeren Schlafzeit übernimmt.
const _defaultBedMinutes = 23 * 60;
const _defaultWakeMinutes = 7 * 60;

/// Höchste Textskalierung in Segmenten, damit keine Beschriftung abbricht.
const _segmentMaxTextScale = 1.2;

/// Schnellwahl für das Zieldatum, gezählt ab heute.
const _targetDateWeeks = [8, 12, 16];

/// Vorwerte für Platzhalter und Ausreißer-Hinweis: höchstens so alt.
const _referenceMaxDays = 30;

/// Weicht ein Gewicht um mehr als diesen Anteil vom Vorwert ab, fragt der
/// Check-in vor dem Sichern nach (nur ein Hinweis, keine Validierung).
/// Übernommen wird ein Ausreißer nur über die ausdrückliche Bestätigung am
/// Hinweis, nie über ein weiteres „Sichern“.
const _outlierShare = 0.10;

const _fromCheckIn = 'aus dem Check-in';

class BodyScreen extends StatefulWidget {
  const BodyScreen({
    required this.viewModel,
    this.cardio,
    this.overview,
    this.clock,
    this.visibility,
    this.isVisible,
    this.syncStatus,
    super.key,
  });

  final BodyViewModel viewModel;

  /// Dashboard mit Gewichtsverlauf; mit ihm zeigt der Tab oben dieselbe
  /// Gewichtskarte wie der Kalender, ohne ihn eine Karte aus den Check-ins.
  final ProgressViewModel? overview;

  /// Pulsgurt und Check-in für die HRV-Messung; ohne Wert entfällt der Einstieg.
  final CardioFeature? cardio;

  /// Uhr für „heute“; Tests setzen einen festen Tag. Standard: [DateTime.now].
  final DateTime Function()? clock;

  /// Meldet Tab-Wechsel; zusammen mit [isVisible] holt der Tab einen
  /// verpassten Sync nach, sobald er wieder sichtbar ist.
  final Listenable? visibility;
  final bool Function()? isVisible;

  /// Sync-Stand des Kontos. Erreicht ein Sync den Server, lädt der Tab den
  /// Gewichtsverlauf neu, damit ein gerade gesicherter Check-in darin steht.
  final ValueListenable<SyncStatus>? syncStatus;

  @override
  State<BodyScreen> createState() => _BodyScreenState();
}

class _BodyScreenState extends State<BodyScreen> {
  late final TextEditingController _startWeight = TextEditingController();
  late final TextEditingController _targetWeight = TextEditingController();

  /// Gewicht im Check-in; setzt die Eingabe wie eine Anzeige (Kerning).
  late final TextEditingController _checkInWeight =
      GainerReadoutTextController();

  /// Gewichtsfeld im Check-in; ein neuer Check-in setzt den Fokus hinein.
  final _checkInWeightFocus = FocusNode();
  final _composition = CheckInBodyComposition();
  BodyGoalKind _kind = BodyGoalKind.maintain;

  /// Eingabeeinheit im Editor; startet bei jedem Öffnen in der Kontoeinheit.
  BodyWeightUnit _unit = BodyWeightUnit.kilograms;

  /// Vorbelegung des Haltegewichts beim Wechsel zu „Halten“ mit ihrer
  /// Herkunft. Bleibt sie unverändert, bringt ein Wechsel zurück das vorige
  /// Zielgewicht ([_targetBeforeMaintain]) wieder.
  String? _maintainPrefill;
  String? _maintainSource;
  String? _targetBeforeMaintain;

  /// Gespeichertes Halten-Ziel beim Öffnen und sein Haltegewicht als Text:
  /// Bleibt das Haltegewicht gleich, sichert der Editor das gespeicherte
  /// Startgewicht unverändert, statt es still umzuschreiben.
  BodyGoal? _openedMaintain;
  String _openedTargetText = '';
  late DateTime _startDate = _now();
  DateTime? _targetDate;
  late DateTime _checkInDate = _now();

  /// Sind die Zeilen Zu Bett, Aufgestanden und Dauer unter der Kachel
  /// „Schlaf“ aufgeklappt?
  bool _sleepOpen = false;

  /// Zählt die Speicherversuche; ein erneutes „Sichern“ ohne Gewicht sagt
  /// den Feldfehler noch einmal an.
  int _saveAttempts = 0;

  /// Ausreißer-Rückfrage im Sheet; nach dem Erscheinen holt das Sheet sie
  /// ins Bild, auch über der Tastatur eines kleinen iPhones.
  final _outlierKey = GlobalKey();

  // Schlaf als Minuten seit Mitternacht; null = nicht gesetzt.
  int? _bedMinutes;
  int? _wakeMinutes;
  int? _existingSleepMinutes;
  bool _sleepFromHealth = false;

  /// Schlaf aus Health als echte Zeitpunkte. Gilt, solange [_sleepFromHealth]
  /// gesetzt ist; aus den Uhrzeiten allein ist die doppelte Herbststunde
  /// mehrdeutig.
  ({DateTime bedtime, DateTime wake})? _healthSleep;
  String? _healthWeightText;
  int _healthToken = 0;
  StateSetter? _sheetSetState;

  /// Läuft gerade ein Check-in-Editor? Dann wartet eine neue Anfrage.
  bool _editorOpen = false;

  /// Ist der Ziel-Editor offen? Dann öffnet keine Anfrage den Check-in.
  bool _goalEditorOpen = false;

  /// Zählt jedes Öffnen des Check-ins; ein später Autofokus gilt nur für
  /// das Öffnen, das ihn angefordert hat.
  int _checkInOpening = 0;

  /// Wartet ein Autofokus auf die Health-Antwort? Jede Berührung des Sheets
  /// und jeder Datumswechsel heben ihn auf.
  bool _autofocusPending = false;

  /// Gewichtseingabe beim letzten Sichern; der Feldfehler gilt nur für sie.
  String? _weightAtSave;

  /// Eingabe, zu der der Ausreißer-Hinweis gerade steht; jede Änderung im
  /// Feld hebt ihn auf.
  String? _outlierText;

  /// Ausdrücklich bestätigter Ausreißer dieses Editors („824 kg ist
  /// richtig“); er fragt nicht noch einmal.
  String? _confirmedOutlierText;

  DateTime _now() => (widget.clock ?? DateTime.now)();

  @override
  void initState() {
    super.initState();
    widget.viewModel.addListener(_onCheckInRequest);
    _checkInWeight.addListener(_onCheckInWeightChanged);
    widget.visibility?.addListener(_onVisibility);
    widget.syncStatus?.addListener(_onSyncStatus);
    _syncedAt = widget.syncStatus?.value.lastSyncedAtUtc;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      widget.viewModel.load();
      final overview = widget.overview;
      if (overview != null &&
          overview.dashboard == null &&
          !overview.isLoading) {
        overview.load();
      }
      _onCheckInRequest();
    });
  }

  /// Öffnet den Check-in eines Tages, den der Kalender angefordert hat. Nach
  /// dem Frame, damit der Tab-Wechsel zuerst sichtbar ist.
  void _onCheckInRequest() {
    if (widget.viewModel.todayCheckInRequested ||
        widget.viewModel.goalEditorRequested) {
      _scheduleTodayRequest();
    }
    if (widget.viewModel.requestedCheckInDate == null || _editorOpen) return;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted || _editorOpen) return;
      final date = DateTime.tryParse(
        widget.viewModel.takeCheckInRequest() ?? '',
      );
      if (date == null) return;
      await _openCheckIn(widget.viewModel, day: date);
    });
  }

  /// Ob [_onTodayRequest] und [_onGoalRequest] schon auf das nächste Bild
  /// warten.
  bool _todayRequestScheduled = false;

  void _scheduleTodayRequest() {
    if (_todayRequestScheduled) return;
    _todayRequestScheduled = true;
    WidgetsBinding.instance
      ..addPostFrameCallback((_) {
        _todayRequestScheduled = false;
        if (!mounted) return;
        _onTodayRequest();
        _onGoalRequest();
      })
      ..ensureVisualUpdate();
  }

  /// Widget oder Kurzbefehl: öffnet das Formular von heute, wenn heute noch
  /// kein Check-in gesichert ist und nichts anderes offen ist. Bis das erste
  /// Laden fertig ist (Kaltstart), wartet die Anfrage; danach gilt sie genau
  /// einmal, auch wenn sie nichts öffnet.
  void _onTodayRequest() {
    final model = widget.viewModel;
    if (!model.todayCheckInRequested) return;
    if (model.snapshot == null && model.errorMessage == null) return;
    model.takeTodayCheckInRequest();
    if (model.snapshot == null ||
        _todayEntry(model) != null ||
        _editorOpen ||
        _goalEditorOpen ||
        Navigator.of(context, rootNavigator: true).canPop()) {
      return;
    }
    unawaited(_openCheckIn(model));
  }

  /// „Erste Schritte“: öffnet den Zieleditor, wie [_onTodayRequest] erst nach
  /// dem Laden und nur, wenn nichts anderes offen ist.
  void _onGoalRequest() {
    final model = widget.viewModel;
    if (!model.goalEditorRequested) return;
    if (model.snapshot == null && model.errorMessage == null) return;
    model.goalEditorRequested = false;
    if (model.snapshot == null ||
        _editorOpen ||
        _goalEditorOpen ||
        Navigator.of(context, rootNavigator: true).canPop()) {
      return;
    }
    unawaited(_openGoal(model));
  }

  @override
  void didUpdateWidget(BodyScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.visibility, widget.visibility)) {
      oldWidget.visibility?.removeListener(_onVisibility);
      widget.visibility?.addListener(_onVisibility);
    }
    if (!identical(oldWidget.syncStatus, widget.syncStatus)) {
      oldWidget.syncStatus?.removeListener(_onSyncStatus);
      widget.syncStatus?.addListener(_onSyncStatus);
      _syncedAt = widget.syncStatus?.value.lastSyncedAtUtc;
      _overviewReloadPending = false;
    }
  }

  /// Letzter Server-Sync, nach dem dieser Tab den Verlauf geladen hat.
  DateTime? _syncedAt;

  /// Ein Sync kam, während der Tab verdeckt war; beim Anzeigen nachladen.
  bool _overviewReloadPending = false;

  bool get _visible => widget.isVisible?.call() ?? true;

  /// Nur ein Sync, der den Server erreicht hat, bringt einen neuen Verlauf;
  /// wartende lokale Änderungen allein laden nichts.
  void _onSyncStatus() {
    final syncedAt = widget.syncStatus?.value.lastSyncedAtUtc;
    if (syncedAt == null || syncedAt == _syncedAt) return;
    _syncedAt = syncedAt;
    if (_visible) {
      _overviewReloadPending = false;
      unawaited(widget.overview?.load());
    } else {
      _overviewReloadPending = true;
    }
  }

  void _onVisibility() {
    if (!_overviewReloadPending || !_visible) return;
    _overviewReloadPending = false;
    unawaited(widget.overview?.load());
  }

  @override
  void dispose() {
    widget.viewModel.removeListener(_onCheckInRequest);
    widget.visibility?.removeListener(_onVisibility);
    widget.syncStatus?.removeListener(_onSyncStatus);
    for (final controller in [_startWeight, _targetWeight, _checkInWeight]) {
      controller.dispose();
    }
    _checkInWeightFocus.dispose();
    _composition.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ChangeNotifierProvider.value(
    value: widget.viewModel,
    child: Consumer<BodyViewModel>(
      // Auch das Dashboard baut neu auf: Kommt es nach dem ersten Bild, ersetzt
      // seine Gewichtskarte die Karte aus den Check-ins.
      builder: (context, model, _) => ListenableBuilder(
        listenable: Listenable.merge([model.weightUnit, ?widget.overview]),
        builder: (context, _) => _screen(model),
      ),
    ),
  );

  Widget _screen(BodyViewModel model) => GainerScaffold(
    title: _checkInTitle,
    trailing: [
      GainerToolbarButton(
        key: const ValueKey('body-open-checkin'),
        icon: CupertinoIcons.add,
        semanticLabel: 'Check-in eintragen',
        onPressed: model.isSaving ? null : () => _openCheckIn(model),
      ),
    ],
    children: [
      if (model.isLoading && model.snapshot == null)
        const Center(child: CupertinoActivityIndicator()),
      if (model.errorMessage != null)
        _NoticeCard(
          key: const ValueKey('body-error'),
          message: model.errorMessage!,
        ),
      // Zuerst der Zustand von heute, erst darunter der Gewichtsverlauf. Mit
      // Eintrag steht „Heute erfasst“ als Kopfzeile im Gewichtspanel.
      if (model.snapshot != null) ...[
        if (_todayPanel(model) case final panel?) ...[
          panel,
          if (_waitingResting(model) case final waiting?) ...[
            const SizedBox(height: GainerSpacing.s),
            waiting,
          ],
          const SizedBox(height: GainerSpacing.l),
        ],
        _hero(model),
        const SizedBox(height: GainerSpacing.l),
      ],
      if (_todayRows(model) case final rows when rows.isNotEmpty) ...[
        GainerGroupedSection(header: 'Heute', children: rows),
        const SizedBox(height: GainerSpacing.l),
      ],
      if (_recovery(model) case final recovery?) ...[
        RecoverySection(assessment: recovery),
        const SizedBox(height: GainerSpacing.l),
      ],
      GainerGroupedSection(header: 'Körperziel', children: _goalRows(model)),
      const SizedBox(height: GainerSpacing.l),
      BodyProgressSection(
        measurements: model.measurements,
        photos: model.photos,
        clock: _now,
      ),
      if (_restingCard(model) case final card?) ...[
        const SizedBox(height: GainerSpacing.l),
        card,
      ],
      const SizedBox(height: GainerSpacing.l),
      const GainerSectionHeader(title: 'Verlauf'),
      const SizedBox(height: GainerSpacing.xs),
      _history(model, isLoading: model.isLoading),
    ],
  );

  /// Heutiger Check-in, falls vorhanden.
  DailyCheckIn? _todayEntry(BodyViewModel model) =>
      _checkInFor(model, _dateOnly(_now()));

  /// Wird oben die Gewichtskarte des Dashboards gezeigt?
  bool get _showsOverview => widget.overview?.dashboard != null;

  /// Gewicht als Held: die Dashboard-Karte mit Verlauf, sonst das zuletzt
  /// eingetragene Gewicht. Mit Check-in von heute trägt sie die Kopfzeile
  /// „Heute erfasst“ mit „Bearbeiten“ (Council R4 N4).
  Widget _hero(BodyViewModel model) {
    final today = _todayEntry(model);
    final unit = model.weightUnit.value;
    // Öffnet den Check-in von heute zum Bearbeiten; beim Sichern gesperrt.
    final VoidCallback? edit = model.isSaving
        ? null
        : () => _openCheckIn(model);
    final recorded = today == null
        ? null
        : CheckInRecordedHeader(
            weightKg: today.weightKg,
            unit: unit,
            onEdit: edit,
          );
    if (widget.overview case final overview? when overview.dashboard != null) {
      return TodayWeightOverview(
        viewModel: overview,
        today: _now(),
        todayWeightKg: today?.weightKg,
        todayBodyFatPercent: today?.bodyFatPercent,
        todayLeanBodyMassKg: today?.leanBodyMassKg,
        // Wie das Gewicht von heute: das lokal gesicherte Ziel gilt sofort,
        // auch bevor das Dashboard es kennt.
        goalWeightKg: model.snapshot?.activeGoal?.value.targetWeightKg,
        weightUnit: unit,
        // Der Fortschritt steht hier unter „Körperziel“.
        checkIn: WeightPanelInCheckIn(recordedHeader: recorded),
      );
    }
    final latest = model.snapshot?.checkIns.firstOrNull?.value;
    return BodyWeightHero(
      latestWeightKg: latest?.weightKg,
      latestDate: DateTime.tryParse(latest?.localDate ?? ''),
      today: _now(),
      unit: unit,
      targetWeightKg: model.snapshot?.activeGoal?.value.targetWeightKg,
      header: recorded,
    );
  }

  List<Widget> _goalRows(BodyViewModel model) {
    final snapshot = model.snapshot;
    if (snapshot == null) {
      return [
        GainerListRow(
          title: model.isLoading
              ? 'Zieldaten werden geladen …'
              : 'Zieldaten sind nicht verfügbar.',
        ),
      ];
    }
    final goal = snapshot.activeGoal?.value;
    if (goal == null) {
      return [
        GainerListRow(
          key: const ValueKey('body-open-goal'),
          title: 'Körperziel festlegen',
          leadingIcon: CupertinoIcons.scope,
          showChevron: true,
          onTap: () => _openGoal(model),
        ),
      ];
    }
    final target = DateTime.tryParse(goal.targetDate ?? '');
    return [
      GainerListRow(
        key: const ValueKey('body-open-goal'),
        title: EnergyLabels.bodyGoal(goal.kind),
        subtitle: target == null
            ? null
            : 'Bis ${formatGermanDate(target, today: _now())}',
        value: _goalWeights(goal),
        leadingIcon: CupertinoIcons.scope,
        showChevron: true,
        onTap: () => _openGoal(model),
      ),
      ?_goalProgress(snapshot.checkIns.map((item) => item.value), goal),
      // Eine Ablesung, keine Aktion: der Wert als Anzeige unter dem Titel.
      if (model.observedExpenditureKcal case final kilocalories?)
        ObservedExpenditureReading(
          key: const ValueKey('body-observed-expenditure'),
          kilocalories: kilocalories,
        ),
      if (model.energyCalculator case final feature?)
        _calculatorRow(model, feature),
    ];
  }

  /// „84 → 78 kg“ in der Kontoeinheit; „Halten“ nur das gehaltene Gewicht.
  String _goalWeights(BodyGoal goal) {
    if (goal.kind == BodyGoalKind.maintain) {
      return _formatWeight(goal.targetWeightKg);
    }
    final unit = widget.viewModel.weightUnit.value;
    return '${formatGermanNumber(unit.fromKg(goal.startWeightKg))} → '
        '${_formatWeight(goal.targetWeightKg)}';
  }

  /// „Kalorienziel berechnen“; mit Hinweis zur Neuberechnung dessen Frage
  /// und Grund, und der Rechner öffnet als Neuberechnung.
  Widget _calculatorRow(BodyViewModel model, EnergyCalculatorFeature feature) {
    final hint = model.recalculationHint;
    return GainerListRow(
      key: const ValueKey('body-calculate-energy'),
      title: hint == null
          ? 'Kalorienziel berechnen'
          : EnergyLabels.recalculationQuestion,
      subtitle: hint == null ? null : EnergyLabels.recalculationReason(hint),
      leadingIcon: CupertinoIcons.flame,
      showChevron: true,
      onTap: () => _calculate(model, feature, hint),
    );
  }

  Future<void> _calculate(
    BodyViewModel model,
    EnergyCalculatorFeature feature,
    RecalculationHint? hint,
  ) async {
    final adopted = await showEnergyCalculatorSheet(
      context,
      feature: feature,
      recalculation: hint,
    );
    if (adopted && mounted) unawaited(model.refreshRecalculationHint());
  }

  /// Nach dem Sichern eines Körperziels: Kalorienziel jetzt berechnen?
  Future<void> _offerCalculator(BodyViewModel model) async {
    final feature = model.energyCalculator;
    if (feature == null || !mounted) return;
    final calculate = await showEnergyCalculatorOffer(context);
    if (calculate && mounted) await _calculate(model, feature, null);
  }

  Widget? _restingCard(BodyViewModel model) {
    final snapshot = model.snapshot;
    final cardio = widget.cardio;
    final canMeasure = cardio != null && cardio.body != null;
    final entries = snapshot?.restingEntries ?? const <RestingEntry>[];
    if (!canMeasure && entries.isEmpty) return null;
    return RestingHistoryCard(
      entries: entries,
      today: _now(),
      onMeasure: canMeasure
          ? () async {
              await openHrvMeasurement(context, cardio);
              if (mounted) await widget.viewModel.load();
            }
          : null,
    );
  }

  /// Zustand von heute ganz oben (R5 E #9): ohne Check-in „Heute noch nicht
  /// gewogen“ mit der Signaltaste „Check-in eintragen“. Mit Check-in null:
  /// Dann steht „Heute erfasst“ mit „Bearbeiten“ als Kopfzeile im
  /// Gewichtspanel ([_hero]). Das „+“ oben bleibt immer.
  Widget? _todayPanel(BodyViewModel model) {
    if (_todayEntry(model) != null) return null;
    final today = _dateOnly(_now());
    final latest = model.snapshot?.checkIns
        .map((item) => item.value)
        .where((value) => value.localDate.compareTo(today) < 0)
        .firstOrNull;
    return CheckInTodayPanel(
      latest: latest == null
          ? null
          : (date: latest.localDate, weightKg: latest.weightKg),
      now: _now(),
      unit: model.weightUnit.value,
      // Öffnet den neuen Check-in von heute.
      onOpen: model.isSaving ? null : () => _openCheckIn(model),
    );
  }

  /// Ohne Check-in von heute: ein heute schon gemessener Ruhewert, der auf
  /// den Check-in wartet; sonst null.
  Widget? _waitingResting(BodyViewModel model) {
    final snapshot = model.snapshot;
    if (snapshot == null || _todayEntry(model) != null) return null;
    final today = _dateOnly(_now());
    final waiting = snapshot.pendingResting
        .where((item) => item.localDate == today)
        .firstOrNull;
    if (waiting == null) return null;
    return GainerGroupedSection(
      children: [
        GainerListRow(
          key: const ValueKey('body-pending-resting'),
          title: 'Ruhepuls und HRV',
          subtitle: 'wartet auf Check-in',
          value: _restingText(waiting),
        ),
      ],
    );
  }

  /// Ziel-Fortschritt unter der Zielzeile (R5 F.2) aus dem lokalen Ziel und
  /// den lokalen Check-ins.
  Widget? _goalProgress(Iterable<DailyCheckIn> checkIns, BodyGoal goal) {
    final BodyGoalTarget target = (
      kind: goal.kind,
      startWeightKg: goal.startWeightKg,
      targetWeightKg: goal.targetWeightKg,
      startDate: goal.startDate,
      targetDate: goal.targetDate,
    );
    final progress = BodyGoalProgress.evaluate(
      goal: target,
      weights: [
        for (final entry in checkIns)
          (date: entry.localDate, weightKg: entry.weightKg),
      ],
      today: _dateOnly(_now()),
    );
    if (progress == null) return null;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        GainerSpacing.m,
        GainerSpacing.s,
        GainerSpacing.m,
        GainerSpacing.m,
      ),
      child: BodyGoalProgressView(
        progress: progress,
        goal: target,
        unit: widget.viewModel.weightUnit.value,
      ),
    );
  }

  /// Vergleich von heute mit dem eigenen Schnitt; null ohne Werte.
  RecoveryAssessment? _recovery(BodyViewModel model) {
    final snapshot = model.snapshot;
    if (snapshot == null) return null;
    final assessment = RecoveryAssessment.of(
      LocalDay.of(_now()),
      checkIns: [for (final item in snapshot.checkIns) item.value],
      recoveryDays: snapshot.recoveryDays,
    );
    return RecoverySection.hasData(assessment) ? assessment : null;
  }

  /// Weitere Werte von heute unter dem Titel „Heute“; das Gewicht und
  /// „Bearbeiten“ stehen im Panel oben ([_todayPanel]).
  List<Widget> _todayRows(BodyViewModel model) {
    final snapshot = model.snapshot;
    if (snapshot == null) {
      return [
        GainerListRow(
          title: model.isLoading
              ? 'Check-in wird geladen …'
              : 'Check-in konnte nicht geladen werden.',
        ),
      ];
    }
    final entry = _todayEntry(model);
    if (entry == null) return const [];
    final origin = _recovery(model) == null ? null : _fromCheckIn;
    return [
      // Die Dashboard-Karte zeigt Körperfett und fettfreie Masse selbst.
      if (!_showsOverview)
        for (final line in bodyCompositionLines(
          entry,
          widget.viewModel.weightUnit.value,
        ))
          GainerListRow(title: line.label, value: line.value),
      // Alte Check-ins konnten die gegessenen Kalorien selbst erfassen. Der
      // Wert ist nicht die Summe aus dem Essen-Tab und sagt das auch.
      if (entry.caloriesKcal case final calories?)
        GainerListRow(
          key: const ValueKey('body-today-legacy-calories'),
          title: 'Kalorien gegessen',
          subtitle: 'Check-in-Wert, nicht aus Essen',
          value: '${formatGermanNumber(calories, maxDecimals: 0)} kcal',
        ),
      if (entry.steps case final steps?)
        GainerListRow(title: 'Schritte', value: formatStepCount(steps)),
      // Der Schlaf steht mit Vergleich unter „Erholung“. Ruhepuls und HRV des
      // Check-ins sind eigene Messungen und nennen neben „Erholung“ ihre
      // Herkunft.
      if (entry.restingHeartRateBpm case final rate?)
        GainerListRow(
          title: 'Ruhepuls',
          subtitle: origin,
          value: formatBpm(rate),
        ),
      if (entry.restingHrvMs case final hrv?)
        GainerListRow(title: 'HRV (RMSSD)', subtitle: origin, value: '$hrv ms'),
    ];
  }

  String _restingText(RestingEntry entry) => [
    if (entry.restingHeartRateBpm case final rate?) formatBpm(rate),
    if (entry.restingHrvMs case final hrv?) '$hrv ms',
  ].join(' · ');

  Widget _history(BodyViewModel model, {required bool isLoading}) {
    final snapshot = model.snapshot;
    if (snapshot == null) {
      return const GainerGroupedSection(
        children: [GainerListRow(title: 'Verlauf wird geladen …')],
      );
    }
    final entries = snapshot.checkIns;
    final goals = snapshot.goalHistory;
    if (entries.isEmpty && goals.isEmpty) {
      // Die Zeile sagt selbst, was hier erscheint; keine Fußnote dazu.
      return GainerGroupedSection(
        children: [
          GainerListRow(
            title: isLoading
                ? 'Verlauf wird geladen …'
                : 'Noch keine Check-ins',
          ),
        ],
      );
    }
    final today = _now();
    return GainerGroupedSection(
      children: [
        for (final item in goals)
          GainerListRow(
            title: 'Ziel: ${EnergyLabels.bodyGoal(item.value.kind)}',
            subtitle: switch (DateTime.tryParse(item.value.startDate)) {
              final start? => 'Ab ${formatGermanDate(start, today: today)}',
              null => null,
            },
            value: _goalWeights(item.value),
          ),
        if (entries.isEmpty)
          const GainerListRow(title: 'Noch keine Check-ins gespeichert.'),
        for (final item in entries.take(10))
          GainerListRow(
            key: ValueKey('body-history-${item.value.localDate}'),
            title: _mediumDate(item.value.localDate, weekday: true),
            value: _historyValue(item.value),
            showChevron: true,
            // Öffnet den Check-in dieses Tages zum Ansehen und Ändern.
            onTap: model.isSaving
                ? null
                : () => _openCheckIn(
                    model,
                    day: DateTime.parse(item.value.localDate),
                  ),
          ),
      ],
    );
  }

  /// Gewicht, bei gemessenem Körperfett dahinter „· 15,2 % KF“.
  String _historyValue(DailyCheckIn entry) {
    final fat = entry.bodyFatPercent;
    final weight = _formatWeight(entry.weightKg);
    return fat == null ? weight : '$weight · ${formatBodyFatPercent(fat)} KF';
  }

  Future<void> _openGoal(BodyViewModel model) async {
    _unit = bodyWeightUnitOf(model.weightUnit.value);
    final value = model.snapshot?.activeGoal?.value;
    _kind = value?.kind ?? BodyGoalKind.maintain;
    // Das erste Ziel startet beim jüngsten, frischen Check-in.
    final recent = _recentCheckIn(model);
    _startWeight.text = switch ((value, recent)) {
      (final goal?, _) => _editableWeight(
        weightForDisplay(goal.startWeightKg, _unit),
      ),
      (null, final entry?) => _editableWeight(
        weightForDisplay(entry.weightKg, _unit),
      ),
      (null, null) => '',
    };
    _targetWeight.text = value == null
        ? ''
        : _editableWeight(weightForDisplay(value.targetWeightKg, _unit));
    _startDate = DateTime.tryParse(value?.startDate ?? '') ?? _now();
    _targetDate = DateTime.tryParse(value?.targetDate ?? '');
    _openedMaintain = value?.kind == BodyGoalKind.maintain ? value : null;
    _openedTargetText = _targetWeight.text;
    _clearMaintainPrefill();
    // Das erste Ziel startet bei „Halten“: das gehaltene Gewicht wie beim
    // Wechsel dorthin vorbelegen.
    if (value == null && _kind == BodyGoalKind.maintain) {
      _prefillMaintain(model);
    }
    _goalEditorOpen = true;
    try {
      await _showEditor(model, goal: true);
    } finally {
      _goalEditorOpen = false;
    }
  }

  /// Jüngster Check-in, solange er jünger als 7 Tage ist (ab 7 Tagen zeigt
  /// die Gewichtskarte sein Alter als veraltet).
  DailyCheckIn? _recentCheckIn(BodyViewModel model) {
    final latest = model.snapshot?.checkIns.firstOrNull?.value;
    if (latest == null) return null;
    final age = WeightAge.fromDate(latest.localDate, _now());
    return age.severity == WeightAgeSeverity.stale ? null : latest;
  }

  /// Öffnet den Check-in für [day], ohne Angabe für heute.
  Future<void> _openCheckIn(BodyViewModel model, {DateTime? day}) async {
    final date = day ?? _now();
    _unit = bodyWeightUnitOf(model.weightUnit.value);
    _checkInDate = DateTime(date.year, date.month, date.day);
    _prefillCheckIn(model, _checkInDate);
    final health = _loadHealth(model, _checkInDate);
    final opening = ++_checkInOpening;
    final openedDate = _checkInDate;
    // Nur ein neuer Check-in startet im Gewichtsfeld; Bearbeiten nicht.
    _autofocusPending = _checkInFor(model, _dateOnly(_checkInDate)) == null;
    unawaited(health.then((_) => _autofocusWeight(opening, openedDate)));
    _editorOpen = true;
    try {
      await _showEditor(model, goal: false);
    } finally {
      _editorOpen = false;
    }
  }

  /// Setzt nach der Health-Antwort den Fokus ins leere Gewichtsfeld, damit
  /// morgens nur noch Zahl und „Sichern“ fehlen. Unterbleibt, sobald Health
  /// ein Gewicht eingetragen hat, das Sheet berührt wurde, das Datum
  /// wechselte, etwas darüber liegt oder VoiceOver läuft.
  void _autofocusWeight(int opening, DateTime date) {
    if (!mounted || !_autofocusPending) return;
    WidgetsBinding.instance
      ..addPostFrameCallback((_) {
        final field = _checkInWeightFocus.context;
        if (!mounted ||
            !_editorOpen ||
            !_autofocusPending ||
            opening != _checkInOpening ||
            _checkInDate != date ||
            _checkInWeight.text.trim().isNotEmpty ||
            field == null ||
            ModalRoute.of(field)?.isCurrent != true ||
            MediaQuery.accessibleNavigationOf(context)) {
          return;
        }
        _autofocusPending = false;
        _checkInWeightFocus.requestFocus();
      })
      ..ensureVisualUpdate();
  }

  DailyCheckIn? _checkInFor(BodyViewModel model, String localDate) => model
      .snapshot
      ?.checkIns
      .where((item) => item.value.localDate == localDate)
      .firstOrNull
      ?.value;

  /// Füllt Gewicht und Schlaf aus Apple Health vor, ohne Eingaben zu überschreiben.
  Future<void> _loadHealth(BodyViewModel model, DateTime date) async {
    final token = ++_healthToken;
    final loaded = await model.loadCheckInHealth(_dateOnly(date));
    if (loaded == null || !mounted || token != _healthToken) return;
    if (_checkInWeight.text.trim().isEmpty && loaded.weightKg != null) {
      final text = _editableWeight(weightForDisplay(loaded.weightKg!, _unit));
      _checkInWeight.text = text;
      _healthWeightText = text;
    }
    final weight = _parseEditableDouble(_checkInWeight);
    _composition.applyHealth(
      loaded,
      fromKg: (kg) => weightForDisplay(kg, _unit),
      weightKg: weight == null ? null : weightToKilograms(weight, _unit),
    );
    if (_bedMinutes == null && _wakeMinutes == null && loaded.sleep != null) {
      final bed = loaded.sleep!.bedtimeUtc.toLocal();
      final wake = loaded.sleep!.wakeUtc.toLocal();
      _bedMinutes = bed.hour * 60 + bed.minute;
      _wakeMinutes = wake.hour * 60 + wake.minute;
      _healthSleep = (bedtime: bed, wake: wake);
      _sleepFromHealth = true;
    }
    _sheetSetState?.call(() {});
  }

  void _prefillCheckIn(BodyViewModel model, DateTime date) {
    final existing = _checkInFor(model, _dateOnly(date));
    _checkInWeight.text = existing == null
        ? ''
        : _editableWeight(weightForDisplay(existing.weightKg, _unit));
    _healthWeightText = null;
    _weightAtSave = null;
    _clearOutlier();
    _confirmedOutlierText = null;
    _composition.reset(existing, (kg) => weightForDisplay(kg, _unit));
    _bedMinutes = null;
    _wakeMinutes = null;
    _existingSleepMinutes = existing?.sleepMinutes;
    _sleepFromHealth = false;
    _healthSleep = null;
    _sleepOpen = false;
  }

  /// Formular-Sheet für Ziel oder Check-in; „Sichern“ ist die Abschlussaktion.
  /// Ohne feste Höhe: das Sheet passt sich dem Inhalt an und scrollt bei Bedarf.
  Future<void> _showEditor(BodyViewModel model, {required bool goal}) async {
    try {
      await _presentEditor(model, goal: goal);
    } finally {
      _sheetSetState = null;
      _healthToken++;
    }
  }

  Future<void> _presentEditor(BodyViewModel model, {required bool goal}) =>
      showGainerSheet<void>(
        context: context,
        builder: (sheetContext) => ChangeNotifierProvider.value(
          value: model,
          child: Consumer<BodyViewModel>(
            builder: (sheetContext, liveModel, _) => StatefulBuilder(
              builder: (sheetContext, setSheetState) {
                // Nicht mehr merken, sobald das Sheet geschlossen ist: Die
                // Ausblend-Animation baut es sonst noch einmal und hinterlässt
                // einen toten State für die nächste Health-Antwort.
                if (!goal && _editorOpen) _sheetSetState = setSheetState;
                return _editorSheet(
                  sheetContext,
                  liveModel,
                  goal: goal,
                  rebuild: setSheetState,
                );
              },
            ),
          ),
        ),
      );

  /// Hinweis über den Feldern: der Modellfehler, sonst die Feldfehler, die zu
  /// keiner Zeile gehören. Feldfehler stehen direkt an der Zeile.
  String? _editorNotice(BodyViewModel liveModel, {required bool goal}) {
    final rowKeys = goal ? _goalFieldKeys : _checkInFieldKeys;
    final unmatched = [
      for (final entry in liveModel.fieldErrors.entries)
        if (!rowKeys.contains(entry.key)) entry.value,
    ];
    return liveModel.errorMessage ??
        (unmatched.isEmpty ? null : unmatched.join('\n'));
  }

  Widget _editorSheet(
    BuildContext sheetContext,
    BodyViewModel liveModel, {
    required bool goal,
    required StateSetter rebuild,
  }) {
    final notice = _editorNotice(liveModel, goal: goal);
    // Jede Berührung (Datum, Schlaf, Scrollen) hebt den Autofokus auf.
    return Listener(
      onPointerDown: (_) => _autofocusPending = false,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          GainerSheetHeader(
            title: goal ? 'Körperziel' : _checkInTitle,
            trailing: GainerPillButton(
              key: ValueKey(goal ? 'body-save-goal' : 'body-save-checkin'),
              label: 'Sichern',
              isLoading: liveModel.isSaving,
              // Ungültige Schlafzeiten erklärt der Hinweis am Schlaf.
              onPressed: liveModel.isSaving || (!goal && _sleepTimesInvalid)
                  ? null
                  : () => _saveFromSheet(sheetContext, liveModel, goal: goal),
            ),
          ),
          Flexible(
            child: SingleChildScrollView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: const EdgeInsets.fromLTRB(
                GainerSpacing.m,
                GainerSpacing.s,
                GainerSpacing.m,
                GainerSpacing.l,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (notice != null)
                    GainerErrorText(
                      notice,
                      key: const ValueKey('body-sheet-error'),
                      padding: const EdgeInsets.only(bottom: GainerSpacing.s),
                    ),
                  _editorFields(
                    sheetContext,
                    liveModel,
                    goal: goal,
                    rebuild: rebuild,
                    errors: liveModel.fieldErrors,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _saveFromSheet(
    BuildContext sheetContext,
    BodyViewModel liveModel, {
    required bool goal,
  }) async {
    if (goal) {
      await _saveGoal(liveModel);
    } else if (!await _saveCheckIn(liveModel)) {
      // Nicht gesichert (Ausreißer-Hinweis): Das Sheet bleibt offen.
      return;
    }
    if (mounted &&
        liveModel.errorMessage == null &&
        liveModel.fieldErrors.isEmpty &&
        sheetContext.mounted &&
        ModalRoute.of(sheetContext)?.isCurrent == true) {
      Navigator.of(sheetContext).pop();
      // Das Sheet schließt; Haptik und Ansage bestätigen das Sichern.
      unawaited(
        showGainerConfirmation(
          context,
          goal ? 'Ziel gesichert' : 'Check-in gesichert',
        ),
      );
      if (goal) unawaited(_offerCalculator(liveModel));
    }
  }

  Widget _editorFields(
    BuildContext sheetContext,
    BodyViewModel model, {
    required bool goal,
    required StateSetter rebuild,
    required Map<String, String> errors,
  }) {
    if (goal) return _goalFields(rebuild, errors);
    final unitLabel = _unitLabel(_unit);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        CheckInDateChips(
          value: _checkInDate,
          today: _now(),
          onChanged: model.isSaving
              ? null
              : (picked) => rebuild(() {
                  _autofocusPending = false;
                  _checkInDate = picked;
                  _prefillCheckIn(model, _checkInDate);
                  unawaited(_loadHealth(model, _checkInDate));
                }),
        ),
        const SizedBox(height: GainerSpacing.s),
        ListenableBuilder(
          listenable: _checkInWeight,
          builder: (context, _) =>
              _weightPanel(sheetContext, model, errors['weightKg']),
        ),
        const SizedBox(height: GainerSpacing.panelGap),
        CheckInTileRow(
          start: _sleepTile(rebuild, errors['sleepMinutes']),
          end: _stepsTile(model, errors['steps']),
        ),
        _sleepRows(rebuild, errors['sleepMinutes']),
        const SizedBox(height: GainerSpacing.panelGap),
        _composition.section(unitLabel: unitLabel, errors: errors),
      ],
    );
  }

  /// Panel „Gewicht“: Anzeigefeld, Feldfehler, Waagen-Skala und
  /// Ausreißer-Rückfrage.
  Widget _weightPanel(
    BuildContext sheetContext,
    BodyViewModel model,
    String? fieldError,
  ) {
    final reference = _referenceCheckIn(model);
    final error = _weightError(fieldError);
    final outlier = _outlierHint(sheetContext, model);
    return CheckInWeightPanel(
      field: CheckInWeightField(
        controller: _checkInWeight,
        focusNode: _checkInWeightFocus,
        unit: _unitLabel(_unit),
        spokenUnit: _unit == BodyWeightUnit.kilograms ? 'Kilogramm' : 'Pfund',
        placeholder: reference == null ? null : _plainWeight(reference),
        fieldKey: const ValueKey('body-checkin-weight'),
      ),
      value: _parseEditableDouble(_checkInWeight),
      reference: reference == null
          ? null
          : weightForDisplay(reference.weightKg, _unit),
      referenceLabel: reference == null ? null : _referenceLabel(reference),
      error: error == null
          ? null
          : GainerErrorText(
              error,
              key: const ValueKey('body-checkin-weight-error'),
              occurrence: _saveAttempts,
            ),
      outlier: outlier == null
          ? null
          : KeyedSubtree(key: _outlierKey, child: outlier),
      footer:
          _healthWeightText != null && _checkInWeight.text == _healthWeightText
          ? 'Gewicht aus Apple Health'
          : null,
    );
  }

  /// „zuletzt 82,5 kg · gestern“ in der Kopfzeile des Gewichts.
  String _referenceLabel(DailyCheckIn reference) {
    final day = switch (DateTime.tryParse(reference.localDate)) {
      final date? => switch (formatGermanRelativeDate(date, today: _now())) {
        'Heute' => 'heute',
        'Gestern' => 'gestern',
        final text => text,
      },
      null => null,
    };
    final weight = _formatWeight(reference.weightKg).replaceAll(' ', _nbsp);
    return ['zuletzt $weight', ?day].join(' · ');
  }

  /// Feldfehler am Gewicht, solange die Eingabe der beim Sichern gleicht;
  /// ein leeres Gewicht heißt „erforderlich“. Nach dem Ändern verschwindet
  /// der Hinweis, statt auf eine veraltete Meldung zu wechseln.
  String? _weightError(String? error) {
    if (error == null || _checkInWeight.text != _weightAtSave) return null;
    return _checkInWeight.text.trim().isEmpty
        ? 'Gewicht ist erforderlich.'
        : error;
  }

  /// Jüngster Check-in vor dem Tag im Editor, höchstens
  /// [_referenceMaxDays] alt; Vorwert für Platzhalter und Ausreißer.
  DailyCheckIn? _referenceCheckIn(BodyViewModel model) {
    final day = _dateOnly(_checkInDate);
    for (final item
        in model.snapshot?.checkIns ??
            const <({String id, DailyCheckIn value})>[]) {
      final entry = item.value;
      if (entry.localDate.compareTo(day) >= 0) continue;
      final age = WeightAge.fromDate(entry.localDate, _checkInDate);
      return age.days <= _referenceMaxDays ? entry : null;
    }
    return null;
  }

  /// Gewicht ohne Einheit in der Kontoeinheit, z. B. „82,5“.
  String _plainWeight(DailyCheckIn entry) => formatGermanNumber(
    widget.viewModel.weightUnit.value.fromKg(entry.weightKg),
  );

  /// Hinweis am Gewicht, solange die Eingabe der beim Hinweis gleicht:
  /// „Deutlich anders als zuletzt (82,5 kg)“.
  String? _outlierMessage(BodyViewModel model) {
    if (_outlierText == null || _checkInWeight.text != _outlierText) {
      return null;
    }
    final reference = _referenceCheckIn(model);
    if (reference == null) return null;
    return 'Deutlich anders als zuletzt (${_formatWeight(reference.weightKg)})';
  }

  /// Hinweis in Warnfarbe mit zwei Wegen: „82,4 kg meinen?“ übernimmt eine
  /// passende Kommaverschiebung ins Feld, „824 kg ist richtig“ bestätigt
  /// ausdrücklich und sichert. Ohne offenen Hinweis null.
  Widget? _outlierHint(BuildContext sheetContext, BodyViewModel model) {
    final message = _outlierMessage(model);
    final reference = _referenceCheckIn(model);
    final value = _parseEditableDouble(_checkInWeight);
    if (message == null || reference == null || value == null) return null;
    final unitLabel = _unitLabel(_unit);
    final shifted = _commaShift(value, reference);
    final typed = _checkInWeight.text;
    // Zahl und Einheit bleiben bei großer Schrift auf einer Zeile.
    String weight(double amount) =>
        '${formatGermanNumber(amount, maxDecimals: 2)}$_nbsp$unitLabel';
    return CheckInOutlierHint(
      message: message,
      suggestion: shifted == null ? null : '${weight(shifted)} meinen?',
      confirmLabel: '${weight(value)} ist richtig',
      onSuggest: shifted == null || model.isSaving
          ? null
          : () {
              GainerHaptics.selection();
              // Die Änderung im Feld hebt den Hinweis auf.
              _checkInWeight.text = _editableWeight(shifted);
            },
      onConfirm: model.isSaving
          ? null
          : () {
              _confirmedOutlierText = typed;
              _clearOutlier();
              unawaited(_saveFromSheet(sheetContext, model, goal: false));
            },
    );
  }

  /// Kommaverschiebung (÷ 10 oder × 10), die in die Nähe des Vorwerts
  /// führt, z. B. 824 → 82,4 oder 8,24 → 82,4; in der Eingabeeinheit.
  double? _commaShift(double value, DailyCheckIn reference) {
    final last = weightForDisplay(reference.weightKg, _unit);
    for (final candidate in [value / 10, value * 10]) {
      if ((candidate - last).abs() / last <= _outlierShare) return candidate;
    }
    return null;
  }

  void _onCheckInWeightChanged() {
    if (_outlierText != null && _checkInWeight.text != _outlierText) {
      _clearOutlier();
    }
  }

  void _clearOutlier() => _outlierText = null;

  /// Prüft die Eingabe vor dem Sichern gegen den Vorwert. Liefert true,
  /// wenn gesichert werden darf; sonst steht der Hinweis am Feld. Ein
  /// weiteres „Sichern“ übernimmt den Ausreißer nie, sondern zeigt den
  /// Hinweis erneut; nur „… ist richtig“ bestätigt ihn. Ein unverändert
  /// gespeichertes Gewicht des Tages fragt nicht noch einmal.
  bool _confirmOutlier(BodyViewModel model) {
    final text = _checkInWeight.text;
    final value = _parseEditableDouble(_checkInWeight);
    final reference = _referenceCheckIn(model);
    if (value == null || !value.isFinite || value <= 0 || reference == null) {
      return true;
    }
    final kilograms = weightToKilograms(value, _unit);
    final share = (kilograms - reference.weightKg).abs() / reference.weightKg;
    final saved = _checkInFor(model, _dateOnly(_checkInDate));
    if (share <= _outlierShare ||
        text == _confirmedOutlierText ||
        (saved != null &&
            text.trim() ==
                _editableWeight(weightForDisplay(saved.weightKg, _unit)))) {
      return true;
    }
    // Erstes oder erneutes „Sichern“: der Hinweis steht (wieder) am Feld.
    _outlierText = text;
    _sheetSetState?.call(() {});
    GainerHaptics.warning();
    if (_outlierMessage(model) case final message?) {
      unawaited(gainerAnnounce(context, message, assertive: true));
    }
    _revealOutlier();
    return false;
  }

  /// Holt die Rückfrage nach dem Erscheinen ganz ins Bild: Auf einem
  /// kleinen iPhone mit Tastatur liegt sie sonst unter dem Rand.
  void _revealOutlier() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final target = _outlierKey.currentContext;
      if (!mounted || target == null || !target.mounted) return;
      unawaited(
        Scrollable.ensureVisible(
          target,
          duration: MediaQuery.disableAnimationsOf(target)
              ? Duration.zero
              : const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
        ),
      );
    });
  }

  /// Rest und nötige Rate des Entwurfs gegen das aktuelle Gewicht (R5 F.2)
  /// in der Einheit des Editors: „noch 4,4 kg“, mit Zieldatum „nötig −0,51
  /// kg/Woche“. Leer für „Halten“, eine unpassende Richtung oder ohne
  /// Gewicht in den letzten 30 Tagen.
  List<String> _draftProgress() {
    final start = _positiveWeight(_startWeight);
    final target = _positiveWeight(_targetWeight);
    if (start == null ||
        target == null ||
        _kind == BodyGoalKind.maintain ||
        goalDirectionHint(_kind, start, target) != null) {
      return const [];
    }
    final targetDate = _targetDate;
    final progress = BodyGoalProgress.evaluate(
      goal: (
        kind: _kind,
        startWeightKg: weightToKilograms(start, _unit),
        targetWeightKg: weightToKilograms(target, _unit),
        startDate: _dateOnly(_startDate),
        targetDate: targetDate == null ? null : _dateOnly(targetDate),
      ),
      weights: [
        for (final item
            in widget.viewModel.snapshot?.checkIns ??
                const <({String id, DailyCheckIn value})>[])
          (date: item.value.localDate, weightKg: item.value.weightKg),
      ],
      today: _dateOnly(_now()),
    );
    final remaining = progress?.remainingKg;
    final required = progress?.rate.requiredKgPerWeek;
    final unit = _unit == BodyWeightUnit.kilograms
        ? WeightUnit.kg
        : WeightUnit.lbs;
    return [
      if (remaining != null && remaining > 0)
        'noch ${formatGermanNumber(unit.fromKg(remaining))} ${unit.label}',
      if (required != null)
        'nötig ${formatBodyWeightTrend(required, unit, maxDecimals: 2)}',
    ];
  }

  /// Körperziel: Zusammenfassung oben, darunter Art, Gewichte und Zeitraum.
  /// „Halten“ fragt nur das eine Gewicht ab, das gehalten wird.
  Widget _goalFields(StateSetter rebuild, Map<String, String> errors) {
    final unitLabel = _unitLabel(_unit);
    final target = _targetDate;
    final today = _dayOf(_now());
    final maintain = _kind == BodyGoalKind.maintain;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ListenableBuilder(
          listenable: Listenable.merge([_startWeight, _targetWeight]),
          builder: (context, _) => BodyGoalSummary(
            kind: _kind,
            startWeight: _positiveWeight(_startWeight),
            targetWeight: _positiveWeight(_targetWeight),
            unit: unitLabel,
            period: target == null
                ? null
                : formatGoalPeriod(_startDate, target),
            progress: _draftProgress(),
          ),
        ),
        const SizedBox(height: GainerSpacing.m),
        // Segmente wachsen wie in iOS nur begrenzt mit; sonst schneidet
        // „Abnehmen“ bei großer Schrift ab.
        MediaQuery.withClampedTextScaling(
          maxScaleFactor: _segmentMaxTextScale,
          child: GainerSegmentedControl<BodyGoalKind>(
            key: const ValueKey('body-goal-kind'),
            value: _kind,
            options: {
              for (final kind in const [
                BodyGoalKind.bulk,
                BodyGoalKind.maintain,
                BodyGoalKind.cut,
              ])
                kind: EnergyLabels.bodyGoal(kind),
            },
            onChanged: (value) => rebuild(() => _changeKind(value)),
          ),
        ),
        const SizedBox(height: GainerSpacing.l),
        // Die Einheit kommt aus „Persönliche Daten“; hier gibt es keine
        // zweite Auswahl.
        ListenableBuilder(
          listenable: Listenable.merge([_startWeight, _targetWeight]),
          builder: (context, _) => GainerGroupedSection(
            header: 'Gewicht',
            footer: maintain && _targetWeight.text == _maintainPrefill
                ? _maintainSource
                : null,
            children: [
              if (maintain)
                _numberRow(
                  'Halten bei',
                  _targetWeight,
                  unit: unitLabel,
                  // Start und Ziel sind hier dasselbe Gewicht.
                  errorText:
                      errors['targetWeightKg'] ?? errors['startWeightKg'],
                  fieldKey: const ValueKey('body-target-weight'),
                )
              else ...[
                _numberRow(
                  'Startgewicht',
                  _startWeight,
                  unit: unitLabel,
                  errorText: errors['startWeightKg'],
                  fieldKey: const ValueKey('body-start-weight'),
                ),
                _numberRow(
                  'Zielgewicht',
                  _targetWeight,
                  unit: unitLabel,
                  errorText: errors['targetWeightKg'],
                  fieldKey: const ValueKey('body-target-weight'),
                ),
              ],
              ?_startTodayRow(rebuild, today),
            ],
          ),
        ),
        const SizedBox(height: GainerSpacing.l),
        _goalPeriod(rebuild, today),
      ],
    );
  }

  /// Zeitraum des Körperziels: Start, optionales Zieldatum und dessen
  /// Entfernen.
  Widget _goalPeriod(StateSetter rebuild, DateTime today) {
    final target = _targetDate;
    final earliestTarget = _dayOf(_startDate).add(const Duration(days: 1));
    return GainerGroupedSection(
      header: 'Zeitraum',
      children: [
        GainerDateRow(
          key: const ValueKey('body-start-date'),
          title: 'Startdatum',
          value: _startDate,
          format: (date) => formatGermanRelativeDate(date, today: _now()),
          // Der Start liegt vor einem gesetzten Zieldatum.
          maximum: target?.subtract(const Duration(days: 1)),
          onChanged: (picked) => rebuild(() {
            _startDate = picked;
            // Ein Zieldatum vor dem Start ergibt keinen Zeitraum.
            if (_targetDate case final end? when !end.isAfter(picked)) {
              _targetDate = null;
            }
          }),
        ),
        // Ohne Zieldatum zeigt die Zeile „Optional“; der Kalender öffnet
        // beim Vorschlag „In 12 Wochen“ und übernimmt erst den Tipp.
        GainerDateRow(
          key: const ValueKey('body-target-date'),
          title: 'Zieldatum',
          value: target,
          placeholder: 'Optional',
          anchor: _suggestedTargetDate(today),
          format: (date) => formatGermanRelativeDate(date, today: _now()),
          minimum: earliestTarget,
          shortcuts: [
            for (final weeks in _targetDateWeeks)
              if (today.add(Duration(days: weeks * 7)) case final day
                  when !day.isBefore(earliestTarget))
                (label: 'In $weeks Wochen', value: day),
          ],
          onChanged: (picked) => rebuild(() => _targetDate = _dayOf(picked)),
        ),
        // Das Zieldatum ist optional: sichtbar entfernbar statt nur
        // über langes Drücken.
        if (target != null)
          GainerListRow(
            key: const ValueKey('body-target-date-remove'),
            title: 'Zieldatum entfernen',
            isDestructive: true,
            onTap: () {
              GainerHaptics.selection();
              rebuild(() => _targetDate = null);
            },
          ),
      ],
    );
  }

  /// Wechsel der Zielart. Zu „Halten“ wird das gehaltene Gewicht sichtbar
  /// vorbelegt; zurück kommt das vorige Zielgewicht wieder, solange die
  /// Vorbelegung unverändert ist.
  void _changeKind(BodyGoalKind value) {
    if (value == _kind) return;
    if (value == BodyGoalKind.maintain) {
      _prefillMaintain(widget.viewModel);
    } else if (_kind == BodyGoalKind.maintain) {
      if (_maintainPrefill case final prefill?
          when _targetWeight.text == prefill) {
        _targetWeight.text = _targetBeforeMaintain ?? '';
      }
      _clearMaintainPrefill();
    }
    _kind = value;
  }

  /// Belegt das Haltegewicht mit dem aktuellsten bekannten Gewicht vor: dem
  /// jüngsten frischen Check-in, sonst dem Startgewicht. Wer hält, hält das
  /// Gewicht von jetzt, nicht das alte Ziel. Die Fußzeile nennt die Herkunft.
  void _prefillMaintain(BodyViewModel model) {
    final recent = _recentCheckIn(model);
    final start = _startWeight.text.trim();
    final (text, source) = switch (recent) {
      // Zurück zum geöffneten Halten-Ziel: dessen gespeichertes Gewicht, damit
      // nichts still umgeschrieben wird.
      _ when _openedMaintain != null => (_openedTargetText, null),
      final entry? => (
        _editableWeight(weightForDisplay(entry.weightKg, _unit)),
        _checkInSource(entry),
      ),
      null when start.isNotEmpty => (start, 'Vom Startgewicht übernommen'),
      null => (null, null),
    };
    if (text == null || text == _targetWeight.text.trim()) return;
    _targetBeforeMaintain = _targetWeight.text;
    _maintainPrefill = text;
    _maintainSource = source;
    _targetWeight.text = text;
  }

  void _clearMaintainPrefill() {
    _maintainPrefill = null;
    _maintainSource = null;
    _targetBeforeMaintain = null;
  }

  /// Herkunft des vorbelegten Haltegewichts: „Gewicht von heute
  /// übernommen“, „… von gestern …“ oder „… vom 28. Nov. …“.
  String _checkInSource(DailyCheckIn entry) =>
      switch (WeightAge.fromDate(entry.localDate, _now()).days) {
        0 => 'Gewicht von heute übernommen',
        1 => 'Gewicht von gestern übernommen',
        _ => 'Gewicht vom ${_mediumDate(entry.localDate)} übernommen',
      };

  /// Nach einem Wechsel der Zielart: „Ab heute mit 82,4 kg starten“ mit dem
  /// Gewicht des jüngsten, frischen Check-ins, als Aktion bei den Gewichten.
  /// Setzt Start erst auf Tipp, nie von selbst; ohne Wechsel, ohne frischen
  /// Check-in oder bei schon passendem Start null.
  Widget? _startTodayRow(StateSetter rebuild, DateTime today) {
    final model = widget.viewModel;
    final active = model.snapshot?.activeGoal?.value;
    final recent = _recentCheckIn(model);
    if (active == null || recent == null || active.kind == _kind) return null;
    final weightText = _editableWeight(
      weightForDisplay(recent.weightKg, _unit),
    );
    final maintain = _kind == BodyGoalKind.maintain;
    // Bei „Halten“ ist das gehaltene Gewicht zugleich der Start.
    final shownStart = maintain ? _targetWeight : _startWeight;
    if (_dayOf(_startDate) == today && shownStart.text.trim() == weightText) {
      return null;
    }
    return GainerListRow(
      key: const ValueKey('body-goal-start-today'),
      title:
          'Ab heute mit '
          '${_formatWeight(recent.weightKg).replaceAll(' ', _nbsp)} starten',
      isAction: true,
      onTap: () {
        GainerHaptics.selection();
        rebuild(() {
          _startDate = today;
          _startWeight.text = weightText;
          if (maintain) _targetWeight.text = weightText;
          // Ein Zieldatum vor dem neuen Start ergibt keinen Zeitraum.
          if (_targetDate case final end? when !end.isAfter(today)) {
            _targetDate = null;
          }
        });
      },
    );
  }

  /// Vorschlag beim ersten Antippen: in 12 Wochen, frühestens am Tag nach
  /// dem Start.
  DateTime _suggestedTargetDate(DateTime today) {
    final suggestion = today.add(const Duration(days: 12 * 7));
    final earliest = _dayOf(_startDate).add(const Duration(days: 1));
    return suggestion.isBefore(earliest)
        ? earliest.add(const Duration(days: 12 * 7))
        : suggestion;
  }

  /// Eingegebenes Gewicht für die Zusammenfassung; leer oder ungültig `null`.
  double? _positiveWeight(TextEditingController controller) {
    final value = _parseEditableDouble(controller);
    return value != null && value.isFinite && value > 0 ? value : null;
  }

  /// Gespeicherte Dauer ohne neu eingetragene Uhrzeiten.
  bool get _sleepStoredOnly =>
      _bedMinutes == null &&
      _wakeMinutes == null &&
      _existingSleepMinutes != null;

  /// Dauer aus den Uhrzeiten, sonst die gespeicherte; `null` ohne Schlaf.
  int? get _sleepDuration =>
      _sleepWindow()?.minutes ??
      (_sleepStoredOnly ? _existingSleepMinutes : null);

  /// Herkunft unter der Dauer: „aus Apple Health“, „ohne Uhrzeiten“ oder die
  /// eingetragenen Uhrzeiten „23:00–07:00“.
  String? _sleepNote() {
    final bed = _bedMinutes;
    final wake = _wakeMinutes;
    if (_sleepFromHealth) return 'aus Apple Health';
    if (_sleepStoredOnly) return 'ohne Uhrzeiten';
    if (bed != null && wake != null) {
      return '${formatMinuteOfDay(bed)}–${formatMinuteOfDay(wake)}';
    }
    return null;
  }

  /// Die Uhrzeiten stehen offen, solange sie etwas zu sagen haben: nach
  /// einem Tipp auf die Kachel, bei einem Fehler am Schlaf und bei einer
  /// Uhrzeit, die es in der Nacht der Zeitumstellung nicht gibt.
  bool _sleepRowsOpen(String? errorText) =>
      _sleepOpen || errorText != null || _sleepTimesInvalid;

  /// Kachel „Schlaf“: die Dauer als Anzeige mit Herkunft, ohne Schlaf die
  /// Zeilenaktion „Eintragen“. Ein Tipp klappt Zu Bett, Aufgestanden und
  /// Dauer darunter auf.
  Widget _sleepTile(StateSetter rebuild, String? errorText) {
    final duration = _sleepDuration;
    final note = _sleepNote();
    final open = _sleepRowsOpen(errorText);
    return CheckInTile(
      key: const ValueKey('body-checkin-sleep'),
      kennung: 'Schlaf',
      value: duration == null
          ? const CheckInTileAction(label: 'Eintragen')
          : CheckInDurationReadout(minutes: duration),
      footnote: note,
      semanticsLabel: [
        'Schlaf',
        if (duration == null) 'Eintragen' else spokenSleepDuration(duration),
        ?note,
      ].join(', '),
      semanticsHint: 'Uhrzeiten bearbeiten',
      expanded: open,
      // Mit Fehler bleibt sie offen, damit der Hinweis sichtbar bleibt.
      onTap: errorText != null || _sleepTimesInvalid
          ? null
          : () {
              GainerHaptics.selection();
              rebuild(() => _sleepOpen = !_sleepOpen);
            },
    );
  }

  /// Zu Bett, Aufgestanden und Dauer unter der Kachel „Schlaf“, aufgeklappt
  /// in 220 ms.
  Widget _sleepRows(StateSetter rebuild, String? errorText) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    return AnimatedSize(
      duration: reduceMotion
          ? Duration.zero
          : const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
      alignment: Alignment.topCenter,
      child: _sleepRowsOpen(errorText)
          ? _sleepTimes(rebuild, errorText)
          : const SizedBox(width: double.infinity),
    );
  }

  /// Die aufgeklappten Zeilen. Die Dauer folgt aus den Uhrzeiten; ohne
  /// Uhrzeiten steht dort der gespeicherte Wert.
  Widget _sleepTimes(StateSetter rebuild, String? errorText) {
    final duration = _sleepDuration;
    return Padding(
      padding: const EdgeInsets.only(top: GainerSpacing.panelGap),
      child: GainerGroupedSection(
        key: const ValueKey('body-checkin-sleep-times'),
        footer: errorText ?? _sleepTimesFooter(),
        children: [
          _timeRow(
            'Zu Bett',
            const ValueKey('body-checkin-bedtime'),
            _bedMinutes,
            _defaultBedMinutes,
            (minutes) => rebuild(() {
              _bedMinutes = minutes;
              _sleepFromHealth = false;
            }),
          ),
          _timeRow(
            'Aufgestanden',
            const ValueKey('body-checkin-wake'),
            _wakeMinutes,
            _defaultWakeMinutes,
            (minutes) => rebuild(() {
              _wakeMinutes = minutes;
              _sleepFromHealth = false;
            }),
          ),
          GainerListRow(
            key: const ValueKey('body-checkin-sleep-duration'),
            title: 'Dauer',
            // Ein Check-in speichert nur die Dauer: Ohne neu eingetragene
            // Zu-Bett- und Aufstehzeit beschreibt die Zeile den Wert, statt
            // wie eine Systemmeldung zu klingen.
            subtitle: _sleepStoredOnly ? 'ohne Uhrzeiten' : null,
            value: duration == null ? '–' : formatSleepDuration(duration),
          ),
        ],
      ),
    );
  }

  String? _sleepTimesFooter() => _sleepTimesInvalid
      ? 'Diese Uhrzeit gibt es in der Nacht der Zeitumstellung nicht.'
      : null;

  /// Leere Uhrzeit: „Eintragen“; die Auswahl öffnet beim Vorschlag
  /// [fallback] und übernimmt erst die angetippte Zeit.
  Widget _timeRow(
    String title,
    Key key,
    int? minutes,
    int fallback,
    ValueChanged<int> onChanged,
  ) {
    return GainerDateRow(
      key: key,
      title: title,
      mode: GainerDateMode.time,
      value: minutes == null ? null : _timeOfDay(minutes),
      placeholder: 'Eintragen',
      anchor: _timeOfDay(fallback),
      format: (value) => formatMinuteOfDay(value.hour * 60 + value.minute),
      onChanged: (picked) => onChanged(picked.hour * 60 + picked.minute),
    );
  }

  DateTime _timeOfDay(int minutes) =>
      DateTime(2000, 1, 1, minutes ~/ 60, minutes % 60);

  /// Kachel „Schritte“: die Schritte aus Apple Health als Anzeige. Eintragen
  /// lassen sie sich nicht, deshalb gibt es ohne Wert keine Aktion.
  Widget _stepsTile(BodyViewModel model, String? errorText) {
    final steps =
        model.checkInHealth?.steps ??
        _checkInFor(model, _dateOnly(_checkInDate))?.steps;
    final note = errorText ?? 'aus Apple Health';
    return CheckInTile(
      key: const ValueKey('body-checkin-steps'),
      kennung: 'Schritte',
      value: steps == null
          // Farben aus dem Sheet, nicht aus dem Tab darunter.
          ? Builder(
              builder: (context) => Text(
                'Keine Daten',
                style: GainerTypography.body.copyWith(
                  color: GainerDesign.colorsOf(context).secondaryText,
                ),
              ),
            )
          : GainerReadout(
              value: formatStepCount(steps),
              size: GainerReadoutSize.m,
              semanticsLabel: '',
            ),
      footnote: note,
      semanticsLabel: [
        'Schritte',
        if (steps == null) 'keine Daten' else formatStepCount(steps),
        note,
      ].join(', '),
    );
  }

  Future<void> _saveGoal(BodyViewModel model) async {
    final targetKg = weightToKilograms(
      _parseEditableDouble(_targetWeight) ?? double.nan,
      _unit,
    );
    await model.saveGoal(
      kind: _kind,
      startWeightKg: _goalStartKg(targetKg),
      targetWeightKg: targetKg,
      startDate: _dateOnly(_startDate),
      targetDate: _targetDate == null ? null : _dateOnly(_targetDate!),
    );
  }

  /// Startgewicht zum Sichern. „Halten“ zeigt nur das gehaltene Gewicht und
  /// sichert es auch als Start; ein geöffnetes Halten-Ziel mit unverändertem
  /// Haltegewicht behält sein gespeichertes Startgewicht.
  double _goalStartKg(double targetKg) {
    if (_kind != BodyGoalKind.maintain) {
      return weightToKilograms(
        _parseEditableDouble(_startWeight) ?? double.nan,
        _unit,
      );
    }
    if (_openedMaintain case final opened?
        when _targetWeight.text == _openedTargetText) {
      return opened.startWeightKg;
    }
    return targetKg;
  }

  /// Eingegebener Schlaf als Zeitpunkte; null, solange eine Uhrzeit fehlt
  /// oder die Uhrzeiten keine gültige Nacht ergeben ([_sleepTimesInvalid]).
  /// Unveränderter Schlaf aus Health behält dessen Zeitpunkte.
  SleepWindow? _sleepWindow() {
    final health = _healthSleep;
    if (_sleepFromHealth && health != null) {
      return sleepWindowBetween(health.bedtime, health.wake);
    }
    final bed = _bedMinutes;
    final wake = _wakeMinutes;
    if (bed == null || wake == null) return null;
    return sleepWindowOn(_checkInDate, bed, wake);
  }

  /// Beide Uhrzeiten gesetzt, aber eine fällt in die übersprungene
  /// Frühlingsstunde und schiebt Zu Bett hinter Aufgestanden.
  bool get _sleepTimesInvalid =>
      _bedMinutes != null && _wakeMinutes != null && _sleepWindow() == null;

  /// Sichert den Check-in; false, wenn erst der Ausreißer-Hinweis kam und
  /// nichts gesichert wurde.
  Future<bool> _saveCheckIn(BodyViewModel model) async {
    _saveAttempts++;
    if (!_confirmOutlier(model)) return false;
    _weightAtSave = _checkInWeight.text;
    final sleep = _sleepWindow();
    final composition = _composition.input(
      _checkInFor(model, _dateOnly(_checkInDate)),
      (value) => weightToKilograms(value, _unit),
    );
    await model.saveCheckIn(
      localDate: _dateOnly(_checkInDate),
      weightKg: weightToKilograms(
        _parseEditableDouble(_checkInWeight) ?? double.nan,
        _unit,
      ),
      // Nur ein im Editor gesetzter oder aus Health übernommener Schlaf;
      // sonst bleibt der gespeicherte Wert (Repository).
      sleepMinutes: sleep?.minutes,
      bedtime: sleep?.bedtime,
      wake: sleep?.wake,
      composition: composition,
    );
    return true;
  }

  double? _parseEditableDouble(TextEditingController controller) =>
      double.tryParse(controller.text.trim().replaceAll(',', '.'));

  /// Anzeige in der Kontoeinheit, z. B. „82,5 kg“ oder „82 kg“.
  String _formatWeight(double kilograms) =>
      formatBodyWeight(kilograms, widget.viewModel.weightUnit.value);

  String _unitLabel(BodyWeightUnit unit) =>
      unit == BodyWeightUnit.kilograms ? 'kg' : 'lbs';

  String _dateOnly(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';

  DateTime _dayOf(DateTime value) =>
      DateTime(value.year, value.month, value.day);

  /// Datum ohne Wochentag („1. Dez.“), Jahr nur außerhalb des laufenden
  /// Jahres; mit [weekday] für Listen („Di., 1. Dez.“).
  String _mediumDate(String date, {bool weekday = false}) =>
      switch (DateTime.tryParse(date)) {
        final parsed? when weekday => formatGermanWeekdayDate(
          parsed,
          today: _now(),
        ),
        final parsed? => formatGermanDate(parsed, today: _now()),
        null => date,
      };

  String _editableWeight(double value) {
    final text = value.toStringAsFixed(6);
    final trimmed = text.replaceFirst(RegExp(r'\.?0+$'), '');
    final withDecimal = trimmed.contains('.') ? trimmed : '$trimmed.0';
    return withDecimal.replaceAll('.', ',');
  }
}

Widget _numberRow(
  String label,
  TextEditingController controller, {
  String? unit,
  String? errorText,
  Key? fieldKey,
}) => GainerTextFieldRow(
  label: label,
  controller: controller,
  placeholder: _emptyPlaceholder,
  unit: unit,
  keyboardType: const TextInputType.numberWithOptions(decimal: true),
  errorText: errorText,
  fieldKey: fieldKey,
);

/// Ladefehler oben im Tab: Rot mit Fehlersymbol (Spec 3.4), ohne getönte
/// Fläche. Ohne Haptik, weil er nicht aus einer eigenen Aktion entsteht.
class _NoticeCard extends StatelessWidget {
  const _NoticeCard({required this.message, super.key});
  final String message;
  @override
  Widget build(BuildContext context) => GainerErrorText(
    message,
    haptic: false,
    padding: const EdgeInsets.only(bottom: 14),
  );
}
