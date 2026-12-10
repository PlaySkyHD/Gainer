import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';

import '../../../domain/models/cardio/cardio_session.dart';
import '../../../domain/models/cardio/gps_track.dart';
import '../../models/local/local_aggregate.dart';
import '../../services/platform/platform_ports.dart';
import '../cardio/cardio_repository.dart';
import '../sync/local_sync_store.dart';
import 'health_authorization.dart';

/// Stand des Apple-Health-Exports einer Cardio-Einheit.
class CardioExportState {
  const CardioExportState({
    required this.exported,
    this.syncVersion,
    this.exportedAtUtc,
    this.failed = false,
    this.routeSaved,
  });

  static const none = CardioExportState(exported: false);

  /// Die Einheit liegt in Apple Health („In Apple Health gesichert“).
  final bool exported;

  /// Version, mit der zuletzt exportiert wurde.
  final int? syncVersion;
  final DateTime? exportedAtUtc;

  /// Der letzte Versuch ist fehlgeschlagen; ein neuer Versuch ist möglich.
  final bool failed;

  /// Einheit mit Strecke (#823): „In Apple Health gesichert (mit Strecke)“
  /// bei true, „(ohne Strecke)“ bei false; null ohne Strecke oder bei
  /// Exporten von vor #823.
  final bool? routeSaved;
}

/// Exportiert beendete Cardio-Einheiten nach Apple Health und führt darüber
/// ein lokales Ledger (`health-ledger:cardio-export:<id>`). Dubletten verhindert
/// HealthKit über Sync-Identifier und -Version.
///
/// Das Ledger merkt sich einen Hash der exportierten Inhalte. Ändern sie sich,
/// geht die Einheit mit einer höheren Version erneut hinaus und ersetzt den
/// Eintrag in Apple Health. Die lokale optimistische Version kann der späteren
/// Server-Version vorauslaufen; eine reine Versionsprüfung verpasste dann
/// Änderungen.
class CardioHealthExporter {
  CardioHealthExporter({
    required this.store,
    required this.repository,
    required this.platform,
    required this.authorization,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  final LocalSyncStore store;
  final CardioRepository repository;
  final CardioHealthPlatform platform;

  /// Die gemeinsame Health-Anfrage vor einem Export von Hand.
  final HealthAuthorization authorization;
  final DateTime Function() _clock;
  final ValueNotifier<int> _revision = ValueNotifier(0);
  final Map<String, Future<WorkoutExportReceipt>> _running = {};

  /// Meldet Beginn und Ende jedes Exports (auch des automatischen), damit
  /// eine offene Detailansicht ihren Stand neu liest.
  ValueListenable<int> get changes => _revision;

  /// Ob gerade ein Export dieser Einheit läuft.
  bool isExporting(String sessionId) => _running.containsKey(sessionId);

  static String ledgerKey(String sessionId) => '$ledgerPrefix$sessionId';

  /// Dieselbe Kennung wie `NativeHealthKit.stableCardioSyncIdentifier`:
  /// SHA-256 über Präfix, Konto und Einheit als kleingeschriebene UUIDs. Damit
  /// kennt das Ledger sie auch nach einem gescheiterten Export. `null` ohne
  /// gültige UUIDs.
  static String? stableSyncIdentifier({
    required String accountId,
    required String sessionId,
  }) {
    if (!_uuid.hasMatch(accountId) || !_uuid.hasMatch(sessionId)) return null;
    final input =
        'gainer.cardio.v1|${accountId.toLowerCase()}|'
        '${sessionId.toLowerCase()}';
    return 'gainer.cardio.v1.${sha256.convert(utf8.encode(input))}';
  }

  static final _uuid = RegExp(
    r'^[0-9a-fA-F]{8}-(?:[0-9a-fA-F]{4}-){3}[0-9a-fA-F]{12}$',
  );

  static const ledgerPrefix = 'health-ledger:cardio-export:';

  /// Stand der Einheit in Apple Health. Gesichert heißt: Apple Health hält
  /// die aktuellen Inhalte. Nach einer Änderung, die noch nicht oder nur
  /// erfolglos exportiert ist, gilt sie als nicht gesichert.
  Future<CardioExportState> exportState(String sessionId) async {
    final raw = await store.readSyncMetadata(ledgerKey(sessionId));
    if (raw is! Map<String, dynamic>) return CardioExportState.none;
    if (raw['status'] == 'failed') {
      return const CardioExportState(exported: false, failed: true);
    }
    final row = await store.readAggregate(
      cardioSessionAggregateType,
      sessionId,
    );
    if (_isExported(raw) && row != null && needsExport(row, raw)) {
      return CardioExportState(
        exported: false,
        failed: raw['lastAttemptFailed'] == true,
      );
    }
    final exported = _isExported(raw);
    return CardioExportState(
      exported: exported,
      syncVersion: raw['syncVersion'] as int?,
      exportedAtUtc: DateTime.tryParse(raw['recordedAtUtc'] as String? ?? '')
          ?.toUtc(),
      routeSaved: exported ? raw['routeSaved'] as bool? : null,
    );
  }

  /// So lange nach dem Ende wartet der Export einer Einheit mit Strecke auf
  /// die Strecke (#823); danach geht sie ohne Route nach Apple Health.
  static const routeWait = Duration(days: 7);

  /// Strecke für den Export: lokal, sonst vom Server. Fehlt sie bis
  /// [routeWait] nach dem Ende, scheitert der Export und wird wiederholt;
  /// danach null (ohne Route).
  Future<GpsTrack?> _route(CardioSession session) async {
    if (!session.trackRecorded) return null;
    final track = await repository.tracks.load(session.sessionId);
    if (track != null && !track.isEmpty) return track;
    if (_clock().difference(session.endedAtUtc) < routeWait) {
      throw StateError('Die Strecke der Einheit ist noch nicht verfügbar.');
    }
    return null;
  }

  static int _syncVersion(int? serverVersion, int optimisticVersion) {
    if (serverVersion != null && serverVersion > 0) return serverVersion;
    return optimisticVersion < 1 ? 1 : optimisticVersion;
  }

  /// Hash der Inhalte, die Apple Health erhält. Notiz, Zone oder Vorlage
  /// zählen nicht: Sie ändern nichts in Apple Health. Pausen hängen nur an,
  /// wenn es welche gibt, damit Einheiten ohne Pause ihren bisherigen Hash
  /// behalten und nicht erneut exportiert werden. Ebenso die Herkunft der
  /// Energie (#820) nur, wenn sie nicht „von Hand“ ist: Energie von vor #820
  /// gilt als von Hand und behält so ihren Hash; jeder Wechsel der Herkunft
  /// ändert ihn.
  static String contentHash(CardioSession session) {
    final method = session.energyKcal == null ? null : session.energyMethod;
    final content = jsonEncode([
      session.activityType.wireName,
      session.startedAtUtc.toUtc().toIso8601String(),
      session.endedAtUtc.toUtc().toIso8601String(),
      session.sampleIntervalSeconds,
      session.heartRateBpm,
      session.distanceKm,
      session.energyKcal,
      if (session.pauses.isNotEmpty)
        [
          for (final pause in session.pauses)
            [pause.startOffsetSeconds, pause.endOffsetSeconds],
        ],
      if (method != null && method != UnitEnergyMethod.manual)
        {'energyMethod': method.wireName},
    ]);
    return sha256.convert(utf8.encode(content)).toString();
  }

  /// Version für den nächsten Export: die aktuelle, mindestens aber eine über
  /// der zuletzt exportierten, wenn sich die Inhalte geändert haben. Dasselbe
  /// gilt für einen gescheiterten Versuch: Apple Health kann dessen Version
  /// schon halten, und andere Inhalte mit derselben oder einer niedrigeren
  /// Version endeten dort als „schon vorhanden“.
  static int _exportVersion(
    LocalAggregateEnvelope<Object?> row,
    String hash,
    Object? ledger,
  ) {
    var version = _syncVersion(row.serverVersion, row.optimisticVersion);
    if (ledger is! Map) return version;
    if (_isExported(ledger)) {
      version = _above(
        version,
        ledger['syncVersion'],
        ledger['contentHash'],
        hash,
      );
    }
    return _above(
      version,
      ledger['attemptedSyncVersion'],
      ledger['attemptedContentHash'],
      hash,
    );
  }

  /// [version], aber nie unter [earlier]: Apple Health kann diese Version
  /// schon halten. Waren deren Inhalte ([earlierHash]) andere, mindestens eine
  /// darüber, damit HealthKit ersetzt.
  static int _above(
    int version,
    Object? earlier,
    Object? earlierHash,
    String hash,
  ) {
    if (earlier is! int || version > earlier) return version;
    return earlierHash == hash ? earlier : earlier + 1;
  }

  static bool _isExported(Map<dynamic, dynamic> ledger) =>
      ledger['status'] == 'saved' || ledger['status'] == 'alreadyPresent';

  /// Ob ein automatischer Lauf die Einheit (erneut) exportieren muss: noch nie
  /// gesichert, zuletzt gescheitert oder mit geänderten Inhalten. Einträge vor
  /// dem Inhalts-Hash vergleichen die Version. Ein gescheiterter letzter
  /// Versuch zählt auch bei gleichen Inhalten: Apple Health kann das Workout
  /// schon halten, aber ersetzte Proben noch nicht entfernt haben.
  static bool needsExport(LocalAggregateEnvelope<Object?> row, Object? ledger) {
    if (ledger is! Map || !_isExported(ledger)) return true;
    if (ledger['lastAttemptFailed'] == true) return true;
    final session = CardioSession.fromJson(
      (row.workingCopy as Map).cast<String, dynamic>(),
    );
    final storedHash = ledger['contentHash'];
    if (storedHash is String) return storedHash != contentHash(session);
    final exported = ledger['syncVersion'];
    return exported is! int ||
        _syncVersion(row.serverVersion, row.optimisticVersion) > exported;
  }

  /// Schreibt die Einheit nach Apple Health. Die Version ist die Server-
  /// Version, solange die Einheit synchronisiert ist, sonst die lokale
  /// optimistische Version; nach einer Inhaltsänderung mindestens eine über
  /// der zuletzt exportierten. Mit [requestAuthorization] `true` (von Hand)
  /// stellt er vorher die gemeinsame Health-Anfrage, falls sie noch etwas
  /// fragen würde; mit `false` (automatisches Sichern) zeigt er keinen Dialog. Läuft für die Einheit schon ein
  /// Export, liefert dies dessen Ergebnis statt eines zweiten.
  Future<WorkoutExportReceipt> export(
    String sessionId, {
    bool requestAuthorization = true,
  }) {
    final running = _running[sessionId];
    if (running != null) return running;
    final next = _export(sessionId, requestAuthorization: requestAuthorization);
    _running[sessionId] = next;
    _revision.value++;
    return next.whenComplete(() {
      if (identical(_running[sessionId], next)) _running.remove(sessionId);
      _revision.value++;
    });
  }

  Future<WorkoutExportReceipt> _export(
    String sessionId, {
    required bool requestAuthorization,
  }) async {
    final row = await store.readAggregate(
      cardioSessionAggregateType,
      sessionId,
    );
    if (row == null) {
      throw StateError('Die Cardio-Einheit ist nicht verfügbar.');
    }
    final session = CardioSession.fromJson(
      (row.workingCopy as Map).cast<String, dynamic>(),
    );
    if (session.deletedAtUtc != null) {
      throw StateError('Gelöschte Einheiten lassen sich nicht exportieren.');
    }
    // Eine aus Apple Health importierte Einheit liegt dort schon; ein Export
    // erzeugte eine Dublette (und beim nächsten Import eine Schleife).
    if (session.isImportedFromHealth) {
      throw StateError(
        'Aus Apple Health importierte Einheiten gehen nicht zurück.',
      );
    }
    final hash = contentHash(session);
    final syncVersion = _exportVersion(
      row,
      hash,
      await store.readSyncMetadata(ledgerKey(sessionId)),
    );
    try {
      if (requestAuthorization) await authorization.request();
      final route = await _route(session);
      final receipt = await platform.exportCardioSession(
        CardioHealthExport(
          accountId: store.accountId,
          sessionId: sessionId,
          syncVersion: syncVersion,
          activityType: session.activityType.wireName,
          startedAtUtc: session.startedAtUtc,
          endedAtUtc: session.endedAtUtc,
          sampleIntervalSeconds: session.sampleIntervalSeconds,
          heartRateBpm: session.heartRateBpm,
          distanceKm: session.distanceKm,
          energyKcal: session.energyKcal,
          energyMethod: session.energyMethod,
          pauses: session.pauses,
        ),
        route: route,
      );
      await store.writeSyncMetadata(ledgerKey(sessionId), {
        'accountId': store.accountId,
        'sessionId': sessionId,
        'syncIdentifier': receipt.syncIdentifier,
        'syncVersion': receipt.syncVersion,
        'contentHash': hash,
        // Vor der Serverbestätigung exportiert: Verschwindet die Einheit
        // lokal, hat der Server nie von ihr erfahren (siehe Auto-Export).
        'serverConfirmed': (row.serverVersion ?? 0) > 0,
        'status': receipt.status.name,
        'routeSaved': ?receipt.routeSaved,
        'recordedAtUtc': _clock().toUtc().toIso8601String(),
      });
      return receipt;
    } catch (_) {
      // Ein früherer erfolgreicher Export bleibt im Ledger stehen: Seine
      // Kennung und Version braucht eine spätere Löschung oder Ersetzung. Der
      // gescheiterte Versuch wird daneben vermerkt.
      // Versuchte Version und Inhalte: Apple Health kann sie schon halten.
      final attempt = {
        'attemptedSyncVersion': syncVersion,
        'attemptedContentHash': hash,
      };
      final earlier = await store.readSyncMetadata(ledgerKey(sessionId));
      if (earlier is Map && _isExported(earlier)) {
        await store.writeSyncMetadata(ledgerKey(sessionId), {
          ...earlier.cast<String, Object?>(),
          ...attempt,
          'lastAttemptFailed': true,
          'lastAttemptAtUtc': _clock().toUtc().toIso8601String(),
        });
      } else {
        // Mit Kennung, damit eine spätere Löschung das womöglich schon
        // gespeicherte Workout samt Proben findet.
        final syncIdentifier = stableSyncIdentifier(
          accountId: store.accountId,
          sessionId: sessionId,
        );
        await store.writeSyncMetadata(ledgerKey(sessionId), {
          'accountId': store.accountId,
          'sessionId': sessionId,
          'syncIdentifier': ?syncIdentifier,
          'syncVersion': syncVersion,
          ...attempt,
          'serverConfirmed': (row.serverVersion ?? 0) > 0,
          'status': 'failed',
          'retryable': true,
          'recordedAtUtc': _clock().toUtc().toIso8601String(),
        });
      }
      rethrow;
    }
  }
}
