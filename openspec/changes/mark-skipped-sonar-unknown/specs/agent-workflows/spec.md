## MODIFIED Requirements

### Requirement: Sonar-Nichtbetroffenheit im PR-Bericht
`scripts/pr_wait.py` SHALL `Sonar: not expected, no Sonar job or check on <sha7>` als Info ausgeben, wenn am Head kein Sonar-Job von `ci.yml` läuft oder ohne Überspringen lief, kein Sonar-Check existiert, kein Projekt `unknown` ist und keine Checks oder Suites laufen oder fehlen. Die Zeile SHALL das Verdikt nicht ändern. read-sonar-issues SHALL das Verdikt `ready` mit dieser Zeile als Beleg der Nichtbetroffenheit nennen; merge-gate SHALL dafür nur auf read-sonar-issues verweisen.

#### Scenario: Kein Sonar-Workflow und alle Checks fertig
- **GIVEN** ein offener PR, an dessen Head alle Checks grün abgeschlossen sind, beide Sonar-Jobs übersprungen sind oder fehlen und kein Sonar-Check existiert
- **WHEN** `python3 scripts/pr_wait.py <pr> --once` läuft
- **THEN** lautet das Verdikt `ready` und der Bericht enthält genau die Info-Zeile `Sonar: not expected, no Sonar job or check on <sha7>`

#### Scenario: Checks laufen noch
- **GIVEN** ein offener PR ohne erwartetes Sonar-Projekt, an dessen Head noch Checks laufen oder noch keine Checks gemeldet sind
- **WHEN** `pr_wait.py` den Stand bewertet
- **THEN** lautet das Verdikt `pending` und der Bericht enthält keine Zeile `Sonar: not expected`

### Requirement: Sonar-Nichtbetroffenheit je Projekt im PR-Bericht
`scripts/pr_wait.py` SHALL `Sonar <key>: not expected, no Sonar job or check on <sha7>` als Info je Projekt ohne Sonar-Job und -Check ausgeben, wenn es nicht `unknown` ist, ein anderes Projekt erwartet oder `unknown` ist und keine Checks mehr laufen oder fehlen; ohne Änderung des Verdikts und ohne Zeile `Sonar: not expected`. read-sonar-issues SHALL diese Zeile als Beleg der Nichtbetroffenheit des Projekts nennen.

#### Scenario: Nur ein Projekt analysiert, alle Checks fertig
- **GIVEN** ein offener PR, an dessen Head alle Checks grün abgeschlossen sind, nur der Backend-Sonar-Job lief und das Backend-Gate OK ist
- **WHEN** `python3 scripts/pr_wait.py <pr> --once` läuft
- **THEN** lautet das Verdikt `ready`, der Bericht enthält die Info `Sonar playskyhd_gainer_app: not expected, no Sonar job or check on <sha7>` und keine Zeile `Sonar: not expected`

#### Scenario: Nur ein Projekt analysiert, Checks laufen noch
- **GIVEN** ein offener PR mit nur einem erwarteten Sonar-Projekt, an dessen Head noch Checks laufen
- **WHEN** `pr_wait.py` den Stand bewertet
- **THEN** lautet das Verdikt `pending` und der Bericht enthält keine Zeile mit `not expected`

## ADDED Requirements

### Requirement: Unbekannter Sonar-Stand nach gescheitertem Vorgängerjob im PR-Bericht
Ist ein Projekt nicht erwartet, weil ein vom Sonar-Job direkt oder über den Aufrufer benötigter Job am Head nicht erfolgreich endete (auch `cancelled` oder `timed_out`), SHALL `scripts/pr_wait.py` nach Ende aller Checks als Info `Sonar <key>: unknown, not analysed on <sha7> because a needed job did not succeed: <Checks>` statt `not expected` ausgeben, ohne das Verdikt zu ändern. Je Name zählt der jüngste Check. Ein Test SHALL die benötigten Jobs gegen `ci.yml` und `mobile.yml` prüfen.

#### Scenario: Shard rot, App-Analyse übersprungen
- **GIVEN** ein offener PR mit fertigen Checks, rotem oder abgebrochenem Check „Mobile / Flutter tests (shard 1 of 4)“ und deshalb übersprungenem „Mobile / App analysis“
- **WHEN** `python3 scripts/pr_wait.py <pr> --once` läuft
- **THEN** lautet das Verdikt `action needed`, der Bericht nennt für `playskyhd_gainer_app` die Info `unknown` mit dem Shard und für die App keine Zeile `not expected`

#### Scenario: Anderer Check rot
- **GIVEN** ein offener PR mit grünen Shards, übersprungenem „Mobile / App analysis“ und rotem „iOS Simulator XCTest“
- **WHEN** `pr_wait.py` den Stand bewertet
- **THEN** bleibt für die App die Zeile `not expected`
