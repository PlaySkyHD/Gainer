# Proposal

## Why

Ein schreibendes Refinement mit belegtem Ergebnis `already-done` lässt das Issue offen im Status Backlog. Kein Skill regelt das Schließen, deshalb kommt das Issue in die nächste Refinement-Auswahl und wird erneut geprüft. Belegt im Lauf `retro-20261213a` mit #850 und #814, die der Orchestrator danach von Hand schließen musste (#962).

## What Changes

- `.agents/skills/refinement/SKILL.md`: Ergibt das Refinement belegt `already-done`, veröffentlicht es den Beleg mit `origin/main`-SHA als Kommentar und schließt das Issue im selben Lauf, mit `--reason completed`, wenn ein benannter Commit oder PR es erledigt hat, sonst mit `--reason "not planned"`. Danach liest es Zustand und nativen Status mit read-issue zurück und prüft den nativen Parent über complete-parent-issue. Ohne Schreibauftrag gibt es das Schließen als nächsten Schritt an den Aufrufer zurück.
- Frontmatter von `refinement/SKILL.md`: `complete-parent-issue` in `direct_skills` (L3 → L2); `layers.json` und `docs/skill-graph.html` über `check_skill_layers.py --write-registry`.
- `.agents/skills/issue-lifecycle.md`: Zeile „Refinement“ nennt das Schließen nach belegtem already-done.

Non-Goals: Änderungen an refine-issue (L2 liefert weiter nur das Ergebnis), deliver-issues, deliver-retro-issues und batch-delivery; der Zielpfad-Hinweis vor dem Refinement („wird weder geschlossen noch übersprungen“) bleibt unverändert, weil er vor dem Refinement gilt.

Security: keine Auswirkung auf App, API oder Daten. Breaking Changes: keine.

Einordnung: Agent-Workflow, keine Produktfunktion; keine APIs, Datenmodelle oder Backend-Komponenten betroffen.

## Capabilities

### New Capabilities

Keine.

### Modified Capabilities

- `agent-workflows`: neue Anforderung „Refinement schließt belegtes already-done“.

## Impact

`.agents/skills/refinement/SKILL.md`, `.agents/skills/issue-lifecycle.md`, `layers.json`, `docs/skill-graph.html`.
