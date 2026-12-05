# Proposal

## Why

Bei der Ideenaufnahme für #654 suchte ein Agent nach `AGENTS.md`, fand sie nicht und schloss die Ideenaufnahme ab, ohne die vorhandene `CLAUDE.md` im Repository-Root zu lesen. Erst der Nutzer wies im Refinement darauf hin. `.agents/skills/run-with-retro/SKILL.md` ist der gemeinsame Einstieg für eigenständig beauftragte fachliche Skills, nennt das Lesen des Repository-Einstiegs aber nicht (Issue #655).

## What Changes

- `.agents/skills/run-with-retro/SKILL.md`: vor Schritt 1 (Zielskill-Ausführung) eine kurze Auswahlregel: vor dem fachlichen Auftrag die vorhandenen Repository-Einstiegsdateien prüfen; neben automatisch geladenen Anweisungen die vorhandene `CLAUDE.md` lesen; eine fehlende `AGENTS.md` ersetzt diese Prüfung nicht; nur existierende Dateien laden und bereits gelesene Fassungen wiederverwenden.
- Neue Anforderung in `agent-workflows` und Strukturtest `tests/skills/test_run_with_retro_entry.py`.
- Entscheidung: kein design.md; nur ein Regelsatz. Verworfen: eine zusätzliche Root-Datei `AGENTS.md` oder eine Kopie der Regeln (Dopplung, CLAUDE.md enthält nur Verweise).
- Non-Goals: keine Änderung an `CLAUDE.md`, an anderen Einstiegen (deliver-issue, deliver-issues) oder an Skill-Schichten und -Kanten; kein neuer Skill-Aufruf.
- Security: keine Auswirkungen. Breaking Changes: keine. Keine APIs, Datenmodelle oder Backend-Komponenten betroffen; Agent-Umgebung, keine Produktjourney.

## Capabilities

### New Capabilities

### Modified Capabilities
- `agent-workflows`: neue Anforderung zum Laden des Repository-Einstiegs in run-with-retro.

## Impact

- Betroffen: `.agents/skills/run-with-retro/SKILL.md`, `tests/skills/test_run_with_retro_entry.py`. `.agents/skills/layers.json` bleibt unverändert (keine neue Kante).
