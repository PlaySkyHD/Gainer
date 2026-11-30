# Proposal

## Why

Der Basiskatalog hat 103 Übungen. Viele gängige Varianten fehlen, und Nutzer legen sie als eigene Übungen an, oft ohne passende Muskeln. Damit landen sie in der Übungsauswahl in der falschen Region oder unter „Ohne Muskelzuordnung“. Das MIT-lizenzierte exercises-dataset enthält 1.324 Übungen mit Zielmuskel, Hilfsmuskeln und Equipment.

## What Changes

- Der Katalog übernimmt alle Kraft- und Körpergewichtsübungen des Datasets (Stand `7455efae41b330c265e7cd4b78dfa848e7ce5ebd`), ohne Medien: 1.073 neue Einträge, 83 entsprechen bestehenden Basisübungen. 106 Dehn-, Mobilitäts- und reine Cardio-Einträge bekommen später einen eigenen Katalog und fehlen hier. 62 Duplikate fallen weg: dieselbe Übung aus anderer Kameraperspektive oder als „v. 2“ mit demselben Namen und Equipment, und Varianten, deren deutscher Name sich nur durch Satzzeichen, Equipment oder „Variante N“ von einem anderen Eintrag mit gleichem Equipment unterscheidet.
- Jede neue Übung hat einen deutschen Namen mit Equipment in Klammern, eine eigene kurze deutsche Anleitung, Equipment, Übungstyp, Körpergewichtsanteil und Haupt- und Hilfsmuskeln aus der festen Muskelliste. Die Dataset-Muskeln sind grob (z. B. „delts“, „upper back“) und werden je Übung auf den richtigen Muskel abgebildet, damit die Region aus den Hauptmuskeln stimmt.
- Dataset-Übungen, die einer bestehenden Basisübung entsprechen, ersetzen sie nicht: Die bestehende Übung behält ID, Namen, Anleitung und Werte.
- Neue IDs sind UUIDv5 aus dem URL-Namensraum und `https://github.com/hasaneyldrm/exercises-dataset#<id>`.
- Katalogversion `2026.12.1`, Migration `ImportExerciseDataset` fügt die neuen Einträge per `HasData` ein. `EXERCISE-CATALOG-NOTICE.md` dokumentiert Quelle, Revision, Lizenz und Prüfentscheidung.

## Capabilities

### New Capabilities

Keine.

### Modified Capabilities

- `ai-connector`: englische Übungssuche mit englischem Namen in der Antwort.
- `exercise-catalog`: Anforderung „Deutscher Basiskatalog“ um die Übernahme aus dem Dataset ergänzt.

## Impact

Geändert: `exercise-catalog.v3.json`, `EXERCISE-CATALOG-NOTICE.md`, neue Migration und Modell-Snapshot, `ExerciseCatalogSnapshotTests`; `ExerciseCatalogSyncPersistenceTests` und `ConnectorFlowTests` suchen gezielt nach ihren Testübungen, weil der Katalog jetzt 1.176 Einträge hat. Eigene Übungen stehen in der Katalogsuche (auch MCP `search_exercises`) und bei gleicher Punktzahl in den Alternativen vor Katalogübungen, sonst verdrängt der große Katalog sie. Die App liest den Katalog neu, wenn er sich zwischen zwei Seiten ändert (bis zu drei Versuche). Bei der Namensauflösung (`ExerciseNameResolver`) gewinnt die eigene Übung, wenn sie exakt so heißt wie eine Katalogübung; mehrdeutige Kandidaten nennen eigene Übungen zuerst. Geändert dafür: `ExerciseCatalogQueries`, `ExerciseAlternatives.Rank`, `ExerciseNameResolver`, `exercise_alternatives.dart`, `contracts/fixtures/exercise-alternatives.json`, `api_exercise_catalog_provider.dart`.

Jede Basisübung erhält zusätzlich `englishName`. App, API und MCP suchen wortweise in beiden Namen und akzeptieren ein optionales Plural-s. Das optionale Antwortfeld erweitert den OpenAPI-Vertrag; es gibt keinen neuen Endpunkt und keine Änderung am Sync-Protokoll. Die App lädt den Katalog wie bisher seitenweise (100 je Seite) und übernimmt ihn beim nächsten Laden.
