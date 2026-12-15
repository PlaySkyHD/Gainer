# Proposal

## Why

`.gitattributes` setzt `openspec/specs/**/spec.md merge=union`. Nimmt `implement-issue` den Archiv-Commit nach einem Main-Merge per `git revert` zurück, behält der union-Treiber die eigenen Anforderungen in der Hauptspec; im Lauf zu PR #1096 meldete die strikte Validierung danach „ADDED failed … already exists“ (Issue #1099). Bereinigt ein Agent nach einem Main-Merge die Hauptspec in einem eigenen Commit, ist der Head kein Merge mehr, und `review_brief.py --merge-of` fällt auf die volle Runde zurück (Issue #1100, als Duplikat in #1099 gebündelt).

## What Changes

- `implement-issue`: Nach dem Revert eines Archiv-Commits `git diff --exit-code origin/main...HEAD -- openspec/specs` ausführen; bei Exit 1 und ohne uncommittete Änderungen unter `openspec/specs` (sonst anhalten) die Hauptspecs aus der Merge-Base wiederherstellen und vor dem Push per `git commit --amend --no-edit` in den Revert-Commit aufnehmen; jeder andere Exit-Code als 0 oder 1 gilt als unbekannt.
- `batch-delivery.md`, Absatz zu `merge=union`: Bereinigungen nach einem Main-Merge vor dem Push per Amend in den Merge-Commit aufnehmen, damit die Merge-Nachprüfung möglich bleibt.

Non-Goals: `.gitattributes` (union bleibt), `review_brief.py`, `scripts/lint.sh`, `merge-gate.md`. Keine Security-Auswirkungen, keine Breaking Changes; keine APIs, Datenmodelle oder Backend-Komponenten betroffen. Zuordnung: Agenten-Workflow, nicht Teil der Produkt-Kernjourney.

## Capabilities

### New Capabilities

### Modified Capabilities
- `agent-workflows`: neue Anforderungen „Archiv-Revert nach Union-Merge bereinigt Hauptspecs“ und „Bereinigung nach Main-Merge im Merge-Commit“; bestehende Anforderungen bleiben unverändert.

## Impact

`.agents/skills/implement-issue/SKILL.md` (Rücknahmeregel nach Schritt 5), `.agents/skills/batch-delivery.md` (Absatz zu `merge=union`); Hauptspec `openspec/specs/agent-workflows/spec.md`.
