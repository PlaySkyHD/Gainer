## MODIFIED Requirements

### Requirement: PR-Wartehelfer meldet fehlende Issue-Verknüpfungsprüfung
Läuft am Head `.github/workflows/issue-linkage.yml`, fehlt aber der Check „Issue linkage“, SHALL `scripts/pr_wait.py` den PR als `pending` melden und die Reparatur nennen: bei einem unfertigen Lauf oder `success` des jüngsten Warten ohne Dispatch und Rerun, sonst `gh run rerun <id>` des jüngsten, nur wenn alle Läufe `startup_failure` haben den Dispatch `gh workflow run issue-linkage.yml --ref main -f pr_number=<n>`. Ein unfertiger Dispatch-Lauf des Workflows gilt als unfertiger Lauf.

#### Scenario: Startfehler ohne Check
- **GIVEN** alle Checks am Head sind grün, jeder Lauf von `issue-linkage.yml` endete mit `startup_failure` und es gibt keinen Check „Issue linkage“
- **WHEN** ein Agent `python3 scripts/pr_wait.py <pr> --once` ausführt
- **THEN** lautet das Ergebnis `pending` statt `ready`, und die Meldung nennt den Dispatch-Befehl mit dem Zusatz `(PR run did not start)`.

#### Scenario: Gestarteter oder laufender PR-Lauf
- **GIVEN** am Head endete der jüngste gestartete Lauf von `issue-linkage.yml` mit `failure` oder `cancelled`, oder ein Lauf am Head oder ein Dispatch-Lauf des Workflows ist noch nicht abgeschlossen, und es gibt keinen Check „Issue linkage“
- **WHEN** der Agent die Prüfung ausführt
- **THEN** lautet das Ergebnis `pending`, und die Meldung nennt `gh run rerun <id>` des jüngsten gestarteten Laufs beziehungsweise Warten auf den laufenden, aber keinen Dispatch.

#### Scenario: Erfolgreicher Lauf, Check noch nicht sichtbar
- **GIVEN** kein Lauf von `issue-linkage.yml` ist unfertig, der jüngste gestartete endete am Head mit `success`, und es gibt keinen Check „Issue linkage“
- **WHEN** der Agent die Prüfung ausführt
- **THEN** lautet das Ergebnis `pending`, und die Meldung nennt den erfolgreichen Lauf mit „succeeded, check not visible yet“ und Warten, aber weder `gh run rerun` noch einen Dispatch.

#### Scenario: Check nach Reparatur vorhanden
- **GIVEN** derselbe Head trägt zusätzlich einen erfolgreichen Check „Issue linkage“
- **WHEN** der Agent die Prüfung wiederholt
- **THEN** lautet das Ergebnis `ready`.

### Requirement: Deutsche und vorangestellte Gitar-Schlussformeln erkennen
`scripts/pr_wait.py` SHALL einen Code-Review-Abschnitt von `gitar-bot[bot]` mit „✅ Approved“, ohne Befundzähler und ohne Unterabschnitte auch als Freigabe werten, wenn sein Text mit einer beobachteten deutschen Schlussformel oder einer Formel mit Präfix wie „Approved; “ oder „Freigegeben; “ endet, als eigener Satz oder Absatz mit großem Anfangsbuchstaben. Einschränkung, kleingeschriebener Satzanfang, fremdes Präfix oder weiterer Text SHALL Handlung bleiben.

#### Scenario: Deutsche Freigabe aus PR #852
- **GIVEN** ein sonst grüner PR mit dem Gitar-Kommentar aus PR #852: „✅ Approved“, „🟡 Medium risk“, Text endet mit „Keine offenen Befunde.“
- **WHEN** `python3 scripts/pr_wait.py <pr> --once` läuft
- **THEN** lautet das Verdikt `ready` mit Exit 0 und der Bericht enthält `info: comment from gitar-bot[bot] needs no action (Code Review approved, no issues found)`

#### Scenario: Formel mit Präfix
- **GIVEN** ein sonst grüner PR mit einem Gitar-Kommentar, dessen Text mit „Freigegeben; es wurden keine offenen Probleme gefunden.“ (PR #929), „Approved; no issues were found.“ (PR #885) oder „Approved; no open findings.“ (PR #982) endet
- **WHEN** `pr_wait.py` den Stand bewertet
- **THEN** lautet das Verdikt `ready`

#### Scenario: Einschränkung oder kleingeschriebener Satzanfang
- **GIVEN** derselbe Kommentar, dessen Satzende „Die Spalte fällt weg, aber keine offenen Befunde.“ lautet oder dessen Formel nach einem Punkt kleingeschrieben beginnt, etwa „Text. keine offenen Befunde.“
- **WHEN** `pr_wait.py` den Stand bewertet
- **THEN** lautet das Verdikt `action needed`
