## ADDED Requirements

### Requirement: Transkript-Slug in der Retro
Retro Schritt 1 und der Docstring von `scripts/agent-usage.py` SHALL den Slug unter `~/.claude/projects/` als Arbeitsverzeichnis der Session beschreiben, in dem jedes `/` und jedes `.` durch `-` ersetzt ist. Retro Schritt 1 SHALL zusätzlich nennen, wie der Ordner über `ls ~/.claude/projects | grep <letztes Pfadsegment>` gefunden wird.

#### Scenario: Retro in einem T3-Worktree
- **GIVEN** eine Session lief im Arbeitsverzeichnis `/home/<user>/.t3/worktrees/Gainer/<id>`
- **WHEN** der Agent nach Retro Schritt 1 den Slug für `agent-usage.py` bildet
- **THEN** verwendet er `-home-<user>--t3-worktrees-Gainer-<id>` und findet das Transkript
