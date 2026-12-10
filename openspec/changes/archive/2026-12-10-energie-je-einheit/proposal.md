# Proposal

## Why

Gainer kennt für eine Trainingseinheit heute keine Energie. Nur bei Cardio gibt es von Hand eingetragene oder aus Apple Health übernommene kcal ohne Herkunft; Krafttrainings landen in Apple Health als „Andere“ ohne Energie. Der Nutzer möchte für jede Einheit eine aktive Energie mit nachvollziehbarer Methode, auch ohne Pulsmesser, gespeichert, synchronisiert, in App und MCP sichtbar und als aktive Energie in Apple Health, ohne Energie doppelt zu zählen (#820).

## What Changes

- Krafttraining und Cardio tragen `energyKcal` (aktive Energie über dem Grundumsatz, 0–20 000 kcal), `energyMethod` (`manual`, `watch`, `imported`, `power`, `heartRate`, `speed`, `met`; null = keine Energie) und `energyAlgorithm` (`unit-energy-v1` bei Schätzungen).
- Eine gemeinsame Regel `UnitEnergy` in App (Dart) und Server (`Gainer.Core`) schätzt nach Vorrang `power` (ACSM-Beinergometrie, Rad 50–200 W) → `heartRate` (Keytel 2005, nur Cardio, ≥ 80 % Pulsabdeckung) → `speed` (ACSM Gehen/Laufen) → `met` (Compendium, Kraft 3,5 MET, Cardio moderat), immer netto wie „Netto-Energie des Sports“; `manual`, `watch` und `imported` haben Vorrang und bleiben unverändert. Beide prüft die Fixture `contracts/fixtures/unit-energy.json`.
- Die App rechnet beim Speichern und nach Änderungen einer Einheit, solange die Methode eine Schätzung ist; im Cardio-Detail setzt eine Eingabe „von Hand“, Leeren stellt die Schätzung wieder her. Ohne Körpergewicht gibt es keine Schätzung und den Hinweis „Gewicht fehlt für die Schätzung“.
- Anzeige: Live-Kachel „Energie ≈ … kcal“ mit Pulsquelle im Cardio, Herkunft der Energie im Cardio-Detail, Unterzeile „≈ … kcal aktiv“ und Erklärung bei `met` in der Krafttraining-Zusammenfassung.
- MCP: `get_workout`, `list_workouts`, `get_workout_summary` liefern Energie und Methode; `get_cardio_session` und `list_cardio_sessions` zusätzlich die Methode; `log_workout` und `update_workout` schätzen serverseitig.
- Apple Health: Krafttrainings als `traditionalStrengthTraining` mit Gesamtenergie; eine eigene Energieprobe (und bei Cardio Distanzprobe) schreibt das iPhone nur, wenn weder die Methode `watch` ist noch Apple-Watch-Proben im Zeitraum liegen.
- **BREAKING (Sync):** `Workout` und `CardioSession` verlangen das nächste freie Sync-Protokoll (15); ältere Apps erhalten `upgrade_required`. Die Migration setzt die Methode vorhandener Cardio-Energie (`imported` bei Quelle `healthKit`, sonst `manual`).
- Datenschutzerklärung und MCP-Skills nennen die Energie je Einheit.

## Capabilities

### New Capabilities

Keine.

### Modified Capabilities

- `training-session`: Energie je Einheit (Vertrag, Vorrang, Methoden) und Anzeige in der Krafttraining-Zusammenfassung.
- `cardio`: Live-Kachel, Herkunft im Detail, Eingabe von Hand, Energie- und Distanzprobe nur ohne Uhrabdeckung.
- `body-tracking`: Krafttrainings mit Gesamtenergie, Aktivitätstyp und eigener Energieprobe nur ohne Uhrabdeckung.
- `nutrition-targets`: die Netto-Regel gilt gemeinsam für die Energie je Einheit; Ziele bleiben unberührt.
- `ai-connector`: Energie und Methode in den Trainings- und Cardio-Tools, Schätzung in `log_workout`/`update_workout`.
- `offline-sync`: Energie je Einheit in Protokoll 15.

## Impact

- **Server:** `Workout`, `CardioSession` (Felder, CHECK), Migration mit Methoden-Backfill, `WorkoutValues`/`CardioSessionValues` und Snapshots, Validierung, Handler, neue Fachregel `UnitEnergy` in Core, `SyncProtocol`/`SyncResourceProtocol` (15), MCP-Records und Beschreibungen, Schätzung für `log_workout`/`update_workout` aus Profil und Check-in-Gewicht, OpenAPI.
- **App:** `UnitEnergy` (Domain), `Workout`/`CardioSession` mit Energiefeldern, Personenangaben aus Profil und Check-ins, `CardioRepository` und `TrainingLogRepository` rechnen beim Speichern, Sync-Codec, Protokollkonstante, Cardio-Live, Cardio-Detail, Krafttraining-Zusammenfassung, Health-Export (Pigeon, `NativeHealthKit.swift`).
- **Datenschutz:** `deploy/Caddyfile` (`/datenschutz`). Privacy-Manifeste unverändert: Runner deklariert Health und Fitness bereits, keine neue Kategorie, kein Tracking, keine Required-Reason-API; Watch und Widget sind nicht betroffen.
- **MCP-Skills:** `fitness-data-principles/SKILL.md`, `nutrition-energy-macros/references/adherence-and-safety.md`; `GainerMcpGuidance.Instructions` unverändert.
- **Security:** Energie und die genutzten Profilangaben gehören zum eigenen Konto; Lesen und Schreiben bleiben über Nutzerisolation und `IUserContext` gebunden; keine Werte in Logs.
- **Non-Goals:** Live-Messwerte der Uhr und Methode `watch` liefern (#831), Anzeige auf der Uhr (#821), Tagesbudget (#819), GPS (#823), Rückrechnung älterer Einheiten, Eingabe von Hand für Krafttraining, Satzdichte-Modell, Statistik-Tools.
- **Deploy-Reihenfolge:** Backend vor TestFlight.
