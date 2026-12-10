## Why

Wer draußen läuft, geht, wandert oder Rad fährt, zeichnet das heute mit einer anderen App auf. Gainer bekommt solche Einheiten nur über den Health-Import, ohne Strecke, Splits und Höhe; klappt der Import nicht, fehlt die Einheit. Issue #823 (Entwurf vom Nutzer am 2026-12-10 bestätigt) lässt Gainer Outdoor-Einheiten selbst per GPS am iPhone aufzeichnen und auswerten.

## What Changes

- Neue Sportarten `Hiking` („Wandern“) und `OutdoorCycling` („Rad draußen“), beide ohne Leistung und nicht stationär, an allen Stellen der Sportartenliste (App, Server, Energie, Health, Uhr, Strava, MCP, Bedarfsrechner).
- GPS-Aufzeichnung am iPhone für `Running`, `Walking`, `Hiking`, `OutdoorCycling`: Schalter „Strecke aufzeichnen“ im Start-Sheet (Standard an, je Sportart gemerkt), Standortfreigabe „Beim Verwenden“, Aufzeichnung im Hintergrund nur während der Einheit, Pausen, Auto-Pause (Einstellung, Standard aus), Neustart der App ohne Punktverlust.
- Live-Ansicht mit zwei Seiten „Werte“ (Distanz, Tempo aktuell und Ø, GPS-Zustand, letzter Kilometer) und „Karte“ (MapKit, ohne Netz Linie und Hinweis); Kilometeransage bei eingeschalteten Sprachansagen; die Uhr zeigt die GPS-Distanz.
- Reine Dart-Funktionen für Distanz, Höhe, Splits, Bestzeiten, Live-Tempo und Ausdünnen mit gemeinsamer Fixture `contracts/fixtures/gps-track.json`.
- Sync: neue optionale Felder der Einheit (`trackRecorded`, `elevationGainM`, `elevationLossM`, `splits`, `bestEfforts`) mit Plausibilitätsprüfung; die GPS-Distanz ist nicht von Hand änderbar. **BREAKING** für alte App-Versionen: Das Sync-Protokoll steigt auf die beim Merge nächste freie Nummer, ältere Apps bekommen `upgrade_required`.
- Strecke als eigene Server-Tabelle `cardio_tracks` mit `PUT`/`GET /api/v1/cardio-sessions/{id}/track`, eigener Upload-Warteschlange in der App, Abruf auf anderen Geräten, Löschung mit der Einheit und dem Konto, Datenexport `cardioTracks`.
- Detail mit interaktiver MapKit-Karte (nach Tempo gefärbt, Kilometermarken), Splits, Höhenprofil, Bestzeiten.
- Export nach Apple Health mit `HKWorkoutRoute` (über `HKWorkoutRouteBuilder`), nach Strava mit Position und Höhe je Trackpoint; Import der neuen Arten aus Apple Health ohne Strecke.
- MCP: `get_cardio_session` liefert Splits, Höhe, Bestzeiten mit `isPersonalBest`, Zusammenfassung der Strecke und mit `includeTrack: true` höchstens 1.000 vereinfachte Punkte; `list_cardio_sessions` liefert `hasTrack` und `elevationGainM`; Guidance und Skill ziehen mit.
- Datenschutz: Datenschutzerklärung (Standort, Apple Karten, Strava mit Strecke), Runner-`PrivacyInfo.xcprivacy` (Genauer Standort), `Info.plist` (Standorttext, Hintergrundmodus `location`, Health-Text).

## Capabilities

### New Capabilities

Keine.

### Modified Capabilities

- `cardio`: Sportarten, Start-Sheet mit Schalter, GPS-Aufzeichnung, Standortberechtigung, Auto-Pause, Live-Seiten, Kilometeransage, Uhrdistanz, Strecke speichern und abrufen, Splits, Höhe und Bestzeiten, Detail, Health-Export mit Route und Import der neuen Arten.
- `strava-export`: Sportart der neuen Arten und Upload mit GPS.
- `nutrition-targets`: MET-Werte für `Hiking` und `OutdoorCycling`.
- `ai-connector`: Felder von `get_cardio_session` und `list_cardio_sessions`, `includeTrack`.
- `account-access`: Löschung und Export decken Strecken ab.
- `ios-app`: Datenschutzseite (Standort), Privacy Manifest und `Info.plist`.
- `offline-sync`: neue Protokollversion für die Felder der Einheit.

## Impact

- App: `cardio_session.dart`, neues `gps_track.dart`, Cardio-Controller, Start-Sheet, Live- und Detailansicht, Einstellungen, Repository und lokale Datenbank (Strecken und Upload-Warteschlange), Health-Import und -Export, Energie, Uhrzustand, Sync-Protokoll, Pigeon-Schnittstelle.
- iOS nativ: neuer `GpsTrackRecorder`, Karten-Platform-View `GainerTrackMap`, `NativeHealthKit` (Route), `NativeHealthActivity` (Wandern), `NativeWatchConnectivity`, `GainerHealthTypes`, `Info.plist`, `PrivacyInfo.xcprivacy`.
- Server: `CardioSession` samt Validierung, neue Entität `CardioTrack` mit Migration, Track-Endpunkte, Löschdienst, Datenexport, MCP-Tools, Strava-TCX, Energie- und Aktivitätslisten, `SyncContracts.CurrentVersion`.
- Fixtures `contracts/fixtures/gps-track.json` und `energy-calculator.json`, OpenAPI `contracts/openapi/Gainer.Api.json`.
- Datenschutzerklärung in `deploy/Caddyfile`.
