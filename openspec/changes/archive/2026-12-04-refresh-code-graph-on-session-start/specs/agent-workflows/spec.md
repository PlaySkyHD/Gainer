## ADDED Requirements

### Requirement: Agentische Refinement-Übergabe als Standard

Refinement SHALL standardmäßig einen vollständig veröffentlichten und agentisch
ausführbaren Arbeitsauftrag liefern. Nur eine ausdrückliche menschliche
Hybrid-Vorgabe SHALL die Übergabe auf Hybrid begrenzen. Klärungsmodus und
Übergabeziel MUST getrennt behandelt werden; offene materielle Fragen MUST
Bereitschaft verhindern, statt einen stillen Hybrid-Fallback auszulösen.

#### Scenario: Interaktive Klärung ohne Hybrid-Vorgabe
- **GIVEN** fachliche Fragen wurden interaktiv geklärt und der vollständige Auftrag ist veröffentlicht und zurückgelesen
- **WHEN** Refinement die Bereitschaft bestätigt
- **THEN** empfiehlt es eine neue Delivery-Session mit explizitem --mode agentic und speichert diesen Übergabemodus im Issue

#### Scenario: Mensch wünscht ausschließlich Hybrid
- **GIVEN** ein Mensch verlangt ausdrücklich eine Hybrid-Übergabe
- **WHEN** der veröffentlichte Auftrag vollständig geklärt ist
- **THEN** bleibt die Empfehlung bei --mode hybrid, ohne die notwendige initiale Planungstiefe zu reduzieren

#### Scenario: Explizit interaktive Klärung ohne Hybrid-Übergabevorgabe
- **GIVEN** ein Mensch startet Refinement mit --mode hybrid, ohne eine Hybrid-Übergabe oder --handoff hybrid vorzugeben
- **WHEN** der Auftrag vollständig geklärt, veröffentlicht und zurückgelesen ist
- **THEN** bleibt das Übergabeziel agentic; das Klärungsargument und von Aufrufern geerbte Modi ändern das Übergabeziel nicht

#### Scenario: Materielle Frage bleibt offen
- **GIVEN** eine materielle Entscheidung oder ein notwendiger Beleg fehlt
- **WHEN** Refinement die Übergabe prüft
- **THEN** meldet es fehlende Bereitschaft mit konkreter Lücke und empfiehlt keine Delivery als Hybrid-Ausweg

### Requirement: Lokaler Codegraph vor Sessionarbeit

Claude und Codex SHALL bei SessionStart und Wiederaufnahme synchron denselben
Repository-Helfer ausführen. Der Helfer MUST einen fehlenden Graphen im aktuellen
Worktree aufbauen und einen vorhandenen Graphen mit dem aktuellen Code abgleichen.
Die Extraktion MUST Code-only und ohne semantische LLM-Verarbeitung erfolgen.
Graph, Cache, Lock und Log MUST lokal und von Git ignoriert bleiben.

#### Scenario: Frischer Worktree ohne Graph
- **GIVEN** ein vertrauenswürdiges Projekt mit verfügbarem Python, Git und Graphify, aber ohne lokalen Graphen
- **WHEN** Claude oder Codex eine Session startet
- **THEN** baut der gemeinsame Helfer vor Modellarbeit den Code-only-Graphen auf und meldet das Ergebnis als Kontext, ohne Graphartefakte zu versionieren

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
- **THEN** werden ihre Extraktionen serialisiert und die Sessions erhalten erst nach ihrem Refresh dessen Ergebnis

#### Scenario: Graph wird versehentlich versioniert
- **GIVEN** graphify-out/graph.json ist getrackt oder nicht von Git ignoriert
- **WHEN** der Session-Helfer läuft
- **THEN** verweigert er die Extraktion und meldet den Grund als Warnung

#### Scenario: Werkzeug fehlt oder Aufbau schlägt fehl
- **GIVEN** Graphify fehlt, meldet einen Fehler oder überschreitet die begrenzte Laufzeit
- **WHEN** der Session-Helfer den Graphen nicht erfolgreich aktualisieren kann
- **THEN** erhält die Session eine Warnung und den ausdrücklichen Kontext, dass der Graph nicht als aktuell bestätigt ist und Quellen direkt zu lesen sind

#### Scenario: Neue Codex-Hookdefinition
- **GIVEN** eine neue oder geänderte nicht verwaltete Codex-Hookdefinition
- **WHEN** Codex vor deren Ausführung eine Vertrauensprüfung verlangt
- **THEN** dokumentiert die Einrichtung die Freigabe über /hooks und umgeht die Clientprüfung nicht
