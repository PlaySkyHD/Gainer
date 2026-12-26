## ADDED Requirements

### Requirement: CI und Sonar vor der dritten Review-Runde
Gibt es einen PR, SHALL die dritte `code-review`-Runde erst an einem Head ohne Konflikt, mit grüner CI und erledigten Sonar-Befunden starten. Eine erwartete, fehlende oder wegen eines roten Jobs übersprungene Sonar-Analyse SHALL als offen gelten. Bei Ursachen außerhalb des Diffs SHALL nach höchstens einem Rerun ein Blocker folgen, keine Runde. Ist nur „iOS Simulator XCTest“ auch im Rerun am Job-Limit ohne Testfehler rot, SHALL die Runde vor Merge-Freigabe oder Blocker starten.

#### Scenario: Shard rot, Sonar übersprungen, dritte Runde steht an
- **GIVEN** ein PR hatte zwei Review-Runden, am neuen Head ist ein Flutter-Shard rot, und „App analysis“ wurde deshalb übersprungen
- **WHEN** die dritte Runde ansteht
- **THEN** behebt der Workflow zuerst den Shard, wartet am neuen Head auf CI und Sonar, behebt deren Befunde und startet erst dann die dritte Runde

#### Scenario: Ursache außerhalb des Diffs
- **GIVEN** vor der dritten Runde liefert Sonar wegen einer Störung des Dienstes auch nach einem Rerun keine Analyse
- **WHEN** der Workflow über das weitere Vorgehen entscheidet
- **THEN** meldet er einen Blocker mit Run-URL und Meldung, startet die Runde nicht und wartet nicht weiter

#### Scenario: Nur XCTest am Job-Limit
- **GIVEN** vor der dritten Runde ist allein „iOS Simulator XCTest“ rot, auch im Rerun nur am Job-Limit ohne Testfehler
- **WHEN** die dritte Runde ansteht
- **THEN** startet sie an diesem Head, und die Merge-Freigabe oder der Blocker nach pr-delivery folgt erst nach ihrem Ergebnis

#### Scenario: Dritte Runde vor dem Push
- **GIVEN** es gibt noch keinen PR, und zwei Runden vor dem Push sind gelaufen
- **WHEN** die dritte Runde ansteht
- **THEN** startet sie ohne Warten auf CI und Sonar
