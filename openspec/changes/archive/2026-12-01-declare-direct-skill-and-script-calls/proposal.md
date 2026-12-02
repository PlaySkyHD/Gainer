## Why
Direkte Skill-Aufrufe stehen bisher nur im zentralen Schichtenmanifest; direkte Skriptaufrufe sind nicht strukturiert erfasst. Visualisierungen sollen ohne Interpretation von Fließtext reproduzierbar entstehen.

## What Changes
Alle Skill-Header erhalten getrennte direkte Skill-/Skriptlisten. Das vorhandene Prüfskript liest diese Quelle, validiert Pfade und Schichten, erzeugt das kompatible Manifest und exportiert deterministische JSON-/Mermaid-Graphen. Keine Produktänderungen, neuen Dependencies, APIs, Backend-Komponenten oder Datenmodelle. Non-Goals: transitive Kanten, Skript-Importgraph, Laufzeit-Tracing und technische Vollständigkeitsgarantie für natürlichsprachliche Anweisungen. Keine Breaking Changes an bestehenden Skill-Aufrufen; das Metadatenschema wird verbindlich.

## Capabilities
### Modified Capabilities
- agent-workflows: direkte Aufrufmetadaten und deterministische Exporte.
