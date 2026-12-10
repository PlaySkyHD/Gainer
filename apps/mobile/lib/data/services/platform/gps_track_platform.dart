import '../../../domain/models/cardio/cardio_session.dart';
import '../../../domain/models/cardio/gps_track.dart';

/// Stand der Standortfreigabe (#823), wie iOS ihn meldet.
enum LocationAuthorization {
  /// iOS hat noch nicht gefragt; nur dann erscheint der Systemdialog.
  notDetermined,
  denied,
  restricted,

  /// „Beim Verwenden“ oder „Immer“ ohne „Genauer Standort“.
  reducedAccuracy,
  whenInUse,
  always;

  /// Unbekannte Werte gelten als abgelehnt.
  static LocationAuthorization fromWire(String value) => values.firstWhere(
    (state) => state.name == value,
    orElse: () => LocationAuthorization.denied,
  );

  /// Genau genug für eine Strecke.
  bool get allowsTrack => this == whenInUse || this == always;
}

/// Ein Stand des nativen Recorders mit den Punkten ab [fromIndex].
class GpsTrackStatus {
  const GpsTrackStatus({
    required this.sessionId,
    required this.authorization,
    required this.paused,
    required this.pointCount,
    required this.fromIndex,
    required this.points,
    this.location,
  });

  /// Einheit, die gerade aufzeichnet; null ohne Aufzeichnung (etwa nach
  /// einem Neustart der App).
  final String? sessionId;
  final LocationAuthorization authorization;
  final bool paused;

  /// Gespeicherte Punkte insgesamt im Puffer.
  final int pointCount;

  /// Index des ersten Punkts in [points].
  final int fromIndex;
  final List<GpsTrackPoint> points;

  /// Letzter Ort (auch ein verworfener); null ohne Ort.
  final GpsLocationFix? location;
}

/// Letzter Ort des Recorders: Genauigkeit, Geschwindigkeit und Zeit.
class GpsLocationFix {
  const GpsLocationFix({
    required this.atUtc,
    this.horizontalAccuracyMeters,
    this.speedMetersPerSecond,
  });

  final DateTime atUtc;
  final double? horizontalAccuracyMeters;

  /// Null, wenn iOS keine gültige Geschwindigkeit liefert.
  final double? speedMetersPerSecond;
}

/// GPS-Aufzeichnung am iPhone (#823) und die Sprachausgabe der
/// Kilometeransage. Die Punkte puffert die native Seite; Dart liest sie mit
/// [readGpsTrack] ab einem Index.
abstract interface class GpsTrackPlatform {
  /// Fragt „Beim Verwenden“ an (Dialog nur, solange iOS noch nicht gefragt
  /// hat) und liefert danach den Stand.
  Future<LocationAuthorization> requestLocationPermission();

  /// Stand der Freigabe ohne Dialog.
  Future<LocationAuthorization> locationAuthorization();

  /// Startet die Aufzeichnung; ein vorhandener Puffer derselben Einheit
  /// (Neustart der App) läuft weiter.
  Future<void> startGpsTrack({
    required String sessionId,
    required CardioActivityType activityType,
    required DateTime startedAtUtc,
    required bool paused,
  });

  Future<void> pauseGpsTrack(String sessionId);
  Future<void> resumeGpsTrack(String sessionId);

  /// Beendet die Standortaktualisierung; der Puffer bleibt.
  Future<void> stopGpsTrack(String sessionId);

  /// Löscht den Puffer der Einheit.
  Future<void> discardGpsTrack(String sessionId);

  Future<GpsTrackStatus> readGpsTrack(String sessionId, int fromIndex);

  /// Spricht [text] wie die Cardio-Sprachansagen.
  Future<void> speakCardioAnnouncement(String text);
}
