# Proposal

## Why

Nach einem Training zeigt die Zusammenfassung den besten Satz je Übung, aber nicht, ob es besser oder schwächer lief als beim letzten Mal. Mehrere Rekorde derselben Übung füllen mehrere fast gleiche Zeilen. Den Vorschlag für das nächste Training sieht der Nutzer erst in der Trainingsanalyse oder im nächsten Training (#1149).

## What Changes

- Je Übung vergleicht die Zusammenfassung den besten Satz mit dem letzten Training, in dem die Übung vorkam. App und Server rechnen gleich (gemeinsame Fixture).
- Die Karte „Im Vergleich zum letzten Mal“ ersetzt die Tabelle „Übung / Bester Satz“.
- Rekorde stehen je Übung in einer Karte statt je Art in einer Zeile.
- Die Karte „NÄCHSTES MAL“ nennt die Empfehlung der vorhandenen Trainingsanalyse.
- `get_workout_summary` liefert Vorwert, Änderung und Richtung je Übung; der MCP-Skill nennt sie.

Non-Goals: Vergleich ganzer Trainings oder desselben Plans, Diagramme, neue Empfehlungsregeln, geteilte Seiten, Trainingsdetails im Tagebuch, Ausblick über MCP.

Security-Auswirkungen: keine. Der Vergleich nutzt die bestehende Abfrage mit Nutzerfilter; gleiche Daten, gleicher Empfänger, keine Speicherung. Datenschutzseite und Privacy-Manifeste sind nicht betroffen. Breaking Changes: keine, neue MCP-Felder sind optional.

## Capabilities

### New Capabilities

Keine.

### Modified Capabilities

- `training-session`: neue Anforderung „Vergleich und Ausblick in der Zusammenfassung“.
- `training-statistics`: neue Anforderung „Vergleich mit dem letzten Mal“.
- `ai-connector`: neue Anforderung „Vergleich in der Trainingszusammenfassung“.

## Impact

`training_statistics.dart`, `workout_summary_screen.dart`, `workout_screen.dart`, `TrainingStatistics.cs`, `GainerTrainingTools.cs`, `contracts/fixtures/training-statistics.json`, Skill `fitness-data-principles`.
