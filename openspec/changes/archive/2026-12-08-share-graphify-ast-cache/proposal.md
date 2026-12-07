# Proposal

## Why

In einem frischen Worktree fehlt der AST-Cache von Graphify. Der synchrone Kaltaufbau im SessionStart-Hook dauert dann rund 90 bis 100 Sekunden und überschreitet das Startfenster mancher Laufzeitumgebungen (#757). Der Hauptcheckout desselben Repositorys hat meist einen gefüllten Cache; mit ihm sinkt der Aufbau auf etwa 30 Sekunden, ohne den synchronen Vertrag zu ändern.

## What Changes

- Der SessionStart-Helfer übernimmt vor dem Extract `graphify-out/cache/ast` aus dem Hauptcheckout, wenn dieser Ordner im aktuellen Worktree fehlt. Die Quelle ermittelt er aus Git (Elternverzeichnis des gemeinsamen Git-Verzeichnisses), nicht aus Host-Pfaden.
- Kopiert wird innerhalb desselben Locks wie der Extract, nur `cache/ast`, nie `graph.json`.
- Fehlt die Quelle oder scheitert das Kopieren, läuft der Extract kalt wie bisher; ein Kopierfehler steht im Log und erzeugt keine Warnung über den Graphzustand.
- `.agents/hooks/README.md` beschreibt die Cache-Übernahme.

Non-Goals: Hintergrundaufbau, Änderung von `BUILD_TIMEOUT` oder Hook-Timeouts, Suche nach anderen Worktrees als Cache-Quelle, Änderungen an Graphify. Keine Breaking Changes. Security: Es werden nur lokale, ignorierte Cache-Dateien desselben Repositorys kopiert; keine Fitnessdaten, APIs, Datenmodelle oder Backend-Komponenten betroffen. Zuordnung: Agent-Tooling, keine Produktjourney.

## Capabilities

### New Capabilities

### Modified Capabilities
- `agent-workflows`: neue Anforderung zur Übernahme des AST-Caches aus dem Hauptcheckout im frischen Worktree; „Lokaler Codegraph vor Sessionarbeit“ bleibt unverändert.

## Impact

- `.agents/hooks/graphify_session_start.py`
- `tests/skills/test_graphify_session_start.py`
- `.agents/hooks/README.md`
- `openspec/specs/agent-workflows/spec.md` (beim Archivieren)
