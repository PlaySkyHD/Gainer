import 'dart:async';

import 'package:flutter/cupertino.dart';

import '../../../data/models/api/strava_api_models.dart';
import '../../../data/repositories/cardio/cardio_repository.dart';
import '../../../data/repositories/health/cardio_health_exporter.dart';
import '../../../domain/models/cardio/cardio_analysis.dart';
import '../../../domain/models/cardio/cardio_session.dart';
import '../../../domain/models/cardio/gps_track.dart';
import '../../../domain/models/german_number_format.dart';
import '../../core/components/components.dart';
import '../../core/german_date_time.dart';
import '../../core/navigation/single_instance_route.dart';
import '../../core/theme.dart';
import '../sharing/share_link_sheet.dart';
import '../training/unit_energy_text.dart';
import '../training/workout_text_sheet.dart';
import 'cardio_detail_track.dart';
import 'cardio_feature.dart';
import 'cardio_format.dart';
import 'cardio_heart_rate_chart.dart';
import 'cardio_track_map_data.dart';

/// Öffnet die Detailansicht einer gespeicherten Einheit. Liefert true, wenn
/// die Einheit dort gelöscht wurde.
Future<bool?> openCardioDetail(
  BuildContext context,
  CardioFeature feature,
  String sessionId,
) {
  return pushSingleInstance<bool>(
    context,
    key: 'cardio-detail:$sessionId',
    fullscreenDialog: false,
    builder: (_) => CardioDetailScreen(feature: feature, sessionId: sessionId),
  );
}

class CardioDetailScreen extends StatefulWidget {
  const CardioDetailScreen({
    required this.feature,
    required this.sessionId,
    super.key,
  });

  final CardioFeature feature;
  final String sessionId;

  @override
  State<CardioDetailScreen> createState() => _CardioDetailScreenState();
}

class _CardioDetailScreenState extends State<CardioDetailScreen> {
  CardioSession? _session;
  CardioAnalysis? _analysis;
  CardioExportState _export = CardioExportState.none;
  bool _loaded = false;
  bool _exporting = false;

  /// Ohne Energie und ohne Körpergewicht am Tag der Einheit (#820).
  bool _weightMissing = false;
  String? _exportError;
  String? _error;

  /// Strava-Zeile nur bei verbundener Strava und synchronisierter Einheit.
  bool _stravaAvailable = false;
  ApiStravaExport? _strava;
  bool _stravaRequesting = false;
  String? _stravaError;

  /// Fehler beim Ändern der Ergometer-Werte bzw. der Notiz; steht an der
  /// jeweiligen Sektion statt oben auf der Seite.
  String? _ergometerError;
  String? _notesError;

  /// Zählt jedes Scheitern, damit ein gleicher Fehler beim nächsten Versuch
  /// erneut Haptik und Ansage auslöst.
  int _ergometerErrorCount = 0;
  int _notesErrorCount = 0;

  /// Strecke (#823): geladen (lokal oder vom Server), Karte und Höhen; ohne
  /// abrufbare Strecke bleiben beide null.
  bool _trackLoaded = false;
  CardioTrackMapData? _trackMap;
  List<double>? _altitudes;

  /// Bestzeiten früherer Einheiten derselben Sportart für „Neue Bestzeit“.
  List<CardioBestEffort>? _earlierEfforts;

  CardioRepository get _repository => widget.feature.repository;

  @override
  void initState() {
    super.initState();
    _load();
    _loadStrava();
    // Das automatische Sichern läuft nach dem Beenden im Hintergrund weiter.
    widget.feature.health.changes.addListener(_onExportChanged);
  }

  @override
  void dispose() {
    widget.feature.health.changes.removeListener(_onExportChanged);
    super.dispose();
  }

  /// Ein Export dieser oder einer anderen Einheit begann oder endete: Sperre
  /// sofort zeigen, danach den Stand aus dem Ledger lesen.
  Future<void> _onExportChanged() async {
    if (!mounted) return;
    setState(() {});
    try {
      final state = await widget.feature.health.exportState(widget.sessionId);
      if (mounted) setState(() => _export = state);
    } on Object {
      // Der bisherige Stand bleibt sichtbar.
    }
  }

  Future<void> _loadStrava() async {
    final strava = widget.feature.strava;
    if (strava == null) return;
    try {
      // Aus Apple Health importierte Einheiten gehen nicht an Strava.
      final session = await _repository.readSession(widget.sessionId);
      if (session == null || session.isImportedFromHealth) return;
      final serverVersion = await _repository.serverVersionOf(widget.sessionId);
      if (serverVersion == null || serverVersion < 1) return;
      final status = await strava.status();
      if (!status.connected || status.needsReconnect) return;
      final export = await strava.export(
        StravaExportKind.cardio,
        widget.sessionId,
      );
      if (!mounted) return;
      setState(() {
        _stravaAvailable = true;
        _strava = export;
      });
      if (export?.isSending ?? false) unawaited(_followStrava());
    } on Object {
      // Ohne Strava-Stand entfällt die Zeile; der Rest der Ansicht bleibt.
    }
  }

  Future<void> _sendToStrava() async {
    final strava = widget.feature.strava;
    if (strava == null || _stravaRequesting) return;
    setState(() {
      _stravaRequesting = true;
      _stravaError = null;
    });
    try {
      final export = await strava.requestExport(
        StravaExportKind.cardio,
        widget.sessionId,
      );
      if (!mounted) return;
      setState(() => _strava = export);
      if (export.isSending) unawaited(_followStrava());
    } on Object {
      if (mounted) {
        setState(
          () => _stravaError =
              'Die Einheit konnte nicht an Strava übergeben werden. Versuche '
              'es erneut.',
        );
      }
    } finally {
      if (mounted) setState(() => _stravaRequesting = false);
    }
  }

  /// Fragt eine Minute lang nach, bis Strava die Einheit angenommen hat.
  Future<void> _followStrava() async {
    final strava = widget.feature.strava;
    if (strava == null) return;
    for (var check = 0; check < 12; check++) {
      await Future<void>.delayed(const Duration(seconds: 5));
      if (!mounted) return;
      try {
        final export = await strava.export(
          StravaExportKind.cardio,
          widget.sessionId,
        );
        if (!mounted) return;
        setState(() => _strava = export);
        if (!(export?.isSending ?? false)) return;
      } on Object {
        return;
      }
    }
  }

  Future<void> _load() async {
    try {
      final session = await _repository.readSession(widget.sessionId);
      final export = await widget.feature.health.exportState(widget.sessionId);
      final weightMissing = await _isWeightMissing(session);
      if (!mounted) return;
      setState(() {
        _session = session;
        _analysis = session == null ? null : CardioAnalysis.of(session);
        _export = export;
        _weightMissing = weightMissing;
        _loaded = true;
      });
      if (session != null && session.trackRecorded) {
        unawaited(_loadTrack(session));
        unawaited(_loadEarlierEfforts(session));
      }
    } on Object {
      if (mounted) {
        setState(() {
          _loaded = true;
          _error = 'Die Einheit konnte nicht geladen werden.';
        });
      }
    }
  }

  /// Lädt die Strecke lokal oder vom Server; ohne Verbindung bleibt sie aus.
  Future<void> _loadTrack(CardioSession session) async {
    GpsTrack? track;
    try {
      track = await _repository.tracks.load(session.sessionId);
    } on Object {
      track = null;
    }
    if (!mounted) return;
    setState(() {
      _trackLoaded = true;
      if (track != null && !track.isEmpty) {
        _trackMap = CardioTrackMapData.of(track, session.pauses);
        _altitudes = GpsElevation.of(track)?.smoothedMeters;
      }
    });
  }

  /// Bestzeiten früher gestarteter Einheiten derselben Sportart.
  Future<void> _loadEarlierEfforts(CardioSession session) async {
    if (session.bestEfforts.isEmpty) return;
    try {
      final sessions = await _repository.readSessions();
      final earlier = [
        for (final other in sessions)
          if (other.activityType == session.activityType &&
              other.startedAtUtc.isBefore(session.startedAtUtc))
            ...other.bestEfforts,
      ];
      if (mounted) setState(() => _earlierEfforts = earlier);
    } on Object {
      // Ohne Vergleich steht keine „Neue Bestzeit“.
    }
  }

  /// Fehlt der Einheit die Energie, weil am Tag kein Körpergewicht bekannt
  /// ist? Ohne Quelle der Körperwerte oder bei einem Lesefehler nein.
  Future<bool> _isWeightMissing(CardioSession? session) async {
    final people = _repository.energyPeople;
    if (session == null || session.energyKcal != null || people == null) {
      return false;
    }
    try {
      return (await people.personAt(session.startedAtUtc)).weightKg == null;
    } on Object {
      return false;
    }
  }

  Future<void> _delete() async {
    final session = _session;
    if (session == null) return;
    final local = session.startedAtUtc.toLocal();
    final confirmed = await confirmGainerDelete(
      context,
      title: 'Einheit löschen?',
      message:
          '„${session.activityType.label}“ vom ${formatGermanDate(local)} '
          'verschwindet sofort aus dem Tagebuch und wird beim nächsten Sync '
          'entfernt.',
    );
    if (!confirmed || !mounted) return;
    try {
      await _repository.deleteSession(session.sessionId);
      if (!mounted) return;
      unawaited(
        showGainerConfirmation(
          context,
          'Einheit gelöscht',
          kind: GainerConfirmationKind.deleted,
        ),
      );
      Navigator.of(context).pop(true);
    } on Object {
      if (mounted) {
        setState(() => _error = 'Die Einheit konnte nicht gelöscht werden.');
      }
    }
  }

  /// Speichert die Änderung; liefert den Fehlertext oder null bei Erfolg.
  Future<String?> _save({
    double? Function(CardioSession)? distanceKm,
    double? Function(CardioSession)? power,
    double? Function(CardioSession)? incline,
    double? Function(CardioSession)? energy,
    String? Function(CardioSession)? notes,
  }) async {
    final current = _session;
    if (current == null) return null;
    try {
      final updated = await _repository.updateDetails(
        current.sessionId,
        distanceKm: distanceKm == null
            ? current.distanceKm
            : distanceKm(current),
        averagePowerWatts: power == null
            ? current.averagePowerWatts
            : power(current),
        inclinePercent: incline == null
            ? current.inclinePercent
            : incline(current),
        energyKcal: energy == null ? current.energyKcal : energy(current),
        notes: notes == null ? current.notes : notes(current),
      );
      // Geänderte Inhalte sind in Apple Health erst nach einem neuen Export
      // gesichert; ohne automatischen Lauf kommt kein Signal des Exporters.
      final export = await _readExportState();
      final weightMissing = await _isWeightMissing(updated);
      if (mounted) {
        setState(() {
          _session = updated;
          _error = null;
          _export = export ?? _export;
          _weightMissing = weightMissing;
        });
      }
      return null;
    } on Object {
      return 'Die Änderung konnte nicht gespeichert werden.';
    }
  }

  Future<void> _editErgometer() async {
    final current = _session;
    if (current == null) return;
    final result = await showGainerSheet<_Ergometer>(
      context: context,
      builder: (_) => _ErgometerSheet(session: current),
    );
    if (result == null) return;
    final error = await _save(
      distanceKm: (_) => result.distanceKm,
      power: (_) => result.powerWatts,
      incline: (_) => result.inclinePercent,
      energy: (_) => result.energyKcal,
    );
    if (!mounted) return;
    setState(() {
      _ergometerError = error;
      if (error != null) _ergometerErrorCount++;
    });
  }

  Future<void> _editNotes() async {
    final current = _session;
    if (current == null) return;
    final text = await showWorkoutTextSheet(
      context: context,
      title: 'Notiz',
      initialText: current.notes ?? '',
      placeholder: 'Wie war die Einheit?',
      multiline: true,
    );
    if (text == null) return;
    final error = await _save(notes: (_) => text);
    if (!mounted) return;
    setState(() {
      _notesError = error;
      if (error != null) _notesErrorCount++;
    });
  }

  Future<CardioExportState?> _readExportState() async {
    try {
      return await widget.feature.health.exportState(widget.sessionId);
    } on Object {
      return null;
    }
  }

  Future<void> _exportToHealth() async {
    if (_exporting) return;
    setState(() {
      _exporting = true;
      _exportError = null;
    });
    try {
      await widget.feature.health.export(widget.sessionId);
      final state = await widget.feature.health.exportState(widget.sessionId);
      if (mounted) setState(() => _export = state);
    } on Object {
      if (mounted) {
        setState(() {
          _exportError =
              'Das Sichern hat nicht geklappt. Prüfe in der Health-App unter '
              '„Datenzugriff“, ob Gainer Trainings und Puls schreiben darf.';
        });
      }
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  /// „Teilen“ nur mit Strecke oder Distanz (#844): Ohne beides hat die Seite
  /// nichts, was über das Detail hinausgeht, und der Server lehnt ab.
  Widget? _shareButton(CardioSession session) {
    final shareLinks = widget.feature.shareLinks;
    final shareable = session.trackRecorded || (session.distanceKm ?? 0) > 0;
    if (shareLinks == null || !shareable) return null;
    return GainerToolbarButton(
      key: const ValueKey('cardio-detail-share'),
      icon: CupertinoIcons.square_arrow_up,
      semanticLabel: 'Teilen',
      onPressed: () => showCardioShareLinkSheet(
        context,
        feature: shareLinks,
        session: session,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final session = _session;
    return GainerScaffold(
      title: session?.activityType.label ?? 'Cardio',
      trailing: [
        if (session != null) ?_shareButton(session),
        if (session != null)
          GainerToolbarButton(
            icon: CupertinoIcons.trash,
            semanticLabel: 'Einheit löschen',
            onPressed: _delete,
          ),
      ],
      children: [
        if (!_loaded)
          const Center(child: CupertinoActivityIndicator())
        else if (session == null)
          _message(_error ?? 'Die Einheit wurde nicht gefunden.')
        else
          ..._content(context, session),
      ],
    );
  }

  Widget _message(String text) => GainerCard(
    child: Text(
      text,
      style: GainerTypography.body.copyWith(
        color: GainerDesign.colorsOf(context).secondaryText,
      ),
    ),
  );

  List<Widget> _content(BuildContext context, CardioSession session) {
    final analysis = _analysis!;
    final hasTemplate = session.phases.isNotEmpty;
    return [
      if (_error case final error?) ...[
        GainerCard(child: GainerErrorText(error)),
        const SizedBox(height: GainerSpacing.s),
      ],
      if (session.trackRecorded)
        ..._trackSections(session, analysis)
      else
        GainerCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _dateRow(session),
              const SizedBox(height: GainerSpacing.s),
              ..._pulseChart(session),
            ],
          ),
        ),
      const SizedBox(height: GainerSpacing.l),
      _metrics(session, analysis),
      if (hasTemplate) ...[
        const SizedBox(height: GainerSpacing.l),
        GainerGroupedSection(
          key: const ValueKey('cardio-detail-phases'),
          header: 'Phasen',
          children: [
            for (final phase in session.phases)
              GainerListRow(
                title: phase.name,
                subtitle: formatPhaseZone(phase),
                value: formatPhaseDuration(phase.durationSeconds),
              ),
          ],
        ),
      ],
      const SizedBox(height: GainerSpacing.l),
      GainerGroupedSection(
        header: 'Werte',
        children: [
          _distanceRow(session),
          // Steigung nur beim Laufband (#937); der Server lehnt sie sonst ab.
          if (session.activityType.hasIncline)
            GainerListRow(
              key: const ValueKey('cardio-detail-incline'),
              title: 'Ø-Steigung',
              value: switch (session.inclinePercent) {
                final incline? => formatInclinePercent(incline),
                null => '–',
              },
              showChevron: true,
              onTap: _editErgometer,
            ),
          // Leistung nur bei Geräten, die sie anzeigen; der Server lehnt sie
          // sonst ab.
          if (session.activityType.hasPower)
            GainerListRow(
              title: 'Ø-Leistung',
              value: _valueOrDash(session.averagePowerWatts, 'W'),
              showChevron: true,
              onTap: _editErgometer,
            ),
          GainerListRow(
            key: const ValueKey('cardio-detail-energy'),
            title: 'Energie',
            subtitle: _energyOrigin(session),
            value: UnitEnergyText.kcal(session.energy) ?? '–',
            showChevron: true,
            onTap: _editErgometer,
          ),
        ],
      ),
      if (_ergometerError case final error?)
        GainerErrorText(
          error,
          key: const ValueKey('cardio-ergometer-error'),
          occurrence: _ergometerErrorCount,
          padding: const EdgeInsets.fromLTRB(
            GainerSpacing.m,
            GainerSpacing.xs,
            GainerSpacing.m,
            0,
          ),
        ),
      const SizedBox(height: GainerSpacing.l),
      GainerGroupedSection(
        header: 'Notiz',
        children: [
          GainerListRow(
            key: const ValueKey('cardio-edit-notes'),
            title: session.notes ?? 'Notiz hinzufügen',
            showChevron: true,
            onTap: _editNotes,
          ),
        ],
      ),
      if (_notesError case final error?)
        GainerErrorText(
          error,
          key: const ValueKey('cardio-notes-error'),
          occurrence: _notesErrorCount,
          padding: const EdgeInsets.fromLTRB(
            GainerSpacing.m,
            GainerSpacing.xs,
            GainerSpacing.m,
            0,
          ),
        ),
      const SizedBox(height: GainerSpacing.l),
      if (session.isLoggedByAssistant) ...[
        _loggedByAssistant(session),
        const SizedBox(height: GainerSpacing.l),
      ],
      _health(session),
      if (_stravaAvailable && !session.isImportedFromHealth) ...[
        const SizedBox(height: GainerSpacing.l),
        _stravaSection(),
      ],
    ];
  }

  /// Sportart, Datum und Vorlage über dem Inhalt des Kopfs.
  Widget _dateRow(CardioSession session) {
    final colors = GainerDesign.colorsOf(context);
    final local = session.startedAtUtc.toLocal();
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(
          cardioActivityIcon(session.activityType),
          key: const ValueKey('cardio-detail-activity-icon'),
          size: 16,
          color: colors.secondaryText,
        ),
        const SizedBox(width: GainerSpacing.xxs),
        Expanded(
          child: Text(
            '${formatGermanDateTime(local)}'
            '${session.templateName == null ? '' : ' · ${session.templateName}'}',
            style: GainerTypography.label.copyWith(color: colors.secondaryText),
          ),
        ),
      ],
    );
  }

  /// Pulskurve mit Zielband, ohne Puls der Hinweis.
  List<Widget> _pulseChart(CardioSession session) {
    final colors = GainerDesign.colorsOf(context);
    final zone = session.targetZone;
    final hasTemplate = session.phases.isNotEmpty;
    final hasSignal = session.heartRateBpm.any((bpm) => bpm > 0);
    return [
      if (hasSignal)
        CardioHeartRateChart(
          heartRateBpm: session.heartRateBpm,
          sampleIntervalSeconds: session.sampleIntervalSeconds,
          zone: zone,
          phases: session.phases,
          pauses: session.pauses,
        )
      else
        Padding(
          padding: const EdgeInsets.symmetric(vertical: GainerSpacing.l),
          child: Text(
            'Kein Puls erfasst',
            textAlign: TextAlign.center,
            style: GainerTypography.body.copyWith(color: colors.secondaryText),
          ),
        ),
      if (zone != null && !hasTemplate && hasSignal) ...[
        const SizedBox(height: GainerSpacing.xs),
        Text(
          'Zielbereich $zone bpm',
          style: GainerTypography.caption.copyWith(color: colors.accent),
        ),
      ],
    ];
  }

  /// Kopf, Karte, Splits, Höhenprofil, Bestzeiten und Pulskurve einer
  /// Einheit mit Strecke (#823); Kennzahlen und Werte folgen wie ohne.
  List<Widget> _trackSections(CardioSession session, CardioAnalysis analysis) {
    final gain = session.elevationGainM;
    final loss = session.elevationLossM;
    final map = _trackMap;
    return [
      GainerCard(
        key: const ValueKey('cardio-detail-track-head'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _dateRow(session),
            const SizedBox(height: GainerSpacing.m),
            CardioTrackHeadMetrics(
              session: session,
              averageBpm: analysis.averageBpm,
              energyOrigin: _energyOrigin(session),
            ),
          ],
        ),
      ),
      const SizedBox(height: GainerSpacing.l),
      CardioTrackMapCard(loading: !_trackLoaded, data: map),
      if (session.splits.isNotEmpty) ...[
        const SizedBox(height: GainerSpacing.l),
        CardioSplitsCard(
          splits: session.splits,
          cycling: session.activityType.isCycling,
        ),
      ],
      if (gain != null && loss != null) ...[
        const SizedBox(height: GainerSpacing.l),
        CardioElevationCard(
          gainM: gain,
          lossM: loss,
          distanceMeters: map?.distanceMeters,
          altitudeMeters: _altitudes,
        ),
      ],
      if (session.bestEfforts.isNotEmpty) ...[
        const SizedBox(height: GainerSpacing.l),
        CardioBestEffortsSection(
          efforts: session.bestEfforts,
          earlier: _earlierEfforts,
        ),
      ],
      const SizedBox(height: GainerSpacing.l),
      GainerCard(
        key: const ValueKey('cardio-detail-pulse'),
        header: const GainerPanelHeader(kennung: 'Puls'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: _pulseChart(session),
        ),
      ),
    ];
  }

  /// Distanz unter „Werte“: mit Strecke gemessen und nicht änderbar.
  Widget _distanceRow(CardioSession session) {
    final km = session.distanceKm;
    if (session.trackRecorded) {
      return GainerListRow(
        key: const ValueKey('cardio-detail-distance-gps'),
        title: 'Distanz',
        subtitle: 'Gemessen per GPS',
        value: km == null ? '–' : '${formatDistanceKm(km)} km',
      );
    }
    return GainerListRow(
      key: const ValueKey('cardio-edit-ergometer'),
      title: 'Distanz',
      value: _valueOrDash(km, 'km'),
      showChevron: true,
      onTap: _editErgometer,
    );
  }

  /// Ohne Bestätigung von Strava kann die Aktivität schon dort sein; ein
  /// zweites Senden legte sie doppelt an.
  static String _stravaFailure(ApiStravaExport? export) =>
      export?.errorCode == stravaUnconfirmedCode
      ? 'Strava hat das Anlegen nicht bestätigt. Prüfe in Strava, ob die '
            'Aktivität schon da ist, bevor du erneut sendest.'
      : 'Strava hat die Einheit nicht angenommen. Versuche es erneut.';

  Widget _stravaSection() {
    final colors = GainerDesign.colorsOf(context);
    final export = _strava;
    final failed = export?.status == StravaExportStatus.failed;
    final sending = _stravaRequesting || (export?.isSending ?? false);
    return GainerGroupedSection(
      header: 'Strava',
      footer: _stravaError ?? (failed ? _stravaFailure(export) : null),
      children: [
        if (export?.status == StravaExportStatus.completed)
          const GainerListRow(
            key: ValueKey('cardio-strava-done'),
            title: 'An Strava gesendet',
            leadingIcon: CupertinoIcons.checkmark_circle_fill,
          )
        else if (sending)
          GainerListRow(
            key: const ValueKey('cardio-strava-sending'),
            title: 'Wird an Strava gesendet',
            leadingIcon: CupertinoIcons.arrow_up_right_circle,
            trailing: CupertinoActivityIndicator(color: colors.secondaryText),
          )
        else
          GainerListRow(
            key: const ValueKey('cardio-strava-export'),
            title: failed ? 'Erneut an Strava senden' : 'An Strava senden',
            // Im Aktionsrahmen ohne eigenen Kreis.
            leadingIcon: CupertinoIcons.arrow_up_right,
            isAction: true,
            onTap: _sendToStrava,
          ),
      ],
    );
  }

  Widget _metrics(CardioSession session, CardioAnalysis analysis) {
    // Eine nachgetragene Einheit hat keine Reihe, nur den Ø-Puls.
    final average =
        analysis.averageBpm ?? session.averageHeartRateBpm?.toDouble();
    final max = analysis.maxBpm;
    final share = analysis.zoneShare;
    final hrv = analysis.rmssdMs;
    return GainerGroupedSection(
      header: 'Kennzahlen',
      footer: hrv == null
          ? null
          : 'HRV: Während Belastung niedriger als in Ruhe; vergleiche nur '
                'ähnliche Einheiten.',
      children: [
        // Aktive Zeit; Pausen stehen getrennt und fehlen ohne Pause.
        GainerListRow(
          title: 'Dauer',
          value: formatClockDuration(session.duration),
        ),
        if (session.pauses.isNotEmpty)
          GainerListRow(
            key: const ValueKey('cardio-detail-pauses'),
            title: 'Pausen',
            value:
                '${session.pauses.length} · '
                '${formatClockDuration(session.pausedDuration)}',
          ),
        GainerListRow(
          title: 'Ø-Puls',
          value: average == null ? '–' : formatAverageBpm(average),
        ),
        GainerListRow(
          title: 'Max-Puls',
          value: max == null ? '–' : formatBpm(max),
        ),
        if (session.targetZone != null ||
            session.phases.any((phase) => phase.zone != null))
          GainerListRow(
            title: 'Im Zielbereich',
            value: share == null
                ? '–'
                : '${formatCardioDuration(analysis.timeInZone)} '
                      '(${formatPercent(share)})',
          ),
        if (hrv != null) GainerListRow(title: 'HRV (RMSSD)', value: '$hrv ms'),
        if (session.recoveryDropBpm case final drop?)
          GainerListRow(
            title: 'Erholung',
            value: '${formatBpmChange(drop)} in 1 min',
          ),
      ],
    );
  }

  /// Herkunft einer von einem Assistenten nachgetragenen Einheit; sie lässt
  /// sich darunter wie eine eigene in Apple Health sichern.
  Widget _loggedByAssistant(CardioSession session) => GainerGroupedSection(
    children: [
      GainerListRow(
        key: const ValueKey('cardio-logged-by-assistant'),
        title: 'Nachgetragen',
        subtitle: session.sourceName,
        leadingIcon: CupertinoIcons.pencil,
      ),
    ],
  );

  Widget _health(CardioSession session) {
    // Importierte Einheiten stammen aus Apple Health und gehen nicht zurück.
    if (session.isImportedFromHealth) {
      return GainerGroupedSection(
        header: 'Apple Health',
        children: [
          GainerListRow(
            key: const ValueKey('cardio-imported-from-health'),
            title: 'Aus Apple Health importiert',
            subtitle: session.sourceName,
            leadingIcon: CupertinoIcons.heart,
          ),
        ],
      );
    }
    final colors = GainerDesign.colorsOf(context);
    final failed =
        _exportError != null || (_export.failed && !_export.exported);
    // Auch das automatische Sichern sperrt die Zeile; ein Tippen liefe sonst
    // parallel.
    final busy =
        _exporting || widget.feature.health.isExporting(widget.sessionId);
    return GainerGroupedSection(
      header: 'Apple Health',
      footer:
          _exportError ??
          (failed
              ? 'Das letzte Sichern hat nicht geklappt. Prüfe in der '
                    'Health-App unter „Datenzugriff“, ob Gainer Trainings und '
                    'Puls schreiben darf.'
              : null),
      children: [
        if (_export.exported)
          GainerListRow(
            key: const ValueKey('cardio-exported'),
            title: 'In Apple Health gesichert${_routeSuffix(session)}',
            leadingIcon: CupertinoIcons.checkmark_circle_fill,
          )
        else
          GainerListRow(
            key: const ValueKey('cardio-export'),
            title: 'In Apple Health sichern',
            leadingIcon: CupertinoIcons.heart,
            isAction: true,
            trailing: busy
                ? CupertinoActivityIndicator(color: colors.secondaryText)
                : null,
            onTap: busy ? null : _exportToHealth,
          ),
      ],
    );
  }

  /// „ (mit Strecke)“ bzw. „ (ohne Strecke)“ bei einer Einheit mit Strecke
  /// (#823); leer ohne Strecke oder bei einem Export von vor #823.
  String _routeSuffix(CardioSession session) {
    if (!session.trackRecorded) return '';
    return switch (_export.routeSaved) {
      true => ' (mit Strecke)',
      false => ' (ohne Strecke)',
      null => '',
    };
  }

  String _valueOrDash(double? value, String unit) =>
      value == null ? '–' : '${formatGermanNumber(value)} $unit';

  /// Herkunft unter der Energie; ohne Energie der fehlende Grund.
  String? _energyOrigin(CardioSession session) {
    final method = session.energyMethod;
    if (session.energyKcal != null && method != null) {
      return UnitEnergyText.origin(method);
    }
    return _weightMissing ? UnitEnergyText.missingWeight : null;
  }
}

class _Ergometer {
  const _Ergometer({
    this.distanceKm,
    this.powerWatts,
    this.inclinePercent,
    this.energyKcal,
  });

  final double? distanceKm;
  final double? powerWatts;
  final double? inclinePercent;
  final double? energyKcal;
}

/// Sheet für Distanz, Ø-Steigung (nur Laufband), Ø-Leistung (nur bei Arten
/// mit Leistung) und Energie.
/// Leere Felder löschen den Wert. Mit Strecke (#823) ist die Distanz
/// gemessen: Sie steht ohne Feld da und geht unverändert zurück.
class _ErgometerSheet extends StatefulWidget {
  const _ErgometerSheet({required this.session});

  final CardioSession session;

  @override
  State<_ErgometerSheet> createState() => _ErgometerSheetState();
}

class _ErgometerSheetState extends State<_ErgometerSheet> {
  late final _distance = TextEditingController(
    text: _editable(widget.session.distanceKm),
  );
  late final _power = TextEditingController(
    text: _editable(widget.session.averagePowerWatts),
  );
  late final _incline = TextEditingController(
    text: _editable(widget.session.inclinePercent),
  );
  late final _energy = TextEditingController(
    text: _editable(widget.session.energyKcal),
  );
  final _errors = <String, String>{};

  @override
  void dispose() {
    _distance.dispose();
    _power.dispose();
    _incline.dispose();
    _energy.dispose();
    super.dispose();
  }

  static String _editable(double? value) {
    if (value == null) return '';
    final text = value
        .toStringAsFixed(2)
        .replaceFirst(RegExp(r'0+$'), '')
        .replaceFirst(RegExp(r'\.$'), '');
    return text.replaceAll('.', ',');
  }

  /// Leer ist gültig (null), ein Wert im Bereich 0 bis [max] ebenfalls.
  (bool, double?) _parse(String text, double max) {
    final trimmed = text.trim().replaceAll(',', '.');
    if (trimmed.isEmpty) return (true, null);
    final value = double.tryParse(trimmed);
    if (value == null || !value.isFinite || value < 0 || value > max) {
      return (false, null);
    }
    return (true, value);
  }

  /// Ø-Steigung: leer ist gültig (null), sonst 0 bis 30 % mit höchstens
  /// einer Nachkommastelle wie auf dem Server (#937).
  (bool, double?) _parseIncline(String text) {
    final parsed = _parse(text, CardioSession.maxInclinePercent);
    return parsed.$1 && isValidInclinePercent(parsed.$2)
        ? parsed
        : (false, null);
  }

  bool get _measured => widget.session.trackRecorded;

  void _submit() {
    final distance = _measured
        ? (true, widget.session.distanceKm)
        : _parse(_distance.text, maxDistanceKm);
    final hasPower = widget.session.activityType.hasPower;
    final power = hasPower ? _parse(_power.text, maxPowerWatts) : (true, null);
    final incline = widget.session.activityType.hasIncline
        ? _parseIncline(_incline.text)
        : (true, null);
    final energy = _parse(_energy.text, maxEnergyKcal);
    setState(() {
      _errors.clear();
      if (!distance.$1) _errors['distance'] = 'Erlaubt sind 0 bis 1.000 km.';
      if (!power.$1) _errors['power'] = 'Erlaubt sind 0 bis 3.000 W.';
      if (!incline.$1) {
        _errors['incline'] =
            'Erlaubt sind 0 bis 30 % mit höchstens einer Nachkommastelle.';
      }
      if (!energy.$1) _errors['energy'] = 'Erlaubt sind 0 bis 20.000 kcal.';
    });
    if (_errors.isNotEmpty) return;
    // Ein unverändertes Energiefeld ist keine Eingabe von Hand (#820): der
    // gespeicherte Wert geht unverändert zurück, eine Schätzung rechnet neu.
    final stored = widget.session.energyKcal;
    final energyUnchanged = _energy.text.trim() == _editable(stored);
    Navigator.of(context).pop(
      _Ergometer(
        distanceKm: distance.$2,
        powerWatts: power.$2,
        inclinePercent: incline.$2,
        energyKcal: energyUnchanged ? stored : energy.$2,
      ),
    );
  }

  Widget _measuredDistance() {
    final km = widget.session.distanceKm;
    return GainerListRow(
      key: const ValueKey('cardio-field-distance-gps'),
      title: 'Distanz',
      subtitle: 'Gemessen per GPS',
      value: km == null ? '–' : '${formatDistanceKm(km)} km',
    );
  }

  @override
  Widget build(BuildContext context) {
    final maxHeight = MediaQuery.sizeOf(context).height * 0.85;
    const decimal = TextInputType.numberWithOptions(decimal: true);
    final type = widget.session.activityType;
    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: maxHeight),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const GainerSheetHeader(title: 'Werte'),
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(GainerSpacing.m),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  GainerGroupedSection(
                    footer: type.isIndoor
                        ? 'Trage die Werte vom Display des Geräts ein.'
                        : 'Trage die Werte von deiner Uhr oder App ein.',
                    children: [
                      if (_measured)
                        _measuredDistance()
                      else
                        GainerTextFieldRow(
                          label: 'Distanz',
                          unit: 'km',
                          controller: _distance,
                          fieldKey: const ValueKey('cardio-field-distance'),
                          keyboardType: decimal,
                          errorText: _errors['distance'],
                        ),
                      if (type.hasIncline)
                        GainerTextFieldRow(
                          label: 'Ø-Steigung',
                          unit: '%',
                          controller: _incline,
                          fieldKey: const ValueKey('cardio-field-incline'),
                          keyboardType: decimal,
                          errorText: _errors['incline'],
                        ),
                      if (type.hasPower)
                        GainerTextFieldRow(
                          label: 'Ø-Leistung',
                          unit: 'W',
                          controller: _power,
                          fieldKey: const ValueKey('cardio-field-power'),
                          keyboardType: decimal,
                          errorText: _errors['power'],
                        ),
                      GainerTextFieldRow(
                        label: 'Energie',
                        unit: 'kcal',
                        controller: _energy,
                        fieldKey: const ValueKey('cardio-field-energy'),
                        keyboardType: decimal,
                        errorText: _errors['energy'],
                      ),
                    ],
                  ),
                  const SizedBox(height: GainerSpacing.l),
                  GainerPillButton(
                    key: const ValueKey('cardio-ergometer-save'),
                    label: 'Speichern',
                    expand: true,
                    onPressed: _submit,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
