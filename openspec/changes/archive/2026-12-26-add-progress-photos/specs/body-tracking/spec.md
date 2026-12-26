## ADDED Requirements

### Requirement: Fortschrittsfotos nur auf dem iPhone

Fortschrittsfotos SHALL nur als Dateien im App-Ordner des Kontos liegen, je Tag und Perspektive („Vorne“, „Seite“, „Hinten“) höchstens eines. Gespeichert wird ein neu kodiertes JPEG mit höchstens 2048 px langer Seite, ohne Standort und Aufnahmedaten, nur bei entsperrtem iPhone lesbar und im iPhone-Backup enthalten. Die App MUST NOT Fotos an Server, KI, Assistenten, Teilen-Links, Strava, Logs oder Diagnosedaten übertragen, sie bewerten oder analysieren.

#### Scenario: Foto mit Standort
- **GIVEN** ein Foto aus der Mediathek mit Standort und 4000 px langer Seite
- **WHEN** der Nutzer es hinzufügt
- **THEN** ist die gespeicherte Datei höchstens 2048 px lang und enthält weder Standort noch Kamera oder Aufnahmezeit

#### Scenario: Offline
- **GIVEN** das iPhone hat keine Verbindung
- **WHEN** der Nutzer Fotos hinzufügt, vergleicht und löscht
- **THEN** funktioniert alles, und nichts wartet auf einen Sync

### Requirement: Fortschrittsfoto hinzufügen und ersetzen

„Foto hinzufügen“ SHALL Tag (nicht in der Zukunft) und Perspektive wählen lassen und das Foto aufnehmen oder aus der Mediathek holen. Vor dem Ersetzen MUST die App fragen; das alte Foto geht erst, wenn das neue gespeichert ist. Abbruch oder Fehler MUST NOT Fotos ändern oder Reste hinterlassen. Schließen während der Auswahl bricht ab; während des Speicherns MUST der Nutzer das Formular nicht schließen können. Verweigerte Kamera nennt den Weg in die iOS-Einstellungen.

#### Scenario: Leere Kachel
- **GIVEN** am 12. Dezember gibt es nur „Vorne“
- **WHEN** der Nutzer die leere Kachel „Seite“ dieses Tages antippt
- **THEN** sind der 12. Dezember und „Seite“ vorausgewählt

#### Scenario: Speicher voll beim Ersetzen
- **GIVEN** ein Foto „Vorne“ von heute und kein freier Speicher
- **WHEN** der Nutzer es ersetzen will
- **THEN** nennt das Formular den Grund, und das bisherige Foto bleibt

#### Scenario: Mediathek antwortet nicht
- **GIVEN** der Nutzer hat ein Foto gewählt, das iOS erst aus iCloud lädt
- **WHEN** er das Formular vorher schließt
- **THEN** geht es zu, und das Foto wird nicht gespeichert

#### Scenario: Auswahl abgebrochen
- **GIVEN** die Mediathek ist geöffnet
- **WHEN** der Nutzer sie ohne Auswahl schließt
- **THEN** ist kein Foto dazugekommen, und das Formular bleibt offen

### Requirement: Seite Fortschrittsfotos

Die Gruppe „Fortschritt“ SHALL eine Zeile „Fortschrittsfotos“ zeigen. Die Seite SHALL die Tage mit Fotos, neueste zuerst, mit je drei Kacheln zeigen; eine fehlende Perspektive ist eine leere Kachel zum Hinzufügen. Sie MUST sagen, dass die Fotos nur auf diesem iPhone und in dessen Backup liegen, nicht im Datenexport. Eine nicht lesbare Datei MUST NOT die übrigen Fotos sperren und lässt sich löschen. „Alle Fotos löschen“ fragt nach. VoiceOver nennt Perspektive und Datum, nie Bildinhalte.

#### Scenario: Beschädigte Datei
- **GIVEN** drei Tage mit Fotos, eine Datei ist beschädigt
- **WHEN** der Nutzer die Seite öffnet
- **THEN** zeigt ihre Kachel „Nicht lesbar“, alle anderen Fotos erscheinen, und sie lässt sich löschen

#### Scenario: Abgebrochenes Ersetzen
- **GIVEN** nach einem Absturz liegen zwei Dateien für denselben Tag und dieselbe Perspektive im Ordner
- **WHEN** die Seite lädt
- **THEN** erscheint nur das neuere Foto, und das ältere ist entfernt

### Requirement: Fortschrittsfoto ansehen, ändern und löschen

Antippen SHALL das Foto im Vollbild mit Zoom, Tag und Perspektive öffnen. Dort SHALL der Nutzer Tag oder Perspektive ändern und das Foto nach Rückfrage löschen. Ist das Ziel einer Änderung belegt, MUST die App vor dem Ersetzen fragen. Löschen MUST die Datei und das im Speicher gehaltene Bild entfernen; eine frühere Fassung MUST NOT wieder erscheinen.

#### Scenario: Falscher Tag
- **GIVEN** ein Foto „Vorne“ vom 12. Dezember, und am 11. Dezember gibt es keines
- **WHEN** der Nutzer den Tag auf den 11. Dezember ändert
- **THEN** steht das Foto am 11. Dezember, und am 12. Dezember fehlt es

#### Scenario: Belegtes Ziel
- **GIVEN** „Vorne“ und „Seite“ vom selben Tag
- **WHEN** der Nutzer „Vorne“ zu „Seite“ ändert und die Rückfrage abbricht
- **THEN** bleiben beide Fotos unverändert

#### Scenario: Löschen scheitert
- **GIVEN** die Datei lässt sich nicht entfernen
- **WHEN** der Nutzer das Löschen bestätigt
- **THEN** meldet die App den Fehler, und das Foto bleibt sichtbar

### Requirement: Fortschrittsfotos vergleichen

Sobald eine Perspektive an zwei Tagen vorliegt, SHALL die Seite „Vergleichen“ anbieten: zwei Fotos derselben Perspektive nebeneinander, gleich groß und ohne Zuschnitt, darunter der Tag. Zu Beginn stehen links das älteste und rechts das neueste Foto; ab drei Tagen sind beide wählbar. Zur Wahl stehen nur Perspektiven mit zwei Tagen. Die App MUST NOT die Fotos bewerten.

#### Scenario: Ältestes und neuestes Foto
- **GIVEN** „Vorne“ vom 1. Oktober, 1. November und 12. Dezember
- **WHEN** der Nutzer „Vergleichen“ öffnet
- **THEN** stehen der 1. Oktober links und der 12. Dezember rechts

#### Scenario: Nur ein Tag je Perspektive
- **GIVEN** „Vorne“ vom 1. Oktober und „Seite“ vom 12. Dezember
- **WHEN** der Nutzer die Seite öffnet
- **THEN** fehlt „Vergleichen“
