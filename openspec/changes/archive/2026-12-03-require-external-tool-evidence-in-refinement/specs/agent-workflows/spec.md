## ADDED Requirements

### Requirement: Beleg für erwartetes Fremdwerkzeug-Verhalten im Refinement
Hängt ein erwartetes Ergebnis oder Akzeptanzkriterium vom Verhalten eines Fremdwerkzeugs ab, etwa restic, pg_restore oder Docker Compose, SHALL das Refinement es mit einem kurzen Lauf in einem Container (Befehl, Version, Ausgabe) oder mit der zitierten Doku-Stelle samt Version belegen. Das gilt für jedes Issue, nicht nur für Bugs. Fehlt der Beleg, SHALL der Delivery-Preflight `blocked-needs-refinement` liefern, ohne selbst nachzustellen.

#### Scenario: Akzeptanzkriterium aus angenommener Werkzeugsemantik
- **GIVEN** ein Issue erwartet nach zwei Backups genau einen Snapshot und leitet das nur aus der angenommenen Semantik von `restic forget` ab
- **WHEN** das Refinement das Kriterium festschreibt
- **THEN** führt es vorher einen kurzen Lauf in einem Container aus oder zitiert die Doku-Stelle mit Version und hält Befehl, Version und Ausgabe beziehungsweise die Fundstelle im Issue fest

#### Scenario: Preflight ohne Beleg
- **GIVEN** ein Issue enthält ein vom Fremdwerkzeug abhängiges Akzeptanzkriterium ohne Lauf- oder Doku-Beleg
- **WHEN** der Delivery-Preflight die Bereitschaft prüft
- **THEN** liefert er `blocked-needs-refinement` mit dem fehlenden Beleg als Lücke
