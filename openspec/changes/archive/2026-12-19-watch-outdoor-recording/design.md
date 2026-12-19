# Design

## Context

Motivation: siehe proposal.md. Ausführliches Refinement mit Belegen: Issue #845.

- Die Watch-App (`apps/mobile/ios/GainerWatch/`) startet heute nur Sitzungen, die das iPhone über `HKHealthStore.startWatchApp` anstößt; `WatchWorkoutManager` misst und verwirft das Workout; `WatchPhoneLink` empfängt den iPhone-Zustand und sendet Live-Nachrichten.
- Das iPhone filtert GPS-Orte in `GpsTrackFilter` (`Runner/native/GpsTrackRecorder.swift`, reines Foundation) und bildet die fertige Einheit in `CardioSessionController._finishedSession` (Dart): `CardioBucketer`, `GpsTrackThinning`, `GpsTrackAnalysis`, `saveFinished`, danach Health-Export über `onSessionFinished`.
- WatchConnectivity: `transferFile` stellt im Hintergrund zu, auch wenn nur eine Seite aktiv ist; der Empfänger muss die Datei in `session(_:didReceive:)` synchron verschieben. `transferUserInfo` stellt in Reihenfolge zu. Simulator unterstützt beides nicht.
- Swift für Uhr und iPhone baut nur die CI (macOS); lokal `swiftc -parse` und `scripts/check_shared_swift.sh` für Foundation-Dateien in `ios/Shared/`.

## Goals / Non-Goals

**Goals:**
- Eine auf der Uhr aufgezeichnete Einheit ist auf dem iPhone nicht von einer iPhone-Aufzeichnung zu unterscheiden (gleiche Session-Bildung, gleicher Filter).
- Keine Einheit geht durch Übertragung, Neustart oder Akku verloren; keine entsteht doppelt.

**Non-Goals:**
- Kein Server-, Sync- oder Datenmodellwechsel; kein neuer `source`-Wert.
- Keine Live-Übertragung der Uhraufzeichnung ans iPhone.

## Decisions

### 1. Aufzeichnung auf der Uhr als eigene Klasse neben `WatchWorkoutManager`

`WatchOutdoorRecorder` (`GainerWatch/WatchOutdoorRecorder.swift`) besitzt `HKWorkoutSession` (draußen, Sportart der Wahl), `HKLiveWorkoutBuilder` und `CLLocationManager` (`allowsBackgroundLocationUpdates` nur während der Aufzeichnung, `requestWhenInUseAuthorization`). Er pausiert die Sitzung (`pause()`/`resume()`), damit die Energie der Pause nicht zählt, und verwirft am Ende das Workout. `WatchWorkoutManager` bleibt für iPhone-Einheiten zuständig und startet nicht, solange der Recorder läuft (watchOS führt nur eine Workout-Sitzung).

*Alternative:* `WatchWorkoutManager` erweitern. Verworfen: Er ist an die Session-ID des iPhones, Spiegelung und Zählregel gebunden; zwei Betriebsarten in einer Klasse machen beide fehleranfällig.

### 2. Geteilte reine Swift-Typen in `ios/Shared/`

- `GpsTrackFilter.swift`: `GpsFix`, `GpsTrackPoint`, `GpsTrackFilter` aus `GpsTrackRecorder.swift` verschoben (unverändert); `GpsFix.init(location:)` bleibt in `GpsTrackRecorder.swift` und als eigene Erweiterung in der Watch-App.
- `GainerWatchRecording.swift`: Codable-Datei der Aufzeichnung (Schema 1) mit Strecke als Spalten wie `GpsTrack.toJson`, Pulsproben `[offsetMs, bpm]`, Pausen in Sekunden ab Start, Energie- und Distanzsumme, `checkpointAtMs`; dazu reine Logik: Punkt aufnehmen (über den Filter), Pause/Fortsetzen, aktive Dauer, Abschluss nach Absturz, Live-Werte (Distanz, Tempo der letzten 200 m, km/h der letzten 10 s, Ø, GPS-Zustand) mit den Konstanten aus `GpsLiveTempo` und „GPS-Zustand live“.
- Beide stehen in `scripts/check_shared_swift.sh` und werden unter Linux typgeprüft und getestet.

*Alternative:* Live-Werte nur grob (Summe der Distanz). Verworfen: Die Anzeige soll den iPhone-Werten entsprechen.

### 3. Speicher und Übergabe über Dateien

- Uhr: `Application Support/gainer-watch-recordings/<id>.json`, atomar alle 10 s und bei jedem Zustandswechsel. Eine Datei ohne `endedAtMs` ohne laufende Sitzung schließt die App beim Start mit `checkpointAtMs` ab (unter 60 s aktiv: verwerfen).
- Grenzen wie das iPhone sie prüft: Jede Sicherung setzt `checkpointAtMs`; das Ende kappt Pausen darauf, liegt in einer Pause beim Pausenbeginn und höchstens 24 h nach dem Start; ab 200 Pausen gibt es kein „Pause“. Eine kurze Einheit bleibt bis „Speichern“ offen und wird nach einem Neustart verworfen.
- Übergabe: `WCSession.transferFile(url, metadata: ["gainer.watch.recording": id])` für jede beendete Datei, die nicht in `outstandingFileTransfers` steht; Auslöser Ende, Aktivierung, Erreichbarkeit, Rückkehr der App. Bestätigung: `transferUserInfo(["gainer.watch.ack": id])` vom iPhone; die Uhr löscht dann die Datei.
- iPhone: `session(_:didReceive file:)` prüft die ID (UUID) und verschiebt synchron nach `Application Support/gainer-watch-inbox/<id>.json`; danach `watchRecordingsAvailable` an Dart. `takeWatchRecordings` liest alle Eingangsdateien als JSON-Strings; `confirmWatchRecording(id)` löscht die Datei und sendet die Bestätigung.

*Alternative:* `transferUserInfo` mit eingebetteten Daten. Verworfen: Größenlimits und keine Datei-Semantik; `sendMessage` braucht Erreichbarkeit.

### 4. Gemeinsame Session-Bildung in Dart

`CardioFinish.build(draft, endedAt, points:, fallbackSensorName:)` (`lib/domain/models/cardio/cardio_finish.dart`) übernimmt den Körper von `_finishedSession`; der Controller übergibt seine Recorder-Punkte. Der Import baut aus der Datei einen `CardioDraft` (Sportart, Start, Pausen, `sensorName` „Apple Watch“, `WatchMetrics` mit Energie und Distanz der Uhr), faltet die Pulsproben mit `CardioBucketer.fold` und ruft dieselbe Funktion. So gelten Bucketing, Ausdünnung, Analyse und Energieherkunft unverändert.

### 5. Import in Dart

`WatchRecordingImporter` (`lib/data/repositories/cardio/`) läuft im Konto-Scope beim Start, bei `AppLifecycleListener.onResume` und nach dem Rückruf, serialisiert über einen gemeinsamen laufenden Future. Je Datei: `WatchRecording.tryParse` (Schema 1, GPS-Sportart, Ende nach Start, ≤ 24 h, gültige Pausen, Spalten gleich lang); bekannt → nur bestätigen. Bekannt heißt wie beim Health-Import: Einheit vorhanden (auch gelöscht), Tombstone oder Metadatum `watch-recording:imported:<id>`; das Metadatum fängt eine vor dem Sync gelöschte Einheit, deren Zeile schon fehlt; sonst `saveFinished(session, track:)`, `onSessionFinished` wie beim Controller, dann bestätigen. Unlesbare Dateien bleiben. Neue Plattformschnittstelle `WatchRecordingPlatform` statt Erweiterung von `WatchPlatform`, damit vorhandene Fakes unverändert bleiben; `PigeonWatchPlatform` setzt beide um, und der Konto-Scope erzeugt den Importer nur, wenn die Uhr-Plattform sie anbietet (kein weiterer Konstruktorparameter über der Baseline von S107).

### 6. Datenschutz und Manifest

Watch-`Info.plist`: Standorttext, `UIBackgroundModes` `location`. Watch-Manifest: `NSPrivacyCollectedDataTypePreciseLocation`. Keine `UserDefaults`, keine Dateizeitstempel (keine Required-Reason-APIs). Keine Koordinaten oder Inhalte in Logs.

## Risks / Trade-offs

- [Hintergrund-Standort auf watchOS stoppt bei abgedunkelter Uhr (Forenberichte)] → `UIBackgroundModes` `location` plus `allowsBackgroundLocationUpdates` während der aktiven Workout-Sitzung; Gerätetest als Nachweis nach Merge.
- [Übertragung nur auf echten Geräten prüfbar] → Logik in testbaren reinen Typen; Swift-Tests für Eingang und Bestätigung; Gerätetest nach Merge.
- [Ältere iPhone-App ohne Empfang] → Datei bleibt auf der Uhr und wird erneut gesendet, bis eine aktuelle App bestätigt.
- [Konto beim Import] → Import in das angemeldete Konto; ohne Anmeldung wartet der Eingang.

## Migration Plan

Keine Datenmigration. Rollback: Die alte Watch-App ignoriert vorhandene Aufzeichnungsdateien; der iPhone-Eingang bleibt ohne Leser liegen.
