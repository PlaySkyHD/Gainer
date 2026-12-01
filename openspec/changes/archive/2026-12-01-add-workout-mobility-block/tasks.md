# Tasks

## 1. Backend

- [x] 1.1 Entität `WorkoutMobilityEntry`, `WorkoutMobilityEntryValues`, optionales Feld in `WorkoutValues`, Feld im `WorkoutSnapshot`, Validierung (5–1.800 s, höchstens 50, eindeutige IDs). Prüfung: Unit-Tests der Validierung.
- [x] 1.2 `AppDbContext`, Migration `AddWorkoutMobilityEntries`, `dotnet format`. Prüfung: Migration läuft im Integrationstest.
- [x] 1.3 `WorkoutMutationHandler` (null unverändert, leere Liste löscht, Liste ersetzt, Löschen zuerst gespeichert, Katalog-Referenz geprüft, Löschen des Trainings), Snapshots in Verlauf und Übungs-Zusammenführung. Prüfung: Integrationstests gegen PostgreSQL inkl. Payload ohne Feld und Umordnen mit gleichen IDs.
- [x] 1.4 Kennzahlen unberührt. Prüfung: Test, dass Mobilitätseinträge Statistik und Muskelvolumen nicht ändern; bestehende Volumen-, PR- und Alternativen-Tests grün.
- [x] 1.5 MCP `get_workout` mit Einträgen (Name, Dauer, je Seite, Gesamtdauer), Skill-Hinweis. Prüfung: `ConnectorFlowTests` mit zwei Nutzern.

## 2. App

- [x] 2.1 Modell `MobilityEntry`, `Workout.mobilityEntries`, Codec, Dreiwege-Merge. Prüfung: Modell-, Codec- und Merge-Tests.
- [x] 2.2 Karte „Dehnen & Mobilität“ mit Auswahl-Sheet, Stepper, „je Seite“, Wischen zum Löschen. Prüfung: Widget-Test, Textgröße 2 und knapp unter der Stapel-Schwelle.
- [x] 2.3 Timer mit zwei Phasen bei „je Seite“. Prüfung: Test der Phasen.
- [x] 2.4 Anzeige in Detail und Tagebuch. Prüfung: Widget-Test „Dehnen & Mobilität · 6 Übungen · 7 min“; Muskelvolumen-Test ohne Wirkung.

## 3. Spec

- [x] 3.1 `openspec validate add-workout-mobility-block --strict`, im selben PR archivieren, danach `openspec validate --specs --strict`.
