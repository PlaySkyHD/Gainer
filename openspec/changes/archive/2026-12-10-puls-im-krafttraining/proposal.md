# Proposal

## Why

Im Krafttraining zeigt Gainer den Puls nur live im Kopf des Trainingsscreens und speichert nichts (#788). Nach dem Training lässt sich deshalb weder die Belastung je Satz noch die Erholung in den Pausen auswerten, weder in der App noch über den KI-Assistenten oder in Apple Health (#804).

## What Changes

- Läuft ein Krafttraining mit gewählter Pulsquelle (Apple Watch oder Gurt) und eingeschaltetem neuen Schalter „Puls im Krafttraining aufzeichnen“ (Cardio-Einstellungen, Abschnitt „Puls“, Standard an, Gerätezustand des Kontos), zeichnet das iPhone den Puls über das ganze Training als 5-s-Reihe auf, auch in Pausen und im Hintergrund, und speichert sie beim Beenden mit dem Namen der Quelle am Training. Ausschalten während des Trainings verwirft die laufende Reihe.
- Jeder Satz merkt sich den Zeitpunkt, zu dem er im aktiven Training erfasst wurde (`completedAtUtc`), auch beim Abhaken auf der Uhr und unabhängig vom Schalter; Zurücknehmen leert ihn.
- Aus Reihe und Satzzeiten leiten App und Server gleich (gemeinsame Fixture) Ø/Max-Puls, je Satz Start-, Spitzenpuls, Anstieg und Erholung nach 60 s sowie Mittelwerte je Übung ab.
- Die Trainingsansicht eines beendeten Trainings zeigt einen Abschnitt „Puls“ (Kurve mit Satzmarken und Übungsbalken, Ø/Max/Ø-Erholung, Quelle), je Übung eine Kurzzeile und je Satz die Pulsangabe; ohne Daten fehlt alles davon.
- Die Live-Anzeige im Kopf richtet sich bei der Uhr nach dem Verbindungsstatus statt nach einer festen 10-s-Grenze; ein Gurtwert zählt weiter höchstens 10 s.
- `get_workout` und `get_workout_summary` liefern Reihe, Quelle, Kennzahlen und Satzwerte; MCP-Skills nennen sie.
- Der Apple-Health-Export eines Krafttrainings hängt Pulsproben an, außer die Gainer-Watch-App hat im Zeitraum schon Pulsproben geschrieben; neu ist dafür `watchSamplesExist(type:start:end:scope:)` im nativen HealthKit-Teil.
- **BREAKING (Sync):** Workout- und Satz-Payload erhalten neue Felder; `Workout` verlangt Sync-Protokoll 14 (13 hat #828 belegt). Ältere Apps erhalten `upgrade_required`.
- Datenschutzerklärung nennt die Herzfrequenz im Krafttraining.

## Capabilities

### New Capabilities

Keine.

### Modified Capabilities

- `training-session`: Puls im Trainingsscreen speichert künftig (mit Schalter), Satzzeit beim Abhaken auch von der Uhr, neue Anforderungen zur Auswertung je Satz und zum Schalter.
- `ai-connector`: Puls im Krafttraining in `get_workout` und `get_workout_summary`.
- `body-tracking`: Krafttrainings in Apple Health mit Pulsproben ohne Dopplung der Gainer-Watch-App-Proben.
- `offline-sync`: Trainings mit Puls verlangen Protokoll 14.

## Impact

- **Datenmodell/Server:** `Workout` (`SampleIntervalSeconds`, `HeartRateBpm`, `HeartRateSensorName`), `WorkoutSet` (`CompletedAtUtc`), Migration mit Prüfbedingung, `WorkoutValues`/`WorkoutSnapshot`, `WorkoutValidation`, `WorkoutMutationHandler`, `SyncResourceProtocol`/`SyncProtocol` (14), neue Fachberechnung `WorkoutHeartRate` in Core, Kontoexport über den Snapshot.
- **MCP:** `GainerMcpTools.GetWorkout`, `GainerTrainingTools.GetWorkoutSummary`, `update_workout` behält Reihe und Satzzeiten; Skills `fitness-data-principles` und `training-progression-recovery`.
- **App:** `Workout`/`LoggedSet`, Sync-Codec, Protokollkonstante, Pulsaufzeichnung im `ActiveWorkoutController`, gemeinsamer Bucketer mit Cardio, `CardioPreferences` und Cardio-Einstellungen, `WorkoutViewModel` (Satzzeit), Trainingsscreen, neues `WorkoutHeartRateChart` mit Satzmarken und Übungsbalken auf `CardioChartPainter`, Live-Puls, Health-Export (Pigeon, `NativeHealthKit.swift`).
- **Datenschutz:** `deploy/Caddyfile` (`/datenschutz`). Privacy-Manifeste unverändert (Health/Fitness bereits deklariert, keine neue Required-Reason-API, kein Tracking).
- **Security:** Pulsreihen sind Gesundheitsdaten des eigenen Kontos; Lesen und Schreiben bleiben über Nutzerisolation und `IUserContext` gebunden. Keine Werte in Logs.
- **Non-Goals:** Zonenzeiten, Energie aus dem Puls (#820), Puls-Trends über mehrere Trainings, Rohproben (1 s), serverseitiger Schalter, eine Taste „Satz starten“.
- **Phase:** private Kernjourney (Training).
- **Deploy-Reihenfolge:** Backend vor TestFlight.
