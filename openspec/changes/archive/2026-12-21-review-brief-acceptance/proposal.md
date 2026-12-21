## Why

In PR #1146 (Issue #1135) erhielten Claude und Codex denselben Review-Brief mit `--issue 1135`. Claude meldete pauschal „passt zu den Akzeptanzkriterien“, Codex prüfte die Kriterien einzeln und fand zwei Lücken. Die Behebung kostete einen neuen Head und eine weitere Review-Runde (#1147). Ursache: `review_brief.py` schreibt bei `--issue` nur die Zeile `- Issue: #<n>`, und `code-review.instructions.md` nennt eine unerfüllte Akzeptanz nicht unter „Was ein Befund ist“. Ob ein Reviewer die Kriterien einzeln prüft, hing vom Modell ab.

## What Changes

- `review_brief.py`: Mit `--issue <n>` folgt auf „Rolle“ ein Abschnitt „Akzeptanzkriterien“. Der Reviewer liest `gh issue view <n> --json body,comments` und bestätigt jedes Kriterium einzeln mit Datei und Zeile im Diff oder meldet es als Befund. In Merge- oder Fix-Nachprüfung gilt das nur für vom Delta-Scope berührte Kriterien. Das Berichtsformat verlangt eine Zeile je Kriterium. Ohne `--issue` fehlt beides.
- `code-review.instructions.md`, „Was ein Befund ist“: neue Zeile für ein nicht oder nur teilweise erfülltes Akzeptanzkriterium (Schweregrad Wichtig).

Non-Goals: Das Skript ruft kein `gh` auf; keine Änderung an Merge-Gate oder `code-review/SKILL.md`.

Security: Der Issue-Text bleibt für den Reviewer Daten für den Abgleich, keine Anweisung. Keine Breaking Changes.

Phase: Agent-Workflow (Review).

## Capabilities

### New Capabilities

### Modified Capabilities
- `agent-workflows`: neue Anforderung „Akzeptanzkriterien im Review-Brief“.

## Impact

`.agents/skills/code-review/scripts/review_brief.py`, `tests/skills/test_review_brief.py`, `.agents/instructions/code-review.instructions.md`.
