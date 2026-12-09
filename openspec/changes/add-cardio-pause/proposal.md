# Proposal: Cardio-Einheiten pausieren und fortsetzen

## Why

Cardio-Einheiten lassen sich nicht pausieren. Unterbrechungen wie eine Ampel, Trinken oder die Toilette verfälschen Dauer, Durchschnittspuls und Zeit im Zielbereich. Bei der Apple-Watch-App (#788) wurde Pause bewusst weggelassen; Issue #789 holt sie für iPhone und Uhr nach. Die Dauer soll überall die aktive Zeit sein.

## What Changes

- Live-Ansicht: „Pause“ über „Beenden“, im Pausenzustand „Fortsetzen“ als Signaltaste, Hinweis „Pausiert · seit m:ss“ und stehende Dauer. Die laufende Karte zeigt „Cardio pausiert“.
- Neues optionales Feld `pauses` (Offsets in ganzen Sekunden relativ zum Start) an der Cardio-Einheit: App-Modell, Entwurf, Sync-Codec, Backend-Werte, Entity (jsonb) und EF-Migration. Validierung mit `validation_failed`. Ein Speichern ohne `pauses` behält die gespeicherten Pausen.
- Aktive Dauer = (Ende − Start) − Summe der Pausen. Sie ersetzt Ende minus Start in Tagebuch, Kalender, Detail, Heatmap, Wochenstatistik, Wochenrückschau, Fortschritt, Aktivitätsvorschlägen und MCP. Die gemeinsamen Fixtures bekommen je einen Pausenfall.
- Kennzahlen: Pausierte Buckets bleiben in der Pulsreihe (Kurve, grau hinterlegt und gestrichelt), zählen aber nicht in Ø, Max und Zeit im Ziel. Phasen-Offsets gelten in aktiver Zeit. RR-Werte nimmt der Controller in der Pause nicht auf.
- Beenden in der Pause: Ende = Pausenbeginn, keine Erholungsmessung. Kurz-Check und „Beenden von der Uhr“ rechnen mit aktiver Zeit.
- Nativ: Zonenalarm schweigt in der Pause, Aufwärmen, Phasen und Intervallansagen laufen in aktiver Zeit, Karenz beginnt nach dem Fortsetzen neu, Sprachansagen „Pausiert.“ und „Weiter.“. Live Activity zeigt „Pausiert“ mit stehender Dauer.
- Apple Watch: Vertrag mit `pausedAtMs` und `pausedSeconds`, neue Befehle `pause` und `resume`, Anzeige „Pausiert“, Pause/Fortsetzen über „Beenden“, deaktiviert ohne erreichbares iPhone.
- Apple-Health-Export mit `.pause`/`.resume`-Events; die Workout-Dauer ist die aktive Zeit, die Pausen fließen in den Ledger-Hash ein.
- MCP: `list_cardio_sessions` mit aktiver `DurationMinutes` und `PausedMinutes`, `get_cardio_session` mit aktiver `ActiveDurationSeconds`, `PausedSeconds` und `Pauses`. MCP-Skill `fitness-data-principles` nennt die aktive Dauer.

Keine Breaking Changes: Das Feld ist optional; alte Clients senden es nicht und behalten so gespeicherte Pausen. Alte App-Versionen zeigen weiter Ende minus Start an (hingenommen).

## Non-Goals

- Strava-Export (#809, nicht geplant): Das TCX bleibt bei der Gesamtzeit.
- Pausen nachträglich bearbeiten, Auto-Pause, automatisches Ende nach langer Pause.
- Pause im Krafttraining.
- Pausen für aus Apple Health importierte Einheiten.
- Pausieren der `HKWorkoutSession` auf der Uhr.

## Capabilities

### New Capabilities

Keine.

### Modified Capabilities

- `cardio`: Pause und Fortsetzen, aktive Dauer, Kennzahlen mit Pausen, Beenden in der Pause, Live-Funktionen in der Pause, Sync-Feld `pauses`, Live Activity, Uhr und Apple-Health-Export.
- `ai-connector`: Pausen und aktive Dauer in den Cardio-Tools.
- `week-review`: Cardio-Dauer und Cardiominuten als aktive Dauer.
- `training-statistics`: Heatmap und Cardio-Kennzahlen mit aktiver Dauer.
- `nutrition-targets`: Aktivitätsvorschläge mit aktiver Cardio-Dauer.

## Impact

- **App (Flutter)**: `CardioSession`, `CardioDraft`, `CardioBucketer`, `CardioAnalysis`, Sync-Codec, `CardioSessionController`, Live-Ansicht, laufende Karte, Detail und Pulskurve, Wochenstatistik, Heatmap, Wochenrückschau, Fortschritt, Kalender, Tagebuch, Aktivitätsvorschläge, Watch-Koordinator, Health-Exporter.
- **Pigeon/Nativ (iOS)**: `PlatformCardioMonitoringConfig`, `CardioZoneAlarm`, `CardioVoiceSchedule`, `NativeHeartRateMonitor`, Live-Activity-`ContentState` und Widget, `NativeHealthKit.exportCardioSession`.
- **Watch**: `GainerWatchState`, Watch-Befehle, `WatchCardioView`.
- **Backend**: `CardioSession`-Entity, `CardioSessionValues`, Validierung, EF-Migration (jsonb-Spalte), `CardioAnalysis`, `TrainingHeatmap`, `WeekReview`, `ActivitySuggestions`, MCP `GainerCardioTools`, MCP-Skill-Text.
- **Verträge**: `contracts/fixtures/cardio-analysis.json`, `week-review.json`, `training-heatmap.json`, `activity-suggestions.json`.
- **Security**: Keine neuen Endpunkte; Pausen sind Teil der eigenen Cardio-Daten und werden wie diese an den angemeldeten Nutzer gebunden. Keine neue Datenkategorie, Datenschutzerklärung und Privacy-Manifeste bleiben unverändert.
- Gehört zur privaten Kernjourney (Cardio-Training).
