# Design: Cardio-Einheiten pausieren und fortsetzen

## Context

Siehe proposal.md und Issue #789 (Ist-Analyse auf `fabda06e`, Basis `ba705542` ohne relevante Abweichung). Die Zeit einer Cardio-Einheit stammt heute überall aus Start und Ende: Controller (`elapsed = clock − startedAtUtc`), Bucketer, Analyse in Dart und C#, Live Activity (`Text(timerInterval: startedAt...)`), Uhr (`startedAtMs`), Health-Export (`duration: end − start`), MCP und alle Nutzer der Dauer in App und Server.

## Goals / Non-Goals

**Goals:** Ein Pausenzustand auf iPhone und Uhr, der über App-Kill hinweg hält; aktive Dauer als einzige angezeigte Dauer; identische Kennzahlen in App und Server.

**Non-Goals:** siehe proposal.md. Strava bleibt bei Ende minus Start.

## Decisions

### Datenmodell `pauses`

Liste `{ startOffsetSeconds, endOffsetSeconds }` relativ zu `startedAtUtc` in ganzen Sekunden, wie die Phasen. Server: Spalte `Pauses` als jsonb, nullable; `CardioSessionValues.Pauses` ist `IReadOnlyList<CardioPauseValues>?`. `null` im Request behält gespeicherte Pausen (Muster wie `Source`), `[]` löscht sie. Verworfen: Pausen als absolute Zeitstempel (doppelt zu Start/Ende, Zeitzonenfehler) und eine eigene Tabelle (keine Abfragen über Pausen nötig).

Validierung: aufsteigend, ohne Überlappung (`start ≥ vorheriges end`), `0 < start < end ≤ Ende − Start`, höchstens 200, aktive Dauer > 0. `MaximumDurationHours` und Pulsreihenlänge bleiben auf Uhrzeit bezogen, denn der Puls läuft in der Pause weiter.

### Aktive Dauer und Pausen-Buckets

`activeDuration = (Ende − Start) − Σ(end − start)`. Ein Bucket `i` ist pausiert, wenn `i × interval ∈ [start, end)` einer Pause. Für Phasen wird der aktive Offset `i × interval − Σ(beendete Pausen mit end ≤ i × interval)` genutzt. Ø, Max und Zone zählen nur nicht pausierte Buckets mit Signal. Dieselbe Regel steht als Fixture-Regel in `cardio-analysis.json` und wird von Dart und C# geprüft. `CardioSession.duration` (Dart) und alle serverseitigen Nutzer verwenden eine gemeinsame Hilfsfunktion je Sprache, damit keine Stelle Ende minus Start rechnet.

### Entwurf und Controller

`CardioDraft` bekommt `pauses` (abgeschlossene Pausen) und `pausedAtUtc` (offene Pause). Pause/Fortsetzen speichern den Entwurf sofort. `elapsed = (pausedAtUtc ?? clock) − Start − Σ Pausen`. Pause und Fortsetzen laufen über dieselbe serialisierte Kette wie Beenden (kein Doppelstart) und sind in Erholung und nach dem Beenden wirkungslos. RR-Werte werden in der Pause verworfen, weil die RR-Liste keine Zeitstempel hat. Beenden in der Pause: Ende = `pausedAtUtc`, offene Pause verworfen, Pulsreihe auf Ende − Start gekürzt, keine Erholung.

### Nativ (Pigeon, Alarm, Ansagen, Live Activity)

`PlatformCardioMonitoringConfig` bekommt `pausedSeconds` (Summe abgeschlossener Pausen) und `pausedAtUtcEpochMilliseconds` (optional). Pause/Fortsetzen rufen `updateMonitoring`. Daraus berechnet der native Monitor die aktive Zeit; `CardioZoneAlarm` meldet in der Pause nichts und setzt beim Fortsetzen die Karenz neu, `CardioVoiceSchedule` zählt aktive Minuten und sagt „Pausiert.“/„Weiter.“ nur bei eingeschalteten Ansagen. Der `ContentState` bekommt `timerStart` (Start + Σ Pausen) und `pausedElapsedSeconds`; das Widget zeigt laufend `Text(timerInterval: timerStart...)`, pausiert statischen Text „Pausiert“. Die Pulsmessung läuft weiter. Verworfen: Pause erst im Widget berechnen (Widget hat keine Uhrzeit-Updates ohne ContentState-Änderung).

### Watch

`GainerWatchState` bekommt `pausedAtMs` (optional) und `pausedSeconds`; Befehle `pause` und `resume` mit Session-ID. Das iPhone ist Quelle des Zustands und verwirft unpassende Befehle wie bei `end`. Die `HKWorkoutSession` der Uhr wird nicht pausiert, damit der Puls weiterläuft; ihr Workout wird ohnehin verworfen. Ohne erreichbares iPhone sind die Tasten deaktiviert.

### Apple Health

Der Export nutzt `HKWorkout(activityType:start:end:workoutEvents:totalEnergyBurned:totalDistance:metadata:)` mit `.pause`/`.resume`-Events; laut Apple-Doku berechnet diese Variante die Dauer aus der aktiven Zeit. Ohne Pausen bleibt der bisherige Aufbau. Identifier, Version und Dedupe bleiben gleich; die Pausen fließen in den Inhalts-Hash des Ledgers, sodass eine geänderte Pausenliste neu exportiert wird, ein identischer Inhalt nicht.

### MCP

`list_cardio_sessions`: `DurationMinutes` aktiv (kaufmännisch gerundet wie bisher), neu `PausedMinutes`. `get_cardio_session`: `ActiveDurationSeconds` aktiv, neu `PausedSeconds` und `Pauses`. Daten kommen aus derselben nutzergebundenen Abfrage; keine neue Zugriffsstelle.

## Risks / Trade-offs

- [Alte App-Versionen zeigen Ende minus Start] → hingenommen (Issue-Entscheidung); Server und neue App rechnen korrekt.
- [Deprecated `HKWorkout`-Initialisierer] → gleicher Status wie die heute genutzte Variante; Umstellung auf `HKWorkoutBuilder` bleibt möglich, ohne Identifier zu ändern.
- [Swift-Code ist lokal nicht baubar] → Tests in `RunnerTests`/`WatchTests`, Beleg über die PR-CI.
- [Uhrzeitsprünge während einer Pause] → Pausen werden aus der injizierten Uhr gemessen und auf ganze Sekunden abgerundet; negative Pausen werden verworfen.

## Migration Plan

EF-Migration fügt die nullable jsonb-Spalte `Pauses` hinzu; bestehende Zeilen bleiben `null` (= keine Pausen). Rollback: Spalte entfernen, Daten ohne Pausen bleiben gültig.
