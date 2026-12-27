# Delta: body-tracking

## ADDED Requirements

### Requirement: Alle Fortschrittsfotos löschen

„Alle Fotos löschen“ SHALL nach einer Rückfrage jedes Foto entfernen. Lässt sich eine Datei nicht entfernen, MUST die App die übrigen trotzdem löschen und danach melden, dass nicht alle Fotos gelöscht wurden. An keiner Stelle darf dadurch eine ältere Fassung erscheinen.

#### Scenario: Eine Datei lässt sich nicht entfernen
- **GIVEN** Fotos von drei Tagen, und die Datei des ältesten lässt sich nicht entfernen
- **WHEN** der Nutzer „Alle löschen“ bestätigt
- **THEN** sind die beiden neueren Fotos gelöscht, das älteste bleibt sichtbar, und die App meldet „Nicht alle Fotos wurden gelöscht“

#### Scenario: Ältere Fassung lässt sich nicht entfernen
- **GIVEN** nach einem Absturz liegen zwei Fassungen an einer Stelle, und die ältere lässt sich nicht entfernen
- **WHEN** der Nutzer „Alle löschen“ bestätigt
- **THEN** bleibt dort die neuere Fassung sichtbar

## MODIFIED Requirements

### Requirement: Fortschrittsfoto hinzufügen und ersetzen

„Foto hinzufügen“ SHALL Tag (nicht in der Zukunft) und Perspektive wählen lassen und das Foto aufnehmen oder aus der Mediathek holen. Vor dem Ersetzen MUST die App fragen; das alte Foto geht erst, wenn das neue gespeichert ist. Abbruch oder Fehler MUST NOT Fotos ändern oder Reste hinterlassen. Schließen während der Auswahl bricht ab; während des Speicherns MUST der Nutzer das Formular nicht schließen können. Verweigerte Kamera nennt den Weg in die iOS-Einstellungen.

#### Scenario: Leere Kachel
- **GIVEN** am 12. Dezember gibt es nur „Vorne“
- **WHEN** der Nutzer die leere Kachel „Seite“ dieses Tages antippt
- **THEN** sind der 12. Dezember und „Seite“ vorausgewählt

#### Scenario: Leere Kachel eines künftigen Tages
- **GIVEN** nach einer Reise nach Westen ist wieder der 12. Dezember, und es gibt „Vorne“ vom 13. Dezember
- **WHEN** der Nutzer die leere Kachel „Seite“ des 13. Dezember antippt
- **THEN** ist der 12. Dezember vorausgewählt, und das Foto vom 13. Dezember bleibt sichtbar

#### Scenario: Uhr geht während der Auswahl zurück
- **GIVEN** am 12. Dezember wählt der Nutzer für diesen Tag ein Foto aus, das iOS noch lädt
- **WHEN** die Uhr vor dem Eintreffen auf den 11. Dezember zurückgeht
- **THEN** wird kein Foto gespeichert, das Formular nennt den Grund und wählt den 11. Dezember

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

Die Gruppe „Fortschritt“ SHALL eine Zeile „Fortschrittsfotos“ zeigen. Die Seite SHALL die Tage mit Fotos, neueste zuerst, mit je drei Kacheln zeigen; eine fehlende Perspektive ist eine leere Kachel zum Hinzufügen. Sie MUST sagen, dass die Fotos nur auf diesem iPhone und in dessen Backup liegen, nicht im Datenexport. Eine nicht lesbare Datei MUST NOT die übrigen Fotos sperren und lässt sich löschen. VoiceOver nennt Perspektive, Datum und „nicht lesbar“, nie Bildinhalte.

#### Scenario: Beschädigte Datei
- **GIVEN** drei Tage mit Fotos, eine Datei ist beschädigt
- **WHEN** der Nutzer die Seite öffnet
- **THEN** zeigt ihre Kachel „Nicht lesbar“, VoiceOver sagt es dort ebenfalls, alle anderen Fotos erscheinen, und sie lässt sich löschen

#### Scenario: Abgebrochenes Ersetzen
- **GIVEN** nach einem Absturz liegen zwei Dateien für denselben Tag und dieselbe Perspektive im Ordner
- **WHEN** die Seite lädt
- **THEN** erscheint nur das neuere Foto, und das ältere ist entfernt

### Requirement: Fortschrittsfotos vergleichen

Sobald eine Perspektive an zwei Tagen vorliegt, SHALL die Seite „Vergleichen“ anbieten: zwei Fotos derselben Perspektive nebeneinander, gleich groß und ohne Zuschnitt, darunter der Tag. Zu Beginn stehen links das älteste und rechts das neueste Foto; ab drei Tagen sind beide wählbar. Zur Wahl stehen nur Perspektiven mit zwei Tagen. Die App MUST NOT die Fotos bewerten. Scheitert ein Neuladen, MUST der Vergleich das sagen und „Erneut laden“ anbieten.

#### Scenario: Ältestes und neuestes Foto
- **GIVEN** „Vorne“ vom 1. Oktober, 1. November und 12. Dezember
- **WHEN** der Nutzer „Vergleichen“ öffnet
- **THEN** stehen der 1. Oktober links und der 12. Dezember rechts

#### Scenario: Nur ein Tag je Perspektive
- **GIVEN** „Vorne“ vom 1. Oktober und „Seite“ vom 12. Dezember
- **WHEN** der Nutzer die Seite öffnet
- **THEN** fehlt „Vergleichen“

#### Scenario: Neuladen scheitert
- **GIVEN** der Vergleich ist offen
- **WHEN** die App die Fotos neu lädt und den Ordner nicht lesen kann
- **THEN** zeigt der Vergleich „Die Fotos konnten nicht geladen werden.“ und „Erneut laden“, und nach Erfolg wieder beide Fotos
