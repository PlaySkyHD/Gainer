import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:drift/drift.dart';

import '../../../domain/models/cardio/gps_track.dart';
import '../../services/api/api_client.dart';
import '../../services/local/local_database.dart';
import '../sync/local_sync_store.dart';
import 'cardio_repository.dart';

/// Strecken auf dem Server (#823): `PUT`/`GET /api/v1/cardio-sessions/{id}/track`.
abstract interface class CardioTrackRemote {
  /// Lädt die Strecke hoch. Fehler kommen als [ApiException] (Status `409`
  /// bei einer anderen schon gespeicherten Strecke) oder andere Ausnahmen.
  Future<void> upload(String sessionId, GpsTrack track);

  /// Die Strecke vom Server; null, wenn er keine hat (`404`).
  Future<GpsTrack?> download(String sessionId);
}

/// [CardioTrackRemote] über den API-Client des Kontos.
class ApiCardioTrackRemote implements CardioTrackRemote {
  ApiCardioTrackRemote(this.api, {required this.accountId});

  final ApiClient api;

  /// Konto des lokalen Speichers; der Server prüft es wie beim Sync.
  final String accountId;

  @override
  Future<void> upload(String sessionId, GpsTrack track) => api.putCardioTrack(
    sessionId,
    track.toJson(),
    expectedAccountId: accountId,
  );

  @override
  Future<GpsTrack?> download(String sessionId) async {
    final json = await api.getCardioTrack(
      sessionId,
      expectedAccountId: accountId,
    );
    return json == null ? null : GpsTrack.fromJson(json);
  }
}

/// Upload-Stand einer lokalen Strecke.
enum CardioTrackUploadState {
  /// Wartet auf den Upload nach der Serverbestätigung der Einheit.
  pending,

  /// Liegt auf dem Server (hochgeladen oder von dort abgerufen).
  uploaded,

  /// Vom Server dauerhaft abgelehnt (400): Erneutes Senden ändert nichts.
  /// Die Strecke bleibt lokal für Detail und Export.
  rejected;

  static CardioTrackUploadState? fromWire(String value) {
    for (final state in values) {
      if (state.name == value) return state;
    }
    return null;
  }
}

/// Lokale Strecken der Cardio-Einheiten (Tabelle `cardio_tracks`) mit
/// Upload-Warteschlange und Abruf (#823).
///
/// Die Strecke entsteht in derselben Transaktion wie die Einheit
/// ([writePendingInTransaction], aufgerufen von `CardioRepository`) und
/// verschwindet mit ihr. [uploadPending] lädt nach einem Sync-Push alle
/// wartenden Strecken hoch, deren Einheit der Server bestätigt hat; Netzfehler
/// und Serverfehler versuchen es mit Backoff (30 s, verdoppelt, höchstens
/// 1 h) erneut. Die Warteschlange liegt in der Datenbank und übersteht
/// Neustarts.
class CardioTrackRepository {
  CardioTrackRepository({
    required this.store,
    this.remote,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  /// Erster Abstand nach einem gescheiterten Upload.
  static const firstRetryDelay = Duration(seconds: 30);

  /// Längster Abstand zwischen zwei Versuchen.
  static const maxRetryDelay = Duration(hours: 1);

  final LocalSyncStore store;

  /// Server; null ohne Verbindung (Tests): Es bleibt bei den lokalen
  /// Strecken.
  final CardioTrackRemote? remote;
  final DateTime Function() _clock;

  Future<void>? _running;
  bool _again = false;
  Timer? _retry;
  bool _disposed = false;

  LocalDatabase get _db => store.database;

  /// Legt die Strecke als wartend an. Nur innerhalb der Transaktion von
  /// `LocalSyncStore.commitMutation` aufrufen, die die Einheit speichert.
  Future<void> writePendingInTransaction(String sessionId, GpsTrack track) =>
      _db
          .into(_db.localCardioTracks)
          .insertOnConflictUpdate(
            LocalCardioTracksCompanion.insert(
              sessionId: sessionId,
              trackJson: jsonEncode(track.toJson()),
              uploadState: CardioTrackUploadState.pending.name,
              createdAtEpochMs: _clock().toUtc().millisecondsSinceEpoch,
            ),
          );

  /// Entfernt die lokale Strecke; innerhalb der Lösch-Transaktion der Einheit
  /// oder beim Aufräumen.
  Future<void> deleteInTransaction(String sessionId) => (_db.delete(
    _db.localCardioTracks,
  )..where((t) => t.sessionId.equals(sessionId))).go();

  /// Lokale Strecke der Einheit; null ohne.
  Future<GpsTrack?> readLocal(String sessionId) async {
    final row = await _row(sessionId);
    return row == null ? null : _decode(row);
  }

  /// Upload-Stand der lokalen Strecke; null ohne.
  Future<CardioTrackUploadState?> uploadStateOf(String sessionId) async {
    final row = await _row(sessionId);
    return row == null
        ? null
        : CardioTrackUploadState.fromWire(row.uploadState);
  }

  /// Strecke für Detail und Export: lokal, sonst vom Server abgerufen und als
  /// `uploaded` gespeichert. Null, wenn sie weder lokal noch abrufbar ist
  /// (Server ohne Strecke, ohne Verbindung oder Fehler).
  Future<GpsTrack?> load(String sessionId) async {
    final local = await readLocal(sessionId);
    if (local != null) return local;
    final server = remote;
    if (server == null) return null;
    final GpsTrack? track;
    try {
      track = await server.download(sessionId);
    } on Object {
      return null;
    }
    if (track == null || track.isEmpty) return null;
    // Nur zu einer lokal vorhandenen Einheit speichern; eine lokal schon
    // wartende Strecke bleibt.
    final session = await store.readAggregate(
      cardioSessionAggregateType,
      sessionId,
    );
    if (session != null && !_disposed) {
      await _db
          .into(_db.localCardioTracks)
          .insert(
            LocalCardioTracksCompanion.insert(
              sessionId: sessionId,
              trackJson: jsonEncode(track.toJson()),
              uploadState: CardioTrackUploadState.uploaded.name,
              createdAtEpochMs: _clock().toUtc().millisecondsSinceEpoch,
            ),
            mode: InsertMode.insertOrIgnore,
          );
    }
    return track;
  }

  /// Lädt wartende Strecken bestätigter Einheiten hoch; wirft nie. Läuft
  /// schon ein Durchgang, folgt ihm genau ein weiterer.
  Future<void> uploadPending() {
    final running = _running;
    if (running != null) {
      _again = true;
      return running;
    }
    final next = _loop();
    _running = next;
    return next.whenComplete(() {
      if (identical(_running, next)) _running = null;
    });
  }

  /// Beendet geplante Wiederholungen; der Speicher schließt danach.
  void dispose() {
    _disposed = true;
    _retry?.cancel();
    _retry = null;
  }

  Future<void> _loop() async {
    do {
      _again = false;
      try {
        await _uploadOnce();
      } on Object {
        // Der nächste Sync oder die geplante Wiederholung versucht es erneut.
      }
    } while (_again && !_disposed);
  }

  Future<void> _uploadOnce() async {
    final server = remote;
    if (server == null || _disposed) return;
    _retry?.cancel();
    _retry = null;
    await store.ensureAccountBound();
    await _deleteOrphans();
    final rows =
        await (_db.select(_db.localCardioTracks)..where(
              (t) => t.uploadState.equals(CardioTrackUploadState.pending.name),
            ))
            .get();
    int? nextDue;
    for (final row in rows) {
      if (_disposed) return;
      final due = await _uploadRow(server, row);
      if (due != null) nextDue = nextDue == null ? due : math.min(nextDue, due);
    }
    if (nextDue != null) _scheduleRetry(nextDue);
  }

  /// Ein Versuch für [row]; liefert den nächsten fälligen Zeitpunkt (ms),
  /// falls die Strecke weiter wartet und ein Zeitpunkt feststeht. Einheiten
  /// ohne Serverbestätigung warten auf den nächsten Sync.
  Future<int?> _uploadRow(
    CardioTrackRemote server,
    LocalCardioTrack row,
  ) async {
    final session = await store.readAggregate(
      cardioSessionAggregateType,
      row.sessionId,
    );
    if (session == null || (session.serverVersion ?? 0) <= 0) return null;
    final now = _clock().toUtc().millisecondsSinceEpoch;
    final due = row.nextUploadAtEpochMs;
    if (due != null && due > now) return due;
    try {
      await server.upload(row.sessionId, _decode(row));
    } on ApiException catch (error) {
      // 409: Der Server hat schon eine Strecke dieser Einheit; erneutes
      // Senden ändert nichts. Ein Kontowechsel ist kein solcher Fall.
      if (error.statusCode == 409 && error.code != 'account_changed') {
        await _markDone(row.sessionId, CardioTrackUploadState.uploaded);
        return null;
      }
      // 400: Die Strecke passt nicht zur Einheit auf dem Server; dieselbe
      // Anfrage scheitert immer wieder. 404 wartet: Der nächste Pull löscht
      // eine dort gelöschte Einheit samt Strecke.
      if (error.statusCode == 400) {
        await _markDone(row.sessionId, CardioTrackUploadState.rejected);
        return null;
      }
      return _defer(row);
    } on Object {
      return _defer(row);
    }
    await _markDone(row.sessionId, CardioTrackUploadState.uploaded);
    return null;
  }

  Future<void> _markDone(String sessionId, CardioTrackUploadState state) =>
      (_db.update(
        _db.localCardioTracks,
      )..where((t) => t.sessionId.equals(sessionId))).write(
        LocalCardioTracksCompanion(
          uploadState: Value(state.name),
          nextUploadAtEpochMs: const Value(null),
        ),
      );

  /// Merkt den Fehlschlag mit Backoff; liefert den nächsten Versuch (ms).
  Future<int> _defer(LocalCardioTrack row) async {
    final attempts = row.uploadAttempts + 1;
    final next =
        _clock().toUtc().millisecondsSinceEpoch +
        retryDelay(attempts).inMilliseconds;
    await (_db.update(
      _db.localCardioTracks,
    )..where((t) => t.sessionId.equals(row.sessionId))).write(
      LocalCardioTracksCompanion(
        uploadAttempts: Value(attempts),
        nextUploadAtEpochMs: Value(next),
      ),
    );
    return next;
  }

  /// Abstand nach dem [attempts]-ten Fehlschlag: 30 s, verdoppelt, höchstens
  /// 1 h.
  static Duration retryDelay(int attempts) {
    final factor = math.pow(2, math.max(0, math.min(attempts - 1, 20)));
    final seconds = firstRetryDelay.inSeconds * factor;
    return seconds >= maxRetryDelay.inSeconds
        ? maxRetryDelay
        : Duration(seconds: seconds.toInt());
  }

  void _scheduleRetry(int atEpochMs) {
    if (_disposed) return;
    final wait = Duration(
      milliseconds: math.max(
        0,
        atEpochMs - _clock().toUtc().millisecondsSinceEpoch,
      ),
    );
    _retry = Timer(wait, () {
      _retry = null;
      if (!_disposed) unawaited(uploadPending());
    });
  }

  /// Strecken, deren Einheit nicht mehr lokal liegt (vom Server gelöscht und
  /// per Pull entfernt), verschwinden mit ihr.
  Future<void> _deleteOrphans() => _db.customStatement(
    'DELETE FROM cardio_tracks WHERE session_id NOT IN '
    '(SELECT aggregate_id FROM local_resources WHERE aggregate_type = ?)',
    [cardioSessionAggregateType],
  );

  Future<LocalCardioTrack?> _row(String sessionId) async {
    await store.ensureAccountBound();
    return (_db.select(
      _db.localCardioTracks,
    )..where((t) => t.sessionId.equals(sessionId))).getSingleOrNull();
  }

  static GpsTrack _decode(LocalCardioTrack row) =>
      GpsTrack.fromJson(jsonDecode(row.trackJson) as Map<String, dynamic>);
}
