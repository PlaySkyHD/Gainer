## ADDED Requirements

### Requirement: Workflow-Auswahl nach dem ursprünglichen Arbeitsziel
Agenten SHALL einen Auftrag nach seinem ursprünglichen Arbeitsziel einem Workflow zuordnen, nicht nach dem letzten technischen Schritt. Eine Repository-Implementierung mit vorhandenem oder neu anzulegendem Issue SHALL vor Code dem Issue-Workflow zugeordnet werden, außer bei ausdrücklichem full-send oder full-stop. file-pr SHALL nur einen vorbereiteten Branch eigenständig als PR stellen und bei laufendem Implementierungs- oder Issue-Auftrag die Routing-Korrektur an den Aufrufer zurückgeben.

#### Scenario: Implementierungsauftrag mit späterem PR
- **GIVEN** ein Auftrag, eine Änderung im Repository umzusetzen und dafür einen PR zu öffnen
- **WHEN** der Agent den Workflow wählt
- **THEN** ordnet er ihn vor Code dem Issue-Workflow zu, stellt fehlendes Issue und Refinement im zuständigen höheren Ablauf her und nutzt file-pr nicht, um die Startvoraussetzungen zu umgehen

#### Scenario: Eigenständiger PR für einen vorbereiteten Branch
- **GIVEN** ein ausdrücklicher Auftrag, für einen vorhandenen vorbereiteten Branch einen PR zu öffnen, ohne Push- oder Merge-Freigabe
- **WHEN** der Agent den Workflow wählt
- **THEN** verwendet er file-pr, behält die Pflicht-Issue-Verknüpfung und die engeren Grenzen des Auftrags und leitet daraus keine Merge- oder Deployment-Rechte ab

#### Scenario: Offener PR während autorisierter Issue-Delivery
- **GIVEN** eine autorisierte vollständige Issue-Delivery, deren PR geöffnet ist und deren CI noch läuft
- **WHEN** der Agent den nächsten Schritt wählt
- **THEN** führt er den bestehenden PR über den vorgesehenen PR-Abschluss weiter oder speichert einen belegten Warte- oder Blockadezustand, ohne zweiten PR und ohne neuen Worktree für bereits erledigte Schritte

#### Scenario: Ausdrücklicher full-send-Auftrag
- **GIVEN** ein Auftrag, eine Änderung umzusetzen, mit dem ausdrücklichen Trigger „full send“
- **WHEN** der Agent den Workflow wählt
- **THEN** führt er full-send aus und wechselt nicht in den Issue-Workflow; file-pr gilt dort als eigenständiger Filing-Schritt
