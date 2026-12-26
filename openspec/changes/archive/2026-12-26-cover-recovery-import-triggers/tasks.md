# Tasks

## 1. Testlücken schließen

- [x] 1.1 In `health_activity_importer_test.dart` vor dem Zählen der Abrufe `await importer.run();` ergänzen. Prüfung: Der Test ist rot, wenn in `HealthActivityImporter._onAuthorization` die Bedingung `authorization.lastRequestAsked` fehlt, und grün mit unverändertem Produktcode.
- [x] 1.2 In `day_hint_view_model_test.dart` nach „gleiche Eingaben rechnen nicht neu, geänderte schon“ einen Test ergänzen, der `source.recoveryDays` ändert und eine neu gerechnete Analyse erwartet. Prüfung: Der Test ist rot, wenn `_AnalysisKey` die Erholungswerte nicht vergleicht, und grün mit unverändertem Produktcode.

## 2. Kommentar ergänzen

- [x] 2.1 Im Doc-Kommentar zu `SyncProtocol.CurrentVersion` je einen Satz zu den Protokollen 21, 23 und 24 ergänzen. Prüfung: `git grep -n "Protocol 2[134] " -- src/Gainer.Contracts/Sync/SyncContracts.cs` liefert drei Zeilen; `dotnet build src/Gainer.Contracts` und die Formatprüfung sind grün.

## 3. Prüfungen

- [x] 3.1 Beide Testdateien unter `TZ=Europe/Berlin`, `flutter analyze` und `dart format` sind grün, ebenso `openspec validate cover-recovery-import-triggers --strict`.
