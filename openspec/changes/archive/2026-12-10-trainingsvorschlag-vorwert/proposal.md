# Proposal

## Why

Gainer berechnet je Übung schon eine Empfehlung für die nächste Einheit. Sie steht aber nur in der Trainingsanalyse und über MCP. Im laufenden Training sieht der Nutzer nur die Werte vom letzten Mal und kann die Empfehlung nicht übernehmen (#897, erster Schritt von #890). Außerdem rundet der Code den Deload zur nächsten Stufe, obwohl die Spec Abrunden verlangt. Die Regeln tragen keine Version.

## What Changes

- **Regeln (App und Server, Fixture):** Deload-Gewicht wird auf die Gewichtsstufe abgerundet (`floor` in Cent). Neue Schlafbremse: `IncreaseWeight` wird zu `KeepWeight` mit Gewicht und Wiederholungen des letzten Topsatzes, wenn der Check-in von `today` höchstens 360 min Schlaf nennt. Das Feld `SleepMinutes` nennt dann die Schlafdauer. Das Analyseergebnis trägt `AlgorithmVersion = "training-analysis-v2"`.
- **Live-Training (App):** Bei aktivem Schalter „Vorschläge als Vorwerte“ zeigen die Arbeitssätze mit dem Topgewicht der letzten Einheit und die Sätze ohne Vorwert den Vorschlag als Platzhalter. Abhaken und Satzlabel übernehmen ihn. Eine Hinweiszeile „Vorschlag: … · Begründung“ steht über den Sätzen und ist über einen eigenen Schalter abschaltbar. „Mit Vorwerten beenden“ trägt weiter die Werte vom letzten Mal ein. Die Fußzeile „zuletzt …“ bleibt.
- **Einstellungen und Sync:** `TrainingRestSettings` erhält `SuggestionsAsPreviousValues` und `ShowSuggestionHint` (Standard true, Migration mit Default true) als Teil-Update. Es gibt keinen Protokollsprung, weil die App nur geänderte Felder sendet und ältere Apps unbekannte Snapshot-Felder ignorieren.
- **MCP:** `get_training_analysis` liefert `AlgorithmVersion` und `SleepMinutes` und beschreibt Abrundung und Schlafbremse. `get_training_rest_settings` und `set_training_rest_settings` lesen bzw. schreiben beide Schalter. Guidance und MCP-Skills werden angepasst.
- Keine Breaking Changes: Die neuen Antwortfelder sind optional, die Sync-Nutzlast ist rückwärtskompatibel.

## Capabilities

### New Capabilities

Keine.

### Modified Capabilities

- `training-statistics`: Die Empfehlung je Übung erhält die Schlafbremse und die Algorithmusversion.
- `training-session`: Vorschlag als Vorwert, Platzhalterquelle, Übernahme über das Satzlabel und „Mit Vorwerten beenden“.
- `rest-timer`: Zwei synchronisierte Trainingsvorgaben im Konto neben den Pausenvorgaben.
- `ai-connector`: Trainingsanalyse über MCP, Pausenvorgaben lesen und ändern.

## Impact

- **Core/Infrastructure:** `TrainingAnalysis.cs` (Rundung, Bremse, Version, Schlafeingabe), `TrainingAnalysisQueries` (Schlaf des Check-ins von heute), `TrainingRestSettings` samt Change, Validierung, Snapshot, Sync-Payload und Handler, eine EF-Migration.
- **API/MCP:** `GainerAnalysisTools`, `GainerTrainingRestTools`, `GainerTrainingRestWriteTools`, `GainerMcpGuidance`, die Skills `training-progression-recovery` und `fitness-data-principles`, OpenAPI-Vertrag.
- **App:** `training_analysis.dart`, `training_rest_settings.dart` und Sync-Codec, `workout_view_model.dart`, `workout_block_card.dart`, `set_row.dart` (nur Platzhalterquelle), `workout_menu_sheet.dart`.
- **Fixture:** `contracts/fixtures/training-analysis.json`.
- **Sicherheit/Datenschutz:** Es gibt keine neue Datenkategorie und keinen neuen Empfänger. Schlaf wird schon erfasst, und die Auswertung läuft in der App und auf dem eigenen Server. Die Schalter sind Kontoeinstellungen und gelten nur für das eigene Konto (Nutzer aus der Sitzung).
- **Phase:** private Kernjourney (Training).
- **Non-Goals:** Satz- und RIR-Vorschläge, Zielwerte im Plan, Deload-Wochen, Speicherung von angenommen/verworfen, HRV/Ruhepuls (#887), Unsicherheitsangabe, Vorschläge auf der Watch und in der Live-Aktivität (die Uhr zeigt und übernimmt weiter die Werte vom letzten Mal), übrige Analysenregeln.
