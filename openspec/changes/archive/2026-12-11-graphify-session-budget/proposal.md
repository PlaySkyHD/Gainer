# Proposal

## Why

Der erste Lauf neuer Sessions in frischen Worktrees scheitert weiter mit „The provider could not start this turn“ (#921). Der SessionStart-Hook baut den Graphen synchron; mit dem AST-Cache des oft veralteten Hauptcheckouts dauert das rund 110 s, unter Last auch mit aktuellem Cache noch über 90 s. Das Startfenster des Providers liegt bei etwa 90 s. Eine bessere Cache-Quelle allein reicht nicht: Der Sessionstart darf nur ein festes Budget auf den Graphen warten.

## What Changes

- Der Hook startet Lock, Cache-Übernahme und Extract in einem abgekoppelten Worker (`--worker <run-id>`) und wartet höchstens `SYNC_BUDGET = 45` s auf dessen Statusdatei `graphify-out/session-start.status`.
- Innerhalb des Budgets bleibt der Kontext wie bisher (Erfolg oder Warnung). Danach kehrt der Hook mit Exit 0 zurück und meldet: Aufbau läuft im Hintergrund, Graph nicht als aktuell bestätigt, vor der ersten Graph-Navigation `python3 .agents/hooks/graphify_session_start.py --wait` ausführen.
- `--wait` blockiert bis zum Ergebnis des zuletzt gestarteten Laufs (`graphify-out/session-start.run`) und endet mit Exit 0 bei Erfolg, sonst 1.
- Fehlt der AST-Cache, übernimmt der Worker ihn aus dem Checkout desselben Repositorys mit dem jüngsten `graph.json` (Hauptcheckout und alle verknüpften Worktrees), per Hardlink mit Kopie als Rückfall.
- `CLAUDE.md` und `.agents/hooks/README.md` beschreiben `--wait` statt eines parallelen `graphify update .`.

Non-Goals: Änderungen an graphify, `--max-workers`, Hook-Timeouts der Clients, `stale_checkout_notice.py`, Host-Einrichtung. Keine Breaking Changes für Nutzer der App. Security: nur lokale, ignorierte Cache-Dateien desselben Repositorys; keine Fitnessdaten, APIs oder Backend-Komponenten betroffen. Zuordnung: Agent-Tooling.

## Capabilities

### New Capabilities

### Modified Capabilities
- `agent-workflows`: „Lokaler Codegraph vor Sessionarbeit“ wartet nur noch bis zu einem festen Budget; „AST-Cache aus Hauptcheckout im frischen Worktree“ wird zu „AST-Cache aus aktuellstem Checkout im frischen Worktree“ mit Hardlink-Übernahme.

## Impact

- `.agents/hooks/graphify_session_start.py`
- `tests/skills/test_graphify_session_start.py`
- `.agents/hooks/README.md`
- `CLAUDE.md`
- `openspec/specs/agent-workflows/spec.md` (beim Archivieren)
