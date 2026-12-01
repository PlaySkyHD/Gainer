## ADDED Requirements

### Requirement: Direkte Skill- und Skriptmetadaten
Jeder Skill SHALL direkte Skill- und Repository-Skriptaufrufe getrennt im Frontmatter deklarieren, einschließlich explizit leerer Listen. Die Prüfung SHALL unbekannte Skills, ungültige Schichten, doppelte Ziele, fehlende oder aus dem Repository führende Skriptpfade und Abweichungen des generierten Manifests ablehnen.

#### Scenario: Nur direkter Skriptaufruf
- **GIVEN** A ruft B auf und B ruft ein Skript auf, das ein Hilfsmodul importiert
- **WHEN** die Metadaten erfasst werden
- **THEN** deklariert A nur B und B nur den Skripteinstieg; weder transitive Calls noch Imports werden zu direkten Kanten.

#### Scenario: Metadatendrift
- **GIVEN** die direkten Aufrufe eines Skills ändern sich ohne Regeneration von layers.json
- **WHEN** die CI-Prüfung läuft
- **THEN** meldet sie Drift und den Regenerationsbefehl, ohne Dateien zu verändern.

### Requirement: Deterministischer Aufrufgraph
Das gemeinsame Prüfwerkzeug SHALL validierte Metadaten als JSON und Mermaid mit getrennten Skill-/Skriptknotentypen exportieren. Gleiche Metadaten SHALL unabhängig von Dateisystem- oder Listenreihenfolge bytegleiche Ausgabe erzeugen. Exporte SHALL nur direkte deklarierte Kanten enthalten und bei ungültigen Quellen scheitern.

#### Scenario: Wiederholter Export
- **GIVEN** unveränderte direkte Aufrufmetadaten
- **WHEN** der Export zweimal oder mit umgeordneten Listen ausgeführt wird
- **THEN** sind Knoten, Kanten und Ausgabe identisch; ein transitiver Pfad erhält keine zusätzliche direkte Kante.
