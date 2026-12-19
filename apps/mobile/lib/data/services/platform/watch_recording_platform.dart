/// Eingang für Aufzeichnungen der Apple Watch auf dem iPhone (#845).
abstract interface class WatchRecordingPlatform {
  /// Meldet neue Aufzeichnungen im Eingang.
  Stream<void> get recordingsAvailable;

  /// Alle Aufzeichnungen im Eingang als JSON; sie bleiben bis [confirm].
  Future<List<String>> takeRecordings();

  /// Löscht die Aufzeichnung [id] aus dem Eingang und bestätigt sie der Uhr.
  Future<void> confirm(String id);
}
