# Tasks

## 1. Regeln in Core und App (Fixture)

- [x] 1.1 Fixture `contracts/fixtures/training-analysis.json`: `sleepMinutes` je Check-in, `algorithmVersion` und `sleepMinutes` an der Empfehlung, „Kreuzheben ermüdet“ auf 120 kg und −11,11 %, neue Fälle Schlafbremse 340/360/361 min, Check-in ohne Schlaf (Schlaf nur am Vortag) und IncreaseReps bei 300 min; Deload knapp unter einer Stufe (136 kg → 122,4 → 120 kg, −11,76 %); ohne Check-in decken die bestehenden Fälle ab; Dokumentation von Rundung und Bremse im Kopf der Fixture. Prüfung: Fixture-Tests 1.2 und 1.3
- [x] 1.2 C#: Deload-Abrundung, `WithSleepBrake`, `SleepMinutes`, `AlgorithmVersion`, Text der Bremse; `TrainingAnalysisFixtureTests` liest Schlaf und prüft die neuen Felder. Prüfung: `dotnet test tests/Gainer.UnitTests --filter TrainingAnalysisFixtureTests|ExerciseContextFixtureTests`
- [x] 1.3 Dart: dieselben Regeln in `training_analysis.dart` (Schlaf aus den Check-ins von `today`), `algorithmVersion`, `sleepMinutes`; Fixture-Test erweitert. Prüfung: `flutter test test/domain/training/training_analysis_fixture_test.dart`
- [x] 1.4 Server-Abfrage lädt den Schlaf des Check-ins von `today` und wendet die Bremse für Analyse und Übungskontext an. Prüfung: Integrationstest in `TrainingAnalysisQueries`-Tests oder MCP-Test 4.1

## 2. Einstellungen und Sync

- [x] 2.1 Core: `TrainingRestSettings` mit `SuggestionsAsPreviousValues`/`ShowSuggestionHint` (Doc-Kommentar: Trainingsvorgaben), Change mit `bool?`, Validierung zählt beide, Snapshot mit beiden; Sync-Payload liest optionale bool; Handler wendet sie an; EF-Konfiguration und Migration mit Default true. Prüfung: Unit-Tests der Payload/Validierung und Integrationstests „nur Pausen ändern lässt Schalter“, „Schalter ändern“, „Defaults ohne Zeile“
- [x] 2.2 App: `TrainingRestSettings`-Modell, Feld-Enum mit bool-Feldern, `fromJson`/`toJson`, Snapshot-Normalisierung, Merge und Repository-`save` mit beiden Schaltern; Felder fehlen im Snapshot → true. Prüfung: `flutter test test/data/repositories/timer test/data/repositories/sync` (betroffene Dateien)

## 3. Live-Training

- [x] 3.1 Domäne: Platzhalter-Überlagerung (`suggestedPlaceholders`) und Hinweistext (Wert, Begründung, VoiceOver-Label) als reine Funktionen. Prüfung: `test/domain/training/training_suggestion_test.dart` (AK 5–7, Deload ohne Wdh., Reiz wechseln, lb, VoiceOver-Text)
- [x] 3.2 View-Model: Check-ins laden, Analyse je Verlauf/Starttag zwischenspeichern, Empfehlung je Übung, Schalter aus `ActiveWorkoutController.restSettings` beobachten und speichern, `applyPreviousValues` übernimmt den Platzhalter. Prüfung: View-Model-/Widget-Tests in 3.4
- [x] 3.3 UI: Hinweiszeile in `workout_block_card.dart` (über Aufwärmhinweis, nicht tippbar, Umbruch, ein Semantics-Element), `SetRow` mit getrenntem `placeholder`, Schalter im Trainingsmenü mit Untertitel und bedingtem Hinweis-Schalter; Composition übergibt die Quelle. Prüfung: Widget-Tests 3.4
- [x] 3.4 Widget-Tests für AK 5–10 und 12 (Vorschlag, Back-off, Satzlabel, Beenden mit Vorwerten, Schalter aus, nur Hinweis aus, Schlafbremse, Menü, Umbruch bei großer Schrift, VoiceOver; Reiz wechseln und lb in 3.1) sowie Anpassung bestehender Trainings-Tests. Prüfung: `flutter test` der betroffenen Dateien in `test/ui/training`
- [x] 3.5 Uhr und Pausenleiste: „Satz erledigt“ der Uhr übernimmt die Werte vom letzten Mal, die sie zeigt (`applyPreviousValues(lastTime: true)` über `WorkoutScreenLink` und das kurzlebige View-Model); „Als Nächstes“ zeigt die angezeigten Platzhalter. Prüfung: `test/data/services/native/watch_session_coordinator_test.dart` (mit Vorschlag), `test/ui/training/training_suggestion_test.dart` („Als Nächstes“), beide ohne Fix rot

## 4. MCP

- [x] 4.1 `get_training_analysis` liefert `AlgorithmVersion` und `SleepMinutes`, Beschreibung nennt Abrundung und Schlafbremse; `get_training_rest_settings`/`set_training_rest_settings` mit beiden Schaltern und Beschreibungen; `GainerMcpGuidance.Instructions` ergänzt. Prüfung: bestehende MCP-Tests erweitert, `ConnectorFlowTests` mit zwei Nutzern für Lesen und Schreiben der Schalter, `ConnectorFlowTests.Parity` grün
- [x] 4.2 MCP-Skills: `training-progression-recovery/SKILL.md` (Deload abgerundet, Beispiel kurze Nächte), `references/progression-and-periodization.md`, `references/recovery-and-deload.md`, `fitness-data-principles/SKILL.md` (Schalter). Prüfung: `ConnectorFlowTests` (Skills lesbar, Tool-Namen gültig)

## 5. Abschluss

- [x] 5.1 OpenAPI-Vertrag `contracts/openapi/Gainer.Api.json` neu erzeugt, `dotnet format --verify-no-changes`, `flutter analyze`, `dart format --set-exit-if-changed lib test`, `python3 scripts/check_dart_cognitive_complexity.py`, `openspec validate trainingsvorschlag-vorwert --strict`

## Workflow follow-up

- Archivieren mit `openspec archive trainingsvorschlag-vorwert -y`, danach `openspec validate --specs --strict`.
