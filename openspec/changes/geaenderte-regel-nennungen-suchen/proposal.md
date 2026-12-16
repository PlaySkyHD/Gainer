# Proposal

## Why

Das Refinement von #1103 legte zwei Spec-Änderungen fest, übersah aber die Anforderung „Review-Brief per Skript“, die die Merge-Nachprüfung als einzige Ausnahme nannte. Erst die Umsetzung (PR #1105) fand sie per `git grep`. `refinement-readiness.md` gleicht im Punkt „Legt das Design dieselbe Regel in mehreren Zieldateien fest …“ (#1048) nur die vom Design gewählten Zieldateien ab; eine Pflicht, alle bestehenden Nennungen einer geänderten Regel oder Ausnahme zu suchen und jeden Treffer auszuweisen, fehlt. Issue #1106.

## What Changes

- `.agents/skills/refinement-readiness.md`, Designphase, Punkt „Legt das Design dieselbe Regel in mehreren Zieldateien fest …“: ein angehängter Satz verlangt je Begriff der Regel und jeder Ausnahme `git grep -n -i '<Begriff>' origin/main -- .agents openspec/specs`. Jeder Treffer steht im Issue mit Änderung im Scope oder begründet unverändert. Eine Suche, die die geänderte Stelle selbst nicht trifft oder mit Exit größer 1 endet, gilt als nicht ausgeführt (Regel zu null Treffern in derselben Designphase).

Non-Goals: `refine-issue/SKILL.md` (allgemeiner Spec-Abgleich bleibt), `retro/SKILL.md` Schritt 4, Code-Suche außerhalb `.agents`. Keine Security-Auswirkungen, keine Breaking Changes; keine APIs, Datenmodelle oder Backend-Komponenten betroffen. Zuordnung: Agenten-Workflow, nicht Teil der Produkt-Kernjourney.

## Capabilities

### New Capabilities

### Modified Capabilities
- `agent-workflows`: neue Anforderung „Bestehende Nennungen einer geänderten Regel suchen“. „Gleiche Regel in mehreren Zieldateien eines Designs“ bleibt unverändert.

## Impact

`.agents/skills/refinement-readiness.md`; Hauptspec `openspec/specs/agent-workflows/spec.md`.
