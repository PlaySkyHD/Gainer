## MODIFIED Requirements

### Requirement: Sportarten im Zonentrainer

Eine Cardio-Einheit SHALL genau eine Sportart aus der Anforderung „Liste der Sportarten“ haben. Gespeicherte Rad-Ergometer-Einheiten MUST unverändert bleiben.

#### Scenario: Unbekannte Sportart
- **GIVEN** eine Einheit mit Sportart `Swimming`
- **WHEN** die App sie sendet
- **THEN** lehnt der Server mit `validation_failed` ab

#### Scenario: Bestehende Einheiten nach der Migration
- **GIVEN** eine gespeicherte Rad-Ergometer-Einheit mit 165 W
- **WHEN** die Migration `AddCardioActivityTypes` läuft
- **THEN** bleibt die Einheit mit Sportart `IndoorCycling`, 165 W und Version unverändert

### Requirement: Tagebuch und Detail

Cardio-Einheiten SHALL im Trainings-Tagebuch und im Kalender im passenden Monat erscheinen, erkennbar an Label und Symbol ihrer Sportart und mit Dauer, Ø-Puls und Anteil im Zielbereich. Die Detailansicht MUST Label und Symbol der Sportart, die Pulskurve mit Zielband, die Kennzahlen und die änderbaren Werte (Distanz ohne Strecke, kcal, Notiz, bei Arten mit Leistung Ø-Leistung) zeigen. Bei Arten ohne Leistung DARF die App keine Ø-Leistung anbieten. Löschen MUST bestätigt werden.

#### Scenario: Eintrag im Tagebuch
- **GIVEN** eine beendete Einheit vom 18.10. mit 30 min, Ø 132 bpm und 78 % im Zielbereich
- **WHEN** der Nutzer das Tagebuch öffnet
- **THEN** steht im Oktober „Rad-Ergometer · 30 min“ mit „Ø 132 bpm · 78 % in Zone“

#### Scenario: Werte nachtragen
- **GIVEN** eine gespeicherte Einheit
- **WHEN** der Nutzer 14,2 km und 165 W einträgt
- **THEN** zeigt die Detailansicht „Distanz 14,2 km“ und „Ø-Leistung 165 W“ und die Änderung wird synchronisiert

#### Scenario: Laufen ohne Leistung
- **GIVEN** eine gespeicherte Laufeinheit
- **WHEN** der Nutzer die Werte bearbeitet
- **THEN** bietet die App Distanz und kcal an, aber kein Feld „Ø-Leistung“

#### Scenario: Laufen mit Strecke
- **GIVEN** eine mit GPS aufgezeichnete Laufeinheit über 5,03 km
- **WHEN** der Nutzer die Werte bearbeitet
- **THEN** bietet die App kcal und Notiz an, zeigt die Distanz mit „Gemessen per GPS“ und bietet kein Distanzfeld an

### Requirement: Workouts aus Apple Health übernehmen

Nach der Freigabe MUST die App bei Start und Rückkehr neue Workouts aus Apple Health als Cardio-Einheiten mit `source` `healthKit` und Quellname anlegen: Laufen, Gehen, Wandern, Indoor-Rad, Rad draußen, Rudern, Crosstrainer, Stepper, Indoor-Skilanglauf (`SkiErgometer`), mit Distanz, aktiver Energie und Puls, ohne Strecke. Andere Sportarten MUST übersprungen werden. Importierte Einheiten MUST NOT nach Apple Health exportiert werden und zählen im Aktivitätsvorschlag wie aufgezeichnete.

#### Scenario: Krafttraining der Uhr
- **GIVEN** ein Krafttraining-Workout der Uhr in Apple Health
- **WHEN** die App importiert
- **THEN** entsteht keine Cardio-Einheit

#### Scenario: Wanderung und Radtour
- **GIVEN** in Apple Health ein Wander-Workout und ein Rad-Workout ohne Indoor-Kennzeichen, beide mit Route
- **WHEN** die App importiert
- **THEN** entstehen eine Einheit `Hiking` und eine Einheit `OutdoorCycling` mit Distanz, Energie und Puls und ohne Strecke

#### Scenario: Indoor-Rad bleibt Rad-Ergometer
- **GIVEN** ein Rad-Workout mit Indoor-Kennzeichen in Apple Health
- **WHEN** die App importiert
- **THEN** entsteht eine Einheit `IndoorCycling`

### Requirement: Messwerte der Uhr in der Live-Ansicht

Liegt Uhrenergie vor, MUST die Live-Ansicht unter Dauer, Ø-Puls und Max-Puls „Energie N kcal“ und bei Uhrdistanz über 0 ohne Strecke „Distanz X km“ ohne „≈“ zeigen, mit der Fußnote „Energie und Distanz misst die Apple Watch; Pausen zählen nicht mit.“ Ohne Uhrdistanz MUST nur deren Zeile fehlen. In der Pause und ohne erreichbare Uhr MUST der letzte Wert stehen bleiben. Bis Textgröße 2,0 MUST nichts überlaufen; ab 1,5 stehen Beschriftung und Wert untereinander.

#### Scenario: Laufen mit Uhr
- **GIVEN** eine laufende Einheit „Laufen“ ohne Strecke mit gezählten 212 kcal und 3 420 m der Uhr
- **WHEN** die Live-Ansicht aktualisiert
- **THEN** zeigt sie „Energie 212 kcal“, „Distanz 3,42 km“ und die Fußnote, und VoiceOver liest „Energie 212 Kilokalorien“ und „Distanz 3,42 Kilometer“

#### Scenario: Keine Distanz von der Uhr
- **GIVEN** eine laufende Einheit „Rudergerät“ mit Uhrenergie und ohne Uhrdistanz
- **WHEN** die Live-Ansicht erscheint
- **THEN** zeigt sie „Energie“ und die Fußnote, aber keine Zeile „Distanz“

#### Scenario: Pause hält die Uhrwerte
- **GIVEN** eine laufende Einheit mit „Energie 212 kcal“
- **WHEN** der Nutzer pausiert und die Uhr weiter Zuwächse meldet
- **THEN** bleibt „Energie 212 kcal“ stehen, bis er fortsetzt

#### Scenario: Strecke und Uhr
- **GIVEN** eine laufende Einheit „Laufen“ mit Strecke, Uhrenergie 212 kcal und Uhrdistanz 3 420 m
- **WHEN** die Live-Ansicht aktualisiert
- **THEN** zeigt sie die Distanz der Strecke in der Kachel „Distanz“, „Energie 212 kcal“ ohne Zeile „Distanz“ der Uhr und die Fußnote „Energie misst die Apple Watch; Pausen zählen nicht mit.“

## ADDED Requirements

### Requirement: Liste der Sportarten

Erlaubt MUST genau diese Wire-Namen sein:

| Wire | Label | Leistung | Indoor |
|---|---|---|---|
| `IndoorCycling` | Rad-Ergometer | ja | ja |
| `Running` | Laufen | nein | nein |
| `Walking` | Gehen | nein | nein |
| `Hiking` | Wandern | nein | nein |
| `OutdoorCycling` | Rad draußen | nein | nein |
| `Rowing` | Rudergerät | ja | ja |
| `Elliptical` | Crosstrainer | nein | ja |
| `SkiErgometer` | Ski-Ergometer | ja | ja |
| `StairStepper` | Stepper | nein | ja |

#### Scenario: Wanderung speichern
- **GIVEN** eine beendete Einheit mit Sportart `Hiking` ohne Leistung
- **WHEN** die App sie sendet
- **THEN** speichert der Server sie, und Tagebuch und Detail zeigen „Wandern“

#### Scenario: Rad draußen ohne Leistung
- **GIVEN** eine Einheit mit Sportart `OutdoorCycling` und Ø-Leistung 180 W
- **WHEN** die App sie sendet
- **THEN** lehnt der Server mit `validation_failed` ab

### Requirement: Strecke aufzeichnen im Start-Sheet

Für `Running`, `Walking`, `Hiking` und `OutdoorCycling` (Sportarten mit GPS) SHALL das Start-Sheet die Zeile „Strecke aufzeichnen“ mit Untertitel „GPS · nur während der Einheit“ und Schalter zeigen, standardmäßig an und je Sportart lokal gemerkt; für andere Sportarten MUST sie fehlen. Mit Schalter aus MUST die Einheit wie bisher ohne Standort laufen. Die Auswahl „Gerät“ MUST „Wandern“ und „Rad draußen“ anbieten.

#### Scenario: Laufband
- **GIVEN** das Start-Sheet mit Gerät „Laufen“ und „Strecke aufzeichnen“ an
- **WHEN** der Nutzer den Schalter ausschaltet und startet
- **THEN** läuft eine Laufeinheit ohne Strecke, und das nächste Start-Sheet für „Laufen“ zeigt den Schalter aus

#### Scenario: Rudergerät
- **GIVEN** das Start-Sheet mit Gerät „Rudergerät“
- **WHEN** der Nutzer es ansieht
- **THEN** fehlt die Zeile „Strecke aufzeichnen“

### Requirement: Standortberechtigung

Startet eine Einheit mit „Strecke aufzeichnen“, MUST die App die Standortfreigabe „Beim Verwenden“ anfragen, solange iOS noch nicht gefragt hat. Ist sie abgelehnt, eingeschränkt oder ohne „Genauer Standort“, MUST der Schalter ausgehen, das Sheet „Standort nicht freigegeben“, „Ohne Standortfreigabe zeichnet Gainer keine Strecke auf.“ mit „Einstellungen öffnen“ zeigen und „Ohne Strecke starten“ anbieten.

#### Scenario: Erste Aufzeichnung
- **GIVEN** iOS hat Gainer noch nie nach dem Standort gefragt
- **WHEN** der Nutzer eine Laufeinheit mit Strecke startet
- **THEN** erscheint der Systemdialog mit dem Text „Gainer zeichnet während einer Outdoor-Einheit deine Strecke auf, für Karte, Distanz, Tempo und Splits.“

#### Scenario: Freigabe abgelehnt
- **GIVEN** der Nutzer lehnt die Standortfreigabe ab
- **WHEN** das Start-Sheet erneut erscheint
- **THEN** ist der Schalter aus, der Hinweis mit „Einstellungen öffnen“ steht da, und „Ohne Strecke starten“ startet die Einheit ohne Strecke

#### Scenario: Ungenauer Standort
- **GIVEN** die Freigabe „Beim Verwenden“ mit ausgeschaltetem „Genauer Standort“
- **WHEN** der Nutzer eine Einheit mit Strecke starten will
- **THEN** zeigt das Sheet den Hinweis samt „Für Strecken braucht Gainer „Genauer Standort“.“ und startet ohne Strecke erst nach „Ohne Strecke starten“

### Requirement: GPS-Aufzeichnung

Das iPhone MUST den Standort nur zwischen Start und Ende einer Einheit mit Strecke lesen, auch im Hintergrund. Es MUST Orte mit Genauigkeit über 25 m, unter dem Mindestabstand (5 m zu Fuß, 10 m Rad draußen) und Sprünge über 12 m/s zu Fuß bzw. 25 m/s auf dem Rad verwerfen. In der Pause MUST es keine Punkte speichern. Nach einem Neustart der App MUST die Aufzeichnung mit allen bisherigen Punkten weiterlaufen.

#### Scenario: Ungenauer Ort
- **GIVEN** eine laufende Einheit mit Strecke
- **WHEN** iOS einen Ort mit 40 m Genauigkeit meldet
- **THEN** speichert der Recorder keinen Punkt

#### Scenario: Sprung
- **GIVEN** der letzte Punkt liegt 1 s zurück
- **WHEN** ein Ort 30 m entfernt zu Fuß gemeldet wird
- **THEN** wird er verworfen

#### Scenario: Pause
- **GIVEN** eine laufende Einheit mit Strecke
- **WHEN** der Nutzer pausiert, 200 m geht und fortsetzt
- **THEN** kommen in der Pause keine Punkte hinzu, und die 200 m zählen nicht zur Distanz

#### Scenario: App beendet
- **GIVEN** eine Einheit mit 412 gespeicherten Punkten
- **WHEN** die App beendet und neu geöffnet wird
- **THEN** zeigt die Live-Ansicht die bisherige Strecke, und neue Punkte kommen hinzu

### Requirement: GPS-Zustand live

Die Live-Ansicht MUST oben rechts den GPS-Zustand zeigen: „GPS sucht …“ ohne Ort, mit Ort älter als 10 s oder Genauigkeit über 25 m, „GPS schwach“ bei 10–25 m und „GPS gut“ bei höchstens 10 m. Der Start MUST auch ohne Ort möglich sein; Punkte zählen ab dem ersten Ort mit höchstens 25 m.

#### Scenario: Start ohne Fix
- **GIVEN** der Nutzer startet im Treppenhaus ohne Ort
- **WHEN** die Live-Ansicht erscheint
- **THEN** läuft die Dauer, und oben steht „GPS sucht …“

#### Scenario: Guter Empfang
- **GIVEN** der letzte Ort hat 6 m Genauigkeit
- **WHEN** die Live-Ansicht aktualisiert
- **THEN** steht oben „GPS gut“, und VoiceOver liest „GPS gut“

### Requirement: Auto-Pause

Die Cardio-Einstellungen SHALL im Abschnitt „Draußen“ vor „Sprache“ den Schalter „Auto-Pause“ (Standard aus) haben. Ist er an, MUST eine Einheit mit Strecke nach 8 s unter 0,6 m/s zu Fuß bzw. 1,5 m/s auf dem Rad pausieren und nach 3 s darüber fortsetzen. Sie MUST die vorhandenen Pausen nutzen und „Automatisch pausiert · seit m:ss“ zeigen. Eine Pause von Hand MUST NOT automatisch enden.

#### Scenario: Ampel
- **GIVEN** Auto-Pause an und ein Lauf mit Strecke
- **WHEN** der Nutzer 30 s an einer Ampel steht und weiterläuft
- **THEN** pausiert die Einheit 8 s nach dem Stehenbleiben, zeigt 24 s später „Automatisch pausiert · seit 0:24“ und setzt 3 s nach dem Loslaufen fort

#### Scenario: Pause von Hand
- **GIVEN** Auto-Pause an und der Nutzer hat von Hand pausiert
- **WHEN** er weiterläuft
- **THEN** bleibt die Einheit pausiert, bis er „Fortsetzen“ tippt

#### Scenario: Standard aus
- **GIVEN** frische Einstellungen
- **WHEN** der Nutzer an einer Ampel steht
- **THEN** pausiert die Einheit nicht

### Requirement: Live-Seiten mit Strecke

Eine Einheit mit Strecke SHALL die Seiten „Werte“ und „Karte“ haben. „Werte“ MUST Dauer, Distanz, Tempo aktuell und Ø (Rad km/h), Puls mit Zone und den letzten vollen Kilometer zeigen. „Karte“ MUST die Linie mit Position zeigen und ohne Netz die Linie auf leerem Grund mit „Karte ohne Verbindung. Die Aufzeichnung läuft weiter.“ Ab Textgröße 1,3 MUST die Kacheln untereinander stehen.

#### Scenario: Werte beim Laufen
- **GIVEN** ein Lauf mit 4,21 km, aktuell 5:12 pro km und Ø 5:20 pro km
- **WHEN** die Seite „Werte“ aktualisiert
- **THEN** zeigt sie „4,21 km“, „5:12 /km“, „5:20 /km“ und „Letzter Kilometer · km 4 · 5:08“, und VoiceOver liest „Tempo 5 Minuten 12 pro Kilometer“

#### Scenario: Rad
- **GIVEN** eine Radtour mit 28,4 km/h aktuell
- **WHEN** die Seite „Werte“ aktualisiert
- **THEN** zeigt sie „28,4 km/h“ statt eines Tempos pro Kilometer

#### Scenario: Ohne Netz
- **GIVEN** eine laufende Einheit mit Strecke ohne Netzverbindung
- **WHEN** der Nutzer zur Seite „Karte“ wischt
- **THEN** sieht er die Linie auf leerem Grund und den Hinweis, und die Aufzeichnung läuft weiter

### Requirement: Kilometeransage

Sind Sprachansagen an, SHALL die App bei einer Einheit mit Strecke jeden vollen Kilometer genau einmal ansagen, zu Fuß mit Tempo des Kilometers und Puls, auf dem Rad mit Ø-Geschwindigkeit des Kilometers, auch bei gesperrtem Bildschirm. Ohne Pulssignal MUST der Puls entfallen.

#### Scenario: Lauf
- **GIVEN** Sprachansagen an und ein Lauf mit Puls 152
- **WHEN** der dritte Kilometer in 5:12 voll ist
- **THEN** sagt die App „Kilometer 3, 5:12 pro Kilometer, Puls 152.“

#### Scenario: Rad
- **GIVEN** Sprachansagen an und eine Radtour
- **WHEN** der zehnte Kilometer mit 28 km/h voll ist
- **THEN** sagt die App „Kilometer 10, 28 km/h.“

#### Scenario: Ansagen aus
- **GIVEN** Sprachansagen aus
- **WHEN** ein Kilometer voll ist
- **THEN** sagt die App nichts

### Requirement: Distanz mit Strecke

Hat eine Einheit eine Strecke, MUST ihre Distanz aus der Strecke kommen und die Uhrdistanz nicht übernommen werden; während der Einheit MUST die Uhr die GPS-Distanz zeigen. Die Distanz einer solchen Einheit MUST NOT von Hand änderbar sein; der Server MUST eine geänderte Distanz mit `validation_failed` ablehnen.

#### Scenario: Uhr und GPS
- **GIVEN** ein Lauf mit Strecke über 5 032 m und Uhrdistanz 5 180 m
- **WHEN** der Nutzer beendet
- **THEN** speichert die App 5,032 km, und die Uhr zeigte während des Laufs die GPS-Distanz

#### Scenario: Distanz ändern
- **GIVEN** eine gespeicherte Einheit mit Strecke
- **WHEN** eine Änderung mit anderer Distanz beim Server ankommt
- **THEN** lehnt er sie mit `validation_failed` ab

### Requirement: Splits, Höhe und Bestzeiten

Beim Beenden MUST die App aus der Strecke (höchstens 15.000 Punkte, sonst ausgedünnt) Distanz, Anstieg, Abstieg, Splits je vollem Kilometer plus Rest und Bestzeiten (Laufen 1, 5, 10 km, Halbmarathon, Marathon; Rad 10, 20, 40 km) berechnen, wie `contracts/fixtures/gps-track.json` festlegt, und mit der Einheit synchronisieren. Der Server MUST unplausible Werte mit `validation_failed` ablehnen.

#### Scenario: Werte der Fixture
- **GIVEN** die Strecken der Fixture samt Pausen und Puls
- **WHEN** App und Server die Werte berechnen bzw. ausdünnen
- **THEN** stimmen Distanz, Splits, Höhe, Bestzeiten und die verbleibenden Punkte mit der Fixture überein

#### Scenario: Unplausible Splits
- **GIVEN** eine Einheit über 3,2 km mit Splits, deren Summe 4 000 m ergibt
- **WHEN** die App sie sendet
- **THEN** lehnt der Server mit `validation_failed` ab

### Requirement: Strecke speichern und abrufen

Die Strecke MUST außerhalb des Sync-Payloads gespeichert werden: Nach bestätigtem Push lädt die App sie mit `PUT /api/v1/cardio-sessions/{id}/track` hoch und wiederholt vorübergehende Fehler mit Backoff über Neustarts. Gleiche Strecke MUST `204`, eine andere `409 track_immutable`, eine fremde oder unbekannte Einheit `404` ergeben. Andere Geräte MUST sie beim Öffnen des Details abrufen. Sie MUST mit der Einheit gelöscht werden.

#### Scenario: Zweites Gerät
- **GIVEN** eine auf dem iPhone A aufgezeichnete und hochgeladene Strecke
- **WHEN** der Nutzer auf iPhone B das Detail öffnet
- **THEN** lädt B die Strecke und zeigt Karte und Splits

#### Scenario: Offline beendet
- **GIVEN** ein Lauf mit Strecke wird offline beendet
- **WHEN** die App später Netz hat und synchronisiert
- **THEN** lädt sie die Strecke nach der Einheit hoch, auch wenn die App dazwischen neu gestartet wurde

#### Scenario: Fremde Einheit
- **GIVEN** Nutzer A besitzt die Einheit X
- **WHEN** Nutzer B `PUT` oder `GET` für die Strecke von X aufruft
- **THEN** antwortet der Server mit `404`

#### Scenario: Zweite andere Strecke
- **GIVEN** die Einheit X hat eine Strecke
- **WHEN** die App eine andere Strecke für X hochlädt
- **THEN** antwortet der Server mit `409` und Code `track_immutable`

#### Scenario: Einheit gelöscht
- **GIVEN** eine Einheit mit Strecke
- **WHEN** der Nutzer sie löscht
- **THEN** sind Einheit und Strecke auf Gerät und Server entfernt

### Requirement: Abgelehnte Strecke nicht wiederholen

Lehnt der Server eine Strecke dauerhaft ab (`400`), MUST die App den Upload ohne weitere Versuche beenden und die Strecke auf dem Gerät für Detail und Export behalten. `404` MUST mit Backoff warten, bis der nächste Pull eine dort gelöschte Einheit samt Strecke entfernt.

#### Scenario: Strecke dauerhaft abgelehnt
- **GIVEN** eine bestätigte Einheit, deren Strecke der Server mit `400` ablehnt
- **WHEN** die App danach erneut synchronisiert
- **THEN** sendet sie die Strecke nicht noch einmal, und sie bleibt auf dem Gerät für Detail und Export

### Requirement: Detail mit Strecke

Das Detail einer Einheit mit Strecke SHALL Distanz „· GPS“, aktive Zeit, Ø-Tempo (Rad km/h), Anstieg, Ø-Puls und Energie mit Herkunft, eine Karte mit Linie nach Tempo gefärbt, Kilometermarken, Start und Ziel (Antippen öffnet Vollbild), Splits mit schnellstem Kilometer, Höhenprofil und Bestzeiten mit „Neue Bestzeit“ zeigen. Ist die Strecke weder lokal noch abrufbar, MUST „Strecke ohne Verbindung nicht verfügbar“ stehen.

#### Scenario: Splits
- **GIVEN** ein Lauf über 5,3 km mit schnellstem Kilometer 3 in 4:58
- **WHEN** der Nutzer das Detail öffnet
- **THEN** zeigt die Tabelle fünf Kilometer und den Rest 0,3 km, und Kilometer 3 ist hervorgehoben

#### Scenario: Neue Bestzeit
- **GIVEN** frühere Läufe mit bester 5-km-Zeit 25:40
- **WHEN** der Nutzer einen Lauf mit 5 km in 24:58 öffnet
- **THEN** steht bei „5 km · 24:58“ „Neue Bestzeit“

#### Scenario: Strecke nicht verfügbar
- **GIVEN** eine Einheit mit Strecke auf einem zweiten Gerät ohne Netz
- **WHEN** der Nutzer das Detail öffnet
- **THEN** zeigt es Splits und Kennzahlen und statt der Karte „Strecke ohne Verbindung nicht verfügbar“

### Requirement: Route in Apple Health

Der automatische Export MUST eine Einheit mit Strecke als Outdoor-Workout mit `HKWorkoutRoute`, Distanz, Energie und Puls sichern und beim Ersetzen die Route der alten Version mit entfernen. Ohne Freigabe für Routen MUST er ohne Route sichern und „In Apple Health gesichert (ohne Strecke)“ zeigen. Fehlt die Strecke auf dem Gerät und ist nicht abrufbar, MUST er es erneut versuchen und 7 Tage nach Ende ohne Route sichern.

#### Scenario: Lauf mit Route
- **GIVEN** „Trainings automatisch sichern“ an und alle Freigaben
- **WHEN** der Nutzer einen Lauf mit Strecke beendet
- **THEN** hat Apple Health das Workout mit Route, und das Detail zeigt „In Apple Health gesichert (mit Strecke)“

#### Scenario: Erneuter Export
- **GIVEN** ein exportierter Lauf mit Route
- **WHEN** der Nutzer die Energie ändert
- **THEN** ersetzt der Export Workout und Route, ohne eine Dublette zu hinterlassen

#### Scenario: Route nicht freigegeben
- **GIVEN** Workouts sind freigegeben, Routen nicht
- **WHEN** ein Lauf mit Strecke exportiert wird
- **THEN** sichert die App das Workout ohne Route und zeigt „In Apple Health gesichert (ohne Strecke)“
