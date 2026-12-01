## ADDED Requirements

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

#### Scenario: Unvertrauenswürdiger PR-Code
- **GIVEN** ein PR verändert Skripte oder Workflow-Dateien
- **WHEN** der Metadaten-Workflow läuft
- **THEN** führt er ausschließlich Code aus dem vertrauenswürdigen Default-Branch aus.
