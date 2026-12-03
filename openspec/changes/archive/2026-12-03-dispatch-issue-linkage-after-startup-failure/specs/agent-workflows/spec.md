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
- **GIVEN** der `pull_request_target`-Lauf des aktuellen Heads lief vor der Verknüpfung oder wurde abgebrochen
- **WHEN** create-pull-request den Metadaten-Check nach der Link-Änderung neu auswertet
- **THEN** wartet es diesen Lauf ab und startet ihn bei einem anderen Ergebnis als `success` neu; ein Dispatch, der den PR-Lauf über die gemeinsame Concurrency-Gruppe abbrechen würde, kommt nur zum Einsatz, wenn für den Head kein PR-Lauf existiert oder keiner einen Job gestartet hat.

#### Scenario: PR-Lauf mit Startfehler
- **GIVEN** der `pull_request_target`-Lauf des aktuellen Heads endet mit `startup_failure`, ohne Job und ohne Check-Run am Head, und GitHub lehnt einen Rerun ab
- **WHEN** create-pull-request oder file-pr den Check nachprüft
- **THEN** stößt es den Check per `gh workflow run issue-linkage.yml --ref main -f pr_number=<pr>` an, statt einen Rerun oder Body-Edit zu versuchen, und wiederholt das nach jedem weiteren Push am neuen Head, solange der PR-Lauf so endet.

#### Scenario: Unvertrauenswürdiger PR-Code
- **GIVEN** ein PR verändert Skripte oder Workflow-Dateien
- **WHEN** der Metadaten-Workflow läuft
- **THEN** führt er ausschließlich Code aus dem vertrauenswürdigen Default-Branch aus.
