# Tasks

## 1. Grundlagen (Vertrag, Fixture, Sportarten)

- [x] 1.1 Pigeon: `PlatformGpsTrackStatus`, GPS-Methoden, `speakCardioAnnouncement`, Streckenfelder in `PlatformCardioExport`, `routeSaved` in `PlatformWorkoutExportResult`, `HealthWorkoutKind.hiking`; neu erzeugen und formatieren; Prüfung `dart format --set-exit-if-changed lib test pigeons`, `flutter analyze`, CI-Job Pigeon-Abgleich
- [x] 1.2 `CardioActivityType` um `hiking` und `outdoorCycling` mit `supportsGps`/`isCycling` erweitern, MET-Tabelle in `energy_calculator.dart` und `contracts/fixtures/energy-calculator.json` (Fall Wandern moderat); Prüfung Dart-Tests `test/domain` (Enum, Energie-Fixture)
- [x] 1.3 `lib/domain/models/cardio/gps_track.dart` (Segmente, Distanz, Höhe, Splits, Bestzeiten, Live-Tempo, Ausdünnen, Routenzusammenfassung) mit `contracts/fixtures/gps-track.json`; Prüfung Dart-Fixture-Test aller Fälle, Randfälle (Pause zwischen Punkten, fehlende Höhe, Grenzen genau auf 1.000 m, Strecke < 1 km, ohne Puls)

## 2. Server

- [x] 2.1 `CardioActivityTypes`, `EnergyActivityKinds`, `ActivitySuggestions`, MCP-Beschreibungen, `CalculatedTargetPlanner`, `TrainingWriteSupport` um die zwei Arten erweitern; Prüfung bestehende Tests der Listen und Energie-Fixture-Test in C#
- [x] 2.2 `CardioSession` und Sync-Vertrag um `trackRecorded`, Höhe, Splits und Bestzeiten erweitern, Validierung (Splits, Bestzeiten, Distanz unveränderlich, Behalten ohne Feld), Protokoll 17; Prüfung Unit-Tests der Validierung und Integrationstests Sync (Speichern, Ablehnen, Behalten, `upgrade_required` für Protokoll 16)
- [x] 2.3 Entität `CardioTrack`, Migration `AddCardioTracks`, `PUT`/`GET /api/v1/cardio-sessions/{id}/track`, Löschen mit der Einheit, Löschdienst, Datenexport `cardioTracks`; Prüfung Integrationstests mit zwei Nutzern (204, 204 gleich, 409 `track_immutable`, 404 fremd/unbekannt, 400 ungültig), `AccountDeletionCoverageTests`, Export-Test, OpenAPI erzeugt
- [x] 2.4 Server-Ausdünnen und Routenzusammenfassung nach `gps-track.json`; Prüfung C#-Fixture-Test
- [x] 2.5 MCP: `get_cardio_session` (Felder, `isPersonalBest`, `routeSummary`, `includeTrack`), `list_cardio_sessions` (`hasTrack`, `elevationGainM`), Beschreibungen, Guidance, Skill `fitness-data-principles`; Prüfung `ConnectorFlowTests.CardioTrack.cs` mit zwei Nutzern, Skill-Test
- [x] 2.6 Strava: Sportarten `Hike`/`Ride`, TCX mit `Position`, `AltitudeMeters`, Streckendistanz, Warten bis 7 Tage auf die Strecke; Prüfung `StravaActivityContentTests` (Reihenfolge nach XSD, Segmente) und Export-Processor-Test (wartet, nach 7 Tagen ohne GPS)
- [x] 2.7 Nach dem Merge von #833: `update_cardio_session` lehnt eine Distanzänderung einer Einheit mit Strecke vor der Bestätigung ab, ihr Ergebnis enthält wie `get_cardio_session` Bestzeiten und `routeSummary`; Prüfung `ConnectorFlowTests.CardioTrack.cs`

## 3. iOS nativ

- [x] 3.1 `GpsTrackRecorder.swift` (Filter, Pause, Puffer-Datei, Neustart, Aufräumen nach 48 h) samt Anbindung in `GainerMobilePlatform`, `speakCardioAnnouncement`; XCTest für Filter, Pause, Puffer und Neustart; Prüfung `swiftc -parse` und zeilenweises Review, CI-Jobs „iOS Simulator build“ und „iOS Simulator XCTest“
- [x] 3.2 Platform View `gainer/track-map` (`MKMapView`, Live-Linie, Detail mit `MKGradientPolylineRenderer`, Marken, Methodenkanal); Prüfung `swiftc -parse`, zeilenweises Review, CI-Job „iOS Simulator build“
- [x] 3.3 Health-Export mit Route (`HKWorkoutRouteBuilder`), `routeSaved`, Löschen der alten Route, `workoutRoute` in `GainerHealthTypes`, `.hiking`/`.cycling` outdoor; Health-Import `.hiking`; Uhrzuordnung; XCTest für Sportartzuordnung und Route-Metadaten; CI-Jobs „iOS Simulator build“ und „iOS Simulator XCTest“
- [x] 3.4 `Info.plist` (Standorttext, `location`, Health-Text), Runner-`PrivacyInfo.xcprivacy` (Genauer Standort), neue Dateien in `project.pbxproj`; Prüfung `python3 scripts/check_ios_sources.py`, Plist-Test

## 4. App: Daten und Ablauf

- [x] 4.1 `CardioSession` um Streckenfelder (JSON, `copyWith`), Sync-Protokoll 17; Prüfung Modell-Tests (Rundreise, alter Stand ohne Felder)
- [x] 4.2 Lokale Tabelle `cardio_tracks` (Drift-Schema +1), Speichern mit der Einheit in einer Transaktion, Löschen mit der Einheit, Upload-Warteschlange mit Backoff nach bestätigtem Push, Abruf per `GET`; Prüfung Repository- und Upload-Tests (Neustart, 409, Netzfehler, fremde 404)
- [x] 4.3 `GpsTrackPlatform`-Adapter, Controller: Start mit Strecke, Berechtigung, Polling auch im Hintergrund, Pause/Fortsetzen an den Recorder, Auto-Pause, Kilometeransage, Uhrdistanz aus GPS, Beenden mit Ausdünnen und Werten, Neustart; Prüfung Controller-Tests (Start, Pause ohne Punkte, Auto-Pause 8 s/3 s, Pause von Hand bleibt, Ansage einmal je km, Neustart, ohne Punkte ohne Strecke, Uhr zeigt GPS-Distanz)
- [x] 4.4 Health-Exporter mit Strecke (laden, abrufen, 7-Tage-Regel, `routeSaved`), Health-Import `hiking`/`OutdoorCycling`; Prüfung Exporter- und Import-Tests
- [x] 4.5 Einstellungen: `autoPauseEnabled`, Abschnitt „Draußen“, Fußnote Kilometeransage, gemerkter Schalter je Sportart; Prüfung Einstellungs-Widget-Test

## 5. App: Ansichten

- [x] 5.1 Start-Sheet mit „Strecke aufzeichnen“ und Berechtigungshinweis, „Gerät“ mit den zwei Arten; Prüfung Widget-Tests (Zeile nur bei GPS-Arten, gemerkt je Sportart, abgelehnt/ungenau mit „Einstellungen öffnen“ und „Ohne Strecke starten“), Goldens
- [x] 5.2 Live-Seiten „Werte“ und „Karte“, GPS-Zustand, Auto-Pause-Anzeige, Uhrwerte bei Strecke; Prüfung Widget-Tests (Werte, Rad km/h, ohne Netz Linie und Hinweis, Auto-Pause, VoiceOver, Textgröße 1,0/1,3/2,0 ohne Überlauf), Goldens
- [x] 5.3 `GainerTrackMap` (Platform View mit Flutter-Zeichnung als Ersatz), Detail mit Kennzahlen, Karte, Splits, Höhenprofil, Bestzeiten, Vollbild, „nicht verfügbar“, Distanz gesperrt; Prüfung Widget-Tests und Goldens (Lauf, Rad, ohne Strecke, große Schrift)

## 6. Datenschutz und Abschluss

- [x] 6.1 Datenschutzerklärung in `deploy/Caddyfile` (Standort, Strecken, Apple Karten, Strava mit Strecke); Prüfung Edge-Test der Datenschutzseite
- [x] 6.2 `graphify update .`, `python3 scripts/check_dart_cognitive_complexity.py`, `flutter analyze`, betroffene Dart-Ordner, betroffene C#-Testklassen; Prüfung Befehle grün
- [x] 6.3 Review Runde 1: Sync-Codec sendet `trackRecorded`, Höhe, Splits und Bestzeiten; Start ohne Standortfreigabe merkt „aus“ nicht; `400` beendet den Upload als `rejected`; erster Punkt nach einer Pause ohne Sprungprüfung; kein Leserecht für Routen; Höhe und Bestzeiten nur mit `trackRecorded`; Prüfung `cardio_sync_codec_test`, `cardio_start_sheet_track_test`, `cardio_track_repository_test`, `GpsTrackRecorderTests`, `OutdoorHealthExportTests`, `CardioSessionTrackValidationTests`, `OutdoorCardioSyncTests`

## Workflow follow-up

- Nachweis nach Merge (TestFlight, manuell): Lauf von 3 km mit gesperrtem Bildschirm, Pause und Flugmodus; danach App-Store-Datenschutzangaben „Genauer Standort“.
