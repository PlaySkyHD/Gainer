import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:provider/provider.dart';

import '../../../domain/models/body/body_tracking.dart';
import '../../../domain/models/body/body_weight_format.dart';
import '../../../domain/models/german_number_format.dart';
import '../../../domain/models/nutrition/observed_expenditure.dart';
import '../../../domain/models/nutrition/recalculation_hint.dart';
import '../../core/components/components.dart';
import '../../core/theme.dart';
import '../cardio/cardio_feature.dart';
import '../cardio/cardio_format.dart';
import '../cardio/cardio_hrv_measurement_screen.dart';
import '../nutrition/energy_calculator_labels.dart';
import '../nutrition/energy_calculator_sheet.dart';
import '../nutrition/energy_calculator_view_model.dart';
import 'body_view_model.dart';
import 'check_in_body_composition.dart';
import 'check_in_format.dart';
import 'resting_history_card.dart';

const _checkInTitle = 'Check-in';

const _goalFieldKeys = {'startWeightKg', 'targetWeightKg'};
const _checkInFieldKeys = {
  'weightKg',
  'steps',
  'sleepMinutes',
  'bodyFatPercent',
  'leanBodyMassKg',
};

/// Vorschlag für den Zeit-Picker, solange nichts gesetzt ist.
const _defaultBedMinutes = 23 * 60;
const _defaultWakeMinutes = 7 * 60;

class BodyScreen extends StatefulWidget {
  const BodyScreen({
    required this.viewModel,
    this.cardio,
    this.clock,
    super.key,
  });

  final BodyViewModel viewModel;

  /// Pulsgurt und Check-in für die HRV-Messung; ohne Wert entfällt der Einstieg.
  final CardioFeature? cardio;

  /// Uhr für „heute“; Tests setzen einen festen Tag. Standard: [DateTime.now].
  final DateTime Function()? clock;

  @override
  State<BodyScreen> createState() => _BodyScreenState();
}

class _BodyScreenState extends State<BodyScreen> {
  late final TextEditingController _startWeight = TextEditingController();
  late final TextEditingController _targetWeight = TextEditingController();
  late final TextEditingController _checkInWeight = TextEditingController();
  final _composition = CheckInBodyComposition();
  BodyGoalKind _kind = BodyGoalKind.maintain;

  /// Eingabeeinheit im Editor; startet bei jedem Öffnen in der Kontoeinheit.
  BodyWeightUnit _unit = BodyWeightUnit.kilograms;
  late DateTime _startDate = _now();
  DateTime? _targetDate;
  late DateTime _checkInDate = _now();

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

  DateTime _now() => (widget.clock ?? DateTime.now)();

  @override
  void initState() {
    super.initState();
    widget.viewModel.addListener(_onCheckInRequest);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      widget.viewModel.load();
      _onCheckInRequest();
    });
  }

  /// Öffnet den Check-in eines Tages, den der Kalender angefordert hat. Nach
  /// dem Frame, damit der Tab-Wechsel zuerst sichtbar ist.
  void _onCheckInRequest() {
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

  @override
  void dispose() {
    widget.viewModel.removeListener(_onCheckInRequest);
    for (final controller in [_startWeight, _targetWeight, _checkInWeight]) {
      controller.dispose();
    }
    _composition.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ChangeNotifierProvider.value(
    value: widget.viewModel,
    child: Consumer<BodyViewModel>(
      builder: (context, model, _) => ValueListenableBuilder(
        valueListenable: model.weightUnit,
        builder: (context, _, _) => _screen(model),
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
      GainerGroupedSection(header: 'Aktives Ziel', children: _goalRows(model)),
      const SizedBox(height: GainerSpacing.m),
      GainerGroupedSection(header: 'Heute', children: _todayRows(model)),
      if (_restingCard(model) case final card?) ...[
        const SizedBox(height: GainerSpacing.m),
        card,
      ],
      const SizedBox(height: GainerSpacing.l),
      const GainerSectionHeader(title: 'Verlauf'),
      const SizedBox(height: GainerSpacing.xs),
      _history(model, isLoading: model.isLoading),
    ],
  );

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
    return [
      GainerListRow(
        key: const ValueKey('body-open-goal'),
        title: _goalLabel(goal.kind),
        subtitle:
            '${_formatWeight(goal.startWeightKg)}  →  ${_formatWeight(goal.targetWeightKg)}',
        leadingIcon: CupertinoIcons.scope,
        showChevron: true,
        onTap: () => _openGoal(model),
      ),
      if (goal.targetDate case final date?)
        GainerListRow(title: 'Zieldatum', value: _prettyDate(date)),
      if (model.observedExpenditureKcal case final kilocalories?)
        GainerListRow(
          key: const ValueKey('body-observed-expenditure'),
          title: 'Verbrauch (beobachtet)',
          value: ObservedExpenditures.roundedKcalText(kilocalories),
        ),
      if (model.energyCalculator case final feature?)
        _calculatorRow(model, feature),
    ];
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
    final today = _dateOnly(_now());
    final entry = snapshot.checkIns
        .where((item) => item.value.localDate == today)
        .firstOrNull
        ?.value;
    if (entry == null) {
      final waiting = snapshot.pendingResting
          .where((item) => item.localDate == today)
          .firstOrNull;
      return [
        const GainerListRow(title: 'Noch kein Check-in für heute'),
        if (waiting != null)
          GainerListRow(
            key: const ValueKey('body-pending-resting'),
            title: 'Ruhepuls und HRV',
            subtitle: 'wartet auf Check-in',
            value: _restingText(waiting),
          ),
      ];
    }
    return [
      GainerListRow(title: 'Gewicht', value: _formatWeight(entry.weightKg)),
      for (final line in bodyCompositionLines(
        entry,
        widget.viewModel.weightUnit.value,
      ))
        GainerListRow(title: line.label, value: line.value),
      if (entry.caloriesKcal case final calories?)
        GainerListRow(
          title: 'Kalorien',
          value: '${formatGermanNumber(calories, maxDecimals: 0)} kcal',
        ),
      if (entry.steps case final steps?)
        GainerListRow(title: 'Schritte', value: formatStepCount(steps)),
      if (entry.restingHeartRateBpm case final rate?)
        GainerListRow(title: 'Ruhepuls', value: formatBpm(rate)),
      if (entry.restingHrvMs case final hrv?)
        GainerListRow(title: 'HRV (RMSSD)', value: '$hrv ms'),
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
      return GainerGroupedSection(
        footer: isLoading ? null : 'Deine Einträge erscheinen hier, sobald du deinen ersten Check-in gespeichert hast.',
        children: [
          GainerListRow(
            title: isLoading ? 'Verlauf wird geladen …' : 'Noch keine Einträge',
          ),
        ],
      );
    }
    return GainerGroupedSection(
      children: [
        for (final item in goals)
          GainerListRow(
            title:
                '${_goalLabel(item.value.kind)} · ${_prettyDate(item.value.startDate)}',
            subtitle:
                '${_formatWeight(item.value.startWeightKg)} → ${_formatWeight(item.value.targetWeightKg)}',
          ),
        if (entries.isEmpty)
          const GainerListRow(title: 'Noch keine Check-ins gespeichert.'),
        for (final item in entries.take(10))
          GainerListRow(
            key: ValueKey('body-history-${item.value.localDate}'),
            title: _prettyDate(item.value.localDate),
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
    _startWeight.text = value == null
        ? ''
        : _editableWeight(weightForDisplay(value.startWeightKg, _unit));
    _targetWeight.text = value == null
        ? ''
        : _editableWeight(weightForDisplay(value.targetWeightKg, _unit));
    _startDate = DateTime.tryParse(value?.startDate ?? '') ?? _now();
    _targetDate = DateTime.tryParse(value?.targetDate ?? '');
    await _showEditor(model, goal: true);
  }

  void _changeUnit(BodyWeightUnit next) {
    if (next == _unit) {
      return;
    }
    for (final controller in [_startWeight, _targetWeight, _checkInWeight]) {
      final value = _parseEditableDouble(controller);
      if (value == null) {
        continue;
      }
      final kilograms = weightToKilograms(value, _unit);
      controller.text = _editableWeight(weightForDisplay(kilograms, next));
    }
    _composition.changeUnit(
      (value) => weightForDisplay(weightToKilograms(value, _unit), next),
    );
    _unit = next;
  }

  /// Öffnet den Check-in für [day], ohne Angabe für heute.
  Future<void> _openCheckIn(BodyViewModel model, {DateTime? day}) async {
    final date = day ?? _now();
    _unit = bodyWeightUnitOf(model.weightUnit.value);
    _checkInDate = DateTime(date.year, date.month, date.day);
    _prefillCheckIn(model, _checkInDate);
    unawaited(_loadHealth(model, _checkInDate));
    _editorOpen = true;
    try {
      await _showEditor(model, goal: false);
    } finally {
      _editorOpen = false;
    }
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
    _composition.reset(existing, (kg) => weightForDisplay(kg, _unit));
    _bedMinutes = null;
    _wakeMinutes = null;
    _existingSleepMinutes = existing?.sleepMinutes;
    _sleepFromHealth = false;
    _healthSleep = null;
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
    return Column(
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
    );
  }

  Future<void> _saveFromSheet(
    BuildContext sheetContext,
    BodyViewModel liveModel, {
    required bool goal,
  }) async {
    if (goal) {
      await _saveGoal(liveModel);
    } else {
      await _saveCheckIn(liveModel);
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
    BuildContext context,
    BodyViewModel model, {
    required bool goal,
    required StateSetter rebuild,
    required Map<String, String> errors,
  }) {
    final unitLabel = _unitLabel(_unit);
    if (goal) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          GainerSegmentedControl<BodyGoalKind>(
            value: _kind,
            options: const {
              BodyGoalKind.bulk: 'Aufbau',
              BodyGoalKind.maintain: 'Halten',
              BodyGoalKind.cut: 'Abnehmen',
            },
            onChanged: (value) => rebuild(() => _kind = value),
          ),
          const SizedBox(height: GainerSpacing.m),
          GainerGroupedSection(
            header: 'Gewicht',
            children: [
              GainerListRow(
                title: 'Einheit',
                trailing: SizedBox(
                  width: 120,
                  child: GainerSegmentedControl<BodyWeightUnit>(
                    key: const ValueKey('body-goal-weight-unit'),
                    value: _unit,
                    options: const {
                      BodyWeightUnit.kilograms: 'kg',
                      BodyWeightUnit.pounds: 'lbs',
                    },
                    onChanged: (value) => rebuild(() => _changeUnit(value)),
                  ),
                ),
              ),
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
          ),
          const SizedBox(height: GainerSpacing.m),
          GainerGroupedSection(
            header: 'Zeitraum',
            footer: 'Das Zieldatum ist optional.',
            children: [
              GainerDateRow(
                key: const ValueKey('body-start-date'),
                title: 'Startdatum',
                value: _startDate,
                format: _prettyDateTime,
                onChanged: (picked) => rebuild(() => _startDate = picked),
              ),
              GainerListRow(
                key: const ValueKey('body-target-date'),
                title: 'Zieldatum',
                value: _targetDate == null
                    ? 'Kein Datum'
                    : _prettyDateTime(_targetDate!),
                showChevron: true,
                onTap: () => _pickTargetDate(rebuild),
              ),
              // Das Zieldatum ist optional: sichtbar entfernbar statt nur
              // über langes Drücken.
              if (_targetDate != null)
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
          ),
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        GainerGroupedSection(
          children: [
            GainerDateRow(
              key: const ValueKey('body-checkin-date'),
              title: 'Datum',
              value: _checkInDate,
              format: _prettyDateTime,
              maximum: _now(),
              onChanged: model.isSaving
                  ? null
                  : (picked) => rebuild(() {
                      _checkInDate = DateTime(
                        picked.year,
                        picked.month,
                        picked.day,
                      );
                      _prefillCheckIn(model, _checkInDate);
                      unawaited(_loadHealth(model, _checkInDate));
                    }),
            ),
          ],
        ),
        const SizedBox(height: GainerSpacing.m),
        ListenableBuilder(
          listenable: _checkInWeight,
          builder: (context, _) => GainerGroupedSection(
            header: 'Gewicht',
            footer:
                _healthWeightText != null &&
                    _checkInWeight.text == _healthWeightText
                ? 'Gewicht aus Apple Health'
                : 'Gewicht ist erforderlich.',
            children: [
              _numberRow(
                'Gewicht',
                _checkInWeight,
                unit: unitLabel,
                errorText: errors['weightKg'],
                fieldKey: const ValueKey('body-checkin-weight'),
              ),
            ],
          ),
        ),
        const SizedBox(height: GainerSpacing.m),
        _composition.section(unitLabel: unitLabel, errors: errors),
        const SizedBox(height: GainerSpacing.m),
        ..._sleepSection(rebuild, errors['sleepMinutes']),
        const SizedBox(height: GainerSpacing.m),
        ..._stepsSection(model, errors['steps']),
      ],
    );
  }

  String? _sleepFooter() {
    if (_sleepTimesInvalid) {
      return 'Diese Uhrzeit gibt es in der Nacht der Zeitumstellung nicht.';
    }
    return _sleepFromHealth ? 'Schlaf aus Apple Health' : null;
  }

  List<Widget> _sleepSection(StateSetter rebuild, String? errorText) {
    final bed = _bedMinutes;
    final wake = _wakeMinutes;
    final duration =
        _sleepWindow()?.minutes ??
        (bed == null && wake == null ? _existingSleepMinutes : null);
    return [
      GainerGroupedSection(
        header: 'Schlaf',
        footer: errorText ?? _sleepFooter(),
        children: [
          _timeRow(
            'Zu Bett',
            const ValueKey('body-checkin-bedtime'),
            bed,
            _defaultBedMinutes,
            (minutes) => rebuild(() {
              _bedMinutes = minutes;
              _sleepFromHealth = false;
            }),
          ),
          _timeRow(
            'Aufgestanden',
            const ValueKey('body-checkin-wake'),
            wake,
            _defaultWakeMinutes,
            (minutes) => rebuild(() {
              _wakeMinutes = minutes;
              _sleepFromHealth = false;
            }),
          ),
          GainerListRow(
            key: const ValueKey('body-checkin-sleep-duration'),
            title: 'Dauer',
            value: duration == null ? '–' : formatSleepDuration(duration),
          ),
        ],
      ),
    ];
  }

  Widget _timeRow(
    String title,
    Key key,
    int? minutes,
    int fallback,
    ValueChanged<int> onChanged,
  ) => GainerDateRow(
    key: key,
    title: title,
    mode: CupertinoDatePickerMode.time,
    value: _timeOfDay(minutes ?? fallback),
    format: (_) =>
        minutes == null ? 'Nicht gesetzt' : formatMinuteOfDay(minutes),
    onChanged: (picked) => onChanged(picked.hour * 60 + picked.minute),
  );

  DateTime _timeOfDay(int minutes) =>
      DateTime(2000, 1, 1, minutes ~/ 60, minutes % 60);

  List<Widget> _stepsSection(BodyViewModel model, String? errorText) {
    final steps =
        model.checkInHealth?.steps ??
        _checkInFor(model, _dateOnly(_checkInDate))?.steps;
    return [
      GainerGroupedSection(
        header: 'Schritte',
        footer:
            errorText ??
            (steps == null
                ? 'Erlaube Gainer in Apple Health den Zugriff auf Schritte, dann erscheinen sie hier.'
                : null),
        children: [
          steps == null
              ? const GainerListRow(
                  key: ValueKey('body-checkin-steps'),
                  title: 'Schritte',
                  subtitle: 'Keine Daten aus Apple Health',
                )
              : GainerListRow(
                  key: const ValueKey('body-checkin-steps'),
                  title: 'Schritte',
                  value: formatStepCount(steps),
                ),
        ],
      ),
    ];
  }

  Future<void> _pickTargetDate(StateSetter rebuild) async {
    final picked = await showGainerDatePicker(
      context: context,
      title: 'Zieldatum',
      initial: _targetDate ?? _startDate,
    );
    if (picked != null && mounted) {
      rebuild(() => _targetDate = picked);
    }
  }

  Future<void> _saveGoal(BodyViewModel model) async {
    await model.saveGoal(
      kind: _kind,
      startWeightKg: weightToKilograms(
        _parseEditableDouble(_startWeight) ?? double.nan,
        _unit,
      ),
      targetWeightKg: weightToKilograms(
        _parseEditableDouble(_targetWeight) ?? double.nan,
        _unit,
      ),
      startDate: _dateOnly(_startDate),
      targetDate: _targetDate == null ? null : _dateOnly(_targetDate!),
    );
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

  Future<void> _saveCheckIn(BodyViewModel model) async {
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

  /// Datum im Format „3. Okt 2026“ für Zeilen und Sheets.
  String _prettyDateTime(DateTime date) => _prettyDate(_dateOnly(date));

  String _prettyDate(String date) {
    final parsed = DateTime.tryParse(date);
    if (parsed == null) {
      return date;
    }
    const months = [
      'Jan',
      'Feb',
      'Mär',
      'Apr',
      'Mai',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Okt',
      'Nov',
      'Dez',
    ];
    return '${parsed.day}. ${months[parsed.month - 1]} ${parsed.year}';
  }

  String _goalLabel(BodyGoalKind kind) => switch (kind) {
    BodyGoalKind.bulk => 'Muskelaufbau',
    BodyGoalKind.maintain => 'Gewicht halten',
    BodyGoalKind.cut => 'Gewicht reduzieren',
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
  bool decimal = true,
  Key? fieldKey,
}) => GainerTextFieldRow(
  label: label,
  controller: controller,
  placeholder: 'Eintragen',
  unit: unit,
  keyboardType: TextInputType.numberWithOptions(decimal: decimal),
  errorText: errorText,
  fieldKey: fieldKey,
);

class _NoticeCard extends StatelessWidget {
  const _NoticeCard({required this.message, super.key});
  final String message;
  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: colors.destructive.withValues(alpha: .10),
        borderRadius: BorderRadius.circular(GainerRadii.field),
      ),
      child: Text(message, style: TextStyle(color: colors.destructive)),
    );
  }
}
