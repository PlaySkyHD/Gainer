## MODIFIED Requirements

### Requirement: Manuelle Issue-Zuordnung eines PRs
PR-Erstellung SHALL die manuelle Development-Zuordnung zum beauftragten Issue über GitHubs API herstellen und verifizieren. Ein Issue-linkage-Check SHALL diese Zuordnung am aktuellen PR-Head nachweisen. Reine Erwähnungen oder Body-Keywords SHALL nicht als manuelle Zuordnung gelten. API-Fehler SHALL den Nachweis blockieren.

#### Scenario: Fehlende manuelle Zuordnung
- **GIVEN** ein PR erwähnt ein Issue lediglich im Body
- **WHEN** Issue linkage die manuelle Zuordnung prüft
- **THEN** schlägt der Check fehl und nennt den erforderlichen Verknüpfungsschritt.

#### Scenario: Manuelle Verknüpfung
- **GIVEN** der PR wird zum konkreten beauftragten Issue im selben Repository erstellt
- **WHEN** der Helfer die Zuordnung herstellt
- **THEN** verifiziert link das Issue über userLinkedOnly; check --publish veröffentlicht den Nachweis am aktuellen Head.

#### Scenario: Nachprüfung nach der Verknüpfung
- **GIVEN** der `pull_request`-Lauf des aktuellen Heads lief vor der Verknüpfung oder wurde abgebrochen
- **WHEN** create-pull-request den Metadaten-Check nach der Link-Änderung neu auswertet
- **THEN** wartet es diesen Lauf ab und startet ihn bei einem anderen Ergebnis als `success` neu; ein Dispatch, der den PR-Lauf über die gemeinsame Concurrency-Gruppe abbrechen würde, kommt nur zum Einsatz, wenn für den Head kein PR-Lauf existiert oder keiner einen Job gestartet hat.

#### Scenario: PR-Lauf mit Startfehler
- **GIVEN** der `pull_request`-Lauf des aktuellen Heads endet mit `startup_failure`, ohne Job und ohne Check-Run am Head, und GitHub lehnt einen Rerun ab
- **WHEN** create-pull-request oder file-pr den Check nachprüft
- **THEN** stößt es den Check per `gh workflow run issue-linkage.yml --ref main -f pr_number=<pr>` an, statt einen Rerun oder Body-Edit zu versuchen, und wiederholt das nach jedem weiteren Push am neuen Head, solange der PR-Lauf so endet.

#### Scenario: Unvertrauenswürdiger PR-Code
- **GIVEN** ein PR verändert Skripte, etwa `issue_linkage.py` oder `github_api.py`
- **WHEN** der Metadaten-Workflow läuft
- **THEN** lädt er diese Helfer ausschließlich vom vertrauenswürdigen Default-Branch und checkt den PR-Head nie aus. Die Workflow-Datei selbst kommt bei `pull_request` aus dem PR-Branch; das ist akzeptiert, weil nur Collaborators mit Schreibrecht Branches im Repository anlegen.

#### Scenario: Trigger in einem öffentlichen Repository
- **GIVEN** GitHub blockiert `pull_request_target` in öffentlichen Repositories standardmäßig
- **WHEN** ein PR aus einem Branch des Repositorys geöffnet oder aktualisiert wird
- **THEN** startet `issue-linkage.yml` über `pull_request` ohne `startup_failure` und veröffentlicht den Check „Issue linkage“ am Head, ohne Dispatch.

#### Scenario: PR aus einem Fork
- **GIVEN** ein PR kommt aus einem Fork und der `pull_request`-Lauf erhält nur einen Lesetoken
- **WHEN** der Metadaten-Workflow den Check veröffentlichen will
- **THEN** scheitert der Lauf sichtbar, statt einen grünen Check zu erzeugen.

### Requirement: PR-Wartehelfer meldet fehlende Issue-Verknüpfungsprüfung
Läuft am Head `.github/workflows/issue-linkage.yml`, fehlt aber der Check „Issue linkage“, SHALL `scripts/pr_wait.py` den PR als `pending` melden und die Reparatur nennen: bei einem unfertigen Lauf Warten ohne Dispatch, bei einem gestarteten Lauf `gh run rerun <id>` des jüngsten, nur wenn alle Läufe `startup_failure` haben den Dispatch `gh workflow run issue-linkage.yml --ref main -f pr_number=<n>`. Ein unfertiger Dispatch-Lauf des Workflows gilt als unfertiger Lauf.

#### Scenario: Startfehler ohne Check
- **GIVEN** alle Checks am Head sind grün, jeder Lauf von `issue-linkage.yml` endete mit `startup_failure` und es gibt keinen Check „Issue linkage“
- **WHEN** ein Agent `python3 scripts/pr_wait.py <pr> --once` ausführt
- **THEN** lautet das Ergebnis `pending` statt `ready`, und die Meldung nennt den Dispatch-Befehl mit dem Zusatz `(PR run did not start)`.

#### Scenario: Gestarteter oder laufender PR-Lauf
- **GIVEN** am Head endete ein Lauf von `issue-linkage.yml` mit `failure` oder `cancelled`, oder ein Lauf am Head oder ein Dispatch-Lauf des Workflows ist noch nicht abgeschlossen, und es gibt keinen Check „Issue linkage“
- **WHEN** der Agent die Prüfung ausführt
- **THEN** lautet das Ergebnis `pending`, und die Meldung nennt `gh run rerun <id>` des jüngsten gestarteten Laufs beziehungsweise Warten auf den laufenden, aber keinen Dispatch.

#### Scenario: Check nach Reparatur vorhanden
- **GIVEN** derselbe Head trägt zusätzlich einen erfolgreichen Check „Issue linkage“
- **WHEN** der Agent die Prüfung wiederholt
- **THEN** lautet das Ergebnis `ready`.
