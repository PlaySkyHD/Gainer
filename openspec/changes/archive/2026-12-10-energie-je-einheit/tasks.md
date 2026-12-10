# Tasks

## 1. Gemeinsame Regel

- [x] 1.1 Fixture `contracts/fixtures/unit-energy.json` mit jeder Methode, Vorrang, Rückfällen, Grenzwerten (50/200 W, 50/100/134 m/min, genau 80 % Pulsabdeckung, Netto 0), Pausen, fehlendem Profil, Gewicht oder Dauer, Deckel 20 000 und Rundung; Präzision und Rundungsreihenfolge dokumentiert.
- [x] 1.2 `UnitEnergy` in `Gainer.Core` (Keytel, ACSM und Compendium mit Quellen kommentiert); Unit-Test gegen die Fixture.
- [x] 1.3 `UnitEnergy` in der Dart-Domain; Test gegen dieselbe Fixture.

## 2. Server: Modell, Validierung, Sync

- [x] 2.1 `Workout` und `CardioSession` um `EnergyKcal`/`EnergyMethod`/`EnergyAlgorithm`, EF-Konfiguration mit CHECK, Migration mit Methoden-Backfill; Migrationstest für den Backfill.
- [x] 2.2 `WorkoutValues`/`CardioSessionValues` und Snapshots, Validierung (Bereich, Methodenliste, Methode ohne Energie, Energie ohne Methode, Algorithmus nur bei Schätzungen), Handler; Integrationstests für Speichern, Abrufen, Ablehnen und Nutzerisolation.
- [x] 2.3 Protokoll 15 (`SyncProtocol`, `SyncResourceProtocol`, `Workout` und `CardioSession` Minimum 15), MCP-Schreibzugriff auf Trainings ab 15; `SyncContractTests` und `upgrade_required` für Protokoll 14; OpenAPI neu erzeugen.

## 3. MCP

- [x] 3.1 `get_workout`, `list_workouts`, `get_workout_summary`, `get_cardio_session`, `list_cardio_sessions` liefern Energie und Methode; Beschreibungen ergänzt; `ConnectorFlowTests` mit zwei Nutzern.
- [x] 3.2 `WorkoutEnergy` (Profil, Check-in-Gewicht am lokalen Starttag) für `log_workout` und `update_workout`; Tests für Schätzung, Neurechnen mit neuem Gewicht und ohne Gewicht.
- [x] 3.3 Skills `fitness-data-principles` und `nutrition-energy-macros/references/adherence-and-safety.md` angepasst; Skill-Tests grün.

## 4. App: Domain, Speichern, Sync

- [x] 4.1 `Workout` und `CardioSession` mit Energiefeldern (JSON, `copyWith`, Gleichheit) und Sync-Codec; Modell- und Codec-Tests.
- [x] 4.2 `nativeSyncProtocolVersion` 15 mit Protokolltests.
- [x] 4.3 `UnitEnergyPeople` (Profil, Alter am Tag, Check-in-Gewicht am oder vor dem lokalen Starttag) und Einbau in `CardioRepository.saveFinished`/`updateDetails` (Eingabe von Hand, Leeren, Neurechnen) und `TrainingLogRepository.saveWorkout` für beendete Trainings; Repository-Tests.
- [x] 4.4 Health-Import setzt `imported` bei vorhandener Energie; Test.

## 5. App: Anzeige

- [x] 5.1 Live-Kachel „Energie ≈ N kcal“ mit Fußnote im Cardio bei Pulsschätzung, stehen bleibend in der Pause; Controller- und Widget-Tests (mit und ohne Gurt, Textgröße 1,0/1,3/2,0).
- [x] 5.2 Cardio-Detail mit „≈“, Herkunft und „Gewicht fehlt für die Schätzung“; Bearbeiten übergibt die Energie nur bei geändertem Feld; Widget-Tests.
- [x] 5.3 Krafttraining-Zusammenfassung mit Unterzeile, Erklärung bei `met`, Hinweis ohne Gewicht und VoiceOver; Widget-Tests bei Textgröße 1,0/1,3/2,0 und Golden.

## 6. Apple Health

- [x] 6.1 Pigeon: `PlatformCompletedWorkoutExport` mit `energyKcal`/`energyMethod`, `PlatformCardioExport` mit `energyMethod`; Dart und Swift neu generiert; Ports, Exporter und Cardio-Inhaltshash mit Methode; Dart-Tests.
- [x] 6.2 `NativeHealthKit`: Krafttraining als `traditionalStrengthTraining` mit Gesamtenergie, eigene Energieprobe und Cardio-Distanzprobe nur ohne `watch` und ohne Apple-Watch-Proben (`watchSamplesExist` mit `.anyAppleWatch`); XCTest mit gefälschtem Store für beide Pfade; Build und XCTest belegt die macOS-CI.

## 7. Abschluss

- [x] 7.1 Datenschutzerklärung in `deploy/Caddyfile` angepasst.
- [x] 7.2 Lokale Prüfungen: betroffene `dotnet test`-Filter, `flutter analyze`, betroffene Flutter-Tests, `dart format`, Komplexitätscheck, `python3 scripts/check_ios_sources.py`, `graphify update .`.

## Workflow follow-up

- openspec-verify-change, gainer-review, Archiv und `openspec validate --specs --strict`, code-review (nur Claude), PR.
- Nachweis nach Merge (TestFlight und Gerätetest) übernimmt der Orchestrator nach dem Release.
