## ADDED Requirements

### Requirement: Fehlende pull_request-Läufe im PR-Bericht

`scripts/pr_wait.py` SHALL am Head eines PR gegen `main` je einen `pull_request`-Lauf von `ci.yml`, `openspec.yml`, `skills.yml` und `issue-linkage.yml` erwarten. Fehlt einer, SHALL der Bericht `pending` mit einer Zeile ausgeben: bis 5 Minuten nach Erstellung des PR „not created yet; wait“, danach Close/Reopen per REST oder, wenn nur `issue-linkage.yml` fehlt, den Dispatch aus create-pull-request. Mit allen Läufen SHALL der Bericht unverändert bleiben.

#### Scenario: Läufe fehlen am älteren PR
- **GIVEN** ein offener PR, älter als 5 Minuten, mit fertigen CodeQL- und Gitar-Checks und ohne `pull_request`-Lauf am Head
- **WHEN** `python3 scripts/pr_wait.py <pr> --once` läuft
- **THEN** lautet das Verdikt `pending`, der Bericht enthält „pull_request runs missing on the head“ mit dem Close/Reopen-Hinweis und keine Zeile `Sonar: not expected`

#### Scenario: Läufe fehlen am frischen PR
- **GIVEN** derselbe Stand an einem PR, der jünger als 5 Minuten ist
- **WHEN** `pr_wait.py` den Stand bewertet
- **THEN** lautet das Verdikt `pending` mit „pull_request runs not created yet“ und ohne Close/Reopen-Hinweis

#### Scenario: Alle Läufe vorhanden
- **GIVEN** ein PR mit `pull_request`-Läufen aller vier Workflows am Head
- **WHEN** `pr_wait.py` den Stand bewertet
- **THEN** enthält der Bericht keine Zeile zu fehlenden Läufen und ist sonst unverändert

#### Scenario: Nur der Linkage-Lauf fehlt
- **GIVEN** ein PR, älter als 5 Minuten, mit Läufen von `ci.yml`, `openspec.yml` und `skills.yml`, ohne Lauf von `issue-linkage.yml` und ohne Check „Issue linkage“
- **WHEN** `pr_wait.py` den Stand bewertet
- **THEN** lautet das Verdikt `pending` mit dem Befehl `gh workflow run issue-linkage.yml … -f pr_number=<pr>` und ohne Close/Reopen-Hinweis

#### Scenario: Linkage-Dispatch läuft oder ist erledigt
- **GIVEN** derselbe Stand, aber ein Dispatch-Lauf von `issue-linkage.yml` ist noch nicht abgeschlossen oder der Check „Issue linkage“ existiert bereits am Head
- **WHEN** `pr_wait.py` den Stand bewertet
- **THEN** nennt der Bericht keinen weiteren Dispatch: bei laufendem Dispatch Warten, mit vorhandenem Check keine Zeile zu fehlenden Läufen

#### Scenario: Gestapelter PR
- **GIVEN** ein offener PR, dessen Basis ein anderer Branch als `main` ist, ohne `pull_request`-Läufe am Head
- **WHEN** `pr_wait.py` den Stand bewertet
- **THEN** enthält der Bericht keine Zeile zu fehlenden Läufen, weil diese Workflows nur gegen `main` laufen
