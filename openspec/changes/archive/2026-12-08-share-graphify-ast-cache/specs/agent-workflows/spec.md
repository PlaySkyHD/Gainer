## ADDED Requirements

### Requirement: AST-Cache aus Hauptcheckout im frischen Worktree

Fehlt im aktuellen Worktree der AST-Cache des Codegraphen, MUST der
SessionStart-Helfer vor dem Extract den AST-Cache des Hauptcheckouts desselben
Repositorys übernehmen, sofern dieser vorhanden und nicht der aktuelle Worktree
ist. Die Quelle MUST aus Git ermittelt werden. Übernommen wird nur der AST-Cache,
nie der Graph selbst, und nur unter dem Lock des Extracts. Fehlt die Quelle oder
scheitert die Übernahme, MUST der Helfer den Graphen kalt aufbauen.

#### Scenario: Übernahme bei vorhandener Quelle
- **GIVEN** ein verknüpfter Worktree ohne `graphify-out/` und ein Hauptcheckout mit gefülltem AST-Cache
- **WHEN** eine Session im Worktree startet
- **THEN** liegt der AST-Cache des Hauptcheckouts im Worktree vor, bevor der Extract beginnt, und der Graph des Hauptcheckouts wird nicht kopiert

#### Scenario: Kalter Aufbau ohne Quelle
- **GIVEN** ein Worktree ohne AST-Cache und ein Hauptcheckout ohne AST-Cache
- **WHEN** eine Session startet
- **THEN** baut der Helfer den Graphen kalt auf und meldet Erfolg ohne Warnung

#### Scenario: Kopierfehler führt zum kalten Aufbau
- **GIVEN** ein Hauptcheckout mit AST-Cache, dessen Übernahme mit einem Dateisystemfehler scheitert
- **WHEN** eine Session im Worktree startet
- **THEN** läuft der Extract trotzdem, das Ergebnis ist Erfolg ohne Warnung über den Graphzustand, und das Log nennt den Kopierfehler

#### Scenario: Vorhandener Cache bleibt unberührt
- **GIVEN** ein Worktree, der bereits einen AST-Cache hat
- **WHEN** eine Session startet
- **THEN** übernimmt der Helfer keinen Cache aus dem Hauptcheckout
