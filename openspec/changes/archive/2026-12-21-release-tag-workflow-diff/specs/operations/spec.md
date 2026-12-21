## ADDED Requirements

### Requirement: Release-Tag bei abweichenden Workflow-Dateien
Lehnt GitHub das Anlegen des Tags in `publish` mit 403 oder 404 ab, SHALL `release_guard.py` scheitern und als Ursache die Abweichung der SHA unter `.github/workflows/` vom Default-Branch nennen, samt Weg über einen Tag mit Betreiber-Token und erneutem Lauf nur von `publish`. `validate` SHALL bei dieser Abweichung warnen, ohne abzubrechen. Skill `release` und `deploy/RUNBOOK.md` SHALL den Weg nennen; der Skill legt den Tag nur für die zugestimmte Version und SHA an.

#### Scenario: Ziel-SHA weicht unter .github/workflows/ von main ab
- **GIVEN** die Ziel-SHA unterscheidet sich unter `.github/workflows/` von `main`, Deploy und Upload waren erfolgreich
- **WHEN** `validate` und danach `publish` laufen
- **THEN** warnt `validate` und läuft weiter, `publish` scheitert mit der Meldung zu Ursache und Weg, ohne das Draft zu ändern
- **AND** nach dem Tag mit Betreiber-Token auf der zugestimmten SHA übernimmt der erneute Lauf von `publish` den Tag und veröffentlicht das Release

#### Scenario: Keine Abweichung
- **GIVEN** die Ziel-SHA hat unter `.github/workflows/` denselben Stand wie `main`
- **WHEN** `validate` und `publish` laufen
- **THEN** erscheint keine Warnung, und `publish` legt den Tag an und veröffentlicht wie bisher

#### Scenario: Anderer API-Fehler beim Anlegen des Tags
- **GIVEN** `POST git/refs` scheitert mit einem Serverfehler wie 502
- **WHEN** `publish` läuft
- **THEN** scheitert der Guard mit der allgemeinen API-Meldung ohne den Hinweis auf Workflow-Dateien

#### Scenario: Tag zeigt auf eine andere SHA
- **GIVEN** der Tag `vX.Y.Z` existiert bereits und zeigt nicht auf die zugestimmte SHA
- **WHEN** der Agent dem Skill `release` folgt
- **THEN** hält er an, ohne den Tag zu ändern oder neu anzulegen
