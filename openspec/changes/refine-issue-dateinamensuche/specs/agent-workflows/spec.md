## ADDED Requirements

### Requirement: Offene Issues mit denselben Dateien im Refinement
`refine-issue` SHALL im schreibenden Refinement für die zentralen Dateien des Designs (höchstens fünf) nacheinander offene Issues per `gh search issues --repo <repo> "<dateiname>" --state open` suchen, bei mehrdeutigen Namen wie `SKILL.md` mit dem Pfad ab dem Elternordner. Ein anderer Treffer, der dieselbe Datei oder Spec-Anforderung ändert, SHALL unter Abhängigkeiten stehen: als native harte Voraussetzung, wenn das Issue seine Leistung nutzt, sonst als empfohlene Reihenfolge mit Grund.

#### Scenario: Treffer liefert eine genutzte Leistung
- **GIVEN** Issue A baut auf dem Erfassungszustand auf, den das offene Issue B in `watch_session_coordinator.dart` ändert, und B ist nicht Teil derselben Refinement-Auswahl
- **WHEN** refine-issue A im schreibenden Refinement prüft
- **THEN** findet die Dateinamensuche B vor der ersten Veröffentlichung von A, und B wird über link-issue-relations als native harte Voraussetzung von A gespeichert

#### Scenario: Treffer ändert nur dieselbe Datei
- **GIVEN** das offene Issue B ändert eine zentrale Datei von Issue A, aber A nutzt keine Leistung von B
- **WHEN** refine-issue A im schreibenden Refinement prüft
- **THEN** steht B unter Abhängigkeiten als empfohlene Reihenfolge mit Grund, ohne native Voraussetzung

#### Scenario: Mehrdeutiger Dateiname
- **GIVEN** eine zentrale Datei des Designs ist `.agents/skills/refine-issue/SKILL.md`
- **WHEN** refine-issue nach offenen Issues mit dieser Datei sucht
- **THEN** sucht es nach `refine-issue/SKILL.md` statt nach `SKILL.md` allein

### Requirement: Ergebnis der Dateinamensuche im Refinement
`refine-issue` SHALL die gesuchten Dateien und das Ergebnis der Dateinamensuche unter Abhängigkeiten festhalten, auch ohne Treffer. Ein Suchfehler wie HTTP 403 oder 429 SHALL als gescheiterte Suche gelten, nicht als leeres Ergebnis.

#### Scenario: Suche ohne Treffer
- **GIVEN** die Dateinamensuche findet für keine zentrale Datei ein anderes offenes Issue
- **WHEN** refine-issue das Issue veröffentlicht
- **THEN** nennt der Abschnitt Abhängigkeiten die gesuchten Dateien mit dem Ergebnis „keine Treffer“

#### Scenario: Suche scheitert
- **GIVEN** die Dateinamensuche für eine zentrale Datei endet mit HTTP 403 oder 429
- **WHEN** refine-issue das Ergebnis unter Abhängigkeiten festhält
- **THEN** steht die Suche dort als gescheitert, nicht als Suche ohne Treffer
