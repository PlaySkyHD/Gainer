## ADDED Requirements

### Requirement: Job-Log für die XCTest-Fehlerprüfung
pr-delivery SHALL das Log des Jobs „iOS Simulator XCTest“ für die Prüfung auf Testfehler nach Ende des ganzen Laufs mit `gh run view --repo <repo> --job <job-id> --log` in eine Datei holen, nicht mit `gh api` auf `/logs`, das Antworten mit Terminal-Steuerzeichen ablehnt. Nur Exit 0 mit nicht leerer Datei SHALL als gelesenes Log gelten.

#### Scenario: Log mit Farbcodes
- **GIVEN** ein am Job-Limit abgebrochener Job „iOS Simulator XCTest“ in einem abgeschlossenen Lauf, dessen Log Farbcodes enthält
- **WHEN** pr-delivery das Log für die Prüfung auf Testfehler holt
- **THEN** endet der Abruf mit Exit 0 und einer nicht leeren Datei, und die Prüfung zählt die Testfehler darin

#### Scenario: Log nicht abrufbar
- **GIVEN** der Abruf endet mit Exit ungleich 0 oder die Datei ist leer
- **WHEN** pr-delivery den Abbruch einordnet
- **THEN** gilt das Ergebnis als unbekannt, und pr-delivery diagnostiziert den Testschritt, statt den Lauf als Infrastrukturfehler neu zu starten
