## ADDED Requirements

### Requirement: Deterministische interaktive Skill-Ansicht
Der Skill-Generator SHALL aus denselben validierten direkten Metadaten eine selbstständige HTML erzeugen. Sie SHALL Layer L5 bis L1 von oben nach unten, Skills als Knoten und direkte gerichtete Skill-Kanten darstellen. Direkte Skripte SHALL ohne eigene Schicht im Tooltip und separat sichtbar sein. Manifest und HTML SHALL gemeinsam regeneriert und in der CLI/CI auf Drift geprüft werden; die CI SHALL die geprüfte Ansicht als Download bereitstellen.

#### Scenario: Direkte Aufrufe erkunden
- **GIVEN** ein Skill ruft tiefere Skills und Repository-Skripte direkt auf
- **WHEN** der Nutzer den Skill per Hover, Tastatur-Fokus oder Klick untersucht
- **THEN** werden direkte Aufrufer/Aufrufe hervorgehoben und Skript-Einstiegspfade ohne erfundene Skript-Schicht angezeigt; keine transitiven Kanten werden ergänzt.

#### Scenario: Automatische gemeinsame Regeneration
- **GIVEN** Skill-Metadaten oder die HTML-Vorlage wurden geändert
- **WHEN** der vorhandene Regenerationsbefehl ausgeführt wird
- **THEN** aktualisiert er layers.json und docs/skill-graph.html gemeinsam und wiederholte Läufe erzeugen bytegleiche HTML ohne Zeitstempel.

#### Scenario: Veraltete Ansicht
- **GIVEN** die versionierte HTML fehlt oder weicht von Metadaten beziehungsweise Vorlage ab
- **WHEN** die CLI oder CI die Skill-Landschaft validiert oder exportiert
- **THEN** meldet sie Drift mit Regenerationshinweis und stellt keinen irreführend aktuellen Export bereit.

#### Scenario: Offline und sichere Daten
- **GIVEN** eine erzeugte HTML wird ohne Server oder Netzwerk geöffnet
- **WHEN** der Nutzer sucht oder Knoten auswählt
- **THEN** funktionieren Ansicht und Details lokal; Metadaten bleiben Daten und können keine HTML- oder Script-Ausführung einschleusen.
