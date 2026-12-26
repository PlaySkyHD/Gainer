# Tasks

## 1. Test von der Uhrzeit lösen

- [x] 1.1 In `ShareLinksCardioTests.OwnerSharesOwnRunWithTheHiddenRouteAndNobodyElseCan` die feste Uhr einsetzen und den Wert von `createdAtUtc` vor der Textsuche ersetzen. Prüfung: Das Testprojekt baut, `git diff` zeigt keine geänderte oder entfernte `Assert.DoesNotContain`-Zeile, und der CI-Job „Backend build and test“ führt den Test gegen Postgres aus.

## 2. Abschluss

- [x] 2.1 Das Nachspiel am JSON aus CI-Lauf 51956733315 findet mit der Ersetzung keinen Treffer im Original und jede eingebaute Koordinate. Prüfung: Skript aus dem Prüfplan von Issue #1278.
- [x] 2.2 `tools/openspec/openspec.sh validate ignore-creation-time-in-coordinate-check --strict` meldet keinen Befund.
