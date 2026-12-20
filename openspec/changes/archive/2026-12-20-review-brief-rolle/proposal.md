# Proposal

## Why

In der Delivery von #845 (PR #1127, Review vor dem Push, Runde 1) las der Codex-Reviewer `.agents/skills/code-review/SKILL.md` und startete daraufhin selbst ein weiteres Claude-Review über den vollen Diff von 44 Dateien. Das kostete rund 15 Minuten bis zur Triage. Ursache: Weder der Brief aus `review_brief.py` noch Schritt 4 in `code-review/SKILL.md` sagen dem Reviewer, dass er selbst das Review dieser Runde ist; der Skill beschreibt den Ablauf des Aufrufers (Issue #1128).

## What Changes

- `review_brief.py` gibt direkt nach „## Ziel“ in jeder Variante (volle Runde, Merge- und Fix-Nachprüfung, Rückfall auf die volle Runde) einen Abschnitt „## Rolle“ aus: Der Reviewer ist das Review dieser Runde, startet keine weiteren Reviewer, Subagents oder `delegate_task`, führt den Ablauf aus `code-review/SKILL.md` nicht aus, weil dieser den Aufrufer beschreibt, und ändert keine versionierten Dateien.
- Abweichung vom Issue-Vorschlag „Du änderst keine Dateien“: Der Abschnitt „Werkzeuge“ verlangt `npm ci --prefix tools/openspec` und gegebenenfalls `graphify update .`; beide schreiben nur ignorierte Dateien. „keine versionierten Dateien“ vermeidet den Widerspruch.
- `code-review/SKILL.md` Schritt 4 nennt den Abschnitt in einem Satz.
- `tests/skills/test_review_brief.py` prüft den Abschnitt in allen Varianten.

Non-Goals: Änderungen an der Codex- oder Claude-Startlogik in Schritt 2 und am Abschnitt „Zusätzliches Codex-Review“. Keine Security-Auswirkungen, keine Breaking Changes; keine APIs, Datenmodelle oder Backend-Komponenten betroffen. Zuordnung: Agenten-Workflow, nicht Teil der Produkt-Kernjourney.

## Capabilities

### New Capabilities

### Modified Capabilities
- `agent-workflows`: neue Anforderung „Rolle des Reviewers im Review-Brief“; bestehende Anforderungen bleiben unverändert.

## Impact

`.agents/skills/code-review/scripts/review_brief.py`, `.agents/skills/code-review/SKILL.md`, `tests/skills/test_review_brief.py`; Hauptspec `openspec/specs/agent-workflows/spec.md`.
