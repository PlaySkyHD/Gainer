## ADDED Requirements

### Requirement: Sonar-Analyse dem PR-Head zuordnen
Der Sonar-Lesehelfer SHALL für eine übergebene Head-SHA die analysierte Revision der neuesten Sonar-PR-Analyse lesen und erwartete SHA, analysierte SHA, Analysezeit und ein eindeutiges Ergebnis ausgeben. Nur eine identische SHA SHALL als verifiziert gelten; ein grünes Gate SHALL keine Zuordnung belegen.

#### Scenario: Analyse des aktuellen Heads
- **GIVEN** die neueste Sonar-Analyse eines PRs hat die übergebene Head-SHA
- **WHEN** der Lesehelfer ausgeführt wird
- **THEN** meldet er `verified` mit beiden SHAs und der Analysezeit.

#### Scenario: Veraltete oder fehlende Analyse
- **GIVEN** die neueste Analyse hat eine andere SHA oder Sonar listet für den PR keine Analyse mit Commit
- **WHEN** der Lesehelfer ausgeführt wird
- **THEN** meldet er `stale` beziehungsweise `unknown` und keine verifizierte Zuordnung, auch bei grünem Gate.

#### Scenario: Sonar-Liste nicht lesbar
- **GIVEN** die Liste der Sonar-PR-Analysen ist nicht abrufbar
- **WHEN** der Lesehelfer ausgeführt wird
- **THEN** endet er mit einem Fehler statt mit einem Ergebnis.
