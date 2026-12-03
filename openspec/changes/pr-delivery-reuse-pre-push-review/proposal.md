## Why

Seit #556 archiviert `implement-issue` den Change samt Spec-Sync vor dem Review vor dem Push. Der dort geprüfte vollständige Diff entspricht damit genau dem späteren PR-Diff. `pr-delivery` Schritt 3 verlangt trotzdem direkt nach PR-Erstellung ein weiteres unabhängiges Review. Bei PR #564 und PR #567 wurde diese zweite Runde am unveränderten Head und derselben Basis übersprungen, ohne dass eine Regel das deckt (#568). Die Merge-Kriterien verlangen nur ein abgeschlossenes Review am aktuellen Head.

## What Changes

- `pr-delivery` Schritt 3: Nach dem ersten Satz folgt die Regel, dass ein abgeschlossenes `code-review` vor dem Push aus `implement-issue` an genau der PR-Head-SHA als PR-Review gilt, wenn es den vollständigen Diff gegen `git merge-base origin/main <head>` abdeckte, und dessen Beleg übernommen wird. Die Merge-Basis ist durch den Head festgelegt, daher braucht der Beleg keine eigene Basis-SHA. Eine neue Runde ist erst bei neuem Head nötig.

Non-Goals: keine Änderung an `code-review`, an den Merge-Kriterien (`pr-delivery/references/merge-gate.md`), an `implement-issue` oder an den Schichtmetadaten.

## Capabilities

### Modified Capabilities
- agent-workflows: pr-delivery übernimmt ein Review vor dem Push am selben Head und derselben Basis als PR-Review.
