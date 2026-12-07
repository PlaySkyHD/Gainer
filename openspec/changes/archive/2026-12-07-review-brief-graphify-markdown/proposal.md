# Proposal

## Why

Im Review vor dem Push für #738 (PR #743) enthielt der von `review_brief.py` erzeugte Brief im Abschnitt „Werkzeuge“ die Anweisung „`graphify query` vor grep oder dem Lesen von Quelldateien“ ohne Ausnahme. Seit #738 nimmt `CLAUDE.md` reine Markdown-Fragen davon aus, weil der Graph code-only ist. Die Pflichtpfade eines Reviews sind Instructions und andere Markdown-Dateien, also genau solche Fragen. Der Reviewer bekam damit zwei widersprüchliche Anweisungen (Issue #744). Ursache ist `tooling_section()` in `.agents/skills/code-review/scripts/review_brief.py`, die die Regel ohne die Ausnahme ausschreibt.

## What Changes

- `.agents/skills/code-review/scripts/review_brief.py`, `tooling_section()`: Die graphify-Zeile nennt zusätzlich „Reine Markdown-Fragen (Instructions, Skills, Specs) gehen ohne `graphify query` direkt per `git grep`, weil der Graph code-only ist.“ Die OpenSpec-Zeile bleibt unverändert.
- `tests/skills/test_review_brief.py`: Test, dass der Abschnitt „Werkzeuge“ die Ausnahme mit `git grep` sowie weiterhin `graphify update .` und `graphify query` nennt.

Non-Goals: keine Änderung an `CLAUDE.md`, am SessionStart-Hook, an `.agents/skills/retro/SKILL.md` (betrifft den Code-Abgleich), an der Upstream-Quelle `.agents/skills/graphify/` und am externen PreToolUse-Hinweis von graphify; keine Coverage-Fragen aus #742.

Security-Auswirkungen: keine. Breaking Changes: keine. Keine APIs, Datenmodelle oder Backend-Komponenten betroffen; reine Agent-Navigation im Review, Querschnitt ohne Zuordnung zur Kernjourney.

## Capabilities

### New Capabilities

Keine.

### Modified Capabilities

- `agent-workflows`: neue Anforderung „Graph-Hinweis im Review-Brief“.

## Impact

Betroffen sind `review_brief.py` und sein Test. App, Backend, Datenverarbeitung, Privacy-Artefakte und Oberfläche bleiben unverändert.
