## RENAMED Requirements

- FROM: `### Requirement: AST-Cache aus Hauptcheckout im frischen Worktree`
- TO: `### Requirement: AST-Cache aus aktuellstem Checkout im frischen Worktree`

## MODIFIED Requirements

### Requirement: Lokaler Codegraph vor Sessionarbeit

Claude und Codex SHALL bei SessionStart und Wiederaufnahme denselben Helfer
ausführen. Er MUST einen fehlenden Graphen Code-only aufbauen und einen vorhandenen
mit dem Code abgleichen. Er wartet bis zu einem festen Budget; danach MUST der
Aufbau im Hintergrund weiterlaufen und die Session „nicht als aktuell bestätigt“
samt Warte-Einstieg erfahren. Graph, Cache, Status, Lock und Log MUST lokal und
von Git ignoriert bleiben.

#### Scenario: Frischer Worktree ohne Graph
- **GIVEN** ein vertrauenswürdiges Projekt mit verfügbarem Python, Git und Graphify, aber ohne lokalen Graphen
- **WHEN** Claude oder Codex eine Session startet
- **THEN** meldet der gemeinsame Helfer vor Modellarbeit den fertigen Code-only-Graphen oder nach Ablauf des Budgets den Hintergrundaufbau, ohne Graphartefakte zu versionieren

#### Scenario: Budget überschritten
- **GIVEN** der Aufbau dauert länger als das Zeitbudget
- **WHEN** das Budget abläuft
- **THEN** kehrt der Hook mit Exit 0 zurück, Kontext und Systemmeldung nennen den Hintergrundaufbau, das Log und `python3 .agents/hooks/graphify_session_start.py --wait`, und `--wait` liefert danach das Ergebnis dieses Laufs mit Exit 0 bei Erfolg und 1 bei Fehler oder Timeout

#### Scenario: Wiederaufnahme nach Codeänderung
- **GIVEN** ein vorhandener lokaler Graph und geänderte oder gelöschte Codequellen
- **WHEN** eine Session wiederaufgenommen wird
- **THEN** aktualisiert der Helfer den Graphen anhand des aktuellen Worktrees, ohne Dokumente oder Bilder zu extrahieren

#### Scenario: Unterverzeichnis und mehrere Worktrees
- **GIVEN** eine Session startet in einem Unterverzeichnis eines verknüpften Git-Worktrees
- **WHEN** der Helfer läuft
- **THEN** verwendet er dessen Git-Wurzel und eigenen Graphen, ohne den Graphen des Hauptcheckouts zu überschreiben

#### Scenario: Gleichzeitige Sessions
- **GIVEN** zwei Sessionstarts im selben Worktree
- **WHEN** beide den Graphen aktualisieren
- **THEN** werden ihre Extraktionen serialisiert und jede Session erhält das Ergebnis ihrer eigenen Ausführung oder den Hintergrundhinweis

#### Scenario: Graph wird versehentlich versioniert
- **GIVEN** graphify-out/graph.json ist getrackt oder nicht von Git ignoriert
- **WHEN** der Session-Helfer läuft
- **THEN** verweigert er die Extraktion und meldet den Grund als Warnung

#### Scenario: Werkzeug fehlt oder Aufbau schlägt fehl
- **GIVEN** Graphify fehlt, meldet einen Fehler oder überschreitet die begrenzte Laufzeit
- **WHEN** der Session-Helfer den Graphen nicht erfolgreich aktualisieren kann
- **THEN** erhält die Session innerhalb des Budgets eine Warnung und den ausdrücklichen Kontext, dass der Graph nicht als aktuell bestätigt ist und Quellen direkt zu lesen sind, und `--wait` endet mit Exit 1

#### Scenario: Neue Codex-Hookdefinition
- **GIVEN** eine neue oder geänderte nicht verwaltete Codex-Hookdefinition
- **WHEN** Codex vor deren Ausführung eine Vertrauensprüfung verlangt
- **THEN** dokumentiert die Einrichtung die Freigabe über /hooks und umgeht die Clientprüfung nicht

### Requirement: AST-Cache aus aktuellstem Checkout im frischen Worktree

Fehlt im aktuellen Worktree der AST-Cache, MUST der SessionStart-Helfer vor dem
Extract den AST-Cache des Checkouts desselben Repositorys mit dem jüngsten Graphen
übernehmen; Kandidaten sind Hauptcheckout und verknüpfte Worktrees aus dem
gemeinsamen Git-Verzeichnis, ohne den aktuellen. Die Übernahme erfolgt unter dem
Lock des Extracts per Hardlink, bei Linkfehler per Kopie, nie für den Graphen.
Fehlt die Quelle oder scheitert die Übernahme, MUST der Helfer kalt aufbauen.

#### Scenario: Übernahme bei vorhandener Quelle
- **GIVEN** ein verknüpfter Worktree ohne `graphify-out/`, ein Hauptcheckout und zwei weitere Worktrees mit AST-Caches und Graphen unterschiedlichen Alters
- **WHEN** eine Session im Worktree startet
- **THEN** liegt vor dem Extract der AST-Cache des Checkouts mit dem jüngsten Graphen als Hardlinks vor, und kein Graph wird übernommen

#### Scenario: Linkfehler führt zur Kopie
- **GIVEN** ein Quell-Checkout mit AST-Cache, dessen Dateien sich nicht verlinken lassen
- **WHEN** eine Session im Worktree startet
- **THEN** kopiert der Helfer die Dateien, der Extract läuft und das Ergebnis ist Erfolg ohne Warnung

#### Scenario: Kalter Aufbau ohne Quelle
- **GIVEN** ein Worktree ohne AST-Cache und kein anderer Checkout mit AST-Cache
- **WHEN** eine Session startet
- **THEN** baut der Helfer den Graphen kalt auf und meldet Erfolg ohne Warnung

#### Scenario: Kopierfehler führt zum kalten Aufbau
- **GIVEN** ein Quell-Checkout mit AST-Cache, dessen Übernahme beim Aufbau des Staging-Ordners mit einem Dateisystemfehler scheitert
- **WHEN** eine Session im Worktree startet
- **THEN** läuft der Extract trotzdem kalt, das Ergebnis ist Erfolg ohne Warnung über den Graphzustand, und das Log nennt den Fehler

#### Scenario: Vorhandener Cache bleibt unberührt
- **GIVEN** ein Worktree, der bereits einen AST-Cache hat
- **WHEN** eine Session startet
- **THEN** übernimmt der Helfer keinen Cache aus einem anderen Checkout
