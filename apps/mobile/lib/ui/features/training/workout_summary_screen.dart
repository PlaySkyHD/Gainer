import 'package:flutter/cupertino.dart';

import '../../../data/repositories/training/training_log_repository.dart';
import '../../../domain/models/body/body_tracking.dart';
import '../../../domain/models/cardio/cardio_session.dart';
import '../../../domain/models/german_number_format.dart';
import '../../../domain/models/timer/training_rest_settings.dart';
import '../../../domain/models/training/cardio_block.dart';
import '../../../domain/models/training/exercise_catalog_model.dart';
import '../../../domain/models/training/mobility_exercise.dart';
import '../../../domain/models/training/training_analysis.dart';
import '../../../domain/models/training/training_schedule.dart';
import '../../../domain/models/training/training_statistics.dart';
import '../../../domain/models/training/training_trends.dart';
import '../../../domain/models/training/workout_input.dart';
import '../../../domain/models/training/workout_model.dart';
import '../../core/components/components.dart';
import '../../core/german_date_time.dart';
import '../../core/navigation/single_instance_route.dart';
import '../../core/theme.dart';
import '../cardio/cardio_block_preset.dart';
import '../cardio/cardio_feature.dart';
import '../cardio/cardio_offer_card.dart';
import 'training_format.dart';
import 'unit_energy_text.dart';
import 'workout_summary_cards.dart';

/// Ergebnis der Zusammenfassung: „Fertig“ schließt das Training, „Training
/// fortsetzen“ öffnet es wieder.
enum WorkoutSummaryResult { done, resumed }

/// Öffnet die Zusammenfassung eines beendeten Trainings als Vollbild.
Future<WorkoutSummaryResult?> openWorkoutSummary(
  BuildContext context, {
  required TrainingLogRepository repository,
  required String workoutId,
  CardioFeature? cardio,
  TrainingRestSettingsSource? restSettings,
}) {
  return pushSingleInstance<WorkoutSummaryResult>(
    context,
    key: 'workout-summary:$workoutId',
    rootNavigator: false,
    builder: (_) => WorkoutSummaryScreen(
      repository: repository,
      workoutId: workoutId,
      cardio: cardio,
      restSettings: restSettings,
    ),
  );
}

class WorkoutSummaryScreen extends StatefulWidget {
  const WorkoutSummaryScreen({
    required this.repository,
    required this.workoutId,
    this.cardio,
    this.restSettings,
    this.today,
    super.key,
  });

  final TrainingLogRepository repository;
  final String workoutId;

  /// Bezugstag des Datums in der Unterzeile; ohne Angabe heute. Golden-Tests
  /// setzen ihn fest, sonst ändert sich das Datum mit der echten Uhr.
  final DateTime? today;

  /// Mit Cardio erscheint die Karte „Cardio anhängen“. Die Zusammenfassung
  /// öffnet nur nach dem Beenden eines aktiven Trainings, nie für historische.
  final CardioFeature? cardio;

  /// Quelle des Schalters „Vorschläge als Vorwerte“; ohne sie gilt wie im
  /// Training der Standardwert.
  final TrainingRestSettingsSource? restSettings;

  @override
  State<WorkoutSummaryScreen> createState() => _WorkoutSummaryScreenState();
}

/// Alle Kennzahlen der Zusammenfassung, berechnet aus `training_statistics.dart`.
class _SummaryData {
  const _SummaryData({
    required this.workout,
    required this.summary,
    required this.counts,
    required this.unit,
    required this.weightMissing,
    this.mobilityNames = const {},
    this.outlook = const [],
  });

  final Workout workout;

  /// Namen der Mobilitätsübungen je Katalog-ID; fehlt der Katalog, ist sie leer.
  final Map<String, String> mobilityNames;
  final TrainingSummary summary;

  /// Empfehlungen für das nächste Mal in Trainingsreihenfolge; leer ohne
  /// „Vorschläge als Vorwerte“, bei zu wenig Daten und bei Analysefehler.
  final List<ExerciseOutlook> outlook;
  final WorkoutCounts counts;
  final WeightUnit unit;

  /// Fehlendes Körpergewicht: `volume` ohne Körpergewichtsanteile, `energy`
  /// ohne Energie, weil am Tag keines bekannt ist (#820).
  final ({bool volume, bool energy}) weightMissing;

  String exerciseName(String sourceExerciseId) {
    for (final block in workout.exercises) {
      if (block.sourceExerciseId == sourceExerciseId) {
        return block.exerciseNameSnapshot;
      }
    }
    return '';
  }
}

class _WorkoutSummaryScreenState extends State<WorkoutSummaryScreen> {
  _SummaryData? _data;

  /// Erster offener Cardio-Block „danach“; null ohne einen.
  WorkoutCardioBlock? _openCardio;
  bool _failed = false;
  bool _resuming = false;
  String? _resumeError;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final repository = widget.repository;
      final workout = await repository.readWorkout(widget.workoutId);
      final diary = await repository.readDiary();
      final checkIns = await repository.readCheckIns();
      final catalog = await repository.readExercises(includeArchived: true);
      // Gemeinsamer Stand: Die Einheit kommt aus „Persönliche Daten“.
      final settings = await repository.preferences.read();
      if (workout == null || workout.endedAtUtc == null) {
        throw StateError('Das Training ist nicht beendet.');
      }
      final stats = workoutExerciseStats(
        workout,
        checkIns: checkIns,
        catalog: catalog,
      );
      final data = _SummaryData(
        workout: workout,
        mobilityNames: await _mobilityNames(workout),
        summary: summarizeTraining(
          workout,
          history: diary,
          checkIns: checkIns,
          catalog: catalog,
        ),
        counts: workoutCounts(diary, now: workout.startedAtUtc),
        unit: settings.weightUnit,
        weightMissing: (
          volume: stats.any((stat) => stat.bodyweightMissing),
          energy: await _isEnergyWeightMissing(workout),
        ),
        outlook: await _outlook(workout, diary, checkIns, catalog),
      );
      final openCardio = await _readOpenCardio(workout);
      if (!mounted) return;
      setState(() {
        _data = data;
        _openCardio = openCardio;
      });
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  /// Empfehlung der Trainingsanalyse je Übung, gerechnet wie im Training
  /// (3 Monate, lokaler Starttag), aber mit diesem Training und ohne
  /// Bremsen: Die gelten nur für heute, nicht für das nächste Mal. Fehler
  /// lassen nur den Ausblick weg.
  Future<List<ExerciseOutlook>> _outlook(
    Workout workout,
    List<Workout> diary,
    List<DailyCheckIn> checkIns,
    List<CatalogExercise> catalog,
  ) async {
    try {
      final presets = await widget.restSettings?.read();
      if (presets?.settings.suggestionsAsPreviousValues == false) {
        return const [];
      }
      final analysis = TrainingAnalysis.compute(
        diary,
        checkIns: checkIns,
        catalog: catalog,
        period: TrendPeriod.threeMonths,
        today: localDayOfUtc(workout.startedAtUtc),
        options: TrainingAnalysisOptions(
          bodyGoals: await widget.repository.readBodyGoals(),
          dayBrakes: false,
          plans: await widget.repository.readPlans(includeArchived: true),
          planIds: [?workout.sourcePlanId],
        ),
      );
      final byExercise = {
        for (final item in analysis.exercises)
          if (item.status != ExerciseProgressStatus.insufficientData &&
              item.suggestsForPlan)
            item.exerciseId: item.recommendation,
      };
      return [
        for (final id in {
          for (final block in workout.exercises) block.sourceExerciseId,
        })
          if (byExercise[id] case final recommendation?)
            (sourceExerciseId: id, recommendation: recommendation),
      ];
    } catch (_) {
      return const [];
    }
  }

  /// Erster offener Cardio-Block „danach“ für „Cardio anhängen“; ohne lesbare
  /// Einheiten zählt nur der Haken von Hand.
  Future<WorkoutCardioBlock?> _readOpenCardio(Workout workout) async {
    final cardio = widget.cardio;
    if (cardio == null || workout.cardioBlocks.isEmpty) return null;
    var sessions = const <CardioSession>[];
    try {
      sessions = await cardio.repository.readSessions();
    } on Object {
      // Siehe oben.
    }
    final done = cardioSessionsByBlock(
      workout.cardioBlocks,
      localDayOf(workout.startedAtUtc),
      sessions.map(cardioBlockSessionOf),
    );
    return workout.cardioBlocks
        .where(
          (block) =>
              block.placement == CardioBlockPlacement.after &&
              cardioBlockDoneBy(block, done) == null,
        )
        .firstOrNull;
  }

  /// Fehlt die Energie, weil am Tag kein Körpergewicht bekannt ist? Ohne
  /// Quelle der Körperwerte oder bei einem Lesefehler nein.
  Future<bool> _isEnergyWeightMissing(Workout workout) async {
    final people = widget.repository.energyPeople;
    if (workout.energy.energyKcal != null || people == null) return false;
    try {
      return (await people.personAt(workout.startedAtUtc)).weightKg == null;
    } on Object {
      return false;
    }
  }

  /// Namen aus dem Katalog-Cache, ohne Cache aus dem Netz. Fehler lassen die
  /// Zusammenfassung stehen; die Einträge zeigen dann einen neutralen Namen.
  Future<Map<String, String>> _mobilityNames(Workout workout) async {
    final provider = widget.repository.mobilityCatalog;
    if (provider == null || workout.mobilityEntries.isEmpty) return const {};
    try {
      List<MobilityExercise>? catalog = await provider.readCachedCatalog();
      final known = {
        for (final item in catalog ?? const <MobilityExercise>[]) item.id,
      };
      if (workout.mobilityEntries.any(
        (entry) => !known.contains(entry.mobilityExerciseId),
      )) {
        // Die Zusammenfassung wartet nicht lange auf das Netz; ohne Antwort
        // bleiben die Namen aus dem Cache.
        try {
          catalog = await provider.loadCatalog().timeout(
            const Duration(seconds: 3),
          );
        } on Object {
          // Cache-Stand bleibt.
        }
      }
      return {
        for (final item in catalog ?? const <MobilityExercise>[])
          item.id: item.name,
      };
    } catch (_) {
      return const {};
    }
  }

  Future<void> _resume() async {
    setState(() {
      _resuming = true;
      _resumeError = null;
    });
    try {
      await widget.repository.resumeWorkout(widget.workoutId);
      if (mounted) Navigator.of(context).pop(WorkoutSummaryResult.resumed);
    } on ActiveWorkoutExistsException {
      _setResumeError(
        'Ein anderes Training ist bereits aktiv. Beende es zuerst, um dieses Training fortzusetzen.',
      );
    } catch (_) {
      _setResumeError('Das Training konnte nicht fortgesetzt werden.');
    }
  }

  void _setResumeError(String message) {
    if (!mounted) return;
    setState(() {
      _resuming = false;
      _resumeError = message;
    });
  }

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final data = _data;
    return CupertinoPageScaffold(
      backgroundColor: colors.background,
      child: SafeArea(
        child: data == null ? _loading(colors) : _content(context, data),
      ),
    );
  }

  /// Noch ohne Daten: Ladeanzeige oder Ladefehler.
  Widget _loading(GainerColors colors) => Center(
    child: _failed ? _failure(colors) : const CupertinoActivityIndicator(),
  );

  /// Ladefehler: erneut versuchen oder schließen. Das Vollbild hat keine
  /// Zurück-Geste, ohne „Fertig“ käme man hier nicht mehr heraus.
  Widget _failure(GainerColors colors) {
    return Padding(
      padding: const EdgeInsets.all(GainerSpacing.l),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          GainerLoadError(
            message: 'Die Zusammenfassung konnte nicht geladen werden.',
            retryKey: const ValueKey('summary-retry'),
            onRetry: _retry,
          ),
          const SizedBox(height: GainerSpacing.s),
          GainerPillButton(
            key: const ValueKey('summary-close'),
            label: 'Fertig',
            expand: true,
            onPressed: () =>
                Navigator.of(context).pop(WorkoutSummaryResult.done),
          ),
        ],
      ),
    );
  }

  void _retry() {
    setState(() => _failed = false);
    _load();
  }

  /// Inhalt als Liste, darunter fest „Fertig“: Die Abschlussaktion ist ohne
  /// Scrollen erreichbar, auch bei großer Schrift.
  Widget _content(BuildContext context, _SummaryData data) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(child: _list(context, data)),
        Padding(
          padding: const EdgeInsets.fromLTRB(
            GainerSpacing.m,
            GainerSpacing.xs,
            GainerSpacing.m,
            GainerSpacing.xs,
          ),
          child: GainerPillButton(
            key: const ValueKey('summary-done'),
            label: 'Fertig',
            expand: true,
            onPressed: () =>
                Navigator.of(context).pop(WorkoutSummaryResult.done),
          ),
        ),
      ],
    );
  }

  /// Je Übung mit neuem Rekord eine Karte, in Trainingsreihenfolge.
  List<Widget> _recordCards(_SummaryData data) {
    final byExercise = <String, List<NewRecord>>{};
    for (final record in data.summary.newRecords) {
      byExercise.putIfAbsent(record.sourceExerciseId, () => []).add(record);
    }
    return [
      for (final MapEntry(key: id, value: records) in byExercise.entries) ...[
        const SizedBox(height: GainerSpacing.m),
        SummaryRecordCard(
          key: ValueKey('summary-records-$id'),
          name: data.exerciseName(id),
          records: records,
          unit: data.unit,
        ),
      ],
    ];
  }

  Widget _list(BuildContext context, _SummaryData data) {
    final colors = GainerDesign.colorsOf(context);
    final summary = data.summary;
    final workout = data.workout;
    final unit = data.unit;
    return ListView(
      padding: const EdgeInsets.fromLTRB(
        GainerSpacing.m,
        GainerSpacing.l,
        GainerSpacing.m,
        GainerSpacing.m,
      ),
      children: [
        Center(
          child: Container(
            width: 96,
            height: 96,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: colors.accent,
              borderRadius: BorderRadius.circular(GainerRadii.panel + 8),
            ),
            child: Icon(
              CupertinoIcons.checkmark_seal_fill,
              size: 52,
              color: colors.onAccent,
            ),
          ),
        ),
        const SizedBox(height: GainerSpacing.m),
        // Wie die übrigen Titel höchstens 1,5-fach: Bei 2,0 bräche
        // „gemacht!“ auf 320 pt sonst mitten im Wort um.
        MediaQuery.withClampedTextScaling(
          maxScaleFactor: 1.5,
          child: Text(
            'Stark gemacht!',
            textAlign: TextAlign.center,
            style: GainerTypography.largeTitle.copyWith(
              color: colors.primaryText,
            ),
          ),
        ),
        const SizedBox(height: GainerSpacing.xxs),
        Text(
          'Dein ${data.counts.total}. Training · ${data.counts.thisWeek}. diese Woche',
          textAlign: TextAlign.center,
          style: GainerTypography.body.copyWith(color: colors.secondaryText),
        ),
        const SizedBox(height: GainerSpacing.m),
        GainerCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                workout.title,
                style: GainerTypography.cardTitle.copyWith(
                  color: colors.primaryText,
                ),
              ),
              const SizedBox(height: GainerSpacing.xxs),
              _SummaryLine(
                workout: workout,
                duration: summary.duration,
                today: widget.today,
              ),
              const SizedBox(height: GainerSpacing.m),
              _Metrics(
                metrics: [
                  _Metric(
                    readoutKey: const ValueKey('summary-volume'),
                    label: 'Volumen',
                    value: formatGermanNumber(
                      unit.fromKg(summary.volumeKg),
                      maxDecimals: 0,
                    ),
                    unit: unit.label,
                    spokenUnit: unit == WeightUnit.kg ? 'Kilogramm' : 'Pfund',
                  ),
                  _Metric(label: 'Sätze', value: formatCount(summary.setCount)),
                  _Metric(
                    label: 'Wdh.',
                    spokenLabel: 'Wiederholungen',
                    value: formatCount(summary.totalRepetitions),
                  ),
                ],
              ),
              _EnergyNote(
                energy: workout.energy,
                weightMissing: data.weightMissing.energy,
              ),
              if (data.weightMissing.volume) ...[
                const SizedBox(height: GainerSpacing.m),
                Text(
                  'Kein Körpergewicht im Check-in gefunden. Körpergewichtsanteile fehlen in der Zusammenfassung.',
                  style: GainerTypography.caption.copyWith(
                    color: colors.secondaryText,
                  ),
                ),
              ],
            ],
          ),
        ),
        if (widget.cardio case final cardio?)
          CardioOfferCard(
            feature: cardio,
            block: switch (_openCardio) {
              final block? => CardioBlockPreset.workout(block, workout.title),
              null => null,
            },
          ),
        if (summary.comparisons.isNotEmpty ||
            summary.timedComparisons.isNotEmpty) ...[
          const SizedBox(height: GainerSpacing.m),
          SummaryComparisonCard(
            summary: summary,
            exerciseIds: workout.exercises.map(
              (block) => block.sourceExerciseId,
            ),
            nameOf: data.exerciseName,
            unit: unit,
            startedAtUtc: workout.startedAtUtc,
          ),
        ],
        ..._recordCards(data),
        if (workout.mobilityEntries.isNotEmpty) ...[
          const SizedBox(height: GainerSpacing.m),
          _MobilitySummaryCard(
            entries: workout.mobilityEntries,
            names: data.mobilityNames,
          ),
        ],
        if (data.outlook.isNotEmpty) ...[
          const SizedBox(height: GainerSpacing.m),
          SummaryOutlookCard(
            outlook: data.outlook,
            nameOf: data.exerciseName,
            unit: unit,
          ),
        ],
        const SizedBox(height: GainerSpacing.l),
        if (_resumeError case final message?) ...[
          Text(
            message,
            textAlign: TextAlign.center,
            style: GainerTypography.caption.copyWith(color: colors.destructive),
          ),
          const SizedBox(height: GainerSpacing.xs),
        ],
        // Verweis (Spec 3.4): Beschriftung 600 mit Chevron, keine
        // Textaktion ohne Form.
        Center(
          child: GainerTextAction(
            key: const ValueKey('summary-resume'),
            label: 'Noch nicht fertig? Training fortsetzen',
            chevron: true,
            onPressed: _resuming ? null : _resume,
          ),
        ),
      ],
    );
  }
}

/// Unterzeile „Fr., 17. Okt. · 58 min · ≈ 200 kcal aktiv“ (#820); VoiceOver
/// liest die Energie mit ihrer Herkunft.
class _SummaryLine extends StatelessWidget {
  const _SummaryLine({
    required this.workout,
    required this.duration,
    this.today,
  });

  final Workout workout;
  final Duration duration;
  final DateTime? today;

  @override
  Widget build(BuildContext context) {
    final energy = workout.energy;
    final kcal = UnitEnergyText.kcal(energy);
    return Text.rich(
      key: const ValueKey('summary-line'),
      TextSpan(
        children: [
          TextSpan(
            text:
                '${formatGermanRelativeDate(workout.startedAtUtc, today: today, weekday: true)} · '
                '${formatDurationMinutes(duration)}',
          ),
          if (kcal != null)
            TextSpan(
              text: ' · $kcal aktiv',
              semanticsLabel: ', ${_spokenEnergy(energy)}',
            ),
        ],
      ),
      style: GainerTypography.label.copyWith(
        color: GainerDesign.colorsOf(context).secondaryText,
      ),
    );
  }

  static String _spokenEnergy(UnitEnergyValue energy) {
    final value = '${UnitEnergyText.spoken(energy)} aktiv';
    return switch (energy.method) {
      UnitEnergyMethod.met =>
        '$value, geschätzt aus Trainingsdauer und Körpergewicht',
      UnitEnergyMethod.watch => '$value, gemessen mit der Apple Watch',
      final method? => '$value, ${UnitEnergyText.origin(method)}',
      null => value,
    };
  }
}

/// Erklärung unter der Kennzahlenreihe (#820): bei einer Schätzung aus
/// Dauer und Gewicht, wie sie entsteht; ohne Energie, dass das Gewicht fehlt.
class _EnergyNote extends StatelessWidget {
  const _EnergyNote({required this.energy, required this.weightMissing});

  static const metText =
      'Aktive Energie geschätzt aus Trainingsdauer und Körpergewicht. Mit '
      'Apple Watch wird sie gemessen.';

  final UnitEnergyValue energy;
  final bool weightMissing;

  @override
  Widget build(BuildContext context) {
    final String? text;
    if (energy.energyKcal == null) {
      text = weightMissing ? UnitEnergyText.missingWeight : null;
    } else {
      text = energy.method == UnitEnergyMethod.met ? metText : null;
    }
    if (text == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: GainerSpacing.m),
      child: Text(
        text,
        key: const ValueKey('summary-energy-note'),
        style: GainerTypography.caption.copyWith(
          color: GainerDesign.colorsOf(context).secondaryText,
        ),
      ),
    );
  }
}

/// Block „Dehnen & Mobilität“ als Panel mit Kennung (Spec 4.3): Name und
/// Dauer je Eintrag, darunter die Gesamtdauer als Anzeige.
class _MobilitySummaryCard extends StatelessWidget {
  const _MobilitySummaryCard({required this.entries, required this.names});

  final List<MobilityEntry> entries;
  final Map<String, String> names;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final row = GainerTypography.body.copyWith(color: colors.primaryText);
    final total = mobilityTotalMinutes(entries);
    return GainerCard(
      key: const ValueKey('summary-mobility'),
      header: GainerPanelHeader(
        kennung: mobilityBlockTitle,
        trailing: Text(
          formatMobilityExerciseCount(entries.length),
          style: GainerTypography.footnote.copyWith(
            color: colors.secondaryText,
          ),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final entry in entries) ...[
            _TableRow(
              left: names[entry.mobilityExerciseId] ?? mobilityFallbackName,
              right: formatMobilityEntryDuration(entry),
              style: row,
              rightStyle: row.copyWith(
                fontWeight: FontWeight.w600,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
            const SizedBox(height: GainerSpacing.xs),
          ],
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Expanded(
                child: Text(
                  'Gesamt',
                  style: GainerTypography.footnote.copyWith(
                    color: colors.secondaryText,
                  ),
                ),
              ),
              GainerReadout(
                key: const ValueKey('summary-mobility-total'),
                value: formatCount(total),
                unit: 'min',
                size: GainerReadoutSize.m,
                semanticsLabel: '$total ${total == 1 ? 'Minute' : 'Minuten'}',
                align: TextAlign.end,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Kennzahlen der Zusammenfassung nebeneinander; ab Textgröße 1,3
/// untereinander mit der Kennung links.
class _Metrics extends StatelessWidget {
  const _Metrics({required this.metrics});

  final List<_Metric> metrics;

  /// Ab dieser Textgröße stehen die Kennzahlen als Zeilen.
  static const rowsFrom = 1.3;

  @override
  Widget build(BuildContext context) {
    final rows = MediaQuery.textScalerOf(context).scale(1) >= rowsFrom;
    if (rows) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (index, metric) in metrics.indexed) ...[
            if (index > 0) const SizedBox(height: GainerSpacing.xs),
            metric.asRow(),
          ],
        ],
      );
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [for (final metric in metrics) Expanded(child: metric)],
    );
  }
}

/// Eine Kennzahl als Kennung über einer Anzeige (Spec 4.2, `readoutM`).
/// VoiceOver liest Kennung und Zahl als ein Element: „Volumen, 120
/// Kilogramm“.
class _Metric extends StatelessWidget {
  const _Metric({
    required this.label,
    required this.value,
    this.spokenLabel,
    this.unit,
    this.spokenUnit,
    this.readoutKey,
  });

  /// Kennung in normaler Schreibung, etwa „Volumen“.
  final String label;

  /// Ausgeschriebene Kennung für VoiceOver, etwa „Wiederholungen“.
  final String? spokenLabel;
  final String value;
  final String? unit;

  /// Ausgeschriebene Einheit, etwa „Kilogramm“.
  final String? spokenUnit;

  /// Schlüssel der Anzeige, damit Tests sie finden.
  final Key? readoutKey;

  String get _spokenValue => [value, ?spokenUnit].join(' ');

  Widget _readout() => GainerReadout(
    key: readoutKey,
    value: value,
    unit: unit,
    size: GainerReadoutSize.m,
    semanticsLabel: _spokenValue,
  );

  Widget _semantics(Widget child) => Semantics(
    container: true,
    label: '${spokenLabel ?? label}, $_spokenValue',
    excludeSemantics: true,
    child: child,
  );

  /// Kennung links, Anzeige rechts; für große Schrift.
  Widget asRow() => _semantics(
    Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(child: GainerKennung(label)),
        const SizedBox(width: GainerSpacing.xs),
        _readout(),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) => _semantics(
    Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        GainerKennung(label),
        const SizedBox(height: GainerSpacing.xxs),
        _readout(),
      ],
    ),
  );
}

class _TableRow extends StatelessWidget {
  const _TableRow({
    required this.left,
    required this.right,
    required this.style,
    this.rightStyle,
  });

  final String left;
  final String right;
  final TextStyle style;

  /// Stil des Werts rechts; ohne Angabe [style].
  final TextStyle? rightStyle;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          flex: 3,
          child: Text(
            left,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: style,
          ),
        ),
        Expanded(
          flex: 2,
          child: Text(
            right,
            textAlign: TextAlign.end,
            style: rightStyle ?? style,
          ),
        ),
      ],
    );
  }
}
