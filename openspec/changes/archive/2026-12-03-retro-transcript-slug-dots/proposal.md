## Why

Die Retro ruft `scripts/agent-usage.py` mit `~/.claude/projects/<slug>/<session-id>` auf. Retro Schritt 1 beschreibt den Slug als Arbeitsverzeichnis „with `/` replaced by `-`“. Claude Code ersetzt aber auch `.` durch `-`: Für einen T3-Worktree unter `~/.t3/worktrees/...` heißt der Ordner `-home-<user>--t3-worktrees-...`, nicht `-home-<user>-.t3-worktrees-...`. Bei der Retro zum Refinement von #566 meldete das Skript deshalb „Keine Transkripte gefunden.“ (#574). Der Docstring von `scripts/agent-usage.py` enthält dieselbe unvollständige Regel.

## What Changes

- `retro` Schritt 1: Der Halbsatz „`<slug>` is the session's working directory with `/` replaced by `-`“ wird ersetzt durch „`<slug>` is the session's working directory with every `/` and `.` replaced by `-` (find it with `ls ~/.claude/projects | grep <last path segment>`)“. Der übrige Satz bleibt unverändert.
- `scripts/agent-usage.py`, Docstring: Der Slug ersetzt `/` und `.` durch `-`.
- Die Pflicht steht als eigene ADDED-Anforderung, statt die bestehende Verbrauchsanforderung zu verlängern.

Non-Goals: keine Änderung am Verhalten von `agent-usage.py`, keine automatische Slug-Ermittlung.

## Capabilities

### Modified Capabilities
- agent-workflows: Die Retro beschreibt den Transkript-Slug so, wie Claude Code ihn bildet.
