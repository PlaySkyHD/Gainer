/// Sync-Protokoll dieser App, für jede Registrierung, jeden Push und Pull.
///
/// Trainingsoperationen verlangen Version 3, die Wassermenge Version 4,
/// eigene Übungen ohne Kategorien Version 5. Version 6 heißt: Die App führt
/// fremde Änderungen (z. B. vom Assistenten) mit ihren wartenden Änderungen
/// zusammen; erst dann schreibt der Server selbst. Ältere Versionen beantwortet
/// der Server mit `upgrade_required`, soweit sie eine Ressource nicht kennen.
/// Alle Wege (Sync und Geräteübergabe) nutzen diese eine Konstante, damit
/// keine Registrierung die gespeicherte Version des Geräts zurücksetzt.
const nativeSyncProtocolVersion = 6;
