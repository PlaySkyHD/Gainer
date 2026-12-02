## Why
Die direkten Metadaten sind bereits als JSON/Mermaid verfügbar; eine direkt öffnende, aktuelle HTML zum Erkunden der Skill-Landschaft fehlt. Issue #486.

## What Changes
- Selbstständige HTML mit L5 bis L1, Skill-Knoten, direkten gerichteten Kanten, Suche und Fokus/Selektion.
- Direkte Skripte im Tooltip und einer separaten Box ohne Layer.
- Bestehender Generator aktualisiert Manifest und HTML gemeinsam; CLI/CI lehnen Drift ab und CI exportiert einen Download.

## Capabilities
### New Capabilities
Keine.
### Modified Capabilities
- `agent-workflows`: deterministische interaktive HTML aus denselben direkten Metadaten.

## Impact
Generator, HTML-Vorlage, generierte docs-Datei, Tests, Skill-Pflegeanweisungen und bestehende CI. Keine neue Runtime-Dependency oder Hosting-Infrastruktur.
