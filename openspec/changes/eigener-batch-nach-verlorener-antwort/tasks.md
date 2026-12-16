# Tasks

## 1. Regressionstests

- [x] 1.1 In `apps/mobile/test/data/sync/sync_reliability_test.dart` Gruppe „lost response to an own mutation“: eigene Löschung eines Trainings (Test 1), eigene Löschung von `training-schedule` (Test 2), „Erneut senden“ bei `user-profile` mit fremdem Feld (Test 3); ohne Fix rot (1 Konflikt bzw. Status `pending`)
- [x] 1.2 Gegenprobe (Test 4): fremder Batch über wartender Löschung bleibt Konflikt `server_deleted_local_pending`; mit und ohne Fix grün

## 2. Umsetzung

- [x] 2.1 `_waitingRows` mit `exceptMutationId`; `_applyTombstone` und `_applyUpsert` lesen bei eigenem Batch die wartenden Zeilen ohne die Ursprungszeile (Tests 1.1 grün, `flutter test test/data/sync/` grün)

## 3. Modell

- [x] 3.1 `Sync.tla`: `PullTomb` angleichen, Ausnahmen in `NoSpuriousConflict` und `ConvergedWhenCaughtUp` entfernen, `…Strict`-Fassungen, Marke `kd` und Ursache `own_tombstone` streichen
- [x] 3.2 Alle fünf `.cfg` mit `OwnTombstoneIsOwn = TRUE` und `OwnBatchAdoptsServer = TRUE`
- [x] 3.3 `scripts/check_tla.sh`: Befund-Läufe entfernen, Gegenproben `eigener-tombstone` und `eigener-batch` ergänzen; Lauf endet mit Exit 0 (lokal oder Job `formal` der CI)
- [x] 3.4 `formal/sync/README.md`: „Keine offenen Befunde“, Schalter in „Gegenproben“, Zahlen der Tabelle „Läufe“ aus dem neuen Lauf, Satz zu den Befund-Schaltern angepasst

## 4. Prüfungen

- [x] 4.1 `flutter analyze`, `dart format --set-exit-if-changed lib test`, Komplexitätsprüfung für geänderte Dateien
- [x] 4.2 `openspec validate eigener-batch-nach-verlorener-antwort --strict`
