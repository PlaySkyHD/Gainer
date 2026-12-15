# Proposal

## Why

Im Lauf `dlv-20261210-training-feedback` hatten 25 Issues vor der Laufvorgabe „höchstens drei Runden“ im Schnitt etwa vier Review-Runden; Folgerunden fanden meist nur Hinweise, deren Behebung jeweils einen neuen Head und damit eine volle Runde erzeugte (#835/PR #896, #948/PR #975, #1044/PR #1059 mit 12 Runden). Keine Regel unterscheidet bestätigte Fehler von Hinweisen, keine begrenzt die Rundenzahl, und Härtung externer Infrastruktur ist nicht als Nicht-Befund genannt (Issue #950, Nutzerentscheidung vom 2026-12-15, Punkte 1, 3 und 4).

## What Changes

- `implement-issue`: neuer Absatz „Review-Runden“ statt des Satzes „Befunde beheben oder belegt triagieren …“. Er definiert bestätigte Fehler und Merge-Blocker, lässt Hinweise ohne neuen Head begründet stehen oder erfasst sie als Folge-Issue, begrenzt Review-Runden auf drei je Issue (Zählregel) und hält vor einer vierten Runde mit einer Frage an den Nutzer an.
- `pr-delivery` Schritte 3 und 5 sowie `merge-gate.md` verweisen auf diesen Absatz, ohne die Bedingung zu wiederholen.
- `code-review.instructions.md`, „Kein Befund“: Betriebsdokumentation und Härtung von Infrastruktur außerhalb des Repositorys nur bei verletzter Zusage aus Spec, Datenschutzseite oder Akzeptanzkriterien.

Non-Goals: Delta-Folgerunde nach einem Fix und `review_brief.py --fix-of` (#1103); Merge ohne Review am Head (bleibt verboten); `code-review/SKILL.md`. Keine Security-Auswirkungen, keine Breaking Changes; keine APIs, Datenmodelle oder Backend-Komponenten betroffen. Zuordnung: Agenten-Workflow, nicht Teil der Produkt-Kernjourney.

## Capabilities

### New Capabilities

### Modified Capabilities
- `agent-workflows`: neue Anforderungen „Hinweise ohne Fehler ohne neuen Head“, „Höchstens drei Review-Runden je Issue“ und „Härtung externer Infrastruktur nur bei verletzter Zusage“; bestehende Anforderungen bleiben unverändert.

## Impact

`.agents/skills/implement-issue/SKILL.md`, `.agents/skills/pr-delivery/SKILL.md`, `.agents/skills/pr-delivery/references/merge-gate.md`, `.agents/instructions/code-review.instructions.md`; Hauptspec `openspec/specs/agent-workflows/spec.md`.
