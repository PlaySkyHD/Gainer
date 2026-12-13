# Proposal

## Why

`frontmatter_paths` in `review_brief.py` erkennt `paths:` nur als Block-Liste. Eine Instruction mit der YAML-Inline-Liste `paths: ["**/*.sh"]` liefert `None` und gilt damit im Review-Brief als Pflicht für jeden Diff, auch ohne passende Datei (#919, aufgefallen im Refinement von #797). Die Form ist zulässiges YAML und wird von keinem Test oder keiner Regel ausgeschlossen.

## What Changes

- `frontmatter_paths` liest zusätzlich die Inline-Liste `paths: ["a", 'b']`: Inhalt zwischen `[` und `]`, an Kommas getrennt, je Wert Leerraum und Anführungszeichen entfernt, leere Werte verworfen.
- Eine Zeile `paths: <wert>`, die weder leer noch eine `[...]`-Liste ist, löst `BriefError` aus; `required_instructions` nennt dabei den Dateinamen, `main` endet mit Exit 1.
- Tests in `tests/skills/test_review_brief.py`: Inline- und Block-Liste ergeben dieselben Globs, ungültiger Wert ergibt `BriefError` und Exit 1, alle echten Instructions liefern eine nicht leere Liste oder `None`, jede Instruction außer `code-review` hat ihren Symlink unter `.claude/rules/`.

## Capabilities

### New Capabilities

### Modified Capabilities
- `agent-workflows`: neue Anforderung „Frontmatter-Formen der Instructions im Review-Brief“.

## Impact

- Betroffen: `.agents/skills/code-review/scripts/review_brief.py`, `tests/skills/test_review_brief.py`. Keine APIs, Datenmodelle oder Backend-Komponenten, keine Produktfunktion (Agent-Umgebung, keine Kernjourney).
- Breaking Changes: keine. Alle vorhandenen Instructions nutzen Block-Listen oder kein `paths:` und ergeben denselben Brief.
- Non-Goals: neue Instructions (#797), Ladelogik von Claude Code, volle YAML-Unterstützung (Globs mit Komma in der Inline-Liste).
