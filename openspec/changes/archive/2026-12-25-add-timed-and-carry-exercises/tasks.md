## 1. Server: Daten, Katalog und Sync

- [x] 1.1 Übungstypen mit Messart, Satzfelder, Validierung, Migration und Katalog (`ExerciseCatalogDomainTests`, `TimedSetSyncTests`)
- [x] 1.2 Protokollversion für Trainings und eigene Übungen, Katalog für ältere Apps (`SyncContractTests`, `TimedSetSyncTests` mit zwei Nutzern)

## 2. Kennzahlen in App und Server

- [x] 2.1 Kennzahlen, Rekorde, Vergleich mit Fixture `training-statistics.json`
- [x] 2.2 Vorwerte je Messart mit Fixture `previous-values.json`
- [x] 2.3 Analyse und Sätze je Muskel mit Fixtures `training-analysis.json` und `muscle-volume.json`
- [x] 2.4 Differenzieller Vergleich Dart gegen C# mit festem Seed

## 3. App

- [x] 3.1 Modell, Codec, Zusammenführen, Vollständigkeit, Wiederholen (`workout_rules_test.dart`, Merge-Test)
- [x] 3.2 Satzzeile mit „Sek.“ und „Meter“, große Schrift, VoiceOver (`set_row`-Widget-Tests, Golden)
- [x] 3.3 Stoppuhr mit Ziel und Pausenende (Controller- und Widget-Test, Golden)
- [x] 3.4 Übungseditor, „Als Nächstes“, Live-Aktivität, fertige Übung, Statistik, Zusammenfassung, Wochenrückblick

## 4. Uhr

- [x] 4.1 Pigeon-Vertrag, Swift-Übertragung und `GainerWatchSetDraft` (Dart-Tests; Build und XCTest im CI-Job `ios-simulator`)

## 5. Weitere Ausgaben

- [x] 5.1 MCP-Tools und Skills (`ConnectorFlowTests` mit zwei Nutzern)
- [x] 5.2 Teilen-Seite und Strava-Text (`ShareWorkoutSnapshotsTests`, `StravaActivityContentTests`)
- [x] 5.3 Mobile-Regel zur Satzvollständigkeit (`git grep -n 'isSetRecorded' -- .agents/instructions/mobile.instructions.md`)
