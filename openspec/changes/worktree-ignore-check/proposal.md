# Proposal

## Why

In #652 / PR #664 legte `prepare_worktree.py` einen Worktree innerhalb des Nutzercheckouts an, der nicht ignoriert war; `git status` meldete danach `?? .worktrees/` (Issue #663). Der Helfer prüft nur Absolutheit, Existenz und Branchkollision des Ziels, nicht, ob ein Ziel im Repository ignoriert ist.

## What Changes

- `.agents/skills/prepare-worktree/scripts/prepare_worktree.py`: Liegt das aufgelöste Ziel innerhalb der Git-Wurzel, bestätigt `git check-ignore -q --no-index --stdin -z` den relativen Pfad vor dem ersten Fetch. Nur Exit 0 gibt frei; Exit 1 bricht mit „Worktree path inside the repository must be git-ignored“ ab, jeder andere Code, Timeout oder fehlendes Git als Werkzeugfehler. Der Pfad geht NUL-terminiert über stdin, nie als argv.
- `.agents/skills/prepare-worktree/SKILL.md`: kurzer Hinweis auf die neue Vorbedingung.
- `tests/skills/test_delivery_helpers.py`: Verhaltenstests für unignoriertes, ignoriertes, negiertes, symlinkaufgelöstes Ziel und Pfade mit Leerzeichen/Zeilenumbruch sowie Werkzeugfehler.
- Non-Goals: keine automatische `.gitignore`-Änderung, kein Standardordner, kein Verschieben oder Löschen vorhandener Worktrees, kein Stash/Reset. Aufrufer und JSON-Ausgabe bleiben unverändert.

## Capabilities

### New Capabilities

### Modified Capabilities
- `agent-workflows`: neue Anforderung, dass ein Worktree-Ziel innerhalb des Repositorys nachweislich ignoriert sein muss.

## Impact

- Betroffen: Skill-Helfer `prepare-worktree`, dessen Skill-Text und Skill-Tests. Keine Produktkomponenten, APIs oder Datenmodelle. Breaking Changes: Aufrufe mit unignoriertem internem Ziel schlagen jetzt fehl; externe Ziele sind unverändert.
