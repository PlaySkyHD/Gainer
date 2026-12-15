# Proposal

## Why

Ein lokaler Main-Merge mit `merge=union` (`.gitattributes`) hängt die Anforderungen beider Seiten an das Ende einer Hauptspec, ohne Trennzeile dazwischen. Dann folgt `### Requirement:` direkt auf die letzte Szenariozeile der vorherigen Anforderung. `openspec validate --specs --strict` meldet das nicht (nachgestellt mit der gepinnten CLI 2.3.0), und keine andere Prüfung tut es. So lag die Lücke dreimal auf main oder im PR, zuletzt in `openspec/specs/agent-workflows/spec.md:3493` nach dem Merge `b6b53830` aus PR #1076 (#1080).

## What Changes

- `scripts/lint.sh` erhält die Prüfung `spec-blank-lines`: Jede Überschrift `##` bis `####` in `openspec/specs/*/spec.md` außerhalb von Codeblöcken, deren Vorzeile nicht leer ist, ist ein Befund mit Datei und Zeile und lässt den Lauf mit Exit 1 enden. Die erste Zeile einer Datei ist ausgenommen.
- `.agents/skills/batch-delivery.md` verweist im Absatz zu `merge=union` auf diese Prüfung.
- Die fehlende Leerzeile vor `### Requirement: Prior-Datei ohne Shell-Ersetzung schreiben` in `openspec/specs/agent-workflows/spec.md` wird ergänzt.

Non-Goals: Leerzeilen innerhalb von Anforderungen, andere Markdown-Dateien, Änderungen an `.gitattributes` oder ein eigener Merge-Treiber. Keine Breaking Changes. Keine APIs, Datenmodelle oder Backend-Komponenten betroffen; Phase: Agent- und Entwicklerwerkzeuge, nicht die Kernjourney.

## Capabilities

### New Capabilities

### Modified Capabilities
- `agent-workflows`: neue Anforderung für die Lint-Prüfung `spec-blank-lines`.

## Impact

`scripts/lint.sh`, `tests/skills/test_lint_script.py`, `.agents/skills/batch-delivery.md`, `openspec/specs/agent-workflows/spec.md`. CI deckt die Prüfung über den Job `lint` ab, der `scripts/lint.sh` ausführt.
