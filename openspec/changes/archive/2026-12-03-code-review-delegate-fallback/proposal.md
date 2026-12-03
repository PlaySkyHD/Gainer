## Why

Bei der Delivery von #591 im Batch `retro-batch-20261203T2215Z` lief der Agent als nativer Subagent eines T3-Threads. `code-review` Schritt 2 verlangt in T3 einen `delegate_task`-Review-Task. Der Aufruf scheiterte mit `parent_not_active` („The calling provider no longer owns an active thread run.“). Der Agent wich auf einen nativen Claude-Subagent aus, ohne dass der Skill diesen Weg nennt (Issue #601). Im Preflight von #601 ließ sich das aus einem nativen Subagent erneut nachstellen, obwohl `orchestrator_capabilities` für den Claude-Provider `canRunChildTask: true` meldete.

## What Changes

- `.agents/skills/code-review/SKILL.md` Schritt 2: Lehnt `delegate_task` den Aufruf mit `parent_not_active` ab, startet der Workflow einen nativen Claude-Subagent mit demselben Brief als unabhängigen Reviewer und weist die abweichende Methode aus. `canRunChildTask` im Katalog belegt die Verfügbarkeit nicht.
- Schritt 6 und Ergebnisangabe: Im Fallback ist jede neue Runde ein neuer nativer Subagent mit Originalbrief; statt der Task-ID wird die Subagent-ID ausgewiesen.
- Folgestellen: `pr-delivery/references/merge-gate.md` und `pr-delivery/SKILL.md` akzeptieren im Review-Beleg auch die Subagent-ID; `deliver-issues/SKILL.md` nennt Folgerunden im Fallback als neuen nativen Subagent.
- Non-Goals: keine Änderung an sol-loop, council, babysit-pr, Skripten oder CI. Keine Aussage, dass der Fehler bei jedem Batch-Lauf auftritt. Keine Security-Auswirkungen, keine Produktkomponenten betroffen.

## Capabilities

### New Capabilities

### Modified Capabilities
- `agent-workflows`: neue Anforderung zum Review-Fallback, wenn `delegate_task` mit `parent_not_active` scheitert.

## Impact

- `.agents/skills/code-review/SKILL.md` (Schritte 2 und 6, Ergebnisabsatz).
- `.agents/skills/pr-delivery/references/merge-gate.md`, `.agents/skills/pr-delivery/SKILL.md`, `.agents/skills/deliver-issues/SKILL.md` (Review-Beleg und Folgerunden).
- Spec `openspec/specs/agent-workflows/spec.md` (ADDED-Anforderung).
