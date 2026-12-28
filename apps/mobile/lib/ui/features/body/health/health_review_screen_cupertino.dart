import 'dart:async';

import 'package:flutter/cupertino.dart';

import '../../../../data/repositories/health/health_activity_importer.dart';
import '../../../../data/repositories/health/health_authorization.dart';
import '../../../../data/repositories/health/health_measurement_imports.dart';
import '../../../../data/repositories/health/health_review_coordinator.dart';
import '../../../../data/repositories/health/health_weight_sync.dart';
import '../../../../data/repositories/health/health_workout_auto_exporter.dart';
import '../../../../data/services/platform/platform_ports.dart';
import '../../../../domain/models/body/body_weight_format.dart';
import '../../../../domain/models/training/training_schedule.dart';
import '../../../core/components/components.dart';
import '../../../core/german_date_time.dart';
import '../../../core/theme.dart';
import 'health_connection_section.dart';
import 'health_review_view_model.dart';
import 'health_waist_section.dart';

class HealthReviewScreen extends StatefulWidget {
  const HealthReviewScreen({
    super.key,
    required this.viewModel,
    this.clock,
    this.activityImport,
    this.workoutAutoExport,
    this.measurementImports,
    this.authorization,
  });
  final HealthReviewViewModel viewModel;

  /// Die gemeinsame Health-Anfrage für den Abschnitt „Verbindung“; null ohne
  /// Apple Health (andere Plattformen, Tests).
  final HealthAuthorization? authorization;

  /// Automatisches Sichern von Trainings; null ohne Apple Health (andere
  /// Plattformen, Tests).
  final HealthWorkoutAutoExporter? workoutAutoExport;

  /// Automatischer Import von Tagesaktivität und Workouts; null ohne Apple
  /// Health (andere Plattformen, Tests).
  final HealthActivityImporter? activityImport;

  /// Automatische Übernahme von Gewicht und Taille; null ohne Apple Health
  /// oder Konto.
  final HealthMeasurementImports? measurementImports;

  /// Uhr für „heute“; Tests setzen einen festen Tag. Standard: [DateTime.now].
  final DateTime Function()? clock;

  @override
  State<HealthReviewScreen> createState() => _HealthReviewScreenState();
}

class _HealthReviewScreenState extends State<HealthReviewScreen> {
  late DateTime _from;
  late DateTime _to;

  /// Workout, das gerade nach Apple Health exportiert wird.
  String? _exportingId;

  /// Null, solange unbekannt; danach, ob der Import schon freigegeben wurde.
  bool? _importAllowed;
  bool _importing = false;
  HealthActivityImportResult? _importResult;

  /// Schalter „Trainings automatisch sichern“; null, solange er lädt.
  bool? _autoExport;

  /// Schreibzugriff auf Trainings in Apple Health, ohne Dialog gelesen;
  /// null, solange er lädt.
  HealthWorkoutWriteAccess? _workoutWriteAccess;
  // Workout erlaubt, Puls, Distanz oder Energie noch offen: Cardio wartet bis
  // zur Nachfrage nach dem nächsten Training.
  bool _samplesPending = false;

  /// Liest den Zugriff nach der Rückkehr aus den iOS-Einstellungen neu.
  AppLifecycleListener? _lifecycle;

  /// Schalter „Gewicht automatisch übernehmen“; null, solange unbekannt.
  bool? _weightAutoImport;

  /// Ob der Gewicht-Lesezugriff schon einmal angefragt wurde.
  bool _weightReadRequested = true;

  DateTime _now() => (widget.clock ?? DateTime.now)();

  @override
  void initState() {
    super.initState();
    final today = _now();
    // Kalendertage statt 6 × 24 Stunden, sonst verrutscht der Start über eine
    // Zeitumstellung kurz nach Mitternacht um einen Tag.
    _from = LocalDay.of(today).addDays(-6).toDateTime();
    _to = today;
    widget.viewModel.load();
    widget.workoutAutoExport?.setting.isEnabled().then((enabled) {
      if (mounted) setState(() => _autoExport = enabled);
    }, onError: (Object _) {});
    _readAccessStates();
    widget.authorization?.addListener(_readAccessStates);
    if (widget.workoutAutoExport != null) {
      _lifecycle = AppLifecycleListener(onResume: _readWorkoutWriteAccess);
    }
  }

  @override
  void dispose() {
    widget.authorization?.removeListener(_readAccessStates);
    _lifecycle?.dispose();
    super.dispose();
  }

  /// Beim Öffnen und nach jeder gemeinsamen Health-Anfrage: die Abschnitte
  /// lesen ihren Freigabe-Stand neu, ohne zu fragen.
  void _readAccessStates() {
    widget.activityImport?.accessRequested.then((allowed) {
      if (mounted) setState(() => _importAllowed = allowed);
    }, onError: (Object _) {});
    _readWorkoutWriteAccess();
    _readWeightImportState();
  }

  /// Fragt nie nach: der Dialog erscheint erst nach dem nächsten Training.
  Future<void> _readWorkoutWriteAccess() async {
    final exporter = widget.workoutAutoExport;
    if (exporter == null) return;
    try {
      final access = await exporter.platform.workoutWriteAccess();
      final pending =
          access == HealthWorkoutWriteAccess.authorized &&
          await exporter.platform.workoutSyncAuthorizationPending();
      if (!mounted) return;
      setState(() {
        _workoutWriteAccess = access;
        _samplesPending = pending;
      });
    } on Object {
      // Unbekannt: der allgemeine Hinweis bleibt.
    }
  }

  Future<void> _readWeightImportState() async {
    final sync = widget.measurementImports?.weight;
    if (sync == null) return;
    try {
      final enabled = await sync.enabled;
      final requested = await sync.accessRequested;
      if (!mounted) return;
      setState(() {
        _weightAutoImport = enabled;
        _weightReadRequested = requested;
      });
    } on Object {
      // Ohne lesbaren Stand bleibt der Schalter deaktiviert.
    }
  }

  List<Widget> _measurementImportChildren() => [
    if (widget.measurementImports?.weight case final sync?) ...[
      _weightAutoImportSection(sync),
      const SizedBox(height: GainerSpacing.m),
    ],
    if (widget.measurementImports case HealthMeasurementImports(
      waist: final sync?,
      :final waistHealth?,
    )) ...[
      HealthWaistSection(sync: sync, waistHealth: waistHealth),
      const SizedBox(height: GainerSpacing.m),
    ],
  ];

  /// Schalter der automatischen Gewichtsübernahme. Einschalten fragt den
  /// Gewicht-Lesezugriff an und übernimmt sofort.
  Widget _weightAutoImportSection(HealthWeightSync sync) {
    final enabled = _weightAutoImport;
    return GainerGroupedSection(
      footer: _weightAutoImportFooter(),
      children: [
        GainerListRow(
          key: const ValueKey('health-weight-auto-import'),
          title: 'Gewicht automatisch übernehmen',
          leadingIcon: CupertinoIcons.arrow_down_circle,
          trailing: GainerSwitch(
            value: enabled ?? false,
            onChanged: enabled == null
                ? null
                : (value) => _setWeightAutoImport(sync, value),
          ),
        ),
      ],
    );
  }

  String _weightAutoImportFooter() {
    const base =
        'Beim Öffnen kommen neue Messungen anderer Quellen, etwa einer '
        'Waage, in deine Check-ins; ein eingegebenes Gewicht bleibt. '
        'Übernommene Werte werden wie jeder Check-in mit dem '
        'Gainer-Server synchronisiert.';
    if (_weightReadRequested || _weightAutoImport != true) return base;
    return '$base Startet, sobald Gainer einmal nach deinem Gewicht gefragt '
        'hat: im Check-in oder mit „Gewichte laden“.';
  }

  Future<void> _setWeightAutoImport(HealthWeightSync sync, bool value) async {
    setState(() => _weightAutoImport = value);
    try {
      await sync.setEnabled(value);
    } on Object {
      // Ungespeichert: der gelesene Stand gilt wieder.
    }
    await _readWeightImportState();
  }

  /// Ein Schalter für Krafttraining und Cardio. Die Berechtigung fragt Gainer
  /// erst nach dem nächsten beendeten Training, nicht hier.
  Widget _workoutAutoExportSection(HealthWorkoutAutoExporter exporter) =>
      GainerGroupedSection(
        header: 'Trainings sichern',
        footer: _workoutAutoExportFooter(),
        children: [
          GainerListRow(
            key: const ValueKey('health-workout-auto-export'),
            title: 'Trainings automatisch sichern',
            leadingIcon: CupertinoIcons.arrow_up_circle,
            trailing: GainerSwitch(
              value: _autoExport ?? true,
              onChanged: _autoExport == null
                  ? null
                  : (value) => _setAutoExport(exporter, value),
            ),
          ),
        ],
      );

  String _workoutAutoExportFooter() {
    const base =
        'Beendete Krafttrainings und Cardio-Einheiten gehen von selbst '
        'nach Apple Health, auch Änderungen und Löschungen.';
    return switch (_workoutWriteAccess) {
      HealthWorkoutWriteAccess.notDetermined =>
        '$base Gainer fragt einmal nach dem nächsten beendeten Training.',
      HealthWorkoutWriteAccess.authorized when _samplesPending =>
        '$base Für Puls, Distanz und Energie fragt Gainer einmal nach dem '
            'nächsten beendeten Training; bis dahin warten Cardio-Einheiten.',
      HealthWorkoutWriteAccess.denied =>
        'Apple Health erlaubt Gainer gerade nicht, Trainings zu sichern. '
            'Erlauben kannst du es in iOS unter '
            'Health → Datenzugriff & Geräte → Gainer.',
      HealthWorkoutWriteAccess.authorized || null => base,
    };
  }

  Future<void> _setAutoExport(
    HealthWorkoutAutoExporter exporter,
    bool enabled,
  ) async {
    final previous = _autoExport;
    setState(() => _autoExport = enabled);
    try {
      await exporter.setting.setEnabled(enabled);
    } on Object {
      if (mounted) setState(() => _autoExport = previous);
      return;
    }
    // Eingeschaltet: vorhandene Einheiten gleich nachziehen.
    if (enabled) unawaited(exporter.run());
  }

  void _prepare(HealthReviewViewModel vm) =>
      vm.prepareReview(fromLocalDate: _date(_from), toLocalDate: _date(_to));

  /// Freigabe des automatischen Imports: Der Dialog erscheint nur nach diesem
  /// Tippen; danach übernimmt die App bei jedem Öffnen von selbst.
  List<Widget> _activityImportChildren(
    BuildContext context,
    HealthActivityImporter importer,
  ) {
    final result = _importResult;
    return [
      GainerGroupedSection(
        header: 'Aktivität übernehmen',
        footer:
            'Beim Öffnen: Schritte, aktive Energie und Workouts (einmal im '
            'Cardio-Tagebuch, auch mit Strava). Aktive Energie zählt nicht '
            'zum Kalorienziel.',
        children: [
          GainerListRow(
            key: const ValueKey('health-activity-import'),
            title: _importAllowed == true
                ? 'Jetzt übernehmen'
                : 'Zugriff erlauben und übernehmen',
            leadingIcon: CupertinoIcons.heart,
            trailing: _importing ? const CupertinoActivityIndicator() : null,
            onTap: _importing ? null : () => _runActivityImport(importer),
          ),
        ],
      ),
      if (result != null && !result.workoutsRead)
        _notice(
          context,
          'Apple Health hat nichts geliefert. Ist Apple Health auf diesem '
          'Gerät verfügbar, prüfe in der Health-App unter Teilen → Apps → '
          'Gainer, ob Gainer lesen darf.',
          isError: true,
        )
      else if (result != null)
        _notice(
          context,
          'Übernommen: ${result.daysSaved} '
          '${result.daysSaved == 1 ? 'Tag' : 'Tage'} Aktivität, '
          '${result.imported} '
          '${result.imported == 1 ? 'Cardio-Einheit' : 'Cardio-Einheiten'}.',
        ),
      const SizedBox(height: GainerSpacing.m),
    ];
  }

  Future<void> _runActivityImport(HealthActivityImporter importer) async {
    setState(() => _importing = true);
    try {
      final result = _importAllowed == true
          ? await importer.run()
          : await importer.requestAccessAndRun();
      final allowed = await importer.accessRequested;
      if (!mounted) return;
      setState(() {
        _importResult = result;
        _importAllowed = allowed;
      });
    } finally {
      if (mounted) setState(() => _importing = false);
    }
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: Listenable.merge([
      widget.viewModel,
      widget.viewModel.weightUnit,
    ]),
    builder: (context, _) {
      final vm = widget.viewModel;
      final review = vm.review;
      return GainerScaffold(
        title: 'Apple Health',
        trailing: _toolbar(vm, review),
        children: [
          if (widget.authorization case final authorization?)
            HealthConnectionSection(authorization: authorization),
          if (widget.activityImport case final importer?)
            ..._activityImportChildren(context, importer),
          ..._measurementImportChildren(),
          if (widget.workoutAutoExport case final exporter?) ...[
            _workoutAutoExportSection(exporter),
            const SizedBox(height: GainerSpacing.m),
          ],
          _rangeSection(vm),
          ..._weightReviewChildren(context, vm, review),
          ..._statusChildren(context, vm),
        ],
      );
    },
  );

  /// Laden oder die geladene Prüfung der Gewichtsproben.
  List<Widget> _weightReviewChildren(
    BuildContext context,
    HealthReviewViewModel vm,
    HealthWeightReview? review,
  ) {
    if (review != null) return _reviewChildren(context, vm, review);
    return [
      const SizedBox(height: GainerSpacing.m),
      GainerPillButton(
        key: const ValueKey('health-load'),
        label: 'Gewichte laden',
        expand: true,
        onPressed: vm.isLoading ? null : () => _prepare(vm),
      ),
    ];
  }

  /// Ergebnisse, Fehler, Workout-Export und Ladezustand.
  List<Widget> _statusChildren(
    BuildContext context,
    HealthReviewViewModel vm,
  ) => [
    if (vm.lastResults.isNotEmpty) ..._importStatusChildren(context, vm),
    if (vm.errorMessage != null)
      _notice(context, vm.errorMessage!, isError: true),
    ..._workoutExportChildren(context, vm),
    // Beim Export zeigt die Zeile den Ladezustand selbst.
    if (vm.isLoading && _exportingId == null)
      const Padding(
        padding: EdgeInsets.all(12),
        child: Center(child: CupertinoActivityIndicator()),
      ),
  ];

  List<Widget> _toolbar(HealthReviewViewModel vm, HealthWeightReview? review) =>
      [
        if (review != null) ...[
          GainerToolbarButton(
            icon: CupertinoIcons.arrow_clockwise,
            semanticLabel: 'Gewichte neu laden',
            onPressed: vm.isLoading ? null : () => _prepare(vm),
          ),
          GainerToolbarButton(
            icon: CupertinoIcons.xmark,
            semanticLabel: 'Prüfung abbrechen',
            onPressed: vm.cancelReview,
          ),
        ],
      ];

  Widget _rangeSection(HealthReviewViewModel vm) => GainerGroupedSection(
    header: 'Gewicht übernehmen',
    footer:
        'Für einzelne Werte: Gainer liest Apple Health hier erst, wenn du '
        'die Gewichte lädst.',
    children: [
      GainerDateRow(
        key: const ValueKey('health-from'),
        title: 'Von',
        value: _from,
        format: (date) => formatGermanRelativeDate(date, today: _now()),
        maximum: _to,
        onChanged: vm.isLoading
            ? null
            : (picked) => setState(() => _from = picked),
      ),
      GainerDateRow(
        key: const ValueKey('health-to'),
        title: 'Bis',
        value: _to,
        format: (date) => formatGermanRelativeDate(date, today: _now()),
        minimum: _from,
        maximum: _now(),
        onChanged: vm.isLoading
            ? null
            : (picked) => setState(() => _to = picked),
      ),
    ],
  );

  List<Widget> _reviewChildren(
    BuildContext context,
    HealthReviewViewModel vm,
    HealthWeightReview review,
  ) => [
    const SizedBox(height: GainerSpacing.m),
    GainerGroupedSection(
      header: 'Gefundene Werte',
      footer:
          'Prüfe Gewicht, Messzeit und Quelle. Erst bestätigte Werte werden '
          'synchronisiert.',
      children: [
        if (review.samples.isEmpty)
          _dataRow(
            context,
            'Keine Werte im Zeitraum gefunden.',
            'Das heißt nicht, dass der Zugriff verweigert wurde.',
          ),
        for (final sample in review.samples)
          GainerListRow(
            title: formatBodyWeight(
              sample.weightKilograms,
              vm.weightUnit.value,
            ),
            subtitle:
                '${_localTime(sample.measuredAtUtc, _now())} · '
                '${sample.sourceName}',
            trailing: GainerSwitch(
              value: vm.selectedProbeIds.contains(sample.uuid),
              onChanged: (value) => vm.selectSample(sample.uuid, value),
            ),
          ),
        GainerListRow(
          title: 'Ich bestätige, dass ausgewählte Check-ins zu meinem Gainer-Konto synchronisiert werden können.',
          trailing: GainerSwitch(
            value: vm.serverSyncNoticeAccepted,
            onChanged: vm.selectedProbeIds.isEmpty
                ? null
                : vm.acceptServerSyncNotice,
          ),
        ),
      ],
    ),
    const SizedBox(height: GainerSpacing.m),
    GainerPillButton(
      label: 'Auswahl übernehmen',
      expand: true,
      onPressed:
          vm.isLoading ||
              !vm.serverSyncNoticeAccepted ||
              vm.selectedProbeIds.isEmpty
          ? null
          : _confirmImport,
    ),
  ];

  List<Widget> _importStatusChildren(
    BuildContext context,
    HealthReviewViewModel vm,
  ) => [
    const SizedBox(height: GainerSpacing.m),
    GainerGroupedSection(
      header: 'Importstatus',
      children: [
        for (final result in vm.lastResults)
          _dataRow(
            context,
            _status(result.status),
            '${formatBodyWeight(result.sample.weightKilograms, vm.weightUnit.value)} · ${_localTime(result.sample.measuredAtUtc, _now())}',
          ),
      ],
    ),
  ];

  List<Widget> _workoutExportChildren(
    BuildContext context,
    HealthReviewViewModel vm,
  ) => [
    const SizedBox(height: GainerSpacing.m),
    GainerGroupedSection(
      header: 'Workouts exportieren',
      footer:
          'Nur synchronisierte, abgeschlossene Workouts, ohne geschätzte '
          'Kalorien oder Pulswerte.',
      children: [
        if (vm.completedWorkouts.isEmpty)
          _dataRow(context, 'Noch keine abgeschlossenen Workouts', ''),
        for (final workout in vm.completedWorkouts)
          Semantics(
            hint: 'Workout nach Apple Health exportieren',
            child: GainerListRow(
              title: workout.value.title,
              subtitle: _timeSpan(
                workout.value.startedAtUtc,
                workout.value.endedAtUtc!,
                _now(),
              ),
              leadingIcon: CupertinoIcons.arrow_up_doc,
              // Der Ladezustand steht an der angetippten Zeile.
              trailing: _exportingId == workout.id
                  ? const CupertinoActivityIndicator()
                  : null,
              showChevron: _exportingId != workout.id,
              onTap: vm.isLoading ? null : () => _export(workout),
            ),
          ),
      ],
    ),
  ];

  Future<void> _confirmImport() async {
    final results = await widget.viewModel.confirmImport();
    if (!mounted) return;
    final conflicts = results
        .where(
          (result) => result.status == HealthImportReviewStatus.dayConflict,
        )
        .toList();
    for (final conflict in conflicts) {
      if (!mounted) return;
      final replace = await showGainerStackedDialog<bool>(
        context: context,
        title: 'Check-in an diesem Tag vorhanden',
        message:
            'Für ${HealthReviewCoordinator.localDateForSample(conflict.sample)} gibt es bereits einen Check-in. Soll nur das Gewicht durch ${formatBodyWeight(conflict.sample.weightKilograms, widget.viewModel.weightUnit.value)} ersetzt werden? Andere Check-in-Werte bleiben erhalten.',
        actions: const [
          GainerDialogAction(label: 'Überspringen', value: false),
          GainerDialogAction(
            label: 'Gewicht ersetzen',
            value: true,
            destructive: true,
          ),
        ],
      );
      if (!mounted) return;
      await widget.viewModel.confirmImport(
        replaceExistingFor: replace == true ? {conflict.sample.uuid} : const {},
        skipFor: replace == true ? const {} : {conflict.sample.uuid},
      );
    }
  }

  Future<void> _export(CompletedWorkoutCandidate workout) async {
    final confirmed = await showGainerStackedDialog<bool>(
      context: context,
      title: 'Workout nach Apple Health exportieren?',
      message: 'Beginn, Ende und Trainingsart werden geschrieben. Der Export ist optional und wiederholbar, falls die Bestätigung verloren geht.',
      actions: const [
        GainerDialogAction(label: 'Abbrechen', value: false),
        GainerDialogAction(label: 'Export bestätigen', value: true),
      ],
    );
    if (confirmed != true || !mounted) return;
    setState(() => _exportingId = workout.id);
    final WorkoutExportReceipt? receipt;
    try {
      receipt = await widget.viewModel.exportWorkout(
        workout.id,
        confirmed: true,
      );
    } finally {
      if (mounted) setState(() => _exportingId = null);
    }
    if (!mounted || receipt == null) return;
    await showGainerStackedDialog<bool>(
      context: context,
      title: 'Apple Health',
      message: receipt.status == HealthExportStatus.saved
          ? 'Workout in Apple Health gespeichert.'
          : 'Workout war bereits in Apple Health vorhanden.',
      actions: const [GainerDialogAction(label: 'Fertig', value: true)],
    );
  }
}

/// Rückmeldung unter einer Aktion: Fehler in Rot mit Fehlersymbol
/// (`GainerErrorText`), ein Ergebnis neutral als Panel.
Widget _notice(BuildContext context, String text, {bool isError = false}) {
  const spacing = EdgeInsets.symmetric(vertical: 6);
  if (isError) return GainerErrorText(text, padding: spacing);
  final colors = GainerDesign.colorsOf(context);
  return Padding(
    padding: spacing,
    child: GainerCard(
      padding: const EdgeInsets.all(GainerSpacing.s),
      child: Text(
        text,
        style: GainerTypography.body.copyWith(color: colors.primaryText),
      ),
    ),
  );
}

/// Textzeile in einer Gruppe: Titel, optional Detail in Sekundärtext.
Widget _dataRow(BuildContext context, String title, String detail) {
  final colors = GainerDesign.colorsOf(context);
  return Padding(
    padding: const EdgeInsets.symmetric(
      horizontal: GainerSpacing.m,
      vertical: 11,
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: GainerTypography.body.copyWith(color: colors.primaryText),
        ),
        if (detail.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              detail,
              style: GainerTypography.label.copyWith(
                color: colors.secondaryText,
              ),
            ),
          ),
      ],
    ),
  );
}

String _date(DateTime value) =>
    '${value.year.toString().padLeft(4, '0')}-${value.month.toString().padLeft(2, '0')}-${value.day.toString().padLeft(2, '0')}';

/// Messzeit nach der Datumsregel: „Heute, 07:12“, „So., 22. Nov., 18:00“.
String _localTime(DateTime value, DateTime today) =>
    formatGermanDateTime(value, today: today);

/// Zeitraum eines Workouts: am selben Tag „So., 22. Nov., 18:00–18:52“,
/// sonst beide Zeitpunkte mit Tag.
String _timeSpan(DateTime startUtc, DateTime endUtc, DateTime today) {
  final start = startUtc.toLocal();
  final end = endUtc.toLocal();
  final sameDay =
      start.year == end.year &&
      start.month == end.month &&
      start.day == end.day;
  return sameDay
      ? '${_localTime(start, today)}–${formatGermanTime(end)}'
      : '${_localTime(start, today)} – ${_localTime(end, today)}';
}

String _status(HealthImportReviewStatus status) => switch (status) {
  HealthImportReviewStatus.imported => 'In Gainer übernommen',
  HealthImportReviewStatus.duplicate => 'Bereits übernommen',
  HealthImportReviewStatus.dayConflict => 'Entscheidung erforderlich',
  HealthImportReviewStatus.skipped => 'Übersprungen',
};
