## Why

Im Refinement von #594 wollte ein Retro-Vorschlag festschreiben, dass Jobs mit main-Cache keinen Ref aus einem `workflow_dispatch`-Input auschecken. `.github/workflows/deploy.yml` tut genau das: Der manuelle Produktions-Deploy übernimmt `ref` aus `workflow_dispatch`, prüft ihn in `resolve-ref` auf `main` und checkt in `build` den Output aus. Erst der Delivery-Preflight fand den Widerspruch. `retro/SKILL.md` Schritt 4 prüft einen Vorschlag gegen Stellen, die einen Befehl oder eine Konvention beschreiben, aber nicht gegen bestehenden Code oder Konfiguration, die eine neue Regel regelt. Issue: #609.

## What Changes

- `.agents/skills/retro/SKILL.md`, Schritt 4: neuer Punkt direkt nach „When the Vorschlag changes a script, command, workflow step or convention, …“. Fügt der Vorschlag eine Regel für Code oder Konfiguration hinzu, prüft die Retro sie gegen jede bestehende Stelle, die die Regel regelt (z. B. `git grep -n 'ref:' origin/main -- .github/workflows` für eine Workflow-Regel). Bricht bestehender Code die Regel, wird die Regel enger gefasst oder die Änderung dieser Stelle in denselben Vorschlag aufgenommen.
- Der bestehende Punkt „find every other place that describes it“ bleibt unverändert.
- Kein neuer Skill-Aufruf; `layers.json` und `docs/skill-graph.html` bleiben unverändert.

Non-Goals: keine Änderung an `refinement-readiness.md`, am Refinement oder am Delivery-Preflight; keine Änderung an Workflows. Keine Breaking Changes, keine Security-Auswirkung, keine APIs, Datenmodelle oder Backend-Komponenten betroffen. Agent-Umgebung, keine Phase der Produkt-Kernjourney.

## Capabilities

### New Capabilities

_Keine._

### Modified Capabilities

- `agent-workflows`: neue Anforderung „Retro prüft neue Regel gegen den geregelten Bestand“.

## Impact

- Datei: `.agents/skills/retro/SKILL.md` (Schritt 4).
- Spec: `openspec/specs/agent-workflows/spec.md`.
