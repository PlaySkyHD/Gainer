## Why

Im Delivery-Preflight von #561 verlangte `refine-issue` eine Ziel-Capability und `refinement-readiness.md` beobachtbare Akzeptanzkriterien. Retro-Issues wie #561, #563, #566 und #568 enthalten beides nicht, weil die Body-Vorlagen in `retro` und `create-issue` nur Beobachtung, Ursache, Vorschlag und Kategorie vorgeben. Der Agent musste Capability und Kriterien jedes Mal selbst ableiten; streng gelesen wäre jedes solche Issue `blocked-needs-refinement` (#569).

## What Changes

- `retro`, Abschnitt „Issues“: Die Body-Vorlage nennt nach **Vorschlag** zusätzlich **Akzeptanzkriterien** (ein bis drei beobachtbare Prüfungen) und **Ziel-Capability** (OpenSpec-Capability des späteren Changes, mit Verweis auf die Regel in `code-review.instructions.md`, Abschnitt „OpenSpec“).
- `create-issue`: Der Satz für `agent-retro` nennt dieselben Teile.

Entscheidungen: Die Vorlage ergänzt statt die Readiness-Prüfung für Retro-Issues zu lockern; die Zuordnungsregel bleibt in `code-review.instructions.md` und wird nur verwiesen.

Non-Goals: Nachpflege bestehender Retro-Issues, Änderungen an `refine-issue` oder `refinement-readiness.md`.

## Capabilities

### New Capabilities

### Modified Capabilities
- agent-workflows: Retro-Issues nennen Akzeptanzkriterien und Ziel-Capability.

## Impact

`.agents/skills/retro/SKILL.md`, `.agents/skills/create-issue/SKILL.md`.
