# Proposal

## Why

Bei #818 (PR #880) musste der Agent drei Regeln gegeneinander abwägen, die einen Parent mit eigenem, abgegrenztem Lieferumfang nicht nennen: `complete-parent-issue` Schritt 2 („Offene Kinder … verhindern Abschluss“), `create-pull-request` (kein unerfüllter Parent als schließende Verknüpfung) und `issue-lifecycle.md` („Ein fertiges Kind schließt den Parent nicht automatisch“). Bliebe ein solcher Parent offen, blockierten er und seine `blocked_by`-Kinder sich gegenseitig (#884).

## What Changes

- `issue-lifecycle.md`: Ein Parent, der seine Kinder ausdrücklich aus den eigenen Kriterien ausnimmt, wird durch seinen eigenen gemergten PR über die schließende Verknüpfung geschlossen; offene Kinder halten ihn nicht offen.
- `complete-parent-issue/SKILL.md` Schritt 2: Nur offene Kinder, die zum Parent-Scope gehören, verhindern den Abschluss; für einen Parent mit eigenem Lieferumfang gilt der Issue-Lifecycle.
- Spec `agent-workflows`, Anforderung „Fachlich geprüfter Parent-Abschluss“: neues Szenario „Parent mit eigenem Lieferumfang“.

## Capabilities

### New Capabilities

### Modified Capabilities
- `agent-workflows`: Szenario „Parent mit eigenem Lieferumfang“ in „Fachlich geprüfter Parent-Abschluss“.

## Impact

- Betroffen: `.agents/skills/issue-lifecycle.md`, `.agents/skills/complete-parent-issue/SKILL.md`, `openspec/specs/agent-workflows/spec.md`. Keine Aufrufkanten, Skripte, APIs oder Produktfunktionen.
- `create-pull-request` bleibt unverändert: Ein Parent mit eigenem Lieferumfang ist nach seinem PR nicht unerfüllt.
- Ohne ausdrückliche Ausnahme im Parent-Body gilt der Parent weiter als Scope-Parent (unverändertes Verhalten).
- Non-Goals: `pr-delivery`, `deliver-issue`, `deliver-issues`, `merge-pull-request`, Refinement-Skills, nachträgliche Änderungen an #818 oder dessen Kindern.
